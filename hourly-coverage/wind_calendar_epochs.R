#!/usr/bin/env Rscript
# Separate two-epoch sustained-wind plot; preserve the pooled wind release.
for(p in c('data.table','ggplot2','jsonlite'))if(!requireNamespace(p,quietly=TRUE))stop('Missing package: ',p)
library(data.table);library(ggplot2)
arg <- grep('^--file=',commandArgs(),value=TRUE)
code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
stopifnot(length(commandArgs(TRUE))==0L)
root <- file.path(repo,'local-data/hourly-weather/ghcnh-2026-12-15')
prior <- file.path(root,'wind-calendar-v1')
out <- file.path(root,'wind-calendar-epochs-v1');dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(system2('git',c('-C',shQuote(repo),'check-ignore','-q',shQuote(out)))==0,
  length(system2('git',c('-C',shQuote(repo),'ls-files','--','local-data'),stdout=TRUE))==0)
inputs <- c(daily=file.path(prior,'daily_reported_wind_maxima.csv'),
  prior_manifest=file.path(prior,'analysis_manifest.json'),prior_checks=file.path(prior,'verification.json'),
  prior_input_hashes=file.path(prior,'input_manifest.csv'),prior_code=file.path(code,'wind_calendar.R'))
stopifnot(all(file.exists(inputs)))
stopifnot(all(unlist(jsonlite::fromJSON(inputs[['prior_checks']]))))
pm <- jsonlite::fromJSON(inputs[['prior_manifest']])
stopifnot(unname(tools::md5sum(inputs[['prior_code']]))==pm$code_md5)
ih <- fread(inputs[['prior_input_hashes']])
stopifnot(all(unname(tools::md5sum(ih$Path))==ih$MD5))
hashes <- data.table(Key=names(inputs),Path=unname(inputs),MD5=unname(tools::md5sum(inputs)))
mf <- file.path(out,'input_manifest.csv')
if(file.exists(mf)) {
  saved <- fread(mf);stopifnot(identical(saved$Key,hashes$Key),identical(saved$MD5,hashes$MD5))
} else fwrite(hashes,mf)
a <- fread(inputs[['daily']]);a[,LocalDate:=as.Date(LocalDate)]
stopifnot(!anyDuplicated(a$LocalDate),
  all(a$Eligible==(a$WindHours>=20L&a$QuarterHoursMinimum>=4L)),
  max(abs(a$MaxWindMPH-a$MaxWindMS*(3600/1609.344)),na.rm=TRUE)<1e-10)
PERIODS <- c('1962-1991','1997-2026')
a <- a[Year %between% c(1962L,1991L)|Year %between% c(1997L,2026L)]
a[,Period:=fifelse(Year<=1991,PERIODS[1],PERIODS[2])]
# The separate comparison has no gust measurements or gust statistics.
a <- a[,.(LocalDate,Year,MonthDay,Period,Reports,WindHours,QuarterHoursMinimum,
  Eligible,MaxWindMPH,FixedHours,FixedQuarterMin,FixedMaxMPH)]
fwrite(a[MonthDay=='02-29'],file.path(out,'leap_days.csv'))
a <- a[MonthDay!='02-29']
fwrite(a,file.path(out,'daily_sustained_wind_cohorts.csv'))
ref <- data.table(RefDate=seq(as.Date('2001-01-01'),as.Date('2001-12-31'),by='day'))
ref[,MonthDay:=format(RefDate,'%m-%d')]
variants <- list(Primary=a[Eligible==TRUE],
  AllHours24=a[WindHours==24L&QuarterHoursMinimum>=4L],
  FixedHour20=a[FixedHours>=20L&FixedQuarterMin>=4L],
  FixedHourMatchedPrimary=a[Eligible==TRUE&FixedHours>=20L&FixedQuarterMin>=4L],
  PrimaryMatchedFixedHour20=a[Eligible==TRUE&FixedHours>=20L&FixedQuarterMin>=4L])
curves <- list();levels <- list()
for(variant in names(variants))for(period in PERIODS) {
  z <- variants[[variant]][Period==period]
  value <- if(variant %in% c('FixedHour20','FixedHourMatchedPrimary'))'FixedMaxMPH' else 'MaxWindMPH'
  stopifnot(all(is.finite(z[[value]])),uniqueN(z$Year)==30L)
  means <- z[,.(Days=.N,MeanMPH=mean(get(value))),by=MonthDay]
  means <- merge(ref,means,by='MonthDay',all.x=TRUE,sort=FALSE);setorder(means,RefDate)
  stopifnot(nrow(means)==365L,all(is.finite(means$MeanMPH)),all(means$Days>0L&means$Days<=30L))
  for(width in c(1L,31L)) {
    x <- means$MeanMPH;half <- (width-1L)%/%2L
    y <- if(width==1L)x else vapply(seq_len(365L),function(i)
      mean(x[((i-1L+(-half:half))%%365L)+1L]),numeric(1))
    if(width>1L) {
      check <- as.numeric(stats::filter(c(tail(x,half),x,head(x,half)),rep(1/width,width),sides=2))[half+seq_len(365L)]
      stopifnot(max(abs(y-check))<1e-10,abs(mean(y)-mean(x))<1e-10)
    }
    curves[[length(curves)+1L]] <- data.table(Variant=variant,Period=period,WindowDays=width,
      RefDate=means$RefDate,MonthDay=means$MonthDay,ContributingYears=means$Days,MeanMPH=y)
  }
  levels[[length(levels)+1L]] <- data.table(Variant=variant,Period=period,Days=nrow(z),
    Years=uniqueN(z$Year),MinimumYearsPerCalendarDate=min(means$Days),MaximumYearsPerCalendarDate=max(means$Days),
    CalendarBalancedMeanMPH=mean(means$MeanMPH),FirstDay=min(z$LocalDate),LastDay=max(z$LocalDate))
}
curves <- rbindlist(curves);levels <- rbindlist(levels)
fwrite(curves,file.path(out,'calendar_wind_curves_by_epoch.csv'))
fwrite(levels,file.path(out,'epoch_coverage_and_levels.csv'))
coverage <- a[,.(ArchiveWindowDays=.N,QualifyingDays=sum(Eligible),
  FixedHourDays=sum(FixedHours>=20L&FixedQuarterMin>=4L)),by=.(Period,Year)]
fwrite(coverage,file.path(out,'coverage_by_year.csv'))
changes <- dcast(curves,Variant+WindowDays+RefDate+MonthDay~Period,value.var='MeanMPH')
changes[,LaterMinusEarlierMPH:=get(PERIODS[2])-get(PERIODS[1])]
fwrite(changes,file.path(out,'descriptive_calendar_differences.csv'))
seasonal <- copy(curves[WindowDays==1L])
seasonal[,Season:=fcase(substr(MonthDay,1,2) %in% c('12','01','02'),'Winter',
  substr(MonthDay,1,2) %in% c('03','04','05'),'Spring',
  substr(MonthDay,1,2) %in% c('06','07','08'),'Summer',default='Fall')]
seasonal <- seasonal[,.(MeanMPH=mean(MeanMPH)),by=.(Variant,Period,Season)]
seasonal <- dcast(seasonal,Variant+Season~Period,value.var='MeanMPH')
seasonal[,LaterMinusEarlierMPH:=get(PERIODS[2])-get(PERIODS[1])]
fwrite(seasonal,file.path(out,'seasonal_descriptive_differences.csv'))
colors <- setNames(c('#17647b','#b25d3c'),PERIODS)
draw_plot <- function(variant,subtitle,filename,method_caption) {
  d <- curves[Variant==variant]
  counts <- levels[Variant==variant]
  p <- ggplot()+
  geom_line(data=d[WindowDays==1L],aes(RefDate,MeanMPH,color=Period),linewidth=.45,alpha=.3)+
  geom_line(data=d[WindowDays==31L],aes(RefDate,MeanMPH,color=Period),linewidth=1.1)+
  scale_color_manual(values=colors)+
  scale_x_date(breaks=seq(as.Date('2001-01-01'),as.Date('2001-12-01'),by='month'),date_labels='%b',
    expand=expansion(mult=c(.005,.005)))+
  labs(title='Tallahassee airport: daily maximum reported sustained wind',
    subtitle=subtitle,
    x='Calendar date',y='Average daily maximum reported wind speed (mph)',color='Years',
    caption=paste0('Thin lines: calendar-day averages. Thick lines: circular centered 31-day averages; February 29 excluded.\n',
      method_caption,'\n',sprintf('Contributing years per date: %d-%d earlier, %d-%d later. The 2026 sample ends December 8; missing days are not filled.',
        counts[Period==PERIODS[1],MinimumYearsPerCalendarDate],counts[Period==PERIODS[1],MaximumYearsPerCalendarDate],
        counts[Period==PERIODS[2],MinimumYearsPerCalendarDate],counts[Period==PERIODS[2],MaximumYearsPerCalendarDate])))+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),legend.position='bottom',
    plot.margin=margin(12,14,10,10))
  ggsave(file.path(out,filename),p,width=10.5,height=6.5,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
}
draw_plot('Primary','Sustained wind; 1962-1991 versus 1997-2026',
  'calendar_daily_maximum_wind_epochs.png','Days require accepted wind in ≥20 EST hours and ≥4 hours per six-hour block.')
draw_plot('FixedHourMatchedPrimary','Consistent clock-hour sampling; 1962-1991 versus 1997-2026',
  'calendar_daily_maximum_wind_epochs_fixed_hour.png',
  'One sustained report per clock hour; explicit specials excluded. Matched days pass both 20-hour coverage screens.')
jsonlite::write_json(list(source_and_prior_code_hashes_verified=TRUE,
  daily_coverage_and_unit_conversion_verified=TRUE,only_sustained_wind_used=TRUE,
  cohorts_each_include_30_calendar_years=TRUE,all_365_dates_supported=TRUE,
  circular_smoothing_independently_verified=TRUE,no_missing_days_filled=TRUE,
  all_outputs_git_ignored_and_untracked=TRUE,input_md5=as.list(setNames(hashes$MD5,hashes$Key)),
  code_md5=unname(tools::md5sum(file.path(code,'wind_calendar_epochs.R')))),
  file.path(out,'verification.json'),pretty=TRUE,auto_unbox=TRUE)
main <- levels[Variant=='Primary']
writeLines(c('# Early and later calendar curves of daily maximum reported sustained wind','',
  'Compare 1962-1991 with 1997-2026 using the same calendar years as the summer, spring and fall temperature curves. Each value is the average of qualifying daily maximum reported sustained winds for that month/day; no gust statistic or peak date is computed.','',
  '![Wind epochs](calendar_daily_maximum_wind_epochs.png)','',
  '| Period | Qualifying non-leap days | Years per calendar date | Calendar-balanced average maximum, mph |',
  '|---|---:|---:|---:|',
  sprintf('| %s | %d | %d-%d | %.3f |',main$Period,main$Days,main$MinimumYearsPerCalendarDate,
    main$MaximumYearsPerCalendarDate,main$CalendarBalancedMeanMPH),'',
  'Thin curves average actual daily maxima by calendar date. Thick curves apply an equal-weight centered 31-calendar-day mean, wrapping December/January. February 29 is retained separately and excluded from the displayed 365-day calendar. No missing observation is filled or scaled.','',
  'Daily maxima, source-aware quality screens and units are inherited from the verified pooled wind analysis. Days require accepted sustained wind in at least 20 distinct EST hours and at least four hours in each six-hour quarter. Maxima use all accepted reports, including specials. These remain report maxima rather than uniform-duration, continuously monitored daily peak winds.','',
  'Each epoch includes observations from 30 calendar years, but not 30 qualifying values at every calendar date. The latest qualifying hourly day is December 8, 2026; the later epoch therefore has no contribution from 2026 after that date. Year/date coverage counts are saved explicitly.','',
  'All-24-hour, fixed-hour and matched-fixed-hour sensitivity curves are saved beside the primary curves. The fixed-hour sensitivity uses one report within 15 minutes of each clock hour and excludes explicit specials. Changes in sampling frequency, wind averaging duration, instruments and site exposure can affect comparisons between these eras. Both follow the 1961 airport move; the 1996 ASOS transition separates the cohorts. These descriptive curves are not a homogenized wind-climate trend or a significance test.','',
  '## Sensitivity to report sampling','',
  '![Matched fixed-hour wind epochs](calendar_daily_maximum_wind_epochs_fixed_hour.png)','',
  'The companion plot uses fixed-hour daily maxima only on days passing both the original and fixed-hour coverage rules. The saved PrimaryMatchedFixedHour20 variant uses all-report maxima on exactly those same dates, so the sampling comparison does not rely on different day sets. Nominal-hour versus actual-timestamp day assignment can still differ near midnight.','',
  '| Daily-maximum sampling, summer | Earlier average, mph | Later average, mph | Later-minus-earlier, mph |',
  '|---|---:|---:|---:|',
  {s <- seasonal[Season=='Summer'&Variant %in% c('Primary','PrimaryMatchedFixedHour20','FixedHourMatchedPrimary')];
    sprintf('| %s | %.3f | %.3f | %+.3f |',s$Variant,s[[PERIODS[1]]],s[[PERIODS[2]]],s$LaterMinusEarlierMPH)},'',
  'The apparent summer increase in the all-report comparison is strongly sensitive to sampling, and should not be read as an established wind-climate change. Sampling affects the size of the broader epoch difference as well. No significance assessment or causal attribution is made.','',
  'The calendar-balanced average gives each of the 365 calendar dates equal weight. It is descriptive rather than an annual maximum, a mean sustained wind, or a trend coefficient.','',
  'Reproduce with `Rscript hourly-coverage/wind_calendar_epochs.R` after `wind_calendar.R`. All new outputs stay in Git-ignored local-data/hourly-weather/ghcnh-2026-12-15/wind-calendar-epochs-v1/. Earlier wind, gust and temperature products are unchanged.','',
  'Files: calendar_wind_curves_by_epoch.csv, daily_sustained_wind_cohorts.csv, epoch_coverage_and_levels.csv, coverage_by_year.csv, descriptive_calendar_differences.csv, input_manifest.csv and verification.json.'),file.path(out,'REPORT.md'))
writeLines(capture.output(sessionInfo()),file.path(out,'sessionInfo.txt'))
print(levels)
