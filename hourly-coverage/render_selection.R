# Summaries of fixed-hour selection; all data and reports remain local-only.
library(ggplot2)
year <- rbindlist(coverage[grepl('_year$',names(coverage))])
labels <- c(primary='Primary: explicit specials excluded, +/-15 min',
  all_reports='All eligible reports, +/-15 min',tight_10='Explicit specials excluded, +/-10 min',
  wmo_routine='FM15/FM12 routine only, +/-15 min')
year[,Label:=factor(Variant,levels=names(labels),labels=labels)]
p <- ggplot(year,aes(Year,Coverage,color=Label))+geom_line(linewidth=.65)+
  scale_y_continuous(labels=function(x)paste0(round(100*x),'%'),limits=c(0,1))+
  labs(title='Coverage after selecting one temperature observation per hour',
    subtitle='Tallahassee airport; March 29, 1961 onward; fixed EST (UTC-5)',
    x='Year (first and last are partial)',y='Selected / expected hours',color=NULL,
    caption='Missing hours remain missing. Legacy SAO reports can mix routine and special observations.')+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),legend.position='bottom')+
  guides(color=guide_legend(ncol=1))
ggsave(file.path(out,'selection_coverage_by_year.png'),p,width=10,height=6,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
h <- coverage$primary_year_hour
p <- ggplot(h,aes(Year,Hour,fill=Coverage))+geom_tile()+
  scale_fill_viridis_c(limits=c(0,1),labels=function(x)paste0(round(100*x),'%'))+
  scale_y_continuous(breaks=c(0,6,12,18,23))+
  labs(title='Selected hourly temperature coverage',
    subtitle='Closest QC-eligible observation within 15 minutes; FM16 and SAOSP excluded',
    x='Year',y='Fixed EST hour',fill='Coverage',
    caption='Each original observation is used at most once. No missing temperature is filled.')+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank())
ggsave(file.path(out,'primary_year_hour_coverage.png'),p,width=11,height=4.8,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))

selected <- primary[Selected==TRUE]
timing <- selected[,.(SelectedHours=.N,MeanSignedMinutes=mean(OffsetMinutes),
  MedianAbsoluteMinutes=median(AbsOffsetMinutes),MaxAbsoluteMinutes=max(AbsOffsetMinutes)),by=Year]
fwrite(timing,file.path(out,'primary_timing_summary_by_year.csv'))
reason <- primary[,.(Hours=.N),by=MissingReason]
winter_summary <- winters[,.(Winters=.N,StrictlyCompleteWinters=sum(CompleteWinter),
  MinCoverage=min(Coverage),MedianCoverage=median(Coverage),
  WintersAtLeast99Pct=sum(Coverage>=.99),WintersAtLeast95Pct=sum(Coverage>=.95)),by=.(Variant,Season)]
fwrite(winter_summary,file.path(out,'winter_coverage_summary.csv'))
pct <- function(x)sprintf('%.3f%%',100*x)
report <- c('# One temperature observation per consistently defined hour','',
  'Input: frozen NOAA GHCNh USW00093805 snapshot ghcnh-2026-12-15. No new download or gap filling.','',
  sprintf('The primary series selects **%s of %s expected hours (%s)**, from March 29, 1961 onward. The complete expected grid is retained, including missing rows and the source archive tail.',
    format(summary$primary_selected_hours,big.mark=','),format(summary$expected_hours,big.mark=','),pct(summary$primary_coverage)),'',
  '## Selection rule','',
  'Use a fixed EST (UTC-5) grid with no daylight-saving changes. A temperature must be present, pass the source-aware not-rejected screen from the audit, lie inside the actual observation window, and be within 15 minutes of its nearest target hour. Explicit special report types FM16 and SAOSP are excluded from the primary series. Among eligible candidates choose the smallest absolute offset. Ties are resolved by report type, quality category, earlier actual timestamp and original raw row identity. Temperature magnitude and the availability of other variables never influence this choice.','',
  'Report-type tie order: FM15; FM12; SAO/SYSA/SYMT; other automatic/unknown types. Quality tie order: passed-all/good flags; gross-check flags; accepted edited/manual/calculated values; blank/not-checked/other understood flags. Codes are source-aware: legacy group B code 4 is calculated, while group A code 4 is gross-check-passing. All accepted temperatures retain their raw flags. Not-rejected is not a claim that every observation was fully tested or that the series is homogeneous.','',
  'The output stores both nominal and actual UTC/EST times, the signed offset, the original Celsius string, Celsius and Fahrenheit values, source identifier, source station, report type, measurement code, quality code and raw row number. An original observation cannot be assigned to two target hours. All candidates and their ranks are saved.','',
  '## Comparisons','',
  '| Rule | Selected hours | Coverage | Added versus primary | Lost versus primary | Different winners on matched hours | Mean absolute temperature difference on matched hours (C) |',
  '|---|---:|---:|---:|---:|---:|---:|',
  sprintf('| Primary | %s | %s | 0 | 0 | 0 | 0 |',format(sum(primary$Selected),big.mark=','),pct(mean(primary$Selected))),
  vapply(seq_len(nrow(compare_stats)),function(i) {
    r <- compare_stats[i,]
    sprintf('| %s | %s | %s | %s | %s | %s | %.4f |',labels[r$Variant],
      format(r$SelectedHours,big.mark=','),pct(r$Coverage),format(r$GainedVersusPrimary,big.mark=','),
      format(r$LostVersusPrimary,big.mark=','),format(r$ChangedRawRows,big.mark=','),r$MeanAbsoluteDifferenceC)
  },character(1)),'',
  'Allowing explicit specials can change which value is chosen even when it adds little coverage. Paired differences describe sensitivity to sampling choices; they are not an estimate of instrument bias. The tighter-window comparison changes eligibility before selecting. The identified-WMO routine comparison cannot supply early years whose reports use legacy types. SAO may include special reports, so the primary series is best described as excluding explicit specials, rather than a uniformly pure routine-report archive.','',
  sprintf('The all-report rule changes %s winners on shared hours and changes %s temperatures. There are %d matched hours with differences of at least 2°C; the largest absolute difference is %.1f°C. The overall mean absolute difference is small because most hours choose the same value; it must not conceal the rare large differences. Candidate timestamps, report types and flags for these cases are saved for review. Their causes are not diagnosed here, and no extra exclusion is selected to improve climate trends.',
    format(compare_stats[Variant=='all_reports']$ChangedRawRows,big.mark=','),
    format(compare_stats[Variant=='all_reports']$ChangedTemperatures,big.mark=','),
    nrow(review),compare_stats[Variant=='all_reports']$MaxAbsoluteDifferenceC),'',
  '![Annual coverage](selection_coverage_by_year.png)','',
  '![Year/hour coverage](primary_year_hour_coverage.png)','',
  '## Missingness and completeness','',
  '| Primary status | Hours |','|---|---:|',
  sprintf('| %s | %s |',reason$MissingReason,format(reason$Hours,big.mark=',')),'',
  '| Rule | Season | Winters | Strict 100% complete | Minimum coverage | Median coverage | At least 99% | At least 95% |',
  '|---|---|---:|---:|---:|---:|---:|---:|',
  sprintf('| %s | %s | %d | %d | %s | %s | %d | %d |',winter_summary$Variant,winter_summary$Season,
    winter_summary$Winters,winter_summary$StrictlyCompleteWinters,pct(winter_summary$MinCoverage),
    pct(winter_summary$MedianCoverage),winter_summary$WintersAtLeast99Pct,winter_summary$WintersAtLeast95Pct),'',
  'Winter coverage is tabulated for the 65 full candidate seasons 1961-62 through 2025-26, requiring the full expected 90/91 days (DJF) or 151/152 days (November-March). A strictly complete day means 24 selected observations, and a strictly complete winter means every expected hour selected. The 99%/95% columns are coverage diagnostics, not adopted winter-mean eligibility thresholds. No partially observed winter mean or trend is calculated. December 2026 remains in the hourly dataset but is outside the completed-winter table.','',
  '## Context and limits','',
  'The selected companion weather table copies other weather variables from the chosen raw timestamp, with their own source/flag columns. It does not select each variable independently, coalesce weather from other timestamps, apply the temperature QC rule to rainfall/clouds, or certify that the row was a single original simultaneous instrument report. GHCNh already harmonizes multiple sources.','',
  'Clock-hour assignment improves consistency but does not correct source timestamp errors, quantization changes, relocation effects, or observing-system changes. Most modern routine reports occur shortly before the hour, so signed offsets and their historical shifts remain important. High coverage does not establish weather-independent missingness. Explicit specials can preferentially occur during changing weather.','',
  'A future winter analysis should choose its coverage rule before fitting trends and compare this hourly series with the preserved daily-extrema midpoint analysis. This step prepares those decisions without updating the earlier warming conclusions.','',
  '## Verification and files','',
  'Checks passed for source hashes, exact raw values/provenance, unique target hours, no raw-observation reuse within a series, timing limits, all-report agreement with the preceding audit, nested eligibility, calendar completeness and deterministic selection. Synthetic tests cover invalid and missing temperatures, explicit specials, quality-code differences by source, ties, narrower windows, midnight/year assignment and input row order.','',
  '- [Primary hourly temperature](hourly_temperature_primary.csv.gz)',
  '- [Companion weather at selected times](weather_at_primary_selected_times.csv.gz)',
  '- [All candidate ranks](candidate_selection_ranks.csv.gz)',
  '- [Comparison summary](selection_comparison_summary.csv)',
  '- [Large-difference candidate provenance](large_difference_candidate_provenance.csv)',
  '- [Matched-hour comparison](matched_hour_comparison.csv.gz)',
  '- [Primary year/month/hour coverage](coverage_primary_by_year_month_hour.csv)',
  '- [Daily completeness](daily_completeness.csv)',
  '- [Winter completeness](winter_completeness.csv)',
  '- [Winter month/hour coverage](winter_month_hour_coverage.csv)',
  '- [Verification](verification.json) and [selection manifest](selection_manifest.json)','',
  'Reproduce: `Rscript hourly-coverage/select_hourly.R`. The design is saved in `hourly-coverage/SELECTION_DESIGN.md`. All selection data, reports and figures are under Git-ignored local-data/. No remote Git operation is performed.')
writeLines(report,file.path(out,'REPORT.md'))
