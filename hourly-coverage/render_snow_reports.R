# Render the snow-report audit and recorded-count analysis.
library(ggplot2)
primary <- annual[Variant=='primary'][order(Year)]
full <- primary[PartialYear==FALSE]
base <- trends[Variant=='primary'&Measure=='SnowHours'&Lag==4&Comparison=='Main']
positive <- primary[SnowHours>0|AcceptedSnowHours>0]
display <- melt(primary[,.(Year,PartialYear,`Temperature-consistent snow code`=SnowHours,
  `Snow code with warm-temperature conflict`=AcceptedSnowHours-SnowHours)],
  id.vars=c('Year','PartialYear'),variable.name='Category',value.name='Reports')
p <- ggplot(display,aes(Year,Reports,fill=Category))+geom_col(width=.8)+
  geom_point(data=primary[PartialYear==TRUE],aes(Year,AcceptedSnowHours),inherit.aes=FALSE,
    shape=1,size=3,color='#333333')+
  scale_fill_manual(values=c('Temperature-consistent snow code'='#216886',
    'Snow code with warm-temperature conflict'='#ce793f'))+
  scale_y_continuous(breaks=scales::breaks_pretty())+
  labs(title='Snow-bearing hourly reports at Tallahassee airport',
    subtitle='One previously selected observation per fixed EST hour; snowflakes, snow showers and rain/snow mixtures',
    x='Calendar year',y='Selected hourly reports',fill=NULL,
    caption='Open circles: partial 1961 and 2026. Blue requires source-QC acceptance and air temperature ≤50°F.\nZero means no retained snow code in this sample. It does not certify snow-free conditions or complete weather reporting.')+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),legend.position='bottom')
ggsave(file.path(out,'annual_snow_reports.png'),p,width=11,height=5.6,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
cc <- melt(primary[,.(Year,`Selected observation available`=Coverage,
  `Nonblank weather code among selected reports`=CodeFractionOfSelected)],id.vars='Year',
  variable.name='Measure',value.name='Fraction')
p <- ggplot(cc,aes(Year,100*Fraction,color=Measure))+geom_line(linewidth=.75)+
  scale_color_manual(values=c('#216886','#ce793f'))+
  labs(title='Observation availability and present-weather coding',x='Calendar year',y='Percent',color=NULL,
    caption='Nonblank weather-code fraction is a coding diagnostic, not a measure of weather completeness.\nA blank may reflect omitted clear-weather coding or missing information; it cannot certify no snow.')+
  theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),legend.position='bottom')+
  guides(color=guide_legend(ncol=1))
ggsave(file.path(out,'snow_report_coverage.png'),p,width=11,height=5.5,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))

fmt <- function(r)sprintf('%+.1f%% [%+.1f%%, %+.1f%%]',r$Estimate,r$Lower,r$Upper)
block <- blocks[Variant=='primary'];psens <- trends[Lag==4]
pd <- dates[Variant=='primary']
share <- sum(full$SnowHours==0)/nrow(full)
report <- c('# Snow-bearing hourly airport reports since 1961','',
  sprintf('Among the %d complete calendar years 1962-2025, **%d years (%.1f%%) have no temperature-consistent snow code in the selected hourly sample**, and **%d years have at least one**. There are **%d retained snow-bearing hourly reports** across those complete years.',
    nrow(full),sum(full$SnowHours==0),100*share,sum(full$SnowHours>0),sum(full$SnowHours)),'',
  sprintf('The exploratory negative-binomial trend in these recorded counts is **%s per decade** (95%% interval), using %d report-coverage-eligible years. This is not an established trend in actual snowfall frequency: weather coding changes and unresolved omissions remain material.',fmt(base),base$N),'',
  '![Annual snow-report counts](annual_snow_reports.png)','',
  '## What is counted','',
  'The main count attaches all nine MW/AW/AU weather fields to the exact original timestamps already chosen for the primary fixed-EST hourly temperature series. A snow code does not trigger a replacement selection. Multiple weather fields describing the same snow at one timestamp count once, and each nominal hour counts once. A harmonized GHCNh timestamp is not necessarily one original independent message.','',
  'Snow means falling flakes, snow showers, or explicit rain/snow mixtures at the station: MW codes 68-75 and 83-86; AW 67,68,70-73,85-87; AU SN tokens excluding vicinity/blowing/drifting descriptors. Snow grains and isolated crystals are added only in the broader sensitivity. Ice pellets/sleet, freezing rain, blowing/drifting snow, preceding-hour-only snow and generic thunderstorm rain-and/or-snow codes are not counted as current falling snow. In particular, the same number means different phenomena in different namespaces.','',
  'Source-specific legacy suspect/error flags are excluded. Blank/untested flags are retained and labelled not rejected, rather than certified good. GHCNh general temperature QC applies to its six core variables, not automatically to present weather.','',
  'The main temperature-consistent series requires a valid not-rejected air temperature at or below 10°C (50°F). This deliberately loose screen allows snow above freezing and removes only obvious warm-code conflicts in the selected sample. It does not verify every retained report or determine whether the snow code or accompanying temperature is erroneous. Source-QC-only counts, all rejected candidate codes and their provenance remain available.','',
  '## Years with snow codes','',
  'Calendar years with at least one source-QC-accepted falling-snow code in the primary selected sample:','',
  '| Year | QC-accepted coded snow hours | Temperature-consistent hours | Distinct reported-snow dates | Code/temperature conflicts | Partial year |',
  '|---|---:|---:|---:|---:|---|',
  sprintf('| %d | %d | %d | %d | %d | %s |',positive$Year,positive$AcceptedSnowHours,positive$SnowHours,
    positive$SnowDays,positive$SnowCodeConflicts,positive$PartialYear),'',
  'All other years are retained as zero detections in the annual table, with availability and blank-code diagnostics. They are not labelled demonstrated snow-free years.','',
  '| Year block | Calendar years | Coverage-eligible years | Years with retained snow | Zero-detection years | Retained hours | Hours / 100,000 selected observations |',
  '|---|---:|---:|---:|---:|---:|---:|',
  sprintf('| %s | %d | %d | %d | %d | %d | %.2f |',block$Period,block$Years,block$EligibleYears,
    block$SnowYears,block$ZeroReportYears,block$SnowHours,block$HoursPer100000Selected),'',
  'These equal 32-year blocks summarize the observed samples. They do not adjust for undocumented changes in snow detection or weather coding.','',
  '## Snow dates in the selected sample','',
  '| Nominal EST date | Retained hourly reports | Minimum air temperature (°C) | Maximum air temperature (°C) |',
  '|---|---:|---:|---:|',
  sprintf('| %s | %d | %.1f | %.1f |',pd$Date,pd$SnowHours,pd$MinimumTemperatureC,pd$MaximumTemperatureC),'',
  'Dates refer to nominal fixed-EST hours, with original timestamps retained. These are report dates, not an independently verified snowfall-event catalogue. Hourly sample counts do not measure exact duration or snow accumulation; brief snow between selected observations can be missed.','',
  if(file.exists(file.path(out,'validation_manifest.json'))) {
    vm <- jsonlite::fromJSON(file.path(out,'validation_manifest.json'))
    sprintf('A spot check against original METAR texts archived by Iowa Environmental Mesonet found current snow tokens in %d matched reports for February 2010, March 2017 and December 2020. Of %d selected GHCNh timestamps checked, %d had an archived METAR within 10 minutes, including %d exact-time matches. Some GHCNh timestamps are synoptic harmonizations rather than original METAR times. The 2017 and 2020 messages include AUTO and clear-sky coding. These transmitted snow tokens do not independently confirm snow reached the ground or rule out sensor error. Check results, time offsets, raw texts, source URLs and hashes are saved separately.',
      vm$matching_current_snow_tokens,vm$selected_reports_checked,vm$matched_reports,vm$exact_timestamp_matches)
  } else 'Original METAR spot checks have not been loaded into this rendering.','',
  '## Code/temperature conflicts and rejected candidates','',
  '| Original EST time | Air temperature (°C) | Wet bulb (°C) | Selected primary nominal time |',
  '|---|---:|---:|---|',
  sprintf('| %s | %.1f | %s | %s |',conflicts$ActualEST,conflicts$TempC,conflicts$wet_bulb_temperature,
    ifelse(is.na(conflicts$PrimaryNominal),'not selected',conflicts$PrimaryNominal)),'',
  'Conflicts are retained in the source-code-only counts and excluded by the separately labelled physical screen. The raw archive also contains source-QC-rejected snow candidates (including an anomalous September code), saved in the provenance tables. No raw source value is changed.','',
  '## Coverage and comparability','',
  '![Coverage and coding](snow_report_coverage.png)','',
  'The archive begins March 29, 1961 for this analysis, so January-March 1961 snow is outside scope. The source snapshot ends December 9, 2026 at 18:53 UTC; the full nominal audit window extends to December 14. Both boundary years are partial and excluded from complete-year models. No snow is imputed into missing hours.','',
  'For descriptive models a year needs at least 95% of expected calendar hours selected and 90% within each of January, February, March, November and December. These are observation-availability checks. They do not establish complete weather reporting. Blank weather fields may reflect omitted clear-weather codes or unavailable information; the archive alone cannot distinguish all such cases. The fraction of nonblank codes changes substantially across observing eras. Snow counts are never divided by the number of nonblank weather codes.','',
  'Weather and temperature can carry different report-type/source metadata within a harmonized row. Excluding explicit special temperature reports therefore does not guarantee that every attached weather element originated in a routine report. The all-report/tighter-window selections are sensitivities. All-timestamp and actual-hour-bin counts additionally find reports between sampled times; changing frequency and special reports affect their detection opportunities. They are not directly comparable with nominal-hour counts.','',
  '## Exploratory change in recorded counts','',
  'Annual negative-binomial NB2 fits use year in decades and log(selected hours / 8766) as an exposure offset. Years, rather than individual snow hours, are the analysis units, since snow hours cluster within storms. Uncertainty uses the preserved actual-calendar-year lag-four HAC sandwich method. These intervals describe the statistical model conditional on a comparable reporting process; that assumption is not established by this audit.','',
  '| Selected series | Snow definition | Years | Relative change per decade [95% CI] |',
  '|---|---|---:|---:|',
  vapply(seq_len(nrow(psens)),function(i)sprintf('| %s | %s | %d | %s |',psens$Variant[i],psens$Measure[i],psens$N[i],fmt(psens[i])),character(1)),'',
  'SnowHours uses the temperature-consistent falling-snow definition. AcceptedSnowHours omits the temperature screen. BroadSnowHours additionally includes snow grains and isolated crystals.','',
  sprintf('The supporting annual any-snow logistic model estimates an odds ratio per decade of %.3f (95%% interval %.3f-%.3f; p=%.3f), from %d years with %d positive years. It models whether a year has any retained report, rather than treating hourly reports within one storm as independent trials.',
    any_trend$OddsRatioPerDecade,any_trend$Lower,any_trend$Upper,any_trend$P,any_trend$Years,any_trend$SnowYears),'',
  sprintf('Leaving out each positive-snow year in turn gives fitted count changes ranging from %+.1f%% to %+.1f%% per decade. These are influence diagnostics, not alternative results chosen to improve significance.',
    min(influence$Estimate),max(influence$Estimate)),'',
  'Counts and weather-type observations should not be substituted for snowfall inches. The airport relocation boundary, later ASOS/observer/reporting changes, and citywide representativeness remain relevant. A warming temperature record does not itself establish a declining snow-report count.','',
  '## Reproduction and saved files','',
  'Run `Rscript hourly-coverage/snow_reports.R` after the frozen hourly selection exists and the NOAA weather codebook is saved locally. The design is hourly-coverage/SNOW_REPORTS_DESIGN.md. Original source hashes, selected raw identities, namespace/QC tests, duplicate channels, exact temperatures, annual denominators and aggregation identities are checked. All data and generated files are in Git-ignored local-data/hourly-weather/ghcnh-2026-12-15/snow-reports-v1/.','',
  '- [Primary annual counts and coverage](primary_annual_snow_counts.csv)',
  '- [All selected-series annual counts](annual_snow_counts_coverage.csv)',
  '- [Dates with selected snow reports](snow_dates_selected_reports.csv)',
  '- [All-record and actual-hour-bin discovery counts](all_records_annual_counts.csv)',
  '- [Snow code/temperature conflicts](snow_code_temperature_conflicts.csv)',
  '- [Original METAR spot checks](raw_metar_spot_checks.csv) and [validation sources/hashes](validation_manifest.json)',
  '- [Snow-related code provenance](snow_related_code_provenance.csv)',
  '- [Full candidate records](snow_candidate_records.csv)',
  '- [Weather code and QC inventory](weather_code_quality_inventory.csv)',
  '- [Year/month/hour availability](year_month_hour_coverage.csv)',
  '- [Recorded count trends](recorded_snow_hour_trends.csv)',
  '- [Positive-year influence](leave_one_positive_year_out.csv)',
  '- [Input hashes](input_manifest.csv) and [verification](verification.json)','',
  'Official code definitions: [NOAA GHCNh present-weather codebook](https://www.ncei.noaa.gov/oa/global-historical-climatology-network/hourly/doc/ghcnh-present-weather-elements.pdf).')
writeLines(report,file.path(out,'REPORT.md'))
