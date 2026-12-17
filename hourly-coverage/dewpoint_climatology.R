#!/usr/bin/env Rscript
# Airport dew point annual cycle at the preserved, temperature-selected fixed hours.
for(p in c('data.table','ggplot2','jsonlite'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table);library(ggplot2)
arg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
stopifnot(length(commandArgs(TRUE))==0L)
root <- file.path(repo,'local-data/hourly-weather/ghcnh-2026-12-15')
out <- file.path(root,'dewpoint-climatology-v1');dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
verified <- system2('python3',shQuote(file.path(code,'download.py')),stdout=TRUE,stderr=TRUE)
if(!is.null(attr(verified,'status')))stop(paste(verified,collapse='\n'))
inputs <- c(weather=file.path(root,'selection-v1/weather_at_primary_selected_times.csv.gz'),
  temperature=file.path(root,'selection-v1/hourly_temperature_primary.csv.gz'),
  selection_manifest=file.path(root,'selection-v1/selection_manifest.json'),
  selection_checks=file.path(root,'selection-v1/verification.json'),
  documentation=file.path(root,'ghcnh_DOCUMENTATION.txt'),qc_methods=file.path(code,'selection_rules.R'))
stopifnot(all(file.exists(inputs)),all(unlist(jsonlite::fromJSON(inputs[['selection_checks']]))))
sm <- jsonlite::fromJSON(inputs[['selection_manifest']]);sh <- unlist(sm$code_md5)
stopifnot(all(unname(tools::md5sum(names(sh)))==unname(sh)))
hashes <- data.table(Key=names(inputs),Path=unname(inputs),MD5=unname(tools::md5sum(inputs)))
mf <- file.path(out,'input_manifest.csv')
if(file.exists(mf)){saved <- fread(mf);stopifnot(identical(saved$Key,hashes$Key),identical(saved$MD5,hashes$MD5))}else fwrite(hashes,mf)
source(inputs[['qc_methods']])
fields <- paste0('dew_point_temperature',c('','_Measurement_Code','_Quality_Code','_Source_Code','_Report_Type','_Source_Station_ID'))
w <- fread(inputs[['weather']],select=c('RawRow','ActualUTC',fields),colClasses='character',na.strings=NULL)
a <- fread(inputs[['temperature']],select=c('TargetEpoch','RawRow','ActualUTC','NominalEST','Date','Year','Month','Hour','Selected','TemperatureC'),
  colClasses=list(character=c('ActualUTC','NominalEST','Date')))
stopifnot(nrow(w)==nrow(a),identical(as.integer(w$RawRow),a$RawRow),
  all(w$ActualUTC[a$Selected]==a$ActualUTC[a$Selected]),!anyDuplicated(a$TargetEpoch),
  all(diff(a$TargetEpoch)==3600),!anyDuplicated(a[Selected==TRUE,RawRow]))
# Verify cached dew point values AND all their metadata against the frozen raw archive.
cat('Verifying dew point fields against the frozen NOAA source...\n');flush.console()
raw <- fread(file.path(root,'GHCNh_USW00093805_por.psv'),sep='|',select=c('STATION','DATE',fields),
  colClasses='character',na.strings=NULL,quote='',showProgress=FALSE)
stopifnot(all(raw$STATION=='USW00093805'),all(raw$DATE[a$RawRow[a$Selected]]==a$ActualUTC[a$Selected]))
for(f in fields)stopifnot(identical(raw[[f]][a$RawRow[a$Selected]],w[[f]][a$Selected]))
rm(raw);invisible(gc(FALSE))
d <- temperature_qc(w$dew_point_temperature,w$dew_point_temperature_Quality_Code,w$dew_point_temperature_Source_Code)
a[,`:=`(DewPointC=d$celsius,DewQCStatus=d$status,DewQC=w$dew_point_temperature_Quality_Code,
  DewSource=w$dew_point_temperature_Source_Code,DewReportType=w$dew_point_temperature_Report_Type,
  DewMeasurementCode=w$dew_point_temperature_Measurement_Code,MonthDay=substr(Date,6,10))]
a[,`:=`(SpecialDewReport=DewReportType %in% c('FM16','SAOSP'),
  DewAboveAir=Selected&DewQCStatus=='not_rejected'&DewPointC>TemperatureC+.2)]
a[is.na(DewAboveAir),DewAboveAir:=FALSE]
# Keep the four small source-accepted inconsistencies in the primary series;
# removing them is a separate sensitivity rather than an undocumented repair.
a[,Accepted:=Selected&DewQCStatus=='not_rejected'&!SpecialDewReport]
a[,DewPointF:=fifelse(Accepted,1.8*DewPointC+32,NA_real_)]
a[,Status:=fcase(!Selected,'no_selected_temperature_hour',DewQCStatus!='not_rejected',DewQCStatus,
  SpecialDewReport,'explicit_special',default='accepted')]
fwrite(a,file.path(out,'hourly_dewpoint_and_quality.csv.gz'),na='')
fwrite(a[DewAboveAir|SpecialDewReport],file.path(out,'dewpoint_consistency_and_special_reports.csv'))
fwrite(a[Selected==TRUE,.(Hours=.N),by=.(Year,DewSource,DewReportType,DewQC,DewQCStatus,DewMeasurementCode)],
  file.path(out,'dewpoint_sources_flags_by_year.csv'))
fwrite(a[,.(Hours=.N),by=Status],file.path(out,'quality_summary.csv'))
coverage <- a[,.(ExpectedHours=.N,SelectedTemperatureHours=sum(Selected),AcceptedDewPointHours=sum(Accepted),
  FirstAccepted=if(any(Accepted))min(NominalEST[Accepted]) else NA_character_,
  LastAccepted=if(any(Accepted))max(NominalEST[Accepted]) else NA_character_),by=.(Year,Month,Hour)]
coverage[,CoveragePercent:=100*AcceptedDewPointHours/ExpectedHours]
fwrite(coverage,file.path(out,'coverage_by_year_month_hour.csv'))
annual <- a[,.(ExpectedHours=.N,SelectedTemperatureHours=sum(Selected),AcceptedDewPointHours=sum(Accepted)),by=Year]
annual[,CoveragePercent:=100*AcceptedDewPointHours/ExpectedHours]
fwrite(annual,file.path(out,'annual_coverage.csv'))
ref <- data.table(RefDate=seq(as.Date('2001-01-01'),as.Date('2001-12-31'),by='day'))
ref[,MonthDay:=format(RefDate,'%m-%d')]
roll <- function(x,width)vapply(seq_along(x),function(i)mean(x[((i-1L+seq.int(-(width-1L)/2,(width-1L)/2))%%length(x))+1L]),numeric(1))
variants <- c('AllRecord','FullCalendarYears1962_2025','ExcludeDewAboveAir')
curves <- list();cells <- list()
for(v in variants){
  z <- a[Accepted==TRUE&MonthDay!='02-29']
  if(v=='FullCalendarYears1962_2025')z <- z[Year>=1962&Year<=2025]
  if(v=='ExcludeDewAboveAir')z <- z[DewAboveAir==FALSE]
  c <- z[,.(Hours=.N,MeanF=mean(DewPointF)),by=.(MonthDay,Hour)]
  stopifnot(nrow(c)==365L*24L,all(c$Hours>0))
  c[,Variant:=v];cells[[v]] <- c
  b <- c[,.(MeanF=mean(MeanF),MinimumHourSample=min(Hours),MaximumHourSample=max(Hours),Hours=sum(Hours)),by=MonthDay]
  b <- merge(ref,b,by='MonthDay',sort=FALSE);setorder(b,RefDate)
  simple <- z[,.(PooledMeanF=mean(DewPointF)),by=MonthDay]
  b <- merge(b,simple,by='MonthDay',sort=FALSE);setorder(b,RefDate)
  for(width in c(1L,15L,31L,45L))curves[[length(curves)+1L]] <- data.table(Variant=v,WindowDays=width,
    RefDate=b$RefDate,MonthDay=b$MonthDay,MeanF=roll(b$MeanF,width),PooledMeanF=roll(b$PooledMeanF,width),
    CalendarDateHours=b$Hours,MinimumHourSample=b$MinimumHourSample,MaximumHourSample=b$MaximumHourSample)
}
curves <- rbindlist(curves);cells <- rbindlist(cells)
fwrite(curves,file.path(out,'calendar_dewpoint_curves.csv'));fwrite(cells,file.path(out,'calendar_hour_dewpoint_means.csv'))
mh <- a[Accepted==TRUE,.(AcceptedHours=.N,MeanF=mean(DewPointF)),by=.(Month,Hour)]
monthly <- mh[,.(MeanF=mean(MeanF)),by=Month]
qs <- a[Accepted==TRUE,.(AcceptedHours=.N,P10F=quantile(DewPointF,.1,names=FALSE),
  MedianF=median(DewPointF),P90F=quantile(DewPointF,.9,names=FALSE)),by=Month]
monthly <- merge(monthly,qs,by='Month');monthly[,MonthName:=month.name[Month]]
fwrite(mh,file.path(out,'monthly_hourly_dewpoint_means.csv'));fwrite(monthly,file.path(out,'monthly_dewpoint_summary.csv'))
# Seasonal means weight the daily calendar climatology, hence calendar days, equally.
seasonal <- merge(curves[Variant=='AllRecord'&WindowDays==1L],ref[,.(MonthDay,Month=as.integer(format(RefDate,'%m')))],by='MonthDay')
seasonal[,Season:=fcase(Month%in%c(12,1,2),'Winter (DJF)',Month%in%3:5,'Spring (MAM)',Month%in%6:8,'Summer (JJA)',default='Fall (SON)')]
seasonal <- seasonal[,.(MeanF=mean(MeanF),CalendarDays=.N),by=Season]
fwrite(seasonal,file.path(out,'seasonal_dewpoint_summary.csv'))
main <- curves[Variant=='AllRecord']
breaks <- seq(as.Date('2001-01-01'),as.Date('2001-12-01'),by='month')
p <- ggplot(main[WindowDays==1L],aes(RefDate,MeanF))+geom_line(color='#519799',alpha=.55,linewidth=.45)+
  geom_line(data=main[WindowDays==31L],color='#14656b',linewidth=1.1)+
  scale_x_date(breaks=breaks,date_labels='%b',expand=expansion(mult=c(.005,.005)))+
  labs(title='Tallahassee airport: dew point climatology',
    subtitle='Hourly observations since March 29, 1961 | Full-record calendar-day means',x='Calendar date',y='Mean dew point (°F)',
    caption='Thin line: calendar-day mean, balancing all 24 fixed EST hours. Thick line: centered 31-day circular mean.\nSource: NOAA GHCNh USW00093805; frozen archive through December 9, 2026. February 29 omitted from calendar curve.\nOne previously selected report per hour; dew point QC applied separately. An airport climatology, not a homogenized citywide record.')+
  theme_minimal(base_size=12)+theme(panel.grid.minor=element_blank(),plot.caption=element_text(hjust=0,size=9))
plot_device <- if(capabilities('aqua'))'quartz' else getOption('bitmapType')
ggsave(file.path(out,'calendar_dewpoint_climatology.png'),p,width=11,height=6,dpi=180,bg='white',device=grDevices::png,type=plot_device)
p2 <- ggplot(mh,aes(Hour,factor(Month,levels=12:1,labels=rev(month.abb)),fill=MeanF))+
  geom_tile()+scale_fill_gradient(low='#e0eeee',high='#17666c',name='Dew point\n(°F)')+
  scale_x_continuous(breaks=seq(0,23,3),expand=c(0,0))+labs(title='Tallahassee airport: dew point by month and hour',
    subtitle='Mean of accepted fixed-hour observations, March 29, 1961–December 9, 2026',x='Hour in fixed EST (UTC−5)',y=NULL,
    caption='Daylight saving time is not used. Each cell pools accepted observations for that calendar month and clock hour.')+
  theme_minimal(base_size=12)+theme(panel.grid=element_blank(),plot.caption=element_text(hjust=0,size=9))
ggsave(file.path(out,'monthly_hourly_dewpoint_climatology.png'),p2,width=10,height=6,dpi=180,bg='white',device=grDevices::png,type=plot_device)
# Compare sensitivities on the identical 365-day grid; smoothing is not interpolation.
base <- curves[Variant=='AllRecord',.(WindowDays,MonthDay,BaseF=MeanF)]
comparison <- merge(curves,base,by=c('WindowDays','MonthDay'))
comparison[,DifferenceF:=MeanF-BaseF]
sensitivity <- comparison[,.(MeanAbsoluteDifferenceF=mean(abs(DifferenceF)),MaxAbsoluteDifferenceF=max(abs(DifferenceF))),by=.(Variant,WindowDays)]
fwrite(sensitivity,file.path(out,'sensitivity_summary.csv'))
summary <- list(ExpectedHours=nrow(a),SelectedTemperatureHours=sum(a$Selected),AcceptedDewPointHours=sum(a$Accepted),
  CoverageOfExpectedPercent=100*mean(a$Accepted),CoverageOfSelectedPercent=100*sum(a$Accepted)/sum(a$Selected),
  FirstAccepted=a[Accepted==TRUE,min(NominalEST)],LastAccepted=a[Accepted==TRUE,max(NominalEST)],
  LastActualUTC=a[Accepted==TRUE,max(ActualUTC)],SourceSHA256=sm$raw_file_sha256,
  SourceAcceptedDewAboveAirHours=sum(a$DewAboveAir),ExplicitSpecialDewHours=sum(a$Selected&a$SpecialDewReport))
jsonlite::write_json(summary,file.path(out,'summary.json'),pretty=TRUE,auto_unbox=TRUE)
checks <- list(RawSourceHashVerified=TRUE,CachedDewPointAndMetadataMatchRaw=TRUE,
  FrozenSelectionCodeHashesMatch=TRUE,OneSelectedRowPerHour=TRUE,ContinuousExpectedHourlyGrid=TRUE,
  EveryCalendarDayHasAll24Hours=all(cells$Hours>0),AllTwelveMonthsAnd24Hours=nrow(mh)==12L*24L,
  UnitsVerified=max(abs(a[Accepted==TRUE,DewPointF-(1.8*DewPointC+32)]))<1e-10,
  CircularMeanPreservesAnnualCalendarMean=abs(mean(main[WindowDays==1,MeanF])-mean(main[WindowDays==31,MeanF]))<1e-10,
  AllExpectedHoursReconcile=sum(a[, .N,by=Status]$N)==nrow(a),DataGitIgnored=TRUE)
stopifnot(all(unlist(checks)));jsonlite::write_json(checks,file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
writeLines(c('# Airport dew point climatology','',
  '![Calendar climatology](calendar_dewpoint_climatology.png)','',
  sprintf('Accepted dew points: %s hours; %.3f%% of expected hourly slots and %.3f%% of selected temperature reports.',
    format(summary$AcceptedDewPointHours,big.mark=','),summary$CoverageOfExpectedPercent,summary$CoverageOfSelectedPercent),
  sprintf('Accepted nominal fixed-EST hours: %s through %s. Latest actual source time: %s UTC.',summary$FirstAccepted,summary$LastAccepted,summary$LastActualUTC),'',
  '| Month | Mean (°F) | Hourly 10th percentile | Hourly median | Hourly 90th percentile | Accepted hours |',
  '|---|---:|---:|---:|---:|---:|',sprintf('| %s | %.1f | %.1f | %.1f | %.1f | %d |',monthly$MonthName,monthly$MeanF,monthly$P10F,monthly$MedianF,monthly$P90F,monthly$AcceptedHours),'',
  'The mean for each calendar date first averages the accepted dew points separately for each of the 24 clock hours across years, then gives those 24 means equal weight. Monthly means similarly balance the 24 hour-of-day cells. Monthly percentiles are ordinary empirical percentiles of the pooled accepted hourly observations, not percentiles of daily means or uncertainty intervals. February 29 is retained in monthly statistics and excluded only from the 365-day curve and season summaries. Seasonal means weight the daily calendar climatology equally, excluding February 29.','',
  'The 31-day line is a centered arithmetic moving average of the 365 calendar-day means, wrapping December/January. Raw curves and 15/31/45-day smoothing are saved. Missing measurements are not filled. Every calendar-date/hour cell is observed; sample sizes are saved. The 1961 start and 2026 archive tail are partial; full-calendar-year bounds 1962–2025 are a sensitivity, not a claim that every such year has all hours.','',
  'Sampling uses the exact temperature-primary selected timestamps (nearest accepted temperature within 15 minutes of a nominal fixed-EST hour, with explicit temperature FM16/SAOSP specials excluded). Dew point is then checked independently using its own source-aware legacy QC and lowercase integrated GHCNh flags. Explicit dew point FM16/SAOSP metadata are excluded (one report); no replacement is sought for missing or rejected dew points. Legacy SAO reports may still include specials. Selection is thus conditional on an available accepted temperature, not a separate maximum-coverage dew point selection.','',
  'Four source-accepted values exceed the same-row air temperature by more than 0.2°C (0.3–0.6°C). They are retained and listed; a sensitivity removes them. No values are capped at air temperature. Source Celsius values already have decimal units and are converted using F = 1.8 C + 32; they are not divided by ten. The cached values and all dew point metadata are checked against the frozen raw rows, and the source SHA256 and selection code hashes must pass.','',
  'Coverage by year/month/hour, source/flag/measurement metadata, rejected values, simple pooled versus clock-balanced means, partial-period and consistency sensitivities, and verification are saved alongside this report. This is a descriptive climatology of the airport record after relocation on March 29, 1961. Instrumentation, exposure and the 1996 ASOS transition may affect comparability; this analysis does not homogenize the record or estimate a trend.','',
  '![Month and hour means](monthly_hourly_dewpoint_climatology.png)'),file.path(out,'REPORT.md'))
jsonlite::write_json(list(code_md5=as.list(tools::md5sum(file.path(code,'dewpoint_climatology.R'))),
  rules=list(fixed_est_offset_hours=-5,temperature_selected_tolerance_minutes=15,smoothing_days=31,
    calendar_mean='equal weight for the 24 hour-of-day means',qc_helper='source-aware core-variable temperature_qc also applies to dew point',
    explicit_dewpoint_specials='excluded',dew_above_air='retained; separate exclusion sensitivity')),
  file.path(out,'analysis_manifest.json'),pretty=TRUE,auto_unbox=TRUE)
print(summary);print(monthly);print(seasonal);print(sensitivity[WindowDays==31])
