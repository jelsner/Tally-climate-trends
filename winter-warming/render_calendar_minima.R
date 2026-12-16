# Calendar means, minimum dates and whole-winter uncertainty.
plot_only <- sys.nframe()==0L
if(plot_only) {
  if(!identical(commandArgs(TRUE),'--plot-only'))stop('Use --plot-only to redraw the saved calendar plot.')
  library(data.table)
  arg <- grep('^--file=',commandArgs(),value=TRUE)
  code <- dirname(normalizePath(sub('^--file=','',arg)));repo <- dirname(code)
  out <- file.path(repo,'local-data','temperature-calendar-minima','winter-periods-v1')
  stopifnot(all(unlist(jsonlite::fromJSON(file.path(out,'verification.json')))))
  curves <- fread(file.path(out,'calendar_day_mean_curves.csv'))
  curves[,RefDate:=as.Date(RefDate)]
  points <- fread(file.path(out,'minimum_dates_all_definitions_sources.csv'))
  PERIODS <- c('1962-1991','1997-2026')
  target_dates <- seq(as.Date('2000-12-01'),as.Date('2001-02-28'),by='day')
}
library(ggplot2)
element_labels <- c(TMIN='Average daily low',TMAX='Average daily high')
colors <- setNames(c('#17647b','#b25d3c'),PERIODS)
plot_data <- curves[Variant=='Primary'&WindowDays %in% c(1L,31L)]
plot_data[,Label:=factor(Element,levels=c('TMIN','TMAX'),labels=element_labels)]
marks <- points[Variant=='Primary'&WindowDays==31L]
marks[,`:=`(RefDate=target_dates[FirstMinimumPosition],
  Label=factor(Element,levels=c('TMIN','TMAX'),labels=element_labels))]
p <- ggplot()+geom_line(data=plot_data[WindowDays==1L],aes(RefDate,MeanF,color=Period,group=interaction(Period,Element)),alpha=.35,linewidth=.45)+
  geom_line(data=plot_data[WindowDays==31L],aes(RefDate,MeanF,color=Period,group=interaction(Period,Element)),linewidth=1.1)+
  geom_point(data=marks,aes(RefDate,MinimumF,color=Period),size=2.5)+
  geom_text(data=marks,aes(RefDate,MinimumF,label=format(RefDate,'%b %d'),color=Period),vjust=-1.2,size=3.5,show.legend=FALSE)+
  annotate('text',x=as.Date('2000-12-03'),y=c(51.5,75.5),
    label=c('Average daily low','Average daily high'),hjust=0,color='#444444',size=3.8)+
  scale_color_manual(values=colors)+scale_x_date(date_breaks='2 weeks',date_labels='%b %d')+
  scale_y_continuous(breaks=seq(30,80,5))+
  labs(title='When is the coldest part of the average Tallahassee winter?',
    subtitle='Airport daily temperatures; two cohorts of 30 winters, labelled by winter ending year',
    x='Calendar date',y='Average temperature (°F)',color='Winters ending',
    caption='Thin lines: raw calendar-day means. Thick lines and dots: centered 31-day means and their minima.\nEach calendar date has 30 values per period. February 29 is excluded; November/March provide smoothing support.')+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),legend.position='bottom')
ggsave(file.path(out,'coldest_calendar_dates.png'),p,width=10.5,height=6.5,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
jsonlite::write_json(list(layout='Single panel, shared Fahrenheit axis for average daily lows and highs',
  data_md5=as.list(tools::md5sum(file.path(out,c('calendar_day_mean_curves.csv','minimum_dates_all_definitions_sources.csv')))),
  renderer_md5=unname(tools::md5sum(file.path(code,'render_calendar_minima.R')))),
  file.path(out,'calendar_plot_manifest.json'),pretty=TRUE,auto_unbox=TRUE)
if(plot_only)quit(save='no',status=0L)
u <- primary_changes[BlockLength==1L]
u[,`:=`(Label=factor(Element,levels=c('TMIN','TMAX'),labels=element_labels),
  Window=factor(WindowDays,levels=WINDOWS,labels=c('Raw','15-day','31-day','45-day')))]
p <- ggplot(u,aes(Window,ShiftDays))+geom_hline(yintercept=0,linetype='dashed',color='#777777')+
  geom_errorbar(aes(ymin=LowerShift,ymax=UpperShift),width=.12,color='#17647b')+
  geom_point(size=2.4,color='#17647b')+facet_wrap(~Label,ncol=1)+
  labs(title='Change in the estimated coldest calendar date',x='Calendar-mean definition',
    y='Days later in 1997-2026 versus 1962-1991',
    caption='Bars: empirical 95% whole-winter bootstrap windows (9,999 draws). Negative values mean earlier.\nCalendar-date minima estimate a broad trough; intervals are approximate and sensitive to the seasonal-curve definition.')+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank())
ggsave(file.path(out,'minimum_date_change_uncertainty.png'),p,width=9,height=6,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))

main <- primary_changes[WindowDays %in% c(1L,31L)&BlockLength==1L]
smooth <- main[WindowDays==31L]
sens <- shifts[WindowDays==31L]
unc <- primary_changes[BlockLength==3L]
date_ci <- date_uncertainty[BlockLength==1L&WindowDays==31L]
report <- c('# Calendar dates of the coldest average daily low and high','',
  'The comparison uses the user-selected winters ending **1962-1991** and **1997-2026**, 30 winters in each period. December belongs to the next January-February winter-ending year. These are the same winter cohorts as the earlier seasonal-temperature comparison.','',
  '## Raw and smoothed minimum dates','',
  '| Temperature measure | Definition | Earlier-period minimum date | Later-period minimum date | Later minus earlier | Earlier minimum | Later minimum |',
  '|---|---|---|---|---:|---:|---:|',
  sprintf('| %s | %s | %s | %s | %+d days | %.2f°F | %.2f°F |',element_labels[main$Element],main$Method,
    main$AllTiedDatesEarly,main$AllTiedDatesLater,main$ShiftDays,main$MinimumFEarly,main$MinimumFLater),'',
  'The raw date answers which calendar day has the smallest 30-winter mean. It can be strongly affected by sampling fluctuations and individual cold spells. A 31-day centered mean estimates the coldest part of the broader seasonal cycle. The raw and smoothed dates answer different definitions and are both reported. Neither is the average date of the coldest event in each individual winter.','',
  '![Winter calendar cycles](coldest_calendar_dates.png)','',
  '## Is a date shift resolved?','',
  '| Temperature measure, 31-day cycle | Estimated date change | Approximate 95% bootstrap window for the change |',
  '|---|---:|---:|',
  sprintf('| %s | %+d days | [%+d, %+d] days |',element_labels[smooth$Element],smooth$ShiftDays,smooth$LowerShift,smooth$UpperShift),'',
  if(all(smooth$LowerShift<=0&smooth$UpperShift>=0))
    'Both shift windows include zero. The point-estimate dates differ descriptively, but this comparison does not resolve a shift in the timing of the broad cold-season minimum.' else
    'Some empirical shift windows exclude zero under the specified smoother; source, smoothing-width and interannual-block sensitivities below remain relevant.','',
  '| Temperature measure, 31-day cycle | Period | Approximate 95% bootstrap window for its minimum date |',
  '|---|---|---|',
  sprintf('| %s | %s | %s to %s |',element_labels[date_ci$Element],date_ci$Period,date_ci$LowerDate,date_ci$UpperDate),'',
  '![Date-change uncertainty](minimum_date_change_uncertainty.png)','',
  'Bootstrap draws resample whole winters within each period independently, with a common draw for both extrema and every calendar date. This retains within-winter weather sequences and day/night dependence. The main assessment uses 9,999 independent-winter draws; a sensitivity uses 4,999 circular three-winter-block draws. Empirical 2.5/97.5 percentile bounds use quantile type 1 for discrete calendar positions. These are approximate sampling-variability windows, not exact calendar-day confidence guarantees.','',
  'Each change is calculated directly as the later-period minimum position minus the earlier-period position in the same bootstrap replicate. Separate-period interval overlap is not substituted for this difference calculation. No p-value is created from the sign proportions of date draws. Exact tied minima are all listed; the earliest tied date defines numerical differences and resample minima.','',
  '## Smoothing and source sensitivity','',
  '| Temperature measure | Definition | Earlier date | Later date | Change | 95% independent-winter bootstrap change window |',
  '|---|---|---|---|---:|---:|',
  sprintf('| %s | %s | %s | %s | %+d days | [%+d, %+d] |',element_labels[u$Element],u$Method,
    u$AllTiedDatesEarly,u$AllTiedDatesLater,u$ShiftDays,u$LowerShift,u$UpperShift),'',
  '| Source, 31-day cycle | Temperature measure | Earlier winters | Later winters | Earlier date | Later date | Change |',
  '|---|---|---:|---:|---|---|---:|',
  sprintf('| %s | %s | %d | %d | %s | %s | %+d days |',sens$Variant,element_labels[sens$Element],
    sens$WintersEarly,sens$WintersLater,sens$AllTiedDatesEarly,sens$AllTiedDatesLater,sens$ShiftDays),'',
  'The continuity source is the same inherited primary daily series used in the earlier winter study. NOAA provider flags mark January 20, 1963 TMIN and January 21, 1963 TMAX with internal-consistency flag I. Those values remain in the inherited primary series, as previously documented. Strict provider eligibility excludes the whole 1962-63 winter, leaving 29 early and 30 recent winters. PrimaryMatchedQC uses primary values on that matched winter set. ProviderRounded and ProviderExact use the same strict-QC winter set, distinguishing sample selection and rounding/source effects. No value is newly repaired or replaced for this analysis.','',
  '| Temperature measure | Definition | Change | 95% three-winter-block bootstrap window |',
  '|---|---|---:|---:|',
  sprintf('| %s | %s | %+d days | [%+d, %+d] |',element_labels[unc$Element],unc$Method,
    unc$ShiftDays,unc$LowerShift,unc$UpperShift),'',
  '## Calendar, coverage and interpretation','',
  'The primary daily source is the frozen October 22, 2026 release, which fully contains both winter cohorts. November-March observations provide complete centered-window support, including for December 1 and February 28. All 60 primary padded winters have paired daily extrema on every expected date. Their original DJF means, with leap days included, reproduce the earlier study before any calendar-date transformation.','',
  'February 29 is saved separately and excluded from the common calendar, so every primary calendar-day mean has exactly 30 observations. This avoids letting a leap-day mean with fewer years compete with the full 30-year means. Minimum searches use December 1-February 28; the unsmoothed extended November-March minima also lie within that range. Dates are unrolled across December-January, preventing incorrect signs across New Year.','',
  'Moving averages use equal weights for common calendar dates. Leap-day removal changes the calendar convention around late February; it does not alter the January day labels. A smoothed minimum temperature is an average over its centered date window, rather than the raw mean for the labelled day. Do not treat a one-day fitted difference as a precise physical change in season timing.','',
  'These are airport-based climatological averages for two finite historical periods, not official daily climate normals, first/last frost dates or predictions for an individual year. The coldest part of the annual cycle is a broad trough. Observing-system/source/exposure changes and provider flags remain limitations; both periods follow the 1961 relocation. A winter can warm without its minimum-average date shifting.','',
  '## Reproduction and files','',
  'Run `Rscript winter-warming/calendar_minima.R`. The fixed design is winter-warming/CALENDAR_MINIMA_DESIGN.md. Input hashes, winter/calendar membership, sample counts, previous DJF means, leap-day handling, independent smoother calculations, tie/year-boundary behavior, paired resampling and seeded draws are checked. All generated products remain under Git-ignored local-data/temperature-calendar-minima/winter-periods-v1/.','',
  '- [Main minimum-date comparison](main_calendar_minimum_comparison.csv)',
  '- [All minimum dates and temperatures](minimum_dates_all_definitions_sources.csv)',
  '- [Primary date changes with uncertainty](primary_date_changes_with_uncertainty.csv)',
  '- [Source and smoothing date changes](date_changes_all_definitions_sources.csv)',
  '- [Calendar-day curves](calendar_day_mean_curves.csv)',
  '- [Separate-date uncertainty windows](minimum_date_uncertainty.csv)',
  '- [Padded winter coverage](padded_winter_coverage.csv)',
  '- [Daily data/flag audit](daily_source_calendar_audit.csv)',
  '- [Leap-day observations](leap_day_observations.csv)',
  '- [Bootstrap settings](bootstrap_settings.csv)',
  '- [Input hashes](input_manifest.csv), [analysis manifest](analysis_manifest.json) and [verification](verification.json)')
writeLines(report,file.path(out,'REPORT.md'))
