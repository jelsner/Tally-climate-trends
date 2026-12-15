# Executed by winter_means.R after all estimates and checks are saved.
library(ggplot2)
measure_labels <- c(MeanHourlyF='All 24 hours',NightBlockF='Night: 18:00-05:00 EST',
  DayBlockF='Day: 06:00-17:00 EST',NightMinusDayF='Night minus day',
  AvailableHourMeanF='Unbalanced available-hour mean')
primary_w <- winters[Variant=='primary'&Rule=='primary99'&Season=='DJF']
obs <- melt(primary_w[Eligible==TRUE],id.vars=c('EndingYear','Winter'),
  measure.vars=c('MeanHourlyF','NightBlockF','DayBlockF'),variable.name='Measure',value.name='TemperatureF')
obs[,Segment:=cumsum(c(TRUE,diff(EndingYear)!=1)),by=Measure]
pr <- predictions[Variant=='primary'&Rule=='primary99'&Season=='DJF'&Comparison=='OwnEligible'&Measure %in% unique(obs$Measure)]
obs[,Label:=factor(Measure,levels=names(measure_labels),labels=measure_labels)]
pr[,Label:=factor(Measure,levels=names(measure_labels),labels=measure_labels)]
p <- ggplot()+geom_ribbon(data=pr,aes(EndingYear,ymin=Lower,ymax=Upper),fill='#b9d7e4',alpha=.6)+
  geom_line(data=pr,aes(EndingYear,Mean),color='#135c78',linewidth=.8)+
  geom_line(data=obs,aes(EndingYear,TemperatureF,group=interaction(Measure,Segment)),color='#5a5a5a',linewidth=.4)+
  geom_point(data=obs,aes(EndingYear,TemperatureF),color='#333333',size=1.4)+
  facet_wrap(~Label,ncol=1,scales='free_y')+
  labs(title='Tallahassee airport winter temperatures from hourly observations',
    subtitle='December-February; fixed EST; winters passing the prespecified 99% completeness rule',
    x='Winter ending year',y='Seasonal mean (°F)',
    caption='Points: clock-balanced means. Line and shading: linear fit and pointwise 95% confidence interval (HAC lag 4).\nMissing winters are not joined. Night/day are fixed 12-hour blocks, not daily minima/maxima.')+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank())
ggsave(file.path(out,'winter_hourly_means.png'),p,width=10,height=8.5,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))

cov <- winters[Variant=='primary'&Rule=='primary99']
cov[,Status:=factor(ifelse(Eligible,'Included','Excluded'),levels=c('Included','Excluded'))]
p <- ggplot(cov,aes(EndingYear,100*Coverage,color=Status,shape=Status))+
  geom_hline(yintercept=99,linetype='dashed',color='#777777')+geom_point(size=2)+
  facet_wrap(~Season,ncol=1)+scale_color_manual(values=c(Included='#135c78',Excluded='#b14634'))+
  scale_shape_manual(values=c(Included=16,Excluded=4))+
  labs(title='Winter coverage and eligibility',x='Winter ending year',y='Selected / expected hours (%)',
    caption='99% overall coverage is necessary; each month, each month-hour cell and maximum gap must also pass.')+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),legend.position='bottom',legend.title=element_blank())
ggsave(file.path(out,'winter_eligibility.png'),p,width=10,height=6,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))

md <- rbindlist(matched[grepl('_daily$',names(matched))])
p <- ggplot(md,aes(EndingYear,HourlyMinusDailyF))+geom_hline(yintercept=0,color='#999999')+
  geom_point(color='#135c78',size=1.8)+facet_wrap(~Season,ncol=1)+
  labs(title='Hourly winter mean versus the daily-extrema midpoint',x='Winter ending year',
    y='Hourly minus daily midpoint (°F)',caption='Identical eligible winters within each panel. These are different temperature measures.')+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank())
ggsave(file.path(out,'hourly_daily_midpoint_difference.png'),p,width=10,height=6,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))

num <- function(x)formatC(x,format='f',digits=2)
interval <- function(x) sprintf('%+.3f [%+.3f, %+.3f]',x$Estimate,x$Lower,x$Upper)
tmain <- trends[Variant=='primary'&Rule=='primary99'&Season=='DJF'&Comparison=='OwnEligible'&Lag==4]
base <- tmain[Measure=='MeanHourlyF']
exc <- primary_w[Eligible==FALSE]
sens <- trends[Variant=='primary'&Comparison=='OwnEligible'&Lag==4&Measure=='MeanHourlyF']
alternatives <- trends[Variant %in% c('primary','all_reports','tight_10','daily_midpoint')&
  Season=='DJF'&Lag==4&Measure=='MeanHourlyF'&Comparison!='OwnEligible']
last <- tail(primary_w[Eligible==TRUE],10)
blocks <- period_means[Rule=='primary99']
paired <- rbindlist(matched[!grepl('_daily$',names(matched))])
paired_summary <- paired[,.(N=.N,MeanDifferenceF=mean(DifferenceF),MaxAbsoluteDifferenceF=max(abs(DifferenceF))),by=.(Season,Alternative)]
fwrite(paired_summary,file.path(out,'matched_variant_difference_summary.csv'))
diffsummary <- md[,.(N=.N,MeanDifferenceF=mean(HourlyMinusDailyF),
  MinDifferenceF=min(HourlyMinusDailyF),MaxDifferenceF=max(HourlyMinusDailyF)),by=Season]
fwrite(diffsummary,file.path(out,'hourly_daily_difference_summary.csv'))
lagrows <- trends[Variant=='primary'&Rule=='primary99'&Season=='DJF'&Measure=='MeanHourlyF'&Comparison=='OwnEligible']
report <- c('# Winter means from selected hourly airport temperatures','',
  sprintf('The primary December-February analysis includes **%d of 65 winters**, ending %d-%d. Its fitted change is **%+.3f°F per decade (95%% confidence interval %+.3f to %+.3f)**. This is a descriptive trend in this airport record, with station and observing-system limitations below.',
    base$N,base$FirstYear,base$LastYear,base$Estimate,base$Lower,base$Upper),'',
  sprintf('The fitted mean rises from %.2f°F in the winter ending %d to %.2f°F in the winter ending %d. These are regression endpoints, not the individual observed winter means.',
    base$FittedFirst,base$FirstYear,base$FittedLast,base$LastYear),'',
  '## Prespecified completeness and weighting','',
  'Rules were saved in hourly-coverage/WINTER_MEANS_DESIGN.md before inspecting winter means. Each winter must pass every condition. Percentages use exact integer counts, not rounded coverage.','',
  '| Rule | Winter hours | Every month | Every month × hour cell | Maximum consecutive missing hours |',
  '|---|---:|---:|---:|---:|',
  sprintf('| %s | ≥%d%% | ≥%d%% | ≥%d%% | %d |',WINTER_RULES$Rule,WINTER_RULES$WinterPct,
    WINTER_RULES$MonthPct,WINTER_RULES$MonthHourPct,WINTER_RULES$MaxGap),'',
  'The main season is December-February (DJF); November-March is a broader-season sensitivity. Candidate winters end in 1962 through 2026. The winter ending 2027 is unfinished and excluded. Expected hours include every calendar day, including February 29. All hours use fixed EST (UTC-5); actual observations can lie within 15 minutes of their assigned clock hour.','',
  'For each month and nominal clock hour, average the available selected temperatures. Give all 24 clock hours equal weight within each month, and weight months by calendar days. This prevents unequal hour or month counts from changing their intended seasonal weights. It does not fill individual missing observations or establish that missingness is harmless: observed days must represent missing days within the same month/hour cell. A sensitivity uses the ordinary mean over all available hours.','',
  'Night is 18:00-05:00 and day is 06:00-17:00 fixed EST, each 12 hours. Their average equals the all-hour mean. These blocks are not daily Tmin/Tmax or seasonally changing daylight periods.','',
  '| Selection | Rule | Season | Eligible / 65 | First eligible ending year | Last eligible ending year |',
  '|---|---|---|---:|---:|---:|',
  sprintf('| %s | %s | %s | %d | %d | %d |',coverage_summary$Variant,coverage_summary$Rule,
    coverage_summary$Season,coverage_summary$EligibleWinters,coverage_summary$FirstEligible,coverage_summary$LastEligible),'',
  '![Coverage and eligibility](winter_eligibility.png)','',
  'Primary DJF exclusions (a winter can fail more than one test):','',
  '| Winter | Overall coverage | Minimum month | Minimum month-hour cell | Longest gap (hours) | Failed conditions |',
  '|---|---:|---:|---:|---:|---|',
  sprintf('| %s | %.3f%% | %.3f%% | %.3f%% | %d | %s |',exc$Winter,100*exc$Coverage,
    100*exc$MinimumMonthCoverage,100*exc$MinimumMonthHourCoverage,exc$MaximumMissingRun,exc$ExclusionReasons),'',
  'The latest completed winter, 2025-26, has 99.44% overall coverage but only 25/31 observations (80.65%) in the January 16:00 EST cell. It therefore fails the primary month-hour safeguard. It passes the relaxed rule, under which its all-hour mean is 53.34°F; that value is not included in the primary fit. The unfinished winter 2026-27 is outside every candidate set.','',
  '## Means through time','',
  '![Hourly winter means](winter_hourly_means.png)','',
  'Latest ten eligible primary DJF winters (°F):','',
  '| Winter | All-hour mean | Night block | Day block | Coverage |',
  '|---|---:|---:|---:|---:|',
  sprintf('| %s | %.2f | %.2f | %.2f | %.3f%% |',last$Winter,last$MeanHourlyF,last$NightBlockF,last$DayBlockF,100*last$Coverage),'',
  'Eligible-winter averages within the first and latest 30-year calendar blocks (not official climate normals). Counts differ when a winter fails completeness; these are descriptive means, not paired estimates or confidence intervals.','',
  '| Season | Ending-year block | Eligible winters / 30 | All-hour mean | Night block | Day block |',
  '|---|---|---:|---:|---:|---:|',
  sprintf('| %s | %s | %d | %.2f | %.2f | %.2f |',blocks$Season,blocks$Period,blocks$EligibleWinters,
    blocks$MeanHourlyF,blocks$NightBlockF,blocks$DayBlockF),'',
  '## Descriptive trends and sensitivity','',
  'Fits use winter ending year, ordinary least squares, and a Bartlett/Newey-West covariance with four actual calendar-year lags, finite-sample n/(n−2) scaling and t(n−2) intervals. Missing winters are not compressed into adjacent years. Intervals are pointwise; supporting tests have no multiple-comparison correction. A linear fit describes the record, not a physical attribution or a claim that change is uniform.','',
  '| Primary DJF measure | Winters | °F per decade [95% CI] |',
  '|---|---:|---:|',
  vapply(seq_len(nrow(tmain)),function(i)sprintf('| %s | %d | %s |',measure_labels[tmain$Measure[i]],tmain$N[i],interval(tmain[i])),character(1)),'',
  'The night-minus-day trend is a direct paired contrast; separate significance tests for night and day do not test their difference.','',
  '| Completeness | Season | Eligible winters | All-hour trend °F/decade [95% CI] |',
  '|---|---|---:|---:|',
  vapply(seq_len(nrow(sens)),function(i)sprintf('| %s | %s | %d | %s |',sens$Rule[i],sens$Season[i],sens$N[i],interval(sens[i])),character(1)),'',
  'Changing completeness changes the sample of winters. For two rules applied to exactly the same winters, the primary hourly means are identical; the own-sample trend difference comes entirely from which winters are retained. Trend tables also contain these shared-winter fits.','',
  '| DJF comparison | Selection / measure | Rule | Winters | °F per decade [95% CI] |',
  '|---|---|---|---:|---:|',
  vapply(seq_len(nrow(alternatives)),function(i)sprintf('| %s | %s | %s | %d | %s |',alternatives$Comparison[i],
    alternatives$Variant[i],alternatives$Rule[i],alternatives$N[i],interval(alternatives[i])),character(1)),'',
  '| Selection alternative on shared winters | Season | Winters | Mean alternative minus primary (°F) | Maximum absolute seasonal difference (°F) |',
  '|---|---|---:|---:|---:|',
  sprintf('| %s | %s | %d | %.5f | %.5f |',paired_summary$Alternative,paired_summary$Season,paired_summary$N,
    paired_summary$MeanDifferenceF,paired_summary$MaxAbsoluteDifferenceF),'',
  sprintf('The largest absolute balanced-minus-available-hour mean difference among primary DJF eligible winters is %.4f°F.',
    max(abs(primary_w[Eligible==TRUE]$BalancedMinusAvailableF))),'',
  '| Covariance lag (actual years) | Primary DJF all-hour trend °F/decade [95% CI] |',
  '|---|---:|',
  vapply(seq_len(nrow(lagrows)),function(i)sprintf('| %d | %s |',lagrows$Lag[i],interval(lagrows[i])),character(1)),'',
  '## Comparison with the preserved daily analysis','',
  'The earlier daily measure is the seasonal average of (Tmin + Tmax)/2. The hourly average samples the diurnal curve and need not equal that extrema midpoint. Daily observations may also use different accumulation-day boundaries. Compare trends on the same winters before attributing a difference to the temperature definition. The earlier daily data and results are unchanged.','',
  '| Season | Shared winters | Mean hourly minus daily midpoint (°F) | Minimum | Maximum |',
  '|---|---:|---:|---:|---:|',
  sprintf('| %s | %d | %.3f | %.3f | %.3f |',diffsummary$Season,diffsummary$N,diffsummary$MeanDifferenceF,
    diffsummary$MinDifferenceF,diffsummary$MaxDifferenceF),'',
  '![Hourly minus daily midpoint](hourly_daily_midpoint_difference.png)','',
  '## Station history and interpretation limits','',
  'This series begins after the March 29, 1961 airport relocation, so every analyzed winter is entirely in that station era. The 1996 ASOS transition and other source, precision, instrument, exposure and reporting-time changes remain possible influences. The existing winter-warming station-history assessment documents metadata gaps; high hourly coverage does not resolve them or make this a homogenized series. Airport trends do not by themselves establish a citywide trend or separate regional warming from local changes.','',
  'The inherited source-aware temperature screen means not rejected, not uniformly fully tested. Explicit FM16/SAOSP special reports are excluded in the primary selection; legacy SAO can still mix routine and special reports. All-report and ±10-minute comparisons assess selection sensitivity. The previously identified 111 matched-hour differences of at least 2°C remain available for provenance review; this analysis makes no new temperature-based deletion.','',
  '## Reproduction and saved outputs','',
  'Run `Rscript hourly-coverage/winter_means.R` from the repository root after the saved selection exists. The input manifest freezes hashes and refuses silently changed inputs. The original archive is verified without refreshing it. Synthetic checks cover hour/month weighting, concentrated missingness, gap thresholds and numerical trend covariance. Real-data checks cover complete grids, leap-day denominators, nested rules, all-hour/night/day identities and equality with ordinary means at 100% coverage.','',
  'All products here remain in Git-ignored local-data/hourly-weather/ghcnh-2026-12-15/winter-means-v1/. No Git staging, commit, push or source replacement is performed.','',
  '- [Winter means, coverage and exclusion reasons](winter_means_coverage.csv)',
  '- [Primary December-February table, including excluded winters](primary_djf_winter_means.csv)',
  '- [Primary November-March table](primary_novmar_winter_means.csv)',
  '- [Observed month-hour cell means](observed_month_hour_cell_means.csv)',
  '- [Trend estimates, all comparisons and covariance lags](trend_estimates.csv)',
  '- [First/latest block means](period_means.csv)',
  '- [Shared-winter daily comparison](matched_daily_midpoint_comparison.csv)',
  '- [Shared-winter selection comparison](matched_selection_variant_comparison.csv)',
  '- [Completeness rules](completeness_rules.csv)',
  '- [Input hashes](input_manifest.csv)',
  '- [Analysis manifest](analysis_manifest.json) and [verification](verification.json)')
writeLines(report,file.path(out,'REPORT.md'))
