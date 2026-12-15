#!/usr/bin/env Rscript
# One original temperature observation per fixed clock hour; no interpolation.
for(p in c('data.table','jsonlite','ggplot2'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table)
filearg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',filearg)));repo <- dirname(code)
args <- commandArgs(TRUE);release <- '2026-12-15'
if(length(args)) {
  if(length(args)!=1||!grepl('^--release=[0-9]{4}-[0-9]{2}-[0-9]{2}$',args))stop('Expected --release=YYYY-MM-DD')
  release <- sub('^--release=','',args)
}
root <- file.path(repo,'local-data','hourly-weather',paste0('ghcnh-',release))
out <- file.path(root,'selection-v1');dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(file.exists(file.path(root,'download_manifest.json')),
  file.exists(file.path(root,'audit','audit_summary.json')))
verify <- system2('python3',c(shQuote(file.path(code,'download.py')),paste0('--release=',release)),stdout=TRUE,stderr=TRUE)
if(!is.null(attr(verify,'status')))stop(paste(verify,collapse='\n'))
cat(paste(verify,collapse='\n'),'\n')
if(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))!=0)stop('Output must be Git-ignored.')
tracked <- system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE)
stopifnot(length(tracked)==0L)
source(file.path(code,'selection_rules.R'));test_selection_rules()
VARIABLES <- c('temperature','dew_point_temperature','wind_speed','wind_direction',
  'relative_humidity','station_level_pressure','sea_level_pressure','precipitation',
  'visibility','sky_condition','sky_cover_layer_1')
weather_cols <- as.vector(outer(VARIABLES,c('','_Measurement_Code','_Quality_Code',
  '_Report_Type','_Source_Code','_Source_Station_ID'),paste0))
cols <- c('STATION','DATE',weather_cols)
rawfile <- file.path(root,'GHCNh_USW00093805_por.psv')
d <- fread(rawfile,sep='|',select=cols,colClasses='character',na.strings=NULL,quote='',showProgress=FALSE)
stopifnot(all(d$STATION=='USW00093805'))
raw_rows <- nrow(d)
d[,RawRow:=seq_len(.N)]
d[,ActualEpoch:=as.numeric(as.POSIXct(DATE,format='%Y-%m-%dT%H:%M:%S',tz='UTC'))]
START <- as.numeric(as.POSIXct('1961-03-29 05:00:00',tz='UTC'))
END <- as.numeric(as.POSIXct(paste(as.Date(release),'05:00:00'),tz='UTC'))
stopifnot(!anyNA(d$ActualEpoch),!anyDuplicated(d$DATE))
d <- d[ActualEpoch>=START&ActualEpoch<END]
q <- temperature_qc(d$temperature,d$temperature_Quality_Code,d$temperature_Source_Code)
candidate <- d[,.(RawRow,ActualEpoch,ActualUTC=DATE,
  TempReportType=temperature_Report_Type,TempQC=temperature_Quality_Code,
  TempMeasurementCode=temperature_Measurement_Code,TempSourceCode=temperature_Source_Code,
  TempSourceStation=temperature_Source_Station_ID,TemperatureRaw=temperature)]
candidate[,`:=`(TemperatureC=q$celsius,Present=q$present,TempStatus=q$status)]
candidate[,TargetEpoch:=floor((ActualEpoch+1800)/3600)*3600]
candidate[,OffsetMinutes:=(ActualEpoch-TargetEpoch)/60]
candidate[,AbsOffsetMinutes:=abs(OffsetMinutes)]
candidate[,`:=`(ReportPriority=report_priority(TempReportType),QualityPriority=quality_priority(TempQC,TempSourceCode))]
candidate <- candidate[TargetEpoch>=START&TargetEpoch<END]
near <- candidate[AbsOffsetMinutes<=15]
counts <- near[,.(NearRecords=.N,PresentCandidates=sum(Present),
  QCCandidates=sum(TempStatus=='not_rejected'),FlaggedCandidates=sum(TempStatus=='flagged'),
  UnclassifiedCandidates=sum(TempStatus=='unclassified'),
  PrimaryCandidates=sum(TempStatus=='not_rejected'&!TempReportType %in% c('FM16','SAOSP'))),by=TargetEpoch]
specs <- list(
  primary=list(tolerance=15L,exclude_special=TRUE,wmo_only=FALSE),
  all_reports=list(tolerance=15L,exclude_special=FALSE,wmo_only=FALSE),
  tight_10=list(tolerance=10L,exclude_special=TRUE,wmo_only=FALSE),
  wmo_routine=list(tolerance=15L,exclude_special=TRUE,wmo_only=TRUE))
winners <- list();all_ranks <- list()
for(name in names(specs)) {
  ranks <- do.call(select_candidates,c(list(candidates=candidate),specs[[name]]))
  pick <- ranks[SelectionRank==1]
  stopifnot(!anyDuplicated(pick$TargetEpoch),!anyDuplicated(pick$RawRow),
    all(pick$AbsOffsetMinutes<=specs[[name]]$tolerance),all(pick$TempStatus=='not_rejected'))
  if(specs[[name]]$exclude_special)stopifnot(!any(pick$TempReportType %in% c('FM16','SAOSP')))
  winners[[name]] <- pick
  ranks[,Variant:=name]
  all_ranks[[name]] <- ranks
}
fwrite(rbindlist(all_ranks),file.path(out,'candidate_selection_ranks.csv.gz'))
rm(all_ranks);invisible(gc(FALSE))
expected <- data.table(TargetEpoch=seq(START,END-3600,by=3600))
expected[,NominalUTC:=format(as.POSIXct(TargetEpoch,origin='1970-01-01',tz='UTC'),'%Y-%m-%dT%H:%M:%SZ')]
expected[,NominalEST:=format(as.POSIXct(TargetEpoch-18000,origin='1970-01-01',tz='UTC'),'%Y-%m-%d %H:%M:%S')]
expected[,`:=`(Year=as.integer(substr(NominalEST,1,4)),Month=as.integer(substr(NominalEST,6,7)),
  Hour=as.integer(substr(NominalEST,12,13)),Date=substr(NominalEST,1,10))]
expected[,WinterYear:=Year+as.integer(Month>=11)]
stopifnot(nrow(expected)%%24==0,expected$NominalEST[1]=='1961-03-29 00:00:00',
  tail(expected$Date,1)==as.character(as.Date(release)-1))
last_nominal_archive <- max(candidate$TargetEpoch)
datasets <- list();coverage <- list()
tempcols <- c('TargetEpoch','RawRow','ActualEpoch','ActualUTC','TemperatureRaw','TemperatureC',
  'TempStatus','TempReportType','TempQC','TempMeasurementCode','TempSourceCode','TempSourceStation',
  'OffsetMinutes','AbsOffsetMinutes','ReportPriority','QualityPriority')
for(name in names(specs)) {
  ds <- merge(expected,winners[[name]][,..tempcols],by='TargetEpoch',all.x=TRUE,sort=TRUE)
  ds[,Selected:=!is.na(RawRow)]
  ds[,TemperatureF:=TemperatureC*1.8+32]
  ds[,ActualEST:=format(as.POSIXct(ActualEpoch-18000,origin='1970-01-01',tz='UTC'),'%Y-%m-%d %H:%M:%S')]
  ds <- merge(ds,counts,by='TargetEpoch',all.x=TRUE,sort=TRUE)
  for(v in setdiff(names(counts),'TargetEpoch'))set(ds,which(is.na(ds[[v]])),v,0L)
  ds[,MissingReason:='selected']
  ds[Selected==FALSE,MissingReason:='no_candidate_under_this_rule']
  ds[!Selected&PresentCandidates==0,MissingReason:='no_temperature_within_15_minutes']
  ds[!Selected&PresentCandidates>0&QCCandidates==0,MissingReason:='only_flagged_or_unclassified_temperature']
  if(name=='primary')ds[!Selected&QCCandidates>0&PrimaryCandidates==0,MissingReason:='only_explicit_special_reports']
  ds[!Selected&TargetEpoch>last_nominal_archive,MissingReason:='beyond_last_archive_report']
  ds[,Variant:=name]
  fwrite(ds,file.path(out,paste0('hourly_temperature_',name,'.csv.gz')),na='')
  datasets[[name]] <- ds
  for(groups in list('Year',c('Year','Month'),c('Year','Hour'),c('Year','Month','Hour'))) {
    a <- ds[,.(ExpectedHours=.N,SelectedHours=sum(Selected),Coverage=mean(Selected),
      BeforeClock=sum(Selected&OffsetMinutes<0,na.rm=TRUE),
      OnClock=sum(Selected&OffsetMinutes==0,na.rm=TRUE),
      AfterClock=sum(Selected&OffsetMinutes>0,na.rm=TRUE)),by=groups]
    a[,Variant:=name]
    suffix <- paste(tolower(groups),collapse='_')
    key <- paste(name,suffix,sep='_');coverage[[key]] <- a
    fwrite(a,file.path(out,paste0('coverage_',name,'_by_',suffix,'.csv')))
  }
}
primary <- datasets$primary
weather <- d[match(primary$RawRow,d$RawRow),..weather_cols]
weather <- cbind(primary[,.(NominalUTC,NominalEST,ActualUTC,ActualEST,RawRow,Selected)],weather)
stopifnot(nrow(weather)==nrow(primary),
  identical(weather$temperature[primary$Selected],primary$TemperatureRaw[primary$Selected]))
fwrite(weather,file.path(out,'weather_at_primary_selected_times.csv.gz'),na='')
rm(weather);invisible(gc(FALSE))

comparison <- copy(expected)
for(name in names(specs)) {
  a <- datasets[[name]]
  comparison[, (paste0('Selected_',name)):=a$Selected]
  comparison[, (paste0('RawRow_',name)):=a$RawRow]
  comparison[, (paste0('TemperatureC_',name)):=a$TemperatureC]
  comparison[, (paste0('OffsetMinutes_',name)):=a$OffsetMinutes]
}
comparison[,AllMinusPrimaryC:=TemperatureC_all_reports-TemperatureC_primary]
fwrite(comparison,file.path(out,'matched_hour_comparison.csv.gz'),na='')
compare_stats <- list()
for(name in setdiff(names(specs),'primary')) {
  b <- datasets[[name]]
  matched <- primary$Selected&b$Selected
  dif <- b$TemperatureC[matched]-primary$TemperatureC[matched]
  stats <- data.table(Variant=name,ExpectedHours=nrow(primary),SelectedHours=sum(b$Selected),
    Coverage=mean(b$Selected),GainedVersusPrimary=sum(!primary$Selected&b$Selected),
    LostVersusPrimary=sum(primary$Selected&!b$Selected),MatchedHours=sum(matched),
    ChangedRawRows=sum(primary$RawRow[matched]!=b$RawRow[matched]),
    ChangedTemperatures=sum(abs(dif)>1e-10),MeanDifferenceC=mean(dif),
    MeanAbsoluteDifferenceC=mean(abs(dif)),MaxAbsoluteDifferenceC=max(abs(dif)))
  compare_stats[[name]] <- stats
}
compare_stats <- rbindlist(compare_stats)
fwrite(compare_stats,file.path(out,'selection_comparison_summary.csv'))
fwrite(comparison[abs(AllMinusPrimaryC)>=2],file.path(out,'all_report_differences_at_least_2C.csv'),na='')
review <- comparison[abs(AllMinusPrimaryC)>=2]
review_targets <- review$TargetEpoch
review_rows <- candidate[TargetEpoch %in% review_targets&AbsOffsetMinutes<=15]
review_rows[,`:=`(PrimaryWinner=RawRow %in% winners$primary$RawRow,
  AllReportWinner=RawRow %in% winners$all_reports$RawRow)]
fwrite(review_rows,file.path(out,'large_difference_candidate_provenance.csv'),na='')
details <- list()
for(name in names(specs)) {
  a <- datasets[[name]][Selected==TRUE]
  details[[name]] <- a[,.(SelectedHours=.N),by=.(Year,TempReportType,TempSourceCode,TempQC,
    OffsetMinutes)][,Variant:=name]
}
fwrite(rbindlist(details),file.path(out,'selected_type_source_flag_timing_by_year.csv'))
fwrite(primary[,.(Hours=.N),by=MissingReason],file.path(out,'primary_missingness_reasons.csv'))

# Strict completeness checks prepare future analysis without computing winter means.
daily <- rbindlist(lapply(names(specs),function(name) {
  a <- datasets[[name]][,.(ExpectedHours=.N,SelectedHours=sum(Selected)),by=.(Year,Date)]
  a[,`:=`(Variant=name,Complete24=SelectedHours==24L)];a
}))
stopifnot(all(daily$ExpectedHours==24L))
fwrite(daily,file.path(out,'daily_completeness.csv'))
winters <- list();winter_hour <- list()
for(season in c('DJF','NovMar'))for(name in names(specs))for(year in 1962:2026) {
  first <- as.Date(sprintf('%d-%s',year-1,if(season=='DJF')'12-01' else '11-01'))
  last <- as.Date(sprintf('%d-%s',year,if(season=='DJF')'03-01' else '04-01'))-1L
  expect <- (as.integer(last-first)+1L)*24L
  lo <- as.numeric(as.POSIXct(paste(first,'05:00:00'),tz='UTC'))
  hi <- lo+expect*3600
  a <- datasets[[name]][TargetEpoch>=lo&TargetEpoch<hi]
  stopifnot(nrow(a)==expect)
  days <- a[,.(Complete24=all(Selected)),by=Date]
  winters[[length(winters)+1L]] <- data.table(Variant=name,Season=season,
    Winter=paste0(year-1,'-',substr(year,3,4)),EndingYear=year,ExpectedHours=expect,
    SelectedHours=sum(a$Selected),Coverage=mean(a$Selected),Complete24Days=sum(days$Complete24),
    CompleteWinter=all(a$Selected),MinimumClockHourCoverage=min(a[,mean(Selected),by=Hour]$V1))
  hh <- a[,.(ExpectedHours=.N,SelectedHours=sum(Selected),Coverage=mean(Selected)),by=.(Month,Hour)]
  hh[,`:=`(Variant=name,Season=season,EndingYear=year)]
  winter_hour[[length(winter_hour)+1L]] <- hh
}
winters <- rbindlist(winters)
fwrite(winters,file.path(out,'winter_completeness.csv'))
fwrite(rbindlist(winter_hour),file.path(out,'winter_month_hour_coverage.csv'))

# Independent invariants: same source observation, no duplication, bounded timing,
# and the all-report screen must reproduce the earlier audit's candidate coverage.
audit <- jsonlite::fromJSON(file.path(root,'audit','audit_summary.json'))
stopifnot(nrow(primary)==audit$expected_hours,
  sum(datasets$all_reports$Selected)==audit$nearest_clock_not_rejected_hours,
  all(!primary$Selected|datasets$all_reports$Selected),
  all(!datasets$tight_10$Selected|primary$Selected),
  all(!datasets$wmo_routine$Selected|primary$Selected))
for(name in names(specs)) {
  a <- datasets[[name]][Selected==TRUE];i <- match(a$RawRow,d$RawRow)
  stopifnot(!anyNA(i),identical(a$ActualUTC,d$DATE[i]),
    all(a$ActualEpoch>=START&a$ActualEpoch<END),
    identical(a$TemperatureRaw,d$temperature[i]),
    identical(a$TempQC,d$temperature_Quality_Code[i]),
    identical(a$TempSourceCode,d$temperature_Source_Code[i]),
    identical(a$TempSourceStation,d$temperature_Source_Station_ID[i]),
    identical(a$TempReportType,d$temperature_Report_Type[i]),
    max(abs(a$TemperatureC-as.numeric(d$temperature[i])))<1e-12,
    max(abs(a$OffsetMinutes-(a$ActualEpoch-a$TargetEpoch)/60))<1e-12)
  empty <- datasets[[name]][Selected==FALSE]
  stopifnot(all(is.na(empty$TemperatureC)),all(is.na(empty$ActualEpoch)),all(is.na(empty$RawRow)))
}
verification <- list(source_hashes_verified=TRUE,synthetic_selection_tests_passed=TRUE,
  original_values_timestamps_flags_sources_verified=TRUE,one_row_per_expected_hour=TRUE,
  no_raw_observation_used_twice=TRUE,all_offsets_within_rule=TRUE,
  all_report_coverage_matches_prior_audit=TRUE,no_gaps_filled=TRUE,
  no_temperature_magnitude_used_for_ranking=TRUE,data_Git_ignored_and_untracked=TRUE)
jsonlite::write_json(verification,file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
summary <- list(release=release,station='USW00093805',raw_file_rows=raw_rows,
  expected_hours=nrow(primary),primary_selected_hours=sum(primary$Selected),
  primary_coverage=mean(primary$Selected),last_selected_nominal_est=tail(primary[Selected==TRUE]$NominalEST,1),
  missing_primary_hours=sum(!primary$Selected),
  explicit_special_types_excluded=c('FM16','SAOSP'),
  time_basis='fixed EST UTC-5, no DST; nearest clock hour within +/-15 minutes',
  selection_order=c('absolute time distance','report priority on ties','quality priority on ties','earlier actual time','stable raw row'),
  no_interpolation=TRUE,no_winter_means_or_trends_computed=TRUE)
jsonlite::write_json(summary,file.path(out,'selection_summary.json'),pretty=TRUE,auto_unbox=TRUE)
source_manifest <- jsonlite::fromJSON(file.path(root,'download_manifest.json'))
jsonlite::write_json(list(design_md5=unname(tools::md5sum(file.path(code,'SELECTION_DESIGN.md'))),
  code_md5=as.list(tools::md5sum(file.path(code,c('select_hourly.R','selection_rules.R','render_selection.R')))),
  raw_file_sha256=source_manifest$files$sha256[match(basename(rawfile),source_manifest$files$file)],
  rules=specs),file.path(out,'selection_manifest.json'),pretty=TRUE,auto_unbox=TRUE)
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
source(file.path(code,'render_selection.R'))
cat('\nSelection summary:\n');print(summary)
cat('\nComparison summary:\n');print(compare_stats)
cat('\nWinter coverage:\n');print(winters[,.(Winters=.N,Complete=sum(CompleteWinter),
  MinimumCoverage=min(Coverage),MedianCoverage=median(Coverage)),by=.(Variant,Season)])
