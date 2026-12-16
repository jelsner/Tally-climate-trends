# Scientific summaries and figures for the complete summer analysis.
library(ggplot2)
elabel <- c(TMIN='Average daily low',TMAX='Average daily high')
qcolors <- setNames(c('#17647b','#3c8a72','#c67a28','#9b4d83'),c('50th','75th','90th','95th'))
model_label <- c(Daily='Daily summer high-temperature distribution',SummerMean='Distribution of summer-average high temperatures')
save_plot <- function(name,p,w,h)ggsave(file.path(out,name),p,width=w,height=h,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
pm <- melt(annual[Variant=='Primary'],id.vars=c('Variant','Year'),measure.vars=c('MeanLowF','MeanHighF'),
  variable.name='Measure',value.name='TemperatureF')
mp <- mean_predictions[Variant=='Primary'&Period=='PostMove1962'&Measure %in% c('MeanLowF','MeanHighF')]
pm[,Label:=ifelse(Measure=='MeanLowF','Average daily low','Average daily high')]
mp[,Label:=ifelse(Measure=='MeanLowF','Average daily low','Average daily high')]
p <- ggplot()+geom_ribbon(data=mp,aes(Year,ymin=Lower,ymax=Upper,fill=Label),alpha=.18)+
  geom_line(data=pm,aes(Year,TemperatureF,color=Label),linewidth=.45,alpha=.7)+
  geom_point(data=pm,aes(Year,TemperatureF,color=Label),size=1.3)+
  geom_line(data=mp,aes(Year,Mean,color=Label),linewidth=.9)+
  scale_color_manual(values=c('Average daily low'='#17647b','Average daily high'='#b25d3c'))+
  scale_fill_manual(values=c('Average daily low'='#17647b','Average daily high'='#b25d3c'),guide='none')+
  labs(title='Tallahassee airport summer-average temperatures',subtitle='June-August; 65 complete summers, 1962-2026',
    x='Year',y='Summer mean temperature (°F)',color=NULL,
    caption='Lines: OLS trends. Bands: pointwise 95% mean-fit intervals with actual-year lag-four HAC covariance.')+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),legend.position='bottom')
save_plot('summer_mean_trends.png',p,10.5,6)
for(model in QMODELS) {
  if(model=='Daily') {
    obs <- summer[Variant=='Primary',.(Year,TemperatureF=HighF,Element='TMAX')]
  } else {
    obs <- annual[Variant=='Primary',.(Year,TemperatureF=MeanHighF,Element='TMAX')]
  }
  cv <- copy(qcurve_sensitivity[Variant=='Primary'&Model==model])
  cv[,`:=`(Percentile=factor(Tau,levels=TAUS,labels=names(qcolors)),Label=factor(Element,levels=ELEMENTS,labels=elabel))]
  obs[,Label:=factor(Element,levels=ELEMENTS,labels=elabel)]
  p <- ggplot()+geom_point(data=obs,aes(Year,TemperatureF),color='#555555',alpha=if(model=='Daily').045 else .65,
    size=if(model=='Daily').8 else 1.5)+geom_line(data=cv,aes(Year,Fitted,color=Percentile),linewidth=.95)+
    scale_color_manual(values=qcolors)+
    labs(title=paste('Quantile trends:',model_label[model]),subtitle='Tallahassee airport; June-August, 1962-2026',
      x='Year',y='Temperature (°F)',color='Conditional percentile',
      caption=if(model=='Daily')'Daily fits use 5,980 observations; uncertainty resamples whole summers, retaining 65 year clusters.' else
        'Fits use 65 summer means. The 95th percentile has about 3.25 upper-tail years; tail inference is exploratory.')+
    theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),legend.position='bottom')
  save_plot(if(model=='Daily')'summer_daily_quantile_trends.png' else 'summer_average_quantile_trends.png',p,10.5,6)
}
period_colors <- setNames(c('#17647b','#b25d3c'),PERIODS)
cp <- cal_curves[Variant=='Primary'&WindowDays %in% c(1L,31L)]
marks <- copy(cal_points[Variant=='Primary'&WindowDays==31L]);marks[,RefDate:=summer_dates[FirstPeakPosition]]
p <- ggplot()+geom_line(data=cp[WindowDays==1L],aes(RefDate,MeanF,color=Period,group=interaction(Period,Element)),alpha=.3,linewidth=.45)+
  geom_line(data=cp[WindowDays==31L],aes(RefDate,MeanF,color=Period,group=interaction(Period,Element)),linewidth=1.1)+
  geom_point(data=marks,aes(RefDate,PeakF,color=Period),size=2.5)+
  geom_text(data=marks,aes(RefDate,PeakF,label=format(RefDate,'%b %d'),color=Period),vjust=-1.2,size=3.3,show.legend=FALSE)+
  annotate('text',x=as.Date('2001-06-03'),y=c(79,100.5),label=c('Average daily low','Average daily high'),hjust=0,color='#444444',size=3.8)+
  scale_color_manual(values=period_colors)+scale_x_date(date_breaks='2 weeks',date_labels='%b %d')+
  scale_y_continuous(breaks=seq(60,105,5))+
  labs(title='When is the hottest part of the average Tallahassee summer?',subtitle='Two cohorts of 30 complete summers',
    x='Calendar date',y='Average temperature (°F)',color='Summers',
    caption='Thin lines: raw calendar-day means. Thick lines and dots: centered 31-day means and their maxima.\nBoth extrema share one Fahrenheit axis. Every primary calendar date has 30 observations; May/September supply window support.')+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),legend.position='bottom')
save_plot('hottest_calendar_dates.png',p,10.5,6.5)

main_mean <- mean_trends[Variant=='Primary'&Period=='PostMove1962'&Lag==4]
main_q <- quantile_trends[BlockLength==4L][order(Model,Element,Tau)]
cohorts <- cohort_means[Variant=='Primary']
main_dates <- primary_peaks[WindowDays %in% c(1L,31L)&BlockLength==1L]
source_mean <- mean_trends[Period=='PostMove1962'&Lag==4&Measure!='LowMinusHighF']
smooth_dates <- primary_peaks[WindowDays==31L&BlockLength==1L]
q_infl <- merge(q_influence_summary,qpoints[Variant=='Primary',.(Model,Element,Tau,Estimate)],by=c('Model','Element','Tau'))
report <- c('# Summer temperature trends and hottest calendar dates','',
  'The summer season is June 1-August 31. Primary trend fits cover **65 complete summers, 1962-2026**. Calendar-date and level comparisons use **1962-1991 versus 1997-2026**, 30 complete summers each, matching the user-selected winter cohorts.','',
  '## Mean daily high and low trends','',
  '| Summer measure | Summers | °F per decade [95% lag-four HAC interval] |',
  '|---|---:|---:|',
  sprintf('| %s | %d | %+.3f [%+.3f, %+.3f] |',main_mean$Measure,main_mean$N,
    main_mean$Estimate,main_mean$Lower,main_mean$Upper),'',
  'MeanLowF is the summer mean of daily Tmin; MeanHighF is the summer mean of daily Tmax. LowMinusHighF is their paired difference and directly tests a difference in mean warming rates. Daily extrema are not fixed nighttime/daytime clock blocks.','',
  '| Summer cohort | Summers | Average daily low | Average daily high | Midpoint average |',
  '|---|---:|---:|---:|---:|',
  sprintf('| %s | %d | %.2f°F | %.2f°F | %.2f°F |',cohorts$Period,cohorts$Summers,
    cohorts$MeanLowF,cohorts$MeanHighF,cohorts$MeanTemperatureF),'',
  '![Summer means](summer_mean_trends.png)','',
  'Annual summer means use all 92 days, with paired extrema and no missing-date scaling. OLS uncertainty reuses actual-calendar-year lag-four Bartlett/Newey-West covariance, n/(n−2) scaling and t(n−2) intervals. Saved tables include lags one/eight and 1997-forward fits. Identical seasonal day counts make the daily pooled OLS slope equal to the regression slope of annual summer means; that identity is verified.','',
  '## Two distinct quantile analyses','',
  'As requested, quantile trends are calculated only for daily high temperatures (Tmax). **Daily** models describe conditional percentiles of individual daily summer highs given year: the median and hotter-day portions of the JJA high-temperature distribution. Each primary fit includes all 5,980 days with an equal 92-date mix per summer. **SummerMean** models describe conditional quantiles of the 65 summer-average highs, directly analogous to quantile regression on annual rainfall totals. Those describe summers with unusually high average daily maxima. These are different estimands and are not interchangeable. Mean trends and calendar peaks still cover both highs and lows.','',
  '| Quantile model | Temperature measure | Percentile | Trend, °F per decade | Approximate pointwise 95% interval |',
  '|---|---|---:|---:|---:|',
  sprintf('| %s | %s | %.0fth | %+.3f | [%+.3f, %+.3f] |',main_q$Model,
    ifelse(main_q$Model=='Daily','Daily high','Summer-average high'),
    main_q$Tau*100,main_q$Estimate,main_q$Lower,main_q$Upper),'',
  '![Daily-temperature quantiles](summer_daily_quantile_trends.png)','',
  '![Quantiles of summer averages](summer_average_quantile_trends.png)','',
  'Each quantile model is intercept plus a coefficient on (year−2000)/10, in °F per decade, at tau=.50,.75,.90,.95. Daily fits group identical year/temperature cases using frequency weights, exactly reproducing the expanded daily check-loss objective; no daily case is discarded. Original objectives are independently checked with Frisch-Newton, and summer-mean objectives also against enumeration of two-point lines. No artificial jitter is added to integer Fahrenheit temperatures.','',
  'Quantile uncertainty uses 9,999 circular four-calendar-year pairs-block draws, with 4,999 draws each for block lengths one/eight. The same year counts apply to every day in a sampled summer, all high-temperature quantiles and both models. Original year covariates are retained. The inferential climate sample remains 65 year clusters, not 5,980 independent days. Bounds are percentile type-7 2.5/97.5 estimates and are approximate. The 95th quantile of 65 summer averages has about 3.25 upper-tail years; more resampling does not add observed hot summers.','',
  'Bonferroni percentile bounds for four high-temperature slopes within each model are saved, along with paired upper-minus-median intervals. Individual slope significance is not a test of differences. No low-temperature quantile trend is computed. Block-length and source/rounding sensitivities, quantile crossings, original/resample objective checks and nonunique-solution counts are saved. The Barrodale-Roberts solver chooses one optimum if integer ties/resampling cause nonuniqueness; matching objectives need not imply unique coefficients. No failed draw is silently discarded.','',
  if(all(q_median_contrasts[BlockLength==4L,Lower]<=0 & q_median_contrasts[BlockLength==4L,Upper]>=0))
    'Every primary upper-minus-median slope interval includes zero in both models: these results do not establish faster warming in the upper tail than at the median. Summer-average 95th-percentile estimates are particularly sensitive to the small number of hot summers.' else
    'Paired upper-minus-median slope intervals are saved separately; individual slope significance alone does not test faster upper-tail warming.','',
  '| Quantile model | Measure | Percentile | Main slope | Minimum leave-one-summer-out slope | Maximum leave-one-summer-out slope |',
  '|---|---|---:|---:|---:|---:|',
  sprintf('| %s | %s | %.0fth | %+.3f | %+.3f | %+.3f |',q_infl$Model,elabel[q_infl$Element],
    q_infl$Tau*100,q_infl$Estimate,q_infl$MinimumSlope,q_infl$MaximumSlope),'',
  '## Hottest calendar dates','',
  '| Temperature measure | Definition | 1962-1991 date | 1997-2026 date | Later-minus-earlier shift | Approximate 95% shift window | Earlier peak | Later peak |',
  '|---|---|---|---|---:|---:|---:|---:|',
  sprintf('| %s | %s | %s | %s | %+d days | [%+d, %+d] days | %.2f°F | %.2f°F |',elabel[main_dates$Element],
    ifelse(main_dates$WindowDays==1,'Raw calendar-day mean','31-day centered mean'),main_dates$DatesEarly,
    main_dates$DatesLater,main_dates$ShiftDays,main_dates$LowerShift,main_dates$UpperShift,main_dates$PeakFEarly,main_dates$PeakFLater),'',
  '![Hottest calendar dates](hottest_calendar_dates.png)','',
  if(all(smooth_dates$LowerShift<=0&smooth_dates$UpperShift>=0))
    'The smoothed date-shift windows include no change for both extrema; the point dates do not establish a shift in the timing of the broad summer crest.' else
    'At least one smoothed date-shift window excludes zero under the specified definition; source and window-width sensitivities remain important.','',
  'Raw means average each calendar date across the same 30 summers per cohort. The centered 31-day seasonal curve reduces day-to-day weather noise; 15/45-day curves are fixed sensitivities. May 1-September 30 supplies complete window support. Exact ties within 1e-10°F are all listed; the earliest tied date defines numerical shifts. These are maxima of average daily extrema, rather than average dates of each summer’s hottest individual event.','',
  '| Source/window sensitivity | Temperature measure | Earlier date | Later date | Shift |',
  '|---|---|---|---|---:|',
  {s <- cal_shifts[(Variant=='ProviderExact'&WindowDays==31L) |
      (Variant=='Primary'&WindowDays %in% c(15L,45L))];
    sprintf('| %s, %d-day mean | %s | %s | %s | %+d days |',s$Variant,s$WindowDays,
      elabel[s$Element],s$DatesEarly,s$DatesLater,s$ShiftDays)},'',
  'Excluding the entire 2005 and 2025 summers changes the recent 31-day high-temperature maximum from July 16 to August 10; it remains August 4 for lows. The low-temperature shift also changes sign with smoothing width. These sensitivities reinforce the uncertainty in assigning an exact peak date to a broad summer crest. The strict-provider recent cohort has 28 summers; it is a sensitivity check rather than the primary 30-year comparison.','',
  'Date uncertainty resamples whole summers independently within cohorts, jointly for both extrema/all dates: 9,999 independent-summer draws and 4,999 circular three-summer-block draws. Each draw recomputes the calendar means and peaks, then directly subtracts earlier peak position from later position. Type-1 empirical 95% windows are approximate sampling-variability summaries for a broad crest, not exact day-level confidence guarantees.','',
  '## Summer 2026 and source audit','',
  'The earlier statement that the preserved file lacked summer 2026 was incorrect: the October 22 continuity release contains data through October 18, 2026 and therefore the full summer. The separately downloaded December 15 NOAA daily snapshot confirms all 184 June-August 2026 temperature fields (92 days × two extrema) are present and pass provider QC. The overlapping May-September native values and flags are unchanged between snapshots. No full-year completion assumption is used for summer.','',
  'Five inherited summer values are documented: daily high/low on July 8, 2005 (96/71°F), daily high/low on August 18, 2025 (94/75°F), and daily low August 28, 2025 (66°F). The 2025 values are from the preserved NOAA LCD daily summary; the 2005 repairs are inherited from the original temperature study. No new repair is made here.','',
  'Strict provider-QC analyses drop the entire 2005 and 2025 summers, leaving 63 summers overall and 28 recent-cohort summers. PrimaryMatchedQC uses primary values on the same years, separating sample selection from source/rounding effects. ProviderRounded and ProviderExact use provider QC-passing values. Every retained summer has all 92 paired days; calendar comparisons additionally require complete May-September padding.','',
  '| Source | Measure | Summers | Post-move mean trend, °F/decade [95% HAC interval] |',
  '|---|---|---:|---:|',
  sprintf('| %s | %s | %d | %+.3f [%+.3f, %+.3f] |',source_mean$Variant,source_mean$Measure,source_mean$N,
    source_mean$Estimate,source_mean$Lower,source_mean$Upper),'',
  '## Interpretation and reproduction','',
  'All analyzed summers follow the March 1961 airport relocation. Later instrument, exposure, reporting and source changes, including the 1996 ASOS transition, remain limitations. Good coverage and summer quantile regression do not homogenize a station record or establish changes across every Tallahassee neighborhood. Daytime highs, nighttime minima, hot-summer averages and seasonal-crest dates measure different aspects of warming. No causal attribution is inferred.','',
  'Run `Rscript summer-temperature/run_analysis.R`. The design is summer-temperature/DESIGN.md with the explicit high-only user clarification in summer-temperature/HIGH_ONLY_SCOPE.md. Source hashes, native revision/2026 coverage checks, mean-slope identities, weighted/expanded quantile objectives, independent optimizers, shared year resampling, seeds, common-date counts and independent smoother calculations are verified. All new data, bootstrap draws, plots and reports stay in Git-ignored local-data/summer-temperature/summer-1962-2026-high-quantiles-v1/.','',
  '- [Summer means and coverage](summer_mean_temperatures.csv)',
  '- [Mean trends](summer_mean_trends.csv)',
  '- [Main quantile estimates, both distributions](main_summer_quantile_trends.csv)',
  '- [All block-length quantile intervals](summer_quantile_trends.csv)',
  '- [Daily percentiles within each summer](within_summer_daily_percentiles_by_year.csv)',
  '- [Upper-minus-median high-temperature quantile comparisons](upper_minus_median_quantile_contrasts.csv)',
  '- [Hottest-calendar-date comparisons](hottest_calendar_date_comparison.csv)',
  '- [All source/window peak dates](hottest_calendar_dates_all_definitions_sources.csv)',
  '- [Native revision audit](native_temperature_revisions.csv)',
  '- [Data audit summary](data_audit_summary.json)',
  '- [Inherited repairs](inherited_summer_repairs.csv)',
  '- [Input hashes](input_manifest.csv), [analysis manifest](analysis_manifest.json) and [verification](verification.json)')
writeLines(report,file.path(out,'REPORT.md'))
