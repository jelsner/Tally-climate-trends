#!/usr/bin/env Rscript
for(p in c('data.table','ggplot2','jsonlite'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table);library(ggplot2)
arg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
stopifnot(length(commandArgs(TRUE))==0L)
root <- file.path(repo,'local-data/hourly-weather/ghcnh-2026-12-15')
out <- file.path(root,'wind-calendar-v1');dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
verified <- system2('python3',shQuote(file.path(code,'download.py')),stdout=TRUE,stderr=TRUE)
if(!is.null(attr(verified,'status')))stop(paste(verified,collapse='\n'))
inputs <- c(source_manifest=file.path(root,'download_manifest.json'),
  documentation=file.path(root,'ghcnh_DOCUMENTATION.txt'),
  design=file.path(code,'WIND_CALENDAR_DESIGN.md'),selection_methods=file.path(code,'selection_rules.R'))
hashes <- data.table(Key=names(inputs),Path=unname(inputs),MD5=unname(tools::md5sum(inputs)))
mp <- file.path(out,'input_manifest.csv')
if(file.exists(mp)) {
  old <- fread(mp);stopifnot(identical(old$Key,hashes$Key),identical(old$MD5,hashes$MD5))
} else fwrite(hashes,mp)
source(inputs[['selection_methods']])
vars <- c('wind_speed','wind_gust')
cols <- c('STATION','DATE',as.vector(outer(vars,c('','_Quality_Code','_Source_Code','_Report_Type','_Measurement_Code','_Source_Station_ID'),paste0)))
cat('Reading wind values and provenance from the frozen hourly archive...\n');flush.console()
d <- fread(file.path(root,'GHCNh_USW00093805_por.psv'),sep='|',select=cols,colClasses='character',
  na.strings=NULL,quote='',showProgress=FALSE)
stopifnot(all(d$STATION=='USW00093805'))
d[,RawRow:=.I];d[,Epoch:=as.numeric(as.POSIXct(DATE,format='%Y-%m-%dT%H:%M:%S',tz='UTC'))]
stopifnot(!anyNA(d$Epoch))
start <- as.numeric(as.POSIXct('1961-03-29 05:00:00',tz='UTC'))
end <- as.numeric(as.POSIXct('2026-12-15 05:00:00',tz='UTC'))
d <- d[Epoch>=start&Epoch<end]
d[,LocalDate:=as.Date(as.POSIXct(Epoch-18000,origin='1970-01-01',tz='UTC'))]
d[,`:=`(LocalHour=as.integer(format(as.POSIXct(Epoch-18000,origin='1970-01-01',tz='UTC'),'%H',tz='UTC')),
  Year=as.integer(format(LocalDate,'%Y')),TargetEpoch=floor((Epoch+1800)/3600)*3600)]
quality <- list();rows <- list()
for(v in vars) {
  a <- d[,.(RawRow,Epoch,ActualUTC=DATE,LocalDate,LocalHour,Year,TargetEpoch,
    RawValue=get(v),QC=get(paste0(v,'_Quality_Code')),SourceCode=get(paste0(v,'_Source_Code')),
    ReportType=get(paste0(v,'_Report_Type')),MeasurementCode=get(paste0(v,'_Measurement_Code')),
    SourceStation=get(paste0(v,'_Source_Station_ID')))]
  qc <- temperature_qc(a$RawValue,a$QC,a$SourceCode)
  a[,`:=`(ValueMS=qc$celsius,QCStatus=qc$status,Variable=v)]
  a[ValueMS<0&ValueMS!=-9999,QCStatus:='negative_rejected']
  quality[[v]] <- a[,.N,by=.(Variable,SourceCode,ReportType,QC,MeasurementCode,QCStatus)]
  rows[[v]] <- a[QCStatus=='not_rejected']
}
fwrite(rbindlist(quality),file.path(out,'wind_quality_source_inventory.csv'))
wind <- rows[['wind_speed']];gust <- rows[['wind_gust']]
rm(d,rows);invisible(gc(FALSE))
stopifnot(all(wind$ValueMS>=0),all(gust$ValueMS>=0))
mph <- 3600/1609.344
# Distinct observed hours, not report counts, determine daily coverage.
hours <- unique(wind[,.(LocalDate,LocalHour)]);hours[,Quarter:=LocalHour%/%6L]
qcounts <- hours[,.N,by=.(LocalDate,Quarter)]
coverage <- qcounts[,.(WindHours=sum(N),QuarterHoursMinimum=if(.N==4L)min(N) else 0L),by=LocalDate]
daily <- wind[,.(Reports=.N,MaxWindMS=max(ValueMS)),by=LocalDate]
daily <- merge(daily,coverage,by='LocalDate')
gd <- gust[,.(GustReports=.N,MaxGustMS=max(ValueMS)),by=LocalDate]
daily <- merge(daily,gd,by='LocalDate',all.x=TRUE)
# A fixed-hour sensitivity chooses on timing and metadata, never wind magnitude.
candidate <- copy(wind)
candidate[,OffsetMinutes:=(Epoch-TargetEpoch)/60]
candidate <- candidate[abs(OffsetMinutes)<=15&!ReportType %in% c('FM16','SAOSP')&TargetEpoch>=start&TargetEpoch<end]
candidate[,`:=`(ReportPriority=report_priority(ReportType),QualityPriority=quality_priority(QC,SourceCode))]
candidate[,AbsOffset:=abs(OffsetMinutes)]
setorderv(candidate,c('TargetEpoch','AbsOffset','ReportPriority','QualityPriority','Epoch','RawRow'))
selected <- candidate[,head(.SD,1L),by=TargetEpoch]
stopifnot(!anyDuplicated(selected$TargetEpoch),!anyDuplicated(selected$RawRow))
selected[,NominalDate:=as.Date(as.POSIXct(TargetEpoch-18000,origin='1970-01-01',tz='UTC'))]
selected[,NominalHour:=as.integer(format(as.POSIXct(TargetEpoch-18000,origin='1970-01-01',tz='UTC'),'%H',tz='UTC'))]
routine <- selected[,.(FixedHours=.N,FixedMaxMS=max(ValueMS),
  FixedQuarterMin=min(tabulate(NominalHour%/%6L+1L,nbins=4L))),by=.(LocalDate=NominalDate)]
daily <- merge(daily,routine,by='LocalDate',all.x=TRUE)
calendar <- data.table(LocalDate=seq(as.Date('1961-03-29'),as.Date('2026-12-14'),by='day'))
daily <- merge(calendar,daily,by='LocalDate',all.x=TRUE,sort=TRUE)
for(v in c('WindHours','QuarterHoursMinimum','Reports','GustReports','FixedHours','FixedQuarterMin'))
  set(daily,which(is.na(daily[[v]])),v,0L)
daily[,`:=`(Year=as.integer(format(LocalDate,'%Y')),MonthDay=format(LocalDate,'%m-%d'),
  Eligible=WindHours>=20L&QuarterHoursMinimum>=4L,
  MaxWindMPH=MaxWindMS*mph,MaxGustMPH=MaxGustMS*mph,FixedMaxMPH=FixedMaxMS*mph)]
daily[,GustDay:=Eligible&is.finite(MaxGustMPH)]
fwrite(daily,file.path(out,'daily_reported_wind_maxima.csv'))
fwrite(daily[MonthDay=='02-29'],file.path(out,'leap_days.csv'))
fwrite(selected[,.(TargetEpoch,RawRow,ActualUTC,NominalDate,ValueMS,QC,SourceCode,ReportType,
  MeasurementCode,SourceStation,OffsetMinutes)],file.path(out,'fixed_hour_wind_sensitivity.csv.gz'))
annual <- daily[,.(WindowDays=.N,QualifyingDays=sum(Eligible),GustDays=sum(GustDay),
  WindReports=sum(Reports),GustReports=sum(GustReports),MeanWindHours=mean(WindHours)),by=Year]
annual[,PartialYear:=Year %in% c(1961L,2026L)]
fwrite(annual,file.path(out,'wind_coverage_by_year.csv'))
fwrite(daily[,.(CalendarOpportunities=.N,QualifyingDays=sum(Eligible),GustDays=sum(GustDay)),
  by=MonthDay],file.path(out,'wind_coverage_by_calendar_day.csv'))
for(v in c('wind','gust')) {
  x <- if(v=='wind')wind else gust
  fwrite(x[order(-ValueMS)][1:30][,ValueMPH:=ValueMS*mph],file.path(out,paste0('largest_',v,'_reports.csv')))
}
ref <- data.table(RefDate=seq(as.Date('2001-01-01'),as.Date('2001-12-31'),by='day'))
ref[,MonthDay:=format(RefDate,'%m-%d')]
make_means <- function(z,value,variant,measure) {
  a <- z[MonthDay!='02-29',.(Days=.N,MeanMPH=mean(get(value))),by=MonthDay]
  a <- merge(ref,a,by='MonthDay',all.x=TRUE,sort=FALSE);setorder(a,RefDate)
  stopifnot(nrow(a)==365L,all(is.finite(a$MeanMPH)),all(a$Days>0L))
  a[,`:=`(Variant=variant,Measure=measure)];a
}
means <- list()
for(threshold in c(20L,18L,24L)) {
  z <- daily[WindHours>=threshold&QuarterHoursMinimum>=4L]
  variant <- paste0('Hours',threshold)
  means[[length(means)+1L]] <- make_means(z,'MaxWindMPH',variant,'Sustained')
  means[[length(means)+1L]] <- make_means(z[is.finite(MaxGustMPH)],'MaxGustMPH',variant,'GustReportedDays')
}
means[[length(means)+1L]] <- make_means(daily[FixedHours>=20L&FixedQuarterMin>=4L],
  'FixedMaxMPH','FixedHour20','Sustained')
means <- rbindlist(means)
curves <- means[,{
  x <- MeanMPH
  rbindlist(lapply(c(1L,15L,31L,45L),function(width) {
    half <- (width-1L)%/%2L
    smooth <- if(width==1L)x else vapply(seq_len(365L),function(i)
      mean(x[((i-1L+(-half:half))%%365L)+1L]),numeric(1))
    if(width>1L) {
      extended <- c(tail(x,half),x,head(x,half))
      check <- as.numeric(stats::filter(extended,rep(1/width,width),sides=2))[half+seq_len(365L)]
      stopifnot(max(abs(smooth-check))<1e-10)
    }
    data.table(RefDate,MonthDay,Days,WindowDays=width,MeanMPH=smooth)
  }))
},by=.(Variant,Measure)]
fwrite(curves,file.path(out,'annual_calendar_wind_curves.csv'))
comparison <- dcast(curves[Measure=='Sustained'&WindowDays==31L],MonthDay~Variant,value.var='MeanMPH')
sensitivity <- data.table(Comparison=c('24 hours versus primary 20 hours','Fixed-hour versus all-report maxima'),
  LargestAbsoluteSmoothedDifferenceMPH=c(max(abs(comparison$Hours24-comparison$Hours20)),
    max(abs(comparison$FixedHour20-comparison$Hours20))))
fwrite(sensitivity,file.path(out,'smoothed_curve_sensitivity_summary.csv'))
primary <- curves[Variant=='Hours20'&WindowDays %in% c(1L,31L)]
span <- daily[GustDay==TRUE,range(LocalDate)]
primary[,Panel:=factor(Measure,levels=c('Sustained','GustReportedDays'),
  labels=c('Maximum reported sustained wind: all qualifying days',
    sprintf('Maximum reported gust: gust-report days only (%d-%d)',
      as.integer(format(span[1],'%Y')),as.integer(format(span[2],'%Y')))))]
p <- ggplot()+geom_line(data=primary[WindowDays==1L],aes(RefDate,MeanMPH,color=Measure),linewidth=.45,alpha=.35)+
  geom_line(data=primary[WindowDays==31L],aes(RefDate,MeanMPH,color=Measure),linewidth=1.05)+
  facet_wrap(~Panel,ncol=1,scales='free_y')+scale_color_manual(values=c(Sustained='#17647b',GustReportedDays='#b25d3c'),guide='none')+
  scale_x_date(breaks=seq(as.Date('2001-01-01'),as.Date('2001-12-01'),by='month'),date_labels='%b',
    expand=expansion(mult=c(.005,.005)))+
  labs(title='Tallahassee airport: seasonal cycle of daily maximum reported winds',
    subtitle='Pooled observations since March 29, 1961; average daily maxima by calendar date',
    x='Calendar date',y='Average daily maximum reported speed (mph)',
    caption='Thin lines: calendar-day averages. Thick lines: circular centered 31-day averages. Panels use separate vertical ranges.\nDays require wind reports in ≥20 of 24 EST hours and ≥4 hours per six-hour block; February 29 excluded.\nGust panel is conditional on a gust being reported; missing gusts are never zero-filled. Report maxima are not continuous daily peaks.')+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),strip.text=element_text(hjust=0,size=10.5))
ggsave(file.path(out,'annual_calendar_daily_maximum_wind.png'),p,width=11,height=8,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
summary <- list(station='USW00093805',start_est='1961-03-29',
  last_qualifying_day=as.character(max(daily[Eligible==TRUE,LocalDate])),
  qualifying_days=sum(daily$Eligible),gust_report_days=sum(daily$GustDay),
  first_gust_day=as.character(span[1]),last_gust_day=as.character(span[2]),
  sustained_days_per_calendar_date=range(primary[Measure=='Sustained',Days]),
  gust_days_per_calendar_date=range(primary[Measure=='GustReportedDays',Days]),
  minimum_daily_wind_hours=20L,minimum_hours_per_six_hour_quarter=4L,
  units='mph',conversion_mps_to_mph=mph,source_sha256=jsonlite::fromJSON(inputs[['source_manifest']])$files$sha256[1],
  code_md5=unname(tools::md5sum(file.path(code,'wind_calendar.R'))))
jsonlite::write_json(summary,file.path(out,'analysis_manifest.json'),pretty=TRUE,auto_unbox=TRUE)
jsonlite::write_json(list(source_hashes_verified=TRUE,source_aware_qc_applied=TRUE,
  fixed_est_days_and_coverage_verified=TRUE,no_missing_gusts_imputed=TRUE,
  fixed_hour_selection_unique_and_magnitude_independent=TRUE,
  circular_smoother_independently_verified=TRUE,all_365_calendar_dates_supported=TRUE,
  generated_products_git_ignored_and_untracked=TRUE),file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
writeLines(c('# Annual calendar curve of reported daily maximum winds','',
  'The statistic is the mean of daily maxima for each month/day, pooling the airport record from March 29, 1961 onward. There are no early/later epochs, calendar-record maxima or trend regressions.','',
  sprintf('The primary sample contains %s qualifying days through %s. Of these, %s have at least one accepted gust; their observed span is %s to %s.',
    format(summary$qualifying_days,big.mark=','),summary$last_qualifying_day,
    format(summary$gust_report_days,big.mark=','),summary$first_gust_day,summary$last_gust_day),'',
  '![Calendar wind curves](annual_calendar_daily_maximum_wind.png)','',
  'The sustained panel averages every qualifying day’s largest accepted wind_speed report. The gust panel averages maxima only over days with an accepted wind_gust report. Missing gusts are not zero or sustained wind: absence can reflect reporting thresholds, unavailable data or no qualifying gust. The gust curve therefore describes reported-gust days and cannot be interpreted as the mean maximum gust over all days since 1961.','',
  sprintf('Each sustained calendar date has %d-%d qualifying years; each gust calendar date has %d-%d gust-report years. Exact contributing counts are saved.',
    summary$sustained_days_per_calendar_date[1],summary$sustained_days_per_calendar_date[2],
    summary$gust_days_per_calendar_date[1],summary$gust_days_per_calendar_date[2]),'',
  'A qualifying day has accepted sustained-wind reports in at least 20 distinct actual EST hours, with at least four in each six-hour block. Maxima use all accepted reports, including specials, rather than selecting on magnitude. They remain sampled report maxima, not independently measured continuous daily peaks. Wind averaging duration, gust thresholds, reporting frequency, instrument and exposure changes limit historical comparability.','',
  'Wind and gust are in native meters per second and converted to mph using 3600/1609.344. Missing, negative, suspect, erroneous and unclassified values are excluded by source-aware legacy rules. Additional GHCNh lowercase core QC applies to wind_speed; gusts retain their component-source QC. Blank quality codes mean unflagged, not universally quality-assured. Source codes, flags, measurement/report types and the largest retained reports are saved for review.','',
  'Thin lines are raw calendar means. Thick lines average 31 adjacent calendar means equally, wrapping across December/January. February 29 is saved separately and omitted from the common 365-day axis. Partial 1961 and 2026 contribute only observed qualifying days. No absent day or gust is imputed.','',
  'Saved sensitivities use 18 or 24 observed hours per day (the same six-hour safeguard), plus one sustained report per nominal clock hour within 15 minutes, excluding explicit FM16/SAOSP specials. That selection uses timing and metadata rather than wind magnitude. All new products remain Git-ignored alongside the frozen hourly archive.','',
  sprintf('Requiring all 24 observed wind hours changes the 31-day sustained-wind curve by at most %.3f mph. Switching to fixed-hour maxima changes it by at most %.3f mph. The latter comparison combines reporting/sampling changes and the fixed-hour completeness screen, rather than isolating a causal reporting-frequency effect.',
    sensitivity$LargestAbsoluteSmoothedDifferenceMPH[1],sensitivity$LargestAbsoluteSmoothedDifferenceMPH[2]),'',
  'Files: daily_reported_wind_maxima.csv, annual_calendar_wind_curves.csv, wind_coverage_by_year.csv, wind_coverage_by_calendar_day.csv, wind_quality_source_inventory.csv, largest_wind_reports.csv, largest_gust_reports.csv, analysis_manifest.json, input_manifest.csv and verification.json.','',
  'Reproduce: `Rscript hourly-coverage/wind_calendar.R`. Source definitions and quality-code meanings are in the frozen ghcnh_DOCUMENTATION.txt; the original NOAA document URL is recorded in download_manifest.json.'),file.path(out,'REPORT.md'))
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
print(summary);print(annual[Year %in% c(1961L,1962L,1970L,1990L,2000L,2026L)])
