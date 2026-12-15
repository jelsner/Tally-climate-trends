# Quantile slopes and conditional annual-total curves.
library(ggplot2)
labels <- c('Median (50th)','75th percentile','90th percentile','95th percentile')
colors <- c('#17647b','#3c8a72','#c67a28','#9b4d83')
curves[,Label:=factor(Tau,levels=TAUS,labels=labels)]
p <- ggplot(z,aes(Year,TotalInches))+geom_point(color='#777777',size=1.8,alpha=.85)+
  geom_line(data=curves,aes(Year,Fitted,color=Label),linewidth=1,inherit.aes=FALSE)+
  scale_color_manual(values=setNames(colors,labels))+
  labs(title='Quantile trends in annual rainfall at Tallahassee airport',
    subtitle='1962-2025; the same 63 complete years at each quantile',
    x='Calendar year',y='Annual precipitation (inches)',color=NULL,
    caption='Lines: linear conditional quantile regressions. Points: observed annual totals.\n2004 is excluded for incomplete precipitation; 2025 includes one sourced trace supplement.')+
  theme_minimal(base_size=12)+theme(panel.grid.minor=element_blank(),legend.position='bottom')+
  guides(color=guide_legend(nrow=2,byrow=TRUE))
ggsave(file.path(out,'annual_rainfall_quantile_trends.png'),p,width=10.5,height=6,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
main_est <- estimates[BlockLength==4L]
main_est[,Label:=factor(Tau,levels=TAUS,labels=labels)]
p <- ggplot(main_est,aes(Label,Estimate,color=Label))+
  geom_hline(yintercept=0,color='#777777',linetype='dashed')+
  geom_errorbar(aes(ymin=Lower,ymax=Upper),width=.12,linewidth=.8)+geom_point(size=2.8)+
  scale_color_manual(values=setNames(colors,labels),guide='none')+
  labs(title='Annual rainfall trends by percentile',
    subtitle='Approximate pointwise 95% intervals: 9,999 four-year calendar-block pairs bootstrap draws',
    x=NULL,y='Trend (inches per decade)',
    caption='Upper-tail fits have few informative extreme years. Individual intervals do not test differences between percentiles.')+
  theme_minimal(base_size=12)+theme(panel.grid.minor=element_blank())
ggsave(file.path(out,'quantile_slope_intervals.png'),p,width=9,height=5.5,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))

fmt <- function(e,lo,hi)sprintf('%+.2f [%+.2f, %+.2f]',e,lo,hi)
pair <- contrasts[BlockLength==4L]
ols <- fread(inputs[['ols']])[Variant=='Primary'&Period=='Post1961Move'&Comparison=='OwnEligible'&Lag==4]
loo <- merge(main_est[,.(Tau,Estimate)],influence_summary,by='Tau')
selected_omissions <- influence[OmittedYear %in% c(1964L,1994L,2018L,2025L)]
report <- c('# Quantile regression of annual rainfall, 1962-2025','',
  'Four separate linear quantile regressions describe how the median and upper percentiles of the conditional annual-total distribution change with year. All use the same 63 complete years from the preceding daily-rainfall analysis. No daily or annual value was changed for this follow-up.','',
  '| Percentile | Trend, inches per decade | Approximate pointwise 95% interval | Fitted annual total in 1962 | Fitted annual total in 2025 |',
  '|---|---:|---|---:|---:|',
  sprintf('| %s | %+.2f | [%+.2f, %+.2f] | %.2f in | %.2f in |',labels,main_est$Estimate,
    main_est$Lower,main_est$Upper,main_est$Fitted1962,main_est$Fitted2025),'',
  '![Conditional annual quantile trends](annual_rainfall_quantile_trends.png)','',
  '![Slope intervals](quantile_slope_intervals.png)','',
  'The fitted 95th percentile describes very wet annual totals conditional on year. Every quantile fit uses all 63 observations; it is not a regression restricted to the wettest 5% of years. These are annual amounts, not daily-rainfall intensity or annual-maximum storm return levels.','',
  '## Model and sample','',
  'For each tau in 0.50,0.75,0.90,0.95, fit Q_tau(annual inches | year) = a_tau + b_tau (year − 2000)/10 using quantreg 6.1 and its Barrodale-Roberts solver. The coefficient b_tau is already inches per decade. The yearly-scale fit, Frisch-Newton optimization and enumeration of every two-point line verify the main objective minima and units.','',
  'Annual totals retain the previous complete-calendar-year rules. The year 2004 is excluded for three missing daily precipitation values. August 18, 2025 is a sourced trace supplement from the saved NOAA LCD daily summary. The inherited daily source hashes and verification passed. The older station era and unfinished 2026 do not enter this analysis.','',
  sprintf('For comparison, the earlier mean-regression slope on these same years is %+.2f inches per decade (lag-four HAC 95%% interval %+.2f to %+.2f). Median quantile regression and the earlier Theil-Sen median-pairwise-slope calculation are different estimators.',
    ols$Estimate,ols$Lower,ols$Upper),'',
  '## Bootstrap uncertainty','',
  'The main intervals are percentiles (2.5%,97.5%, interpolation type 7) of 9,999 four-calendar-year circular case-block bootstrap slopes. Resample original (year,total) pairs together, retaining original numerical years in the regression. Blocks start from the 64-position calendar grid 1962-2025, including the missing 2004 position; unavailable sampled positions are then omitted. The usable resample size can therefore vary. Calendar blocks can wrap from 2025 to 1962. All four quantiles share identical resampling indices.','',
  'This is an approximate case-block inference conditional on the linear trend model. Resampling blocks allows some local dependence and pairs resampling allows heterogeneous annual variability, but neither establishes a stationary climate or corrects observing changes. Finite-sample upper-tail coverage is uncertain. There is no claim that bootstrap intervals have exact 95% coverage in a 63-year record.','',
  '| Percentile | Pointwise interval | Four-slope Bonferroni percentile interval | n × (1 − tau) |',
  '|---|---|---|---:|',
  sprintf('| %s | [%+.2f, %+.2f] | [%+.3f, %+.3f] | %.2f |',labels,main_est$Lower,main_est$Upper,
    main_est$BonferroniLower,main_est$BonferroniUpper,main_est$NominalUpperTailSize),'',
  'The last column is a heuristic for upper-tail information, not the number of observations used by a fit. With about 6.3 and 3.15 upper-tail observations at the 90th and 95th percentiles, those estimates and intervals warrant particular caution. Increasing bootstrap draws does not add observed extreme years. The Bonferroni columns address comparisons across the requested four slopes only approximately, using the same percentile-bootstrap construction.','',
  '## Do upper percentiles change more rapidly than the median?','',
  'Each contrast below subtracts the median slope from the upper-percentile slope within the same bootstrap replicate. This preserves correlation between quantile estimates. An upper-minus-median value below zero means a more negative estimated upper-quantile trend.','',
  '| Upper percentile minus median | Slope difference, inches per decade | Pointwise 95% interval | Three-contrast Bonferroni interval |',
  '|---|---:|---|---|',
  sprintf('| %.0fth − 50th | %+.2f | [%+.2f, %+.2f] | [%+.2f, %+.2f] |',pair$Tau*100,pair$Estimate,
    pair$Lower,pair$Upper,pair$BonferroniLower,pair$BonferroniUpper),'',
  'These paired comparisons, rather than separate single-slope significance tests, assess differences in slopes. They share the upper-tail and resampling limitations. No p-value is manufactured from bootstrap sign proportions.','',
  '## Block-length sensitivity','',
  '| Calendar block length | Percentile | Bootstrap draws | Trend [pointwise 95% interval], inches/decade |',
  '|---:|---:|---:|---|',
  vapply(seq_len(nrow(estimates)),function(i) sprintf('| %d | %.0fth | %d | %s |',estimates$BlockLength[i],
    estimates$Percentile[i],estimates$Replicates[i],fmt(estimates$Estimate[i],estimates$Lower[i],estimates$Upper[i])),character(1)),'',
  'One-year blocks approximate independent calendar-position pairs resampling; eight-year blocks preserve longer local sequences. All choices were fixed before viewing quantile slopes and intervals. The OLS and quantile uncertainty methods differ, so interval widths should not be compared as though generated by the same procedure.','',
  '## Influence and solver diagnostics','',
  '| Percentile | Full-sample slope | Minimum leave-one-year-out slope | Omitted year | Maximum leave-one-year-out slope | Omitted year |',
  '|---|---:|---:|---:|---:|---:|',
  sprintf('| %.0fth | %+.2f | %+.2f | %d | %+.2f | %d |',loo$Tau*100,loo$Estimate,loo$MinimumSlope,
    loo$OmissionGivingMinimum,loo$MaximumSlope,loo$OmissionGivingMaximum),'',
  '| Omitted year | Percentile | Remaining-sample slope, inches/decade |',
  '|---:|---:|---:|',
  sprintf('| %d | %.0fth | %+.2f |',selected_omissions$OmittedYear,selected_omissions$Tau*100,selected_omissions$Estimate),'',
  'The provider-only sample excludes 2025 and is identical to that leave-one-2025-out comparison. All eligible years, including extreme wet and dry years, remain in the main analysis. Influence results are not alternate exclusions selected to improve significance.','',
  '| Block length | Percentile | Nonunique-solution warnings / replicates | Minimum usable years | Maximum usable years |',
  '|---:|---:|---|---:|---:|',
  sprintf('| %d | %.0fth | %d / %d | %d | %d |',diagnostics$BlockLength,diagnostics$Tau*100,
    diagnostics$NonuniqueWarnings,diagnostics$Replicates,diagnostics$MinimumUsedYears,diagnostics$MaximumUsedYears),'',
  'Resampling duplicate observations can yield nonunique optimal solutions. The fixed Barrodale-Roberts algorithm supplies one optimal solution and such warnings are counted. No failed draw is silently dropped. A sample of bootstrap objective values is independently checked with Frisch-Newton; numerical agreement in objective does not guarantee unique coefficients. Saved alternative-coefficient diagnostics make this visible.','',
  sprintf('Independently fitted quantile lines have %d adjacent-quantile/year crossings within 1962-2025. The crossing table is saved; coefficients and plotted lines are not silently rearranged.',nrow(crossings)),'',
  '## Interpretation limits and reproduction','',
  'These descriptive airport trends depend on the selected 1962-2025 period. Prior rainfall analysis showed a different result over the longer station record and no clear recent-period mean trend. Quantile regression does not remove gauge, exposure, source or daily-observation-time changes, establish citywide trends, or attribute a cause. Upper annual quantiles do not directly describe short-duration rain extremes or changes in rainfall seasonality.','',
  'Run `Rscript annual-rainfall/run_quantile_analysis.R` after the saved annual-rainfall study exists. The fixed design is annual-rainfall/QUANTILE_DESIGN.md. Input hashes, original annual sample, calendar handling, independent objective checks, reproducible index/refit checks, shared resamples and complete finite bootstrap output are verified. All results remain under Git-ignored local-data/daily-weather/ghcnd-2026-12-15/annual-quantiles-v1/.','',
  '- [Main quantile trend estimates](quantile_trend_estimates.csv)',
  '- [All block-length interval estimates](quantile_trend_estimates_all_block_lengths.csv)',
  '- [Paired upper-minus-median contrasts](upper_quantile_minus_median_contrasts.csv)',
  '- [Fitted quantile curves](fitted_quantiles.csv)',
  '- [Analysis years and totals](analysis_years_and_totals.csv)',
  '- [Year influence results](leave_one_year_out_quantiles.csv)',
  '- [Bootstrap diagnostics](bootstrap_diagnostics.csv)',
  '- [Independent main solver checks](independent_solver_checks.csv)',
  '- [Resample solver checks](resample_solver_checks.csv)',
  '- [Quantile line crossings](quantile_line_crossings.csv)',
  '- [Input hashes](input_manifest.csv), [analysis manifest](analysis_manifest.json) and [verification](verification.json)','',
  'Method documentation: [quantreg reference manual](https://cran.r-project.org/web/packages/quantreg/quantreg.pdf). Bootstrap indices and full coefficient draws are saved in compressed CSV files for block lengths 1,4,8.')
writeLines(report,file.path(out,'REPORT.md'))
