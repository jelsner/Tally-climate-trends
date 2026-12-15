# Render checked annual precipitation totals and descriptive trends.
library(ggplot2)
primary <- annual[Variant=='Primary']
full <- primary[Eligible==TRUE]
main <- trends[Variant=='Primary'&Period=='Post1961Move'&Comparison=='OwnEligible'&Lag==4]
long <- trends[Variant=='Primary'&Period=='FullStation'&Comparison=='OwnEligible'&Lag==4]
plot_years <- rbindlist(list(full[,.(Year,TotalInches,Panel='Longer airport-station record')],
  full[Year>=1962,.(Year,TotalInches,Panel='Full years after the 1961 airport move')]))
plot_years[,Segment:=cumsum(c(TRUE,diff(Year)!=1)),by=Panel]
plot_curves <- predictions[Variant=='Primary'&Comparison=='OwnEligible'&Lag==4&
  Period %in% c('FullStation','Post1961Move')]
plot_curves[,Panel:=ifelse(Period=='FullStation','Longer airport-station record','Full years after the 1961 airport move')]
levels <- c('Longer airport-station record','Full years after the 1961 airport move')
plot_curves[,Panel:=factor(Panel,levels=levels)];plot_years[,Panel:=factor(Panel,levels=levels)]
p <- ggplot()+geom_ribbon(data=plot_curves,aes(Year,ymin=Lower,ymax=Upper),fill='#bfd9e2',alpha=.7)+
  geom_line(data=plot_curves,aes(Year,Mean),color='#125b73',linewidth=.9)+
  geom_line(data=plot_years,aes(Year,TotalInches,group=interaction(Panel,Segment)),color='#777777',linewidth=.4)+
  geom_point(data=plot_years,aes(Year,TotalInches),color='#333333',size=1.6)+
  facet_wrap(~Panel,ncol=1,scales='free_x')+
  labs(title='Annual precipitation at Tallahassee airport',
    subtitle='Complete January-December totals from daily observations; native metric precision retained',
    x='Calendar year',y='Annual precipitation (inches)',
    caption='Blue line: OLS trend; shading: pointwise 95% confidence interval for the fitted mean (HAC lag 4).\nIncomplete years are omitted and not joined. August 18, 2025 is supplemented by an official reported trace.')+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank())
ggsave(file.path(out,'annual_rainfall_trends.png'),p,width=10.5,height=7.6,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))

pc <- primary[,.(Year,ValidDays,ExpectedDays,Eligible)]
p <- ggplot(pc,aes(Year,100*ValidDays/ExpectedDays,color=Eligible))+geom_point(size=1.8)+
  geom_hline(yintercept=100,linetype='dotted',color='#888888')+
  scale_color_manual(values=c('FALSE'='#bd6747','TRUE'='#125b73'))+
  labs(title='Daily precipitation completeness',x='Calendar year',y='Valid or sourced-supplement days (%)',color='Annual total eligible',
    caption='Every day is required. Presumed-zero measurement flags are excluded from the primary series.\n1940 and 2026 are partial years; missing precipitation is not zero precipitation.')+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),legend.position='bottom')
ggsave(file.path(out,'annual_rainfall_coverage.png'),p,width=10.5,height=4.8,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))

fmt <- function(x)sprintf('%+.2f [%+.2f, %+.2f]',x$Estimate,x$Lower,x$Upper)
own <- trends[Variant=='Primary'&Comparison=='OwnEligible'&Lag==4]
comparison <- trends[Comparison=='OwnEligible'&Lag==4&Period %in% c('FullStation','Post1961Move')]
latest <- tail(full[order(Year)],10)
exclusions <- primary[Eligible==FALSE]
block <- blocks[Variant=='Primary']
stats <- summary[Period %in% c('FullStation','Post1961Move')]
history <- fread(file.path(out,'precipitation_equipment_history.csv'),colClasses='character')
supplement <- fread(file.path(out,'supplement_ledger.csv'))
prepared <- jsonlite::fromJSON(file.path(out,'preparation_summary.json'))
influence_summary <- influence[,.(MinimumSlope=min(Estimate),MaximumSlope=max(Estimate),
  OmissionGivingMinimum=OmittedYear[which.min(Estimate)],OmissionGivingMaximum=OmittedYear[which.max(Estimate)]),by=Period]
fwrite(influence_summary,file.path(out,'influence_summary.csv'))
report <- c('# Annual rainfall totals and long-term trends','',
  sprintf('For **%d complete eligible years ending %d-%d after the 1961 airport move**, annual precipitation changes by **%+.2f inches per decade (95%% interval %+.2f to %+.2f)**. The longer eligible station record (%d years, %d-%d) changes by **%+.2f inches per decade (%+.2f to %+.2f)**.',
    main$N,main$FirstYear,main$LastYear,main$Estimate,main$Lower,main$Upper,
    long$N,long$FirstYear,long$LastYear,long$Estimate,long$Lower,long$Upper),'',
  if(main$Lower<=0&&main$Upper>=0)'The primary interval includes no change: this record does not resolve a long-term increase or decrease in annual total precipitation.' else
    sprintf('The primary interval lies entirely %s zero under this statistical model.',if(main$Estimate>0)'above' else 'below'),'',
  '![Annual precipitation trends](annual_rainfall_trends.png)','',
  '## Daily source, units and completeness','',
  sprintf('A separate NOAA GHCN-Daily USW00093805 snapshot was retrieved for the 2026-12-15 release. PRCP begins %s and the last valid value is %s. The current raw daily snapshot has %d changes to historical PRCP values/flags through the last valid date of the October source. The old heat, cold and winter inputs remain unchanged.',
    prepared$first_PRCP_record,prepared$last_valid_PRCP,prepared$historical_revisions),'',
  'Precipitation is stored as integer tenths of millimeters. Annual totals sum those integers once per daily reporting date, then divide by 254 for inches. Daily values are not rounded to hundredths of inches before summation. PRCP measures liquid-equivalent precipitation, including melted frozen precipitation; rainfall is used here as a convenient short label. This avoids summing overlapping 3/6/12/24-hour accumulations.','',
  'Every annual total requires all 365 or 366 dates. Primary daily values must be nonnegative, have a blank provider quality flag, and have measurement flag blank or T. A trace contributes zero at recorded numeric precision, with trace-day counts retained. Missing, provider-QC-failed and unsupported measurements do not become zero. Incomplete years have no annual-total estimate; their observed partial sum remains explicitly labelled in the CSV. No valid-day-fraction extrapolation is used.','',
  'No MDPR/DAPR/DWPR multiday accumulation records or ambiguous A-G/H/I precipitation measurement flags occur in this station snapshot. The parser stops for review if such flags or accumulation intervals appear, rather than risking overlap or year-boundary errors.','',
  'The provider marks 372 days during 1946-47 as P, meaning missing presumed zero. Those two years are excluded from the primary complete-year series. A separate sensitivity accepts those stored zero values with their original flags. Nonblank quality flags are excluded in every version, including the duplicate-check failures affecting older months.','',
  '## Documented August 2025 supplement','',
  'GHCN-Daily lacks PRCP on August 18, 2025. The preserved NOAA LCD v2 August 2025 daily summary, generated April 1, 2026, reports T in the daily total-liquid-content column for that date. The primary series supplements this single date as a trace, with its original missing value retained in the audit and a separate source ledger. This is a reported observation, not an assumed dry day. ProviderOnly excludes the year without this supplement.','',
  sprintf('The supplemented August sum is %.4f inches, compared with the printed LCD monthly total of 7.18 inches. The small difference reflects native metric versus reported-inch rounding. No other date is supplemented.',prepared$aug2025_inches),'',
  '## Means, variability and recent years','',
  '| Period | Eligible years | Mean annual precipitation | Annual standard deviation | Driest eligible year | Wettest eligible year |',
  '|---|---:|---:|---:|---|---|',
  sprintf('| %s | %d | %.2f in | %.2f in | %d: %.2f in | %d: %.2f in |',stats$Period,stats$N,
    stats$MeanInches,stats$SDInches,stats$DriestYear,stats$DriestInches,stats$WettestYear,stats$WettestInches),'',
  '| Calendar block | Eligible years / 30 | Mean annual precipitation | Median annual precipitation |',
  '|---|---:|---:|---:|',
  sprintf('| %s | %d | %.2f in | %.2f in |',block$Period,block$EligibleYears,block$MeanInches,block$MedianInches),'',
  'These block averages use only eligible years within each specified 30-year interval. They are not complete official climate normals. The latest block ends in 2025 because calendar year 2026 is unfinished.','',
  '| Recent complete year | Annual precipitation (inches) | Trace days | Supplemental dates |',
  '|---|---:|---:|---:|',
  sprintf('| %d | %.2f | %d | %d |',latest$Year,latest$TotalInches,latest$TraceDays,latest$SupplementDays),'',
  '## Trends and sensitivity','',
  'OLS regresses the annual total on calendar year in decades. The main uncertainty uses a Bartlett/Newey-West sandwich with four actual calendar-year lags, n/(n−2) finite-sample scaling and t(n−2) intervals. Missing years retain their actual time spacing. Lag-one and lag-eight checks are saved. The intervals describe the fitted mean trend, not prediction ranges for individual wet or dry years. No change in annual totals is assumed in advance.','',
  '| Primary period | Years | First-last eligible year | Inches per decade [95% CI] | p-value |',
  '|---|---:|---|---:|---:|',
  vapply(seq_len(nrow(own)),function(i)sprintf('| %s | %d | %d-%d | %s | %s |',own$Period[i],own$N[i],
    own$FirstYear[i],own$LastYear[i],fmt(own[i]),format.pval(own$P[i],digits=3,eps=1e-6)),character(1)),'',
  '| Daily treatment | Period | Years | Inches per decade [95% CI] |',
  '|---|---|---:|---:|',
  vapply(seq_len(nrow(comparison)),function(i)sprintf('| %s | %s | %d | %s |',comparison$Variant[i],
    comparison$Period[i],comparison$N[i],fmt(comparison[i])),character(1)),'',
  'ProviderOnly retains the original missing August 2025 value and excludes that year. PresumedZeroSensitivity additionally admits the provider P-flag zeros in 1946-47. All these variants have identical totals on shared eligible years; their own-sample trend differences come from the year sets. Matched-year fits are saved to make that distinction explicit.','',
  '| Primary period | OLS slope | Theil-Sen point slope | Minimum leave-one-year-out OLS | Maximum leave-one-year-out OLS |',
  '|---|---:|---:|---:|---:|',
  vapply(seq_len(nrow(own)),function(i) {
    name <- own$Period[i];r <- robust[Variant=='Primary'&Period==name];v <- influence_summary[Period==name]
    sprintf('| %s | %+.2f | %+.2f | %+.2f | %+.2f |',name,own$Estimate[i],r$TheilSenInchesPerDecade,v$MinimumSlope,v$MaximumSlope)
  },character(1)),'',
  'All entries in the robustness table are inches per decade. Theil-Sen is the median of pairwise slopes using actual year spacing; it is a descriptive point check without an added confidence interval. Each leave-one-year-out fit omits one year solely to assess influence. No real wet or dry year is removed from the primary fit.','',
  '## Coverage exclusions','',
  '![Annual precipitation completeness](annual_rainfall_coverage.png)','',
  '| Year | Available primary days / expected | Missing native values | Provider QC failures | Presumed-zero days | Reason |',
  '|---|---:|---:|---:|---:|---|',
  sprintf('| %d | %d / %d | %d | %d | %d | %s |',exclusions$Year,exclusions$ValidDays,exclusions$ExpectedDays,
    exclusions$MissingNativeDays,exclusions$QCFailedDays,exclusions$PresumedZeroDays,exclusions$ExclusionReasons),'',
  'The primary daily audit and excluded-year CSV list the exact unavailable dates and flags. A partial observed sum for an excluded year is not an annual total or proof that the year was dry.','',
  '## Station history and interpretation','',
  'The longer series includes the earlier airport location and the year spanning the March 29, 1961 relocation. The primary 1962-forward comparison starts with the first complete calendar year after that move. A further fit begins in 1966, after the documented February 1965 precipitation-equipment transition; another excludes 1961 from the longer fit. The older downtown station is not spliced into this analysis.','',
  'The archived October 2026 HOMR precipitation history identifies SRG equipment with unknown observation time before February 1965 and UNIV recording equipment with 2400 observation time from then onward, with additional metadata intervals in 1988, 1996 and 2007. These are metadata entries, not proof of an uninterrupted identical gauge or independently verified physical changes at every interval boundary. Source flags, exposure, instrument changes and observation-day timing still limit homogeneity. The relevant metadata are saved alongside this report.','',
  'Annual totals alone cannot reveal changes in rain intensity, rain-day frequency, dry-spell length, seasonality, evapotranspiration, soil moisture or KBDI. A similar annual amount can occur with very different weather sequences. This single airport record does not establish precipitation trends across every Tallahassee neighborhood or provide causal attribution.','',
  '## Reproduction and files','',
  'Run `python3 annual-rainfall/download.py`, then `Rscript annual-rainfall/run_analysis.R`. An existing dated release is hash-verified without a refresh. The design is annual-rainfall/DESIGN.md. The Python and independent R parsers agree on every native daily PRCP value and flag. Calendar, trace/P-flag rules, exact-unit sums, monthly/annual identities, supplemented monthly total and actual-year covariance checks pass. All new data and generated results remain under Git-ignored local-data/daily-weather/ghcnd-2026-12-15/annual-rainfall-v1/.','',
  '- [Primary annual rainfall and coverage](primary_annual_rainfall_inches.csv)',
  '- [All daily-treatment annual totals](annual_precipitation_totals_coverage.csv)',
  '- [Daily values, original flags and provenance](daily_precipitation_audit.csv)',
  '- [Monthly totals and coverage](monthly_precipitation_totals_coverage.csv)',
  '- [Annual trends and uncertainty sensitivities](annual_rainfall_trends.csv)',
  '- [First/latest 30-year block means](first_latest_30year_block_means.csv)',
  '- [Wettest-to-driest complete years](wettest_to_driest_years.csv)',
  '- [Source supplement ledger](supplement_ledger.csv)',
  '- [Snapshot revision audit](daily_snapshot_changes.csv)',
  '- [Precipitation equipment history](precipitation_equipment_history.csv)',
  '- [Input hashes](input_manifest.json), [analysis manifest](analysis_manifest.json) and [verification](verification.json)','',
  'Official source: [NOAA GHCN-Daily airport file](https://www.ncei.noaa.gov/pub/data/ghcn/daily/all/USW00093805.dly) and [format/flag definitions](https://www.ncei.noaa.gov/pub/data/ghcn/daily/readme.txt).')
writeLines(report,file.path(out,'REPORT.md'))
