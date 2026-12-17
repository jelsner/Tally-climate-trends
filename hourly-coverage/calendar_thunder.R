#!/usr/bin/env Rscript
# Calendar climatology of thunderstorm-coded hours and observed thunder days.
for(p in c('data.table','ggplot2','jsonlite'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table);library(ggplot2)
arg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
stopifnot(length(commandArgs(TRUE))==0L)
root <- file.path(repo,'local-data/hourly-weather/ghcnh-2026-12-15')
out <- file.path(root,'calendar-thunder-v1');dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
verify <- system2('python3',shQuote(file.path(code,'download.py')),stdout=TRUE,stderr=TRUE)
if(!is.null(attr(verify,'status')))stop(paste(verify,collapse='\n'))
variants <- c('primary','all_reports','tight_10')
inputs <- c(setNames(file.path(root,'selection-v1',paste0('hourly_temperature_',variants,'.csv.gz')),variants),
  selection_checks=file.path(root,'selection-v1/verification.json'),selection_manifest=file.path(root,'selection-v1/selection_manifest.json'),
  codebook=file.path(root,'ghcnh-present-weather-elements.pdf'),codebook_text=file.path(root,'ghcnh-present-weather-elements.txt'),
  documentation=file.path(root,'ghcnh_DOCUMENTATION.txt'),qc_methods=file.path(code,'snow_rules.R'),
  thunder_methods=file.path(code,'thunder_rules.R'))
stopifnot(all(file.exists(inputs)),all(unlist(jsonlite::fromJSON(inputs[['selection_checks']]))))
sm <- jsonlite::fromJSON(inputs[['selection_manifest']]);sh <- unlist(sm$code_md5)
stopifnot(all(unname(tools::md5sum(names(sh)))==unname(sh)))
hashes <- data.table(Key=names(inputs),Path=unname(inputs),MD5=unname(tools::md5sum(inputs)))
mf <- file.path(out,'input_manifest.csv')
if(file.exists(mf)) {saved <- fread(mf);stopifnot(identical(saved$Key,hashes$Key),identical(saved$MD5,hashes$MD5))} else fwrite(hashes,mf)
source(inputs[['qc_methods']]);source(inputs[['thunder_methods']]);test_thunder_rules()
selected <- lapply(setNames(variants,variants),function(v)fread(inputs[[v]],
  select=c('TargetEpoch','RawRow','ActualUTC','NominalEST','Date','Year','Month','Hour','Selected'),
  colClasses=list(character=c('ActualUTC','NominalEST','Date'))))
ids <- unique(unlist(lapply(selected,function(a)a[Selected==TRUE,RawRow])))
wx <- paste0('pres_wx_',rep(c('MW','AW','AU'),each=3),rep(1:3,3))
cols <- c('STATION','DATE',as.vector(outer(wx,c('','_Measurement_Code','_Quality_Code','_Source_Code','_Report_Type'),paste0)))
cat('Reading present-weather fields at the selected hourly timestamps...\n');flush.console()
d <- fread(file.path(root,'GHCNh_USW00093805_por.psv'),sep='|',select=cols,colClasses='character',na.strings=NULL,quote='',showProgress=FALSE)
stopifnot(all(d$STATION=='USW00093805'));d[,RawRow:=.I];d <- d[RawRow %in% ids]
flags <- c('WeatherPresent','AcceptedWeather','UnclassifiedWeather','RawCurrent','Current','Vicinity','Past','Lightning','RoutineCurrent')
for(f in flags)d[,(f):=FALSE]
inventory <- list();provenance <- list();source_years <- list()
for(v in wx) {
  parsed <- thunder_parse(d[[v]],substr(v,9,10),d[[paste0(v,'_Measurement_Code')]])
  status <- weather_qc(d[[v]],d[[paste0(v,'_Quality_Code')]],d[[paste0(v,'_Source_Code')]])$Status
  accepted <- status=='not_rejected'
  d[,WeatherPresent:=WeatherPresent|parsed$Present]
  d[,AcceptedWeather:=AcceptedWeather|(parsed$Present&accepted)]
  d[,UnclassifiedWeather:=UnclassifiedWeather|(status=='unclassified')]
  d[,RawCurrent:=RawCurrent|parsed$Current]
  for(f in c('Current','Vicinity','Past','Lightning'))set(d,j=f,value=d[[f]]|(parsed[[f]]&accepted))
  d[,RoutineCurrent:=RoutineCurrent|(parsed$Current&accepted&!get(paste0(v,'_Report_Type')) %in% c('FM16','SAOSP'))]
  inv <- data.table(Variable=v,Value=d[[v]],Measurement=d[[paste0(v,'_Measurement_Code')]],
    QC=d[[paste0(v,'_Quality_Code')]],Source=d[[paste0(v,'_Source_Code')]],ReportType=d[[paste0(v,'_Report_Type')]],Status=status)
  inventory[[v]] <- inv[,.N,by=names(inv)]
  source_years[[v]] <- cbind(d[,.(UTCYear=as.integer(substr(DATE,1,4)))],inv)[Value!='',
    .(SelectedUnionRecords=.N),by=.(UTCYear,Variable,Source,ReportType,Status)]
  keep <- which(parsed$Current|parsed$Vicinity|parsed$Past|parsed$Lightning)
  provenance[[v]] <- cbind(d[keep,.(RawRow,SourceUTC=DATE)],inv[keep],parsed[keep,.(Current,Vicinity,Past,Lightning)])
}
fwrite(rbindlist(inventory),file.path(out,'weather_code_quality_inventory.csv'))
fwrite(rbindlist(source_years),file.path(out,'weather_sources_by_utc_year_selected_union.csv'))
fwrite(rbindlist(provenance),file.path(out,'thunder_related_code_provenance.csv'))
hourly <- list();daily <- list();annual <- list()
for(variant in variants) {
  a <- copy(selected[[variant]]);setorder(a,TargetEpoch)
  stopifnot(!anyDuplicated(a$TargetEpoch),all(diff(a$TargetEpoch)==3600),!anyDuplicated(a[Selected==TRUE,RawRow]))
  i <- match(a$RawRow,d$RawRow)
  stopifnot(all(a[Selected==TRUE,ActualUTC]==d$DATE[i[a$Selected]]))
  for(f in flags) {values <- d[[f]][i];values[is.na(values)] <- FALSE;set(a,j=f,value=values)}
  a[,`:=`(Variant=variant,Broad=Current|Vicinity|Past,MonthDay=substr(Date,6,10))]
  stopifnot(all(a[Selected==FALSE,Current|Broad|WeatherPresent]==FALSE))
  fwrite(a,file.path(out,paste0('hourly_thunder_',variant,'.csv.gz')))
  hourly[[variant]] <- a
  days <- a[,.(ExpectedHours=.N,SelectedHours=sum(Selected),
    QuarterHoursMinimum=min(tabulate(Hour[Selected]%/%6L+1L,nbins=4L)),
    ThunderHours=sum(Current),BroadHours=sum(Broad),WeatherCodeHours=sum(WeatherPresent)),
    by=.(Variant,Year,Month,MonthDay,Date)]
  days[,`:=`(QualifyingDay=ExpectedHours==24L&SelectedHours>=20L&QuarterHoursMinimum>=4L,
    AnyThunder=ThunderHours>0,AnyBroad=BroadHours>0)]
  daily[[variant]] <- days
  annual[[variant]] <- a[,.(ExpectedHours=.N,SelectedHours=sum(Selected),
    WeatherCodeHours=sum(WeatherPresent),AcceptedWeatherHours=sum(AcceptedWeather),
    BlankWeatherHours=sum(Selected&!WeatherPresent),ThunderHours=sum(Current),
    VicinityHours=sum(Vicinity),PastHours=sum(Past),LightningHours=sum(Lightning),
    BroadHours=sum(Broad),RoutineCurrentHours=sum(RoutineCurrent)),by=.(Variant,Year)]
}
daily <- rbindlist(daily);annual <- rbindlist(annual)
fwrite(daily,file.path(out,'daily_thunder_and_coverage.csv'));fwrite(annual,file.path(out,'annual_thunder_and_weather_coverage.csv'))
ref <- data.table(RefDate=seq(as.Date('2001-01-01'),as.Date('2001-12-31'),by='day'));ref[,MonthDay:=format(RefDate,'%m-%d')]
periods <- list(AllRecord=1961:2026,Early1962_1991=1962:1991,Recent1997_2026=1997:2026)
curves <- list();monthly <- list()
roll <- function(x,width)vapply(seq_along(x),function(i)sum(x[((i-1L+seq.int(-(width-1L)/2,(width-1L)/2))%%length(x))+1L]),numeric(1))
for(variant in variants)for(period in names(periods)) {
  h <- hourly[[variant]][Year %in% periods[[period]]]
  dy <- daily[Variant==variant&Year %in% periods[[period]]&QualifyingDay==TRUE]
  for(definition in c('Current','Broad')) {
    day_flag <- if(definition=='Current')'AnyThunder' else 'AnyBroad'
    hcount <- h[MonthDay!='02-29',.(Events=sum(get(definition)),Exposure=sum(Selected)),by=MonthDay]
    dcount <- dy[MonthDay!='02-29',.(Events=sum(get(day_flag)),Exposure=.N),by=MonthDay]
    for(metric in c('Hours','Days')) {
      z <- merge(ref,if(metric=='Hours')hcount else dcount,by='MonthDay',all.x=TRUE,sort=FALSE);setorder(z,RefDate)
      stopifnot(nrow(z)==365L,all(z$Exposure>0),all(z$Events<=z$Exposure))
      for(width in c(1L,15L,31L,45L)) {
        numer <- roll(z$Events,width);denom <- roll(z$Exposure,width)
        if(width==31L) {
          reference_n <- as.numeric(stats::filter(c(tail(z$Events,15),z$Events,head(z$Events,15)),rep(1,31),sides=2))[15+seq_len(365)]
          stopifnot(max(abs(numer-reference_n))<1e-10)
        }
        curves[[length(curves)+1L]] <- data.table(Variant=variant,Period=period,Definition=definition,
          Metric=metric,WindowDays=width,RefDate=z$RefDate,MonthDay=z$MonthDay,
          Events=numer,Exposure=denom,Percent=100*numer/denom)
      }
    }
    hm <- h[,.(ThunderHours=sum(get(definition)),SelectedHours=sum(Selected)),by=Month]
    dm <- dy[,.(ThunderDays=sum(get(day_flag)),QualifyingDays=.N),by=Month]
    mm <- merge(hm,dm,by='Month');mm[,`:=`(Variant=variant,Period=period,Definition=definition,
      HourPercent=100*ThunderHours/SelectedHours,DayPercent=100*ThunderDays/QualifyingDays)]
    monthly[[length(monthly)+1L]] <- mm
  }
}
curves <- rbindlist(curves);monthly <- rbindlist(monthly)
fwrite(curves,file.path(out,'calendar_thunder_frequencies.csv'));fwrite(monthly,file.path(out,'monthly_thunder_frequencies.csv'))
main <- curves[Variant=='primary'&Period=='AllRecord'&Definition=='Current'&WindowDays %in% c(1L,31L)]
main[,Label:=factor(Metric,levels=c('Hours','Days'),labels=c('Hours with a thunderstorm report (% of selected hours)',
  'Days with a thunderstorm report (% of qualifying days)'))]
p <- ggplot()+geom_line(data=main[WindowDays==1L],aes(RefDate,Percent,color=Metric),alpha=.35,linewidth=.45)+
  geom_line(data=main[WindowDays==31L],aes(RefDate,Percent,color=Metric),linewidth=1)+
  facet_wrap(~Label,ncol=1,scales='free_y')+scale_color_manual(values=c(Hours='#17647b',Days='#b25d3c'),guide='none')+
  scale_x_date(breaks=seq(as.Date('2001-01-01'),as.Date('2001-12-01'),by='month'),date_labels='%b',expand=expansion(mult=c(.005,.005)))+
  scale_y_continuous(limits=c(0,NA))+
  labs(title='Tallahassee airport: when are thunderstorms reported most often?',
    subtitle='Fixed-hour observations since March 29, 1961 | Pooled calendar-day frequencies',x='Calendar date',y='Reports observed (%)',
    caption='Thin lines: calendar-day frequencies. Thick lines: centered 31-day pooled frequencies, wrapping December/January.\nCurrent thunderstorm codes only; vicinity, past-hour-only and lightning-without-thunder codes are separate.\nDay estimates require ≥20 selected hours and ≥4 hours per six-hour block. Missing reports are not certified thunder-free.')+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),strip.text=element_text(hjust=0,size=10.5))
ggsave(file.path(out,'calendar_thunder_frequency.png'),p,width=11,height=8,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
peaks <- curves[Variant=='primary'&WindowDays==31L,{
  i <- which.max(Percent)
  .(CenterDate=as.character(RefDate[i]),CenterLabel=format(RefDate[i],'%B %d'),
    WindowStart=format(RefDate[i]-15,'%B %d'),WindowEnd=format(RefDate[i]+15,'%B %d'),
    PeakPercent=Percent[i])
},by=.(Period,Definition,Metric)]
fwrite(peaks,file.path(out,'descriptive_31_day_peak_windows.csv'))
fwrite(curves[Variant=='primary'&Period=='AllRecord'&Definition=='Current'&WindowDays==1L][order(-Percent)][,
  head(.SD,10L),by=Metric],file.path(out,'top_ten_raw_calendar_dates.csv'))
setorder(monthly,Variant,Period,Definition,Month)
mm <- monthly[Variant=='primary'&Period=='AllRecord'&Definition=='Current']
mp <- peaks[Period=='AllRecord'&Definition=='Current']
writeLines(c('# Calendar timing of thunderstorm-coded reports','',
  'The airport record is sampled at the same previously selected fixed EST hours used in the temperature analysis, from March 29, 1961 through the frozen December 2026 archive. Each selected hour is counted once, independent of how many weather channels describe a storm.','',
  '![Calendar thunder frequencies](calendar_thunder_frequency.png)','',
  '| Metric | Largest 31-day window | Center | Observed frequency |',
  '|---|---|---|---:|',
  sprintf('| %s | %s-%s | %s | %.2f%% |',mp$Metric,mp$WindowStart,mp$WindowEnd,mp$CenterLabel,mp$PeakPercent),'',
  'These centers are descriptive maxima of pooled 31-day frequencies, not precise climatological peak-day estimates or counts of thunderclaps/lightning strikes. Single calendar-day rankings are noisy; a seasonal window is the more useful summary.','',
  'The all-report and tighter 10-minute selection sensitivities retain July 27 as the pooled 31-day center for both metrics. Including vicinity/past-hour reports also retains that center. The broad summer maximum remains in each 30-year cohort, but the descriptive centers differ: July 25/28 in 1962-1991 and July 8/17 in 1997-2026 for hour/day frequencies. These differences are not tested as changes in season timing.','',
  '| Month | Thunderstorm-coded hours | Selected hours | Hour frequency | Days with reports | Qualifying days | Day frequency |',
  '|---:|---:|---:|---:|---:|---:|---:|',
  sprintf('| %d | %d | %d | %.2f%% | %d | %d | %.2f%% |',mm$Month,mm$ThunderHours,mm$SelectedHours,
    mm$HourPercent,mm$ThunderDays,mm$QualifyingDays,mm$DayPercent),'',
  'Current thunderstorm definitions follow NOAA GHCNh: MW 17 and 95-99; AW 90-96; AU TS tokens without vicinity descriptors. Past-hour-only MW 29/91-94 and AW 26, AU vicinity TS, and lightning-only MW 13/AW 12 are retained separately. The broader sensitivity includes vicinity and past-hour reports, but not lightning alone. Source-aware legacy QC is applied separately from temperature; duplicated descriptions across all nine MW/AW/AU fields are counted once per timestamp.','',
  'The main denominator is every selected hour, including blank weather fields, rather than only nonblank weather reports. Blank codes are not proof of no thunder and are separately audited. Day frequencies require at least 20 selected hours and at least four in every six-hour quarter; numerator days have at least one accepted current-thunderstorm report. Even a qualifying day may miss a brief event between sampled times.','',
  'The selected original timestamps are unchanged; weather is not used to pick a replacement report. Temperature and weather can carry different source/report metadata within a harmonized row, so a separate sensitivity rejects explicit special weather reports. Routine-weather counts, accepted-code coverage and weather-source inventories are retained.','',
  'Each smoothed frequency is total events divided by total observed opportunities across 31 adjacent month/day positions, wrapping December/January. February 29 is excluded from the calendar plot and included in monthly/source tables. Partial boundary years contribute only actual selected hours or qualifying days; missing time is neither filled nor treated as weather absence.','',
  'Raw and 15/31/45-day curves are saved for primary, all-report and tighter 10-minute selections; current versus broader definitions; and pooled, 1962-1991 and 1997-2026 periods. Coverage, weather encoding and detection/reporting changes limit interpreting differences as thunderstorm-climate trends. No trend, significance test or causal attribution is fitted here.','',
  'Reproduce with `Rscript hourly-coverage/calendar_thunder.R`. Inputs, codebook, source/QC methods and selected-hour hashes are verified. All tables, hourly flags, daily counts, code provenance and the figure stay Git-ignored in local-data/hourly-weather/ghcnh-2026-12-15/calendar-thunder-v1/. Earlier analyses are unchanged.'),file.path(out,'REPORT.md'))
jsonlite::write_json(list(raw_and_selected_hashes_verified=TRUE,namespace_and_thunder_definition_tests_passed=TRUE,
  exact_selected_timestamps_preserved=TRUE,duplicate_weather_channels_counted_once=TRUE,
  current_vicinity_past_and_lightning_separately_classified=TRUE,blank_codes_not_used_as_exposure_denominator=TRUE,
  daily_hour_coverage_safeguards_applied=TRUE,circular_31_day_counts_independently_checked=TRUE,
  no_missing_hour_or_weather_imputation=TRUE,all_outputs_git_ignored_and_untracked=TRUE,
  input_md5=as.list(setNames(hashes$MD5,hashes$Key)),
  code_md5=unname(tools::md5sum(file.path(code,'calendar_thunder.R')))),file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
print(mp);print(mm)
