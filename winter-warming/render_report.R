# Render numerical results from the frozen winter analysis.
library(ggplot2)
primary <- subset(winter,Source=='Primary'&Season=='DJF'&Eligible)
labels <- c(MeanTemp='Winter average: midpoint of daily extrema',
  MeanTMIN='Nighttime proxy: average daily minimum',MeanTMAX='Daytime proxy: average daily maximum',
  FreezingDays='Freezing days: daily minimum <=32 F',ColdHighs='Cold highs: daily maximum <50 F')
long <- do.call(rbind,lapply(names(labels),function(m)data.frame(
  EndingYear=primary$EndingYear,Winter=primary$Winter,Measure=m,Value=primary[[m]])))
long$Measure <- factor(long$Measure,levels=names(labels))
draw <- subset(curves,Season=='DJF'&Source=='Primary'&Period %in% c('Full','PostMove'))
draw$Measure <- factor(draw$Measure,levels=names(labels))
draw$Period <- factor(draw$Period,levels=c('Full','PostMove'),labels=c('Full station record','After March 1961 airport move'))
base <- theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),legend.position='bottom')
plot_measures <- function(ms,ylabel,title,filename) {
  a <- long[long$Measure %in% ms,]; b <- draw[draw$Measure %in% ms,]
  p <- ggplot(a,aes(EndingYear,Value))+
    geom_line(color='#8b969e',linewidth=.35)+geom_point(color='#707f89',size=.9)+
    geom_ribbon(data=b,aes(y=NULL,ymin=Lower,ymax=Upper,fill=Period,group=Period),alpha=.12)+
    geom_line(data=b,aes(y=Mean,color=Period),linewidth=.8)+
    geom_vline(xintercept=c(1946.44,1961.24),linetype='dashed',color='#666666',linewidth=.35)+
    geom_vline(xintercept=1996.25,linetype='dotted',color='#888888',linewidth=.35)+
    facet_wrap(~Measure,ncol=1,scales='free_y',labeller=as_labeller(labels))+
    scale_color_manual(values=c('#916d50','#176178'))+scale_fill_manual(values=c('#916d50','#176178'))+
    scale_x_continuous(breaks=c(1941,1962,1980,2000,2026))+
    labs(title=title,subtitle='December-February; winters labeled by January-February ending year',
      x='Winter ending year (2026 = winter 2025-26)',y=ylabel,color=NULL,fill=NULL,
      caption=paste('Bands: 95% dependence-robust intervals for fitted means; not prediction intervals.',
        'Dashed: 1946/1961 relocations; dotted: April 1996 ASOS metadata transition.',
        if(any(ms %in% c('FreezingDays','ColdHighs')))
          'Observed counts use actual 90/91 days; fitted counts standardized to 90 days.' else
          'Station history limits interpretation across the entire record.',sep='\n'))+base
  height <- if(length(ms)==3)9 else 7
  ggsave(file.path(out,paste0(filename,'.png')),p,width=10,height=height,dpi=180,bg='white',
    device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
  ggsave(file.path(out,paste0(filename,'.pdf')),p,width=10,height=height,device=grDevices::pdf)
}
plot_measures(c('MeanTemp','MeanTMIN','MeanTMAX'),'Winter temperature (F)',
  'Are Tallahassee airport winters getting warmer?','winter_temperatures')
plot_measures(c('FreezingDays','ColdHighs'),'Days per winter',
  'Tallahassee airport winter cold events','winter_cold_events')
coverage_plot <- winter
coverage_plot$Fraction <- coverage_plot$PairedValid/coverage_plot$ExpectedDays
coverage_plot <- subset(coverage_plot,Source %in% c('Primary','ProviderRounded'))
coverage_plot$Source <- factor(coverage_plot$Source,levels=c('Primary','ProviderRounded'),
  labels=c('Continuity series','Provider QC only'))
p <- ggplot(coverage_plot,aes(EndingYear,Source,fill=Fraction))+
  geom_tile(width=.95,height=.8)+
  geom_point(data=subset(coverage_plot,!Eligible),shape=4,size=1.8,color='black')+
  facet_wrap(~Season,ncol=1)+
  scale_fill_viridis_c(limits=c(0,1),name='Daily coverage')+
  labs(title='Winter coverage before trend estimation',
    subtitle='Each analyzed winter requires every day of BOTH daily temperature extrema',
    x='Winter ending year',y=NULL,caption='Crosses mark excluded winters, including near-complete ones. Coverage counts dates with both extrema.')+base
ggsave(file.path(out,'winter_coverage.png'),p,width=10,height=4.5,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))

main <- subset(trends,Season=='DJF'&Source=='Primary'&Period=='PostMove'&Lag==4)
table <- function(z) {
  c('| Measure | Winters | Trend per decade | 95% interval | p | Holm p |',
    '|---|---:|---:|---:|---:|---:|',
    vapply(seq_len(nrow(z)),function(i) {
      r <- z[i,]
      sprintf('| %s | %d | %+.3f %s | %+.3f to %+.3f | %.4g | %s |',
        r$Measure,r$N,r$Estimate,r$Units,r$Lower,r$Upper,r$P,
        if(is.na(r$HolmP))'not adjusted' else sprintf('%.4g',r$HolmP))
    },character(1)))
}
get_result <- function(measure='MeanTemp',period='PostMove',source='Primary',season='DJF',lag=4L) {
  ans <- subset(trends,Measure==measure&Period==period&Source==source&Season==season&Lag==lag)
  stopifnot(nrow(ans)==1);ans
}
mean_result <- get_result(); contrast <- get_result('NightMinusDay')
full_result <- get_result(period='Full');recent_result <- get_result(period='Recent')
qc_result <- get_result(source='ProviderRounded');exact_result <- get_result(source='ProviderExact')
broader_result <- get_result(season='NovMar')
pm <- subset(means,Season=='DJF'&Source=='Primary')
latest <- subset(primary,EndingYear==2026)
coverage_table <- do.call(rbind,lapply(c('DJF','NovMar'),function(season)
  do.call(rbind,lapply(c('Primary','ProviderRounded'),function(src) {
    a <- subset(winter,Season==season&Source==src)
    data.frame(Season=season,Source=src,Candidates=nrow(a),Full=sum(a$Eligible),
      PostMove=sum(a$Eligible&a$EndingYear>=1962),Recent=sum(a$Eligible&a$EndingYear>=1997))
  }))))
write.csv(coverage_table,file.path(out,'coverage_summary.csv'),row.names=FALSE)
season_full_qc <- get_result(period='Full',source='ProviderRounded',season='NovMar')
support <- subset(main,Measure %in% c('MeanTMIN','MeanTMAX','FreezingDays','ColdHighs'))
report <- c('# Are winters in Tallahassee getting warmer?','',
  'Frozen source release: October 22, 2026. Daily observations end October 18, 2026; the last complete winter is 2025-26. No new provider observations were downloaded.','',
  sprintf('**Yes, in the airport record since the 1961 relocation.** Across %d complete December-February winters, from 1961-62 through 2025-26, winter-average temperature rises by **%.2f°F per decade** (95%% dependence-robust interval **%.2f to %.2f°F**). Both daily minima and maxima warm, and both cold-event measures decline. The answer is period-specific: the full station history gives a much smaller, inconclusive average-temperature trend.',mean_result$N,mean_result$Estimate,mean_result$Lower,mean_result$Upper),'',
  '## Primary results: winters 1961-62 through 2025-26','',table(main),'',
  'MeanTemp is the primary outcome, defined as the winter average of daily (TMAX + TMIN)/2. MeanTMIN and MeanTMAX are the average daily minima and maxima. They are proxies for nighttime and daytime conditions, not separately measured night/day intervals. The midpoint is not an hourly measured 24-hour mean. No winter average is rounded to a whole degree.','',
  'FreezingDays counts daily minima <=32°F. ColdHighs counts daily maxima strictly <50°F; exactly 50°F is excluded. Negative count trends mean fewer such days in the expected winter count. Counts use NB2 regression with an exposure offset for the actual 90/91-day season; fitted counts are standardized to 90 days. These percentage changes concern event frequency, not temperature.','',
  sprintf('The minimum-temperature trend is larger in point estimate, but the paired night-minus-day slope difference is only %.2f°F per decade (95%% interval %.2f to %.2f). Its interval includes zero, so these results do **not** establish that nights warmed faster than days. The four supporting outcomes remain supported after the planned Holm correction across those outcomes plus the slope contrast; the largest adjusted p-value among those four is %.4g.',contrast$Estimate,contrast$Lower,contrast$Upper,max(support$HolmP)),'',
  '![Winter temperature trends](winter_temperatures.png)','',
  '![Winter cold-event trends](winter_cold_events.png)','',
  '## Magnitude in observed 30-winter blocks','',
  '| Winters | Eligible winters | Mean temperature °F | Mean minimum °F | Mean maximum °F | Freezing days/winter | Cold highs/winter |',
  '|---|---:|---:|---:|---:|---:|---:|',
  vapply(seq_len(nrow(pm)),function(i) {
    r <- pm[i,]
    sprintf('| %s | %d | %.2f | %.2f | %.2f | %.2f | %.2f |',
      if(r$Period=='1962-1991')'1961-62 through 1990-91' else '1996-97 through 2025-26',
      r$EligibleWinters,r$MeanTemp,r$MeanTMIN,r$MeanTMAX,r$FreezingDays,r$ColdHighs)
  },character(1)),'',
  sprintf('The later block averages **%.2f°F warmer**, with %.2f fewer freezing days and %.2f fewer cold-high days per winter. These are descriptive, nonoverlapping blocks chosen in the plan; their differences are not independent significance tests or official climate normals.',
    diff(pm$MeanTemp),-diff(pm$FreezingDays),-diff(pm$ColdHighs)),'',
  sprintf('Winter 2025-26 averaged %.2f°F (minimum %.2f°F; maximum %.2f°F), with %d freezing days and %d cold highs. It is cooler than the recent 30-winter mean, illustrating substantial variation around the long-term warming trend. One winter does not determine the trend.',latest$MeanTemp,latest$MeanTMIN,latest$MeanTMAX,latest$FreezingDays,latest$ColdHighs),'',
  '## Coverage, flags and source conventions','',
  '| Season | Source | Candidate winters | Full record eligible | Post-move eligible | Recent eligible |',
  '|---|---|---:|---:|---:|---:|',
  sprintf('| %s | %s | %d | %d | %d | %d |',coverage_table$Season,coverage_table$Source,
    coverage_table$Candidates,coverage_table$Full,coverage_table$PostMove,coverage_table$Recent),'',
  'Every primary DJF winter from 1940-41 through 2025-26 has both extrema on all expected dates: 86 winters, including 65 after the 1961 move. All five measures use the same winters. DJF seasons have 90/91 days; November-March has 151/152 days. Zero-event winters remain. Missing days are neither filled nor classified as non-events. The daily mean uses equal weight per day, not per month.','',
  'The continuity series is inherited from the heat analysis: the original archive through 2018 and quality-passing GHCN values thereafter, at whole-F precision. It retains historical observations that have quality flags in the frozen GHCN release; it must not be described as uniformly provider-QC-only. The documented historical repairs and August 2025 supplements all fall outside both winter definitions (verified in inherited_repairs_season_audit.csv).','',
  'The strict provider-QC DJF sensitivity excludes winters 1947-48, 1948-49 and 1962-63. The first two have extensive D flags; 1947-48 also has I flags. In winter 1962-63, the frozen GHCN file flags the January 20 minimum (52°F) and January 21 maximum (50°F) with I flags. These two temperatures are not cold events at the requested cutoffs, but they matter to winter-mean completeness. Entire affected winters are excluded in this strict sensitivity, without selecting exclusions to improve trends. All raw flags and inherited values remain in the audit.','',
  'November-March additionally loses 1941-42 in the continuity series because March 1942 is missing; it remains eligible for DJF. Provider-QC November-March excludes seven winters in total: 1941-42, 1942-43, 1946-47, 1947-48, 1948-49, 1950-51 and 1962-63. Dates and element-specific reasons are in winter_summary_coverage.csv. These are omissions from analysis, not claims that no weather occurred.','',
  '![Winter observation coverage](winter_coverage.png)','',
  'On overlapping quality-passing dates, rounded provider values agree with the inherited continuity series; source_discrepancies.csv has no rows. Matched-winter comparisons therefore isolate the loss of winters from changed values. Direct unrounded Celsius conversion is also analyzed; exact 0°C and 10°C thresholds give the same cold-event classifications on eligible QC winters.','',
  '## Robustness checks','',
  '| Winter-average check | Winters | °F per decade | 95% interval |','|---|---:|---:|---:|',
  sprintf('| DJF, continuity, post-move | %d | %.3f | %.3f to %.3f |',mean_result$N,mean_result$Estimate,mean_result$Lower,mean_result$Upper),
  sprintf('| DJF, provider-QC, post-move | %d | %.3f | %.3f to %.3f |',qc_result$N,qc_result$Estimate,qc_result$Lower,qc_result$Upper),
  sprintf('| DJF, provider-QC unrounded, post-move | %d | %.3f | %.3f to %.3f |',exact_result$N,exact_result$Estimate,exact_result$Lower,exact_result$Upper),
  sprintf('| November-March, continuity, post-move | %d | %.3f | %.3f to %.3f |',broader_result$N,broader_result$Estimate,broader_result$Lower,broader_result$Upper),
  sprintf('| DJF, continuity, recent 1996-97 onward | %d | %.3f | %.3f to %.3f |',recent_result$N,recent_result$Estimate,recent_result$Lower,recent_result$Upper),'',
  'Both temperature components and both cold-event trends retain their directions with intervals excluding zero in the post-move provider-QC and November-March checks. Temperature intervals using one or eight winter-year covariance lags also retain positive lower bounds; both event-count intervals remain negative. The main conclusion is therefore not dependent on the chosen lag-four covariance, the flagged winter, whole-F conversion or the narrow DJF season.','',
  'The recent-era point estimate is larger but has wider uncertainty; no acceleration model or formal slope-break test was planned or fitted. A larger recent slope alone does not establish acceleration. Recent DJF cold-high counts have an interval including zero. Sensitivities are not independent confirmations, and pointwise intervals are not simultaneous intervals.','',
  '## Full history and station interpretation','',table(subset(trends,Season=='DJF'&Source=='Primary'&Period=='Full'&Lag==4)),'',
  sprintf('Across winters 1940-41 through 2025-26, the continuity DJF midpoint trend is %.2f°F per decade (%.2f to %.2f), which is inconclusive. The older warm winters, the subsequent colder middle decades, and documented station changes make a single straight trend a poor summary of the entire pattern. Excluding provider-flagged winters increases the full-record DJF estimate to %.2f°F per decade, but its interval still includes zero.',full_result$Estimate,full_result$Lower,full_result$Upper,get_result(period='Full',source='ProviderRounded')$Estimate),'',
  sprintf('The broader full-record November-March mean is source/coverage-sensitive: the provider-QC estimate is %.2f°F per decade (%.2f to %.2f), with its lower bound just above zero, whereas the continuity version is inconclusive. Excluding the season straddling the 1961 move changes that broader-season result little. The full-record evidence should not be characterized as robust evidence of no change.',season_full_qc$Estimate,season_full_qc$Lower,season_full_qc$Upper),'',
  'HOMR documents relocations on March 1, 1940 (3.5 mi W), June 10, 1946 (3700 ft SE), and March 29, 1961 (3 mi SSW). The station name changes from Dale Mabry Field to Municipal Airport in March 1961. DJF 1960-61 precedes that move; November-March 1960-61 straddles it. The primary period begins with the first full winter after the move, 1961-62. No start date was optimized for trend strength.','',
  'The April 1996 platform history begins ASOS reporting and motivates the 1996-97 recent-era sensitivity. Returned daily TEMP entries list HYGR equipment and observation time 2400 from May 1988 onward; earlier entries list MXMN with unknown observation time. The returned TEMP list has an apparent metadata gap from February 1965 to May 1988, which is not a missing-observation gap. No homogenizing correction is inferred from this incomplete history. The November 2021 position change is explicitly documented as a bulk update to ASOS sensor coordinates, rather than independently established physical relocation.','',
  'The post-move series still spans equipment, exposure and reporting changes. The analysis does not separate every site effect from regional climate change. Conclusions concern airport-based indicators of Tallahassee climate, not uniform warming in all neighborhoods. Regional corroboration was conditional in the plan and was not added because the claim here is explicitly airport-based. No greenhouse-gas attribution, citywide soil or water inference, or future-winter prediction is made.','',
  '## Methods, verification and reproduction','',
  'Temperature fits are ordinary least squares against winter ending year, centered at 2000 and scaled to decades. The primary interval uses a calendar-aware four-lag Bartlett/Newey-West score sandwich, finite-sample n/(n-2), and t(n-2) reference. Minimum-minus-maximum is fitted as a paired series, retaining covariance between extrema. The midpoint slope is checked to equal the mean of the two component slopes.','',
  'Count fits use NB2, variance = mean + mean²/theta, and offset log(season days / standard days). Standard days are 90 for DJF and 151 for November-March. The joint coefficient/log-dispersion information and calendar-aware score sandwich use n/(n-3) and normal slope intervals. All count models fitted here retain finite NB2 dispersion; no Poisson fallback was needed. Count means in the plots are exposure-standardized; period means in the tables are actual observed season counts.','',
  'Lags follow actual winter ending years; omitted winters do not shorten time gaps. Model-based intervals, robust lag-one and lag-eight intervals, residual lag-one correlations, dispersion, optimization gradients and independent coefficient checks are saved. The primary p-value is unadjusted; Holm correction is applied to the five predesignated supporting tests in the primary DJF period. No p-value is interpreted as the probability that a hypothesis is true.','',
  'Checks verify frozen hashes; duplicate dates; Celsius conversion and flags; TMIN<=TMAX; review bounds of -50°F to 130°F (no review cases); complete seasonal calendars and leap days; December assignment; exact threshold inclusivity; direct daily aggregation of example winters; midpoint identities; actual-year HAC calculations against explicit lag-pair sums; and NB likelihood/coefficients against independent MASS fits. calendar_year_reconciliation.csv separates each calendar-year cold count into January-February, December of the following winter, and dates outside DJF. This explains why the earlier annual counts and trends differ from winter results.','',
  'The statistical design follows [WINTER_WARMING_PLAN.md](../../docs/WINTER_WARMING_PLAN.md). No primary design deviation was required. Run `Rscript winter-warming/run_analysis.R` from the repository root; requires R, MASS, ggplot2 and jsonlite. The input manifest checks the original design and referenced saved sources. Existing heat, annual cold and drought analyses remain unchanged. No provider refresh or scheduled job is created.','',
  '- [Winter measures and coverage](winter_summary_coverage.csv)',
  '- [All trends and sensitivities](trend_estimates.csv)',
  '- [Period averages](period_means.csv)',
  '- [Daily source/flag audit](daily_source_flag_audit.csv)',
  '- [Calendar-year reconciliation](calendar_year_reconciliation.csv)',
  '- [Temperature history](temperature_history.csv) and [relocations](station_relocations.csv)',
  '- [Model diagnostics](model_diagnostics.csv)',
  '- [Temperature figure PDF](winter_temperatures.pdf) and [cold-event figure PDF](winter_cold_events.pdf)','',
  'Provider URLs and retrieval dates are retained in the original source manifest: [NOAA GHCN-Daily station file](https://www.ncei.noaa.gov/pub/data/ghcn/daily/all/USW00093805.dly), [GHCN format/QC documentation](https://www.ncei.noaa.gov/pub/data/ghcn/daily/readme.txt), and [NOAA HOMR](https://www.ncei.noaa.gov/access/homr/). The analysis reads the frozen local versions, not current live data.')
writeLines(report,file.path(out,'REPORT.md'))
