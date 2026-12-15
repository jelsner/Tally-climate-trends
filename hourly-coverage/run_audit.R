#!/usr/bin/env Rscript
# Local-only coverage audit, not a temperature trend or a gap-filled data series.
for(p in c('data.table','ggplot2','jsonlite'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table)
filearg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',filearg)));repo <- dirname(code)
args <- commandArgs(TRUE)
release <- '2026-12-15'
if(length(args)) {
  if(length(args)!=1||!grepl('^--release=[0-9]{4}-[0-9]{2}-[0-9]{2}$',args))stop('Expected --release=YYYY-MM-DD')
  release <- sub('^--release=','',args)
}
root <- file.path(repo,'local-data','hourly-weather',paste0('ghcnh-',release))
out <- file.path(root,'audit');dir.create(out,recursive=TRUE,showWarnings=FALSE)
rawfile <- file.path(root,'GHCNh_USW00093805_por.psv')
manifestfile <- file.path(root,'download_manifest.json')
stopifnot(file.exists(rawfile),file.exists(manifestfile))
# Manifest and archive SHA256 must pass the downloader's verification before audit.
verify <- system2('python3',c(shQuote(file.path(code,'download.py')),paste0('--release=',release)),stdout=TRUE,stderr=TRUE)
if(!is.null(attr(verify,'status')))stop(paste(verify,collapse='\n'))
cat(paste(verify,collapse='\n'),'\n')
stopifnot(length(system2('git',c('-C',shQuote(repo),'ls-files','--',shQuote(file.path(root,'*'))),stdout=TRUE))==0L)

VARIABLES <- c('temperature','dew_point_temperature','wind_speed','wind_direction',
  'relative_humidity','station_level_pressure','sea_level_pressure','precipitation',
  'visibility','sky_condition','sky_cover_layer_1')
CORE <- c('temperature','dew_point_temperature','wind_speed','wind_direction',
  'station_level_pressure','sea_level_pressure')
LEGACY_A <- c('313','314','315','322','335','343','344','346')
LEGACY_B <- c('220','221','222','223','347','348')
cols <- c('STATION','DATE','Year','Month','Day','Hour','Minute','LATITUDE','LONGITUDE','ELEVATION',
  as.vector(outer(VARIABLES,c('','_Measurement_Code','_Quality_Code','_Report_Type','_Source_Code','_Source_Station_ID'),paste0)))
header <- names(fread(rawfile,nrows=0,sep='|',showProgress=FALSE))
stopifnot(all(cols %in% header))
cat('Reading selected columns from frozen raw archive...\n')
d <- fread(rawfile,sep='|',select=cols,colClasses='character',na.strings=NULL,quote='',showProgress=FALSE)
stopifnot(all(d$STATION=='USW00093805'))
d[, UTC:=as.POSIXct(DATE,format='%Y-%m-%dT%H:%M:%S',tz='UTC')]
stopifnot(!anyNA(d$UTC))
stopifnot(all(as.integer(format(d$UTC,'%Y',tz='UTC'))==as.integer(d$Year)),
  all(as.integer(format(d$UTC,'%m',tz='UTC'))==as.integer(d$Month)),
  all(as.integer(format(d$UTC,'%d',tz='UTC'))==as.integer(d$Day)),
  all(as.integer(format(d$UTC,'%H',tz='UTC'))==as.integer(d$Hour)),
  all(as.integer(format(d$UTC,'%M',tz='UTC'))==as.integer(d$Minute)))
archive_first <- min(d$UTC);archive_last <- max(d$UTC)
START <- as.POSIXct('1961-03-29 05:00:00',tz='UTC') # midnight EST, UTC-5
END <- as.POSIXct(paste(as.Date(release),'05:00:00'),tz='UTC') # exclusive; last completed EST day
d <- d[UTC>=START&UTC<END]
setorder(d,UTC)
stopifnot(nrow(d)>0)
d[, HourUTC:=floor(as.numeric(UTC)/3600)*3600]
d[, LocalStamp:=as.POSIXct(as.numeric(UTC)-18000,origin='1970-01-01',tz='UTC')]
d[, `:=`(LocalYear=as.integer(format(LocalStamp,'%Y',tz='UTC')),
  LocalMonth=as.integer(format(LocalStamp,'%m',tz='UTC')),
  LocalHour=as.integer(format(LocalStamp,'%H',tz='UTC')))]
duplicate <- d[duplicated(DATE)|duplicated(DATE,fromLast=TRUE)]
fwrite(duplicate[,.(DATE,STATION)],file.path(out,'duplicate_timestamps.csv'))
fwrite(unique(d[,.(LATITUDE,LONGITUDE,ELEVATION)]),file.path(out,'archive_coordinates.csv'))
# Raw rows are harmonized GHCNh station/timestamp records, not counts of all
# original messages that NOAA combined. Preserve variable-specific report types.
quality <- list();availability <- list()
for(v in VARIABLES) {
  value <- d[[v]]
  if(v %in% c('sky_condition','sky_cover_layer_1')) {
    present <- !is.na(value)&nzchar(trimws(value))&!value %in% c('-9999','-9999.0')
  } else {
    number <- suppressWarnings(as.numeric(value))
    present <- is.finite(number)&number != -9999
  }
  q <- d[[paste0(v,'_Quality_Code')]];q[is.na(q)] <- ''
  src <- d[[paste0(v,'_Source_Code')]];src[is.na(src)] <- ''
  rt <- d[[paste0(v,'_Report_Type')]];rt[is.na(rt)] <- ''
  status <- rep('unclassified',nrow(d));status[!present] <- 'missing'
  # Source-aware flags: do NOT treat legacy code 9 as a missing numeric value.
  # GHCNh lower-case QC failures apply to the six CORE variables. For others,
  # their presence is conservatively classified for review, not called accepted.
  lowercase <- grepl('[a-z]',q)
  known_a <- src %in% LEGACY_A
  known_b <- src %in% LEGACY_B
  blank <- !nzchar(gsub('[;[:space:]]','',q))
  if(v %in% CORE) {
    rejected <- lowercase|(known_a&grepl('[2367]',q))|(known_b&grepl('[235]',q))
    understood_a <- !grepl('[^01459AUPIMR;[:space:]]',q)
    understood_b <- !grepl('[^014;[:space:]]',q)
    accepted <- !rejected&(blank|(known_a&understood_a)|(known_b&understood_b))
    status[present&rejected] <- 'flagged'
    status[present&accepted] <- 'not_rejected'
  } else {
    # Expose numeric/categorical availability, not a universal QC screen for
    # precipitation/cloud/RH sources with different semantics and accumulation.
    status[present&blank] <- 'unflagged_not_screened'
  }
  set(d,j=paste0(v,'_Present'),value=present)
  set(d,j=paste0(v,'_NotRejected'),value=status=='not_rejected')
  if(v=='temperature') {
    d[, `:=`(TempStatus=status,TempSpecial=present&rt=='FM16',
      TempFM15=present&rt=='FM15',TempNonFM16=present&rt!='FM16')]
  }
  quality[[v]] <- data.table(Variable=v,SourceCode=src,ReportType=rt,QualityCode=q,
    Status=status)[,.N,by=.(Variable,SourceCode,ReportType,QualityCode,Status)]
  availability[[v]] <- data.table(Year=d$LocalYear,Variable=v,Present=present,
    NotRejected=status=='not_rejected')[,.(Records=.N,PresentRecords=sum(Present),
      NotRejectedRecords=sum(NotRejected)),by=.(Year,Variable)]
}
fwrite(rbindlist(quality),file.path(out,'quality_code_inventory.csv'))
fwrite(rbindlist(availability),file.path(out,'variable_record_availability_by_year.csv'))
fwrite(d[,.(Records=.N,TemperaturePresent=sum(temperature_Present),
  TemperatureNotRejected=sum(temperature_NotRejected)),by=.(LocalYear,Minute)],file.path(out,'report_minutes_by_year.csv'))
fwrite(d[temperature_Present==TRUE,.(Records=.N),by=.(LocalYear,
  ReportType=temperature_Report_Type,SourceCode=temperature_Source_Code)],
  file.path(out,'temperature_report_types_sources_by_year.csv'))
fwrite(d[temperature_Present==TRUE,.(Records=.N),by=.(LocalYear,
  SourceStation=temperature_Source_Station_ID)],file.path(out,'temperature_source_stations_by_year.csv'))

hour <- d[,c(list(Records=.N,UniqueTimestamps=uniqueN(DATE),
  TempFlagged=sum(TempStatus=='flagged'),TempUnclassified=sum(TempStatus=='unclassified'),
  TempSpecial=sum(TempSpecial),TempFM15=sum(TempFM15),TempNonFM16=sum(TempNonFM16)),
  lapply(.SD,sum)),by=HourUTC,.SDcols=c(paste0(VARIABLES,'_Present'),paste0(CORE,'_NotRejected'))]
grid <- data.table(HourUTC=seq(as.numeric(START),as.numeric(END)-3600,by=3600))
grid <- merge(grid,hour,by='HourUTC',all.x=TRUE,sort=TRUE)
count_cols <- setdiff(names(grid),'HourUTC')
for(v in count_cols)set(grid,which(is.na(grid[[v]])),v,0L)
grid[, UTC:=as.POSIXct(HourUTC,origin='1970-01-01',tz='UTC')]
grid[, LocalStamp:=as.POSIXct(HourUTC-18000,origin='1970-01-01',tz='UTC')]
grid[, `:=`(Year=as.integer(format(LocalStamp,'%Y',tz='UTC')),
  Month=as.integer(format(LocalStamp,'%m',tz='UTC')),Hour=as.integer(format(LocalStamp,'%H',tz='UTC')),
  Date=format(LocalStamp,'%Y-%m-%d',tz='UTC'))]
stopifnot(all(grid$Hour %in% 0:23),grid$Date[1]=='1961-03-29',
  tail(grid$Date,1)==as.character(as.Date(release)-1),nrow(grid)%%24==0)
summarize <- function(groups,filename) {
  ans <- grid[,c(list(ExpectedHours=.N,FirstDate=min(Date),LastDate=max(Date),Records=sum(Records),ObservedHours=sum(Records>0),
    UniqueTimestamps=sum(UniqueTimestamps),ExtraRecords=sum(pmax(Records-1L,0L)),
    TempFlaggedHours=sum(TempFlagged>0),TempUnclassifiedHours=sum(TempUnclassified>0),
    TempFM15Hours=sum(TempFM15>0),TempNonFM16Hours=sum(TempNonFM16>0)),
    lapply(.SD,function(v)sum(v>0))),by=groups,
    .SDcols=c(paste0(VARIABLES,'_Present'),paste0(CORE,'_NotRejected'))]
  ans[, `:=`(ReportCoverage=ObservedHours/ExpectedHours,
    TemperatureCoverage=temperature_Present/ExpectedHours,
    TemperatureNotRejectedCoverage=temperature_NotRejected/ExpectedHours)]
  if('Year' %in% groups)ans[, PartialCalendarYear:=Year %in% c(1961L,as.integer(substr(release,1,4)))]
  setorderv(ans,groups);fwrite(ans,file.path(out,filename));ans
}
byyear <- summarize('Year','coverage_by_year.csv')
bymonth <- summarize(c('Year','Month'),'coverage_by_year_month.csv')
byhour <- summarize(c('Year','Hour'),'coverage_by_year_hour.csv')
bymonthhour <- summarize(c('Year','Month','Hour'),'coverage_by_year_month_hour.csv')
clim <- summarize(c('Month','Hour'),'coverage_by_month_hour.csv')
fwrite(grid,file.path(out,'hourly_coverage_grid.csv.gz'))

# Sensitivity to report-time conventions: actual hour bins versus samples within
# 15 minutes of the closest clock hour, retaining the original UTC timestamps.
nom <- copy(d)
nom[, NominalHour:=floor((as.numeric(UTC)+1800)/3600)*3600]
nom[, ClockDistanceMinutes:=abs(as.numeric(UTC)-NominalHour)/60]
nom <- nom[ClockDistanceMinutes<=15&NominalHour>=as.numeric(START)&NominalHour<as.numeric(END)]
nearest <- nom[,.(ClockReports=.N,Temp=sum(temperature_Present),
  TempAccepted=sum(temperature_NotRejected),TempNonFM16=sum(temperature_Present&!TempSpecial)),by=NominalHour]
nearest <- merge(grid[,.(HourUTC,Year,Month,Hour)],nearest,by.x='HourUTC',by.y='NominalHour',all.x=TRUE)
for(v in c('ClockReports','Temp','TempAccepted','TempNonFM16'))nearest[is.na(get(v)),(v):=0L]
fwrite(nearest[,.(ExpectedHours=.N,NearClockReportHours=sum(ClockReports>0),
  NearClockTemperatureHours=sum(Temp>0),NearClockAcceptedHours=sum(TempAccepted>0),
  NearClockNonFM16TemperatureHours=sum(TempNonFM16>0),
  NearClockTemperatureCoverage=sum(Temp>0)/.N),by=Year],file.path(out,'nearest_clock_hour_by_year.csv'))
fwrite(nearest[,.(ExpectedHours=.N,NearClockTemperatureHours=sum(Temp>0),
  NearClockTemperatureCoverage=sum(Temp>0)/.N),by=.(Year,Hour)],file.path(out,'nearest_clock_hour_by_year_hour.csv'))
fwrite(nearest[,.(ExpectedHours=.N,NearClockTemperatureHours=sum(Temp>0),
  NearClockAcceptedHours=sum(TempAccepted>0),NearClockNonFM16TemperatureHours=sum(TempNonFM16>0),
  NearClockTemperatureCoverage=sum(Temp>0)/.N),by=.(Year,Month,Hour)],
  file.path(out,'nearest_clock_hour_by_year_month_hour.csv'))

# Runs are calendar-contiguous missing hour bins, not gaps in a compressed series.
gaps <- list()
for(metric in c('Records','temperature_Present','temperature_NotRejected')) {
  g <- grid[,.(HourUTC,Missing=get(metric)==0)]
  g[,Run:=rleid(Missing)]
  gg <- g[Missing==TRUE,.(StartUTC=min(HourUTC),EndUTC=max(HourUTC),Hours=.N),by=Run]
  gg[, Metric:=metric]
  gg[, `:=`(StartEST=format(as.POSIXct(StartUTC-18000,origin='1970-01-01',tz='UTC'),'%Y-%m-%d %H:%M'),
    EndEST=format(as.POSIXct(EndUTC-18000,origin='1970-01-01',tz='UTC'),'%Y-%m-%d %H:%M'))]
  gaps[[metric]] <- gg
}
gaps <- rbindlist(gaps);setorder(gaps,Metric,-Hours)
last_source_hour <- floor(as.numeric(max(d$UTC))/3600)*3600
gaps[, ArchiveTail:=StartUTC>last_source_hour]
fwrite(gaps,file.path(out,'missing_hour_runs.csv'))
g <- nearest[,.(HourUTC,Missing=Temp==0)]
g[,Run:=rleid(Missing)]
ng <- g[Missing==TRUE,.(StartUTC=min(HourUTC),EndUTC=max(HourUTC),Hours=.N),by=Run]
ng[, `:=`(StartEST=format(as.POSIXct(StartUTC-18000,origin='1970-01-01',tz='UTC'),'%Y-%m-%d %H:%M'),
  EndEST=format(as.POSIXct(EndUTC-18000,origin='1970-01-01',tz='UTC'),'%Y-%m-%d %H:%M'),
  ArchiveTail=StartUTC>last_source_hour)]
setorder(ng,-Hours)
fwrite(ng,file.path(out,'nearest_clock_missing_runs.csv'))
daily <- grid[,.(ExpectedHours=.N,ReportHours=sum(Records>0),
  TemperatureHours=sum(temperature_Present>0),AcceptedTemperatureHours=sum(temperature_NotRejected>0)),by=.(Year,Date)]
fwrite(daily,file.path(out,'daily_hour_coverage.csv'))
latest_row <- max(d$UTC)
summary <- list(station='USW00093805',release=release,
  archive_first_utc=format(archive_first,tz='UTC',usetz=TRUE),archive_last_utc=format(archive_last,tz='UTC',usetz=TRUE),
  audit_start_est='1961-03-29 00:00',audit_end_est=paste(as.Date(release)-1,'23:59:59'),
  last_report_in_window_utc=format(latest_row,tz='UTC',usetz=TRUE),
  raw_records=nrow(d),unique_timestamps=uniqueN(d$DATE),duplicate_rows=nrow(duplicate),
  duplicate_excess_records=nrow(d)-uniqueN(d$DATE),duplicate_timestamp_groups=uniqueN(duplicate$DATE),
  expected_hours=nrow(grid),report_hours=sum(grid$Records>0),
  temperature_hours=sum(grid$temperature_Present>0),
  temperature_not_rejected_hours=sum(grid$temperature_NotRejected>0),
  nearest_clock_temperature_hours=sum(nearest$Temp>0),
  nearest_clock_not_rejected_hours=sum(nearest$TempAccepted>0),
  nearest_clock_non_fm16_hours=sum(nearest$TempNonFM16>0),
  archive_tail_hours=sum(grid$HourUTC>last_source_hour),
  complete_temperature_days=sum(daily$TemperatureHours==24),
  time_basis='UTC retained; audit local standard time is fixed UTC-5, no DST',
  bin_rule='Actual timestamp floor to hour; near-clock-hour +/-15 minute sensitivity also saved',
  storage='Raw data, manifests, parsed data, audit tables and figures are all Git-ignored',
  qc_policy='Numeric-present coverage first; source-aware not-rejected comparison for six core variables. Blank QC is not proof of testing.',
  not_a_trend_analysis=TRUE)
# Coverage denominators and duplicate handling must agree across all resolutions.
stopifnot(sum(byyear$ExpectedHours)==nrow(grid),sum(byyear$Records)==nrow(d),
  sum(bymonth$temperature_Present)==summary$temperature_hours,
  sum(bymonthhour$ObservedHours)==summary$report_hours,
  all(byyear$ObservedHours<=byyear$ExpectedHours),
  all(grid$UniqueTimestamps<=grid$Records),all(daily$ExpectedHours==24L),
  all(nearest[,sum(Temp>0)<=.N]),
  sum(ng$Hours)==sum(nearest$Temp==0))
verification <- list(source_hashes_verified=TRUE,station_id_verified=TRUE,
  UTC_components_verified=TRUE,calendar_and_partial_window_verified=TRUE,
  aggregate_conservation_verified=TRUE,duplicates_separate_from_hour_coverage=TRUE,
  no_missing_values_imputed=TRUE,local_data_tracked_files=0)
jsonlite::write_json(verification,file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
jsonlite::write_json(summary,file.path(out,'audit_summary.json'),pretty=TRUE,auto_unbox=TRUE)
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
source(file.path(code,'render_audit.R'))
cat('\nAudit summary:\n');print(summary)
