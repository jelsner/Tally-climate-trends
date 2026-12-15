# Coverage figures and report are local-only, beside the detailed audit tables.
library(ggplot2)
theme_set(theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank()))
nearest_hours <- nearest[,.(Coverage=sum(Temp>0)/.N),by=.(Year,Hour)]
plotdata <- rbindlist(list(
  byhour[,.(Year,Hour,Coverage=TemperatureCoverage,Measure='Temperature: actual timestamp hour bin')],
  nearest_hours[,.(Year,Hour,Coverage,Measure='Temperature: within 15 minutes of nearest clock hour')]))
plotdata[,Measure:=factor(Measure,levels=c('Temperature: actual timestamp hour bin',
  'Temperature: within 15 minutes of nearest clock hour'))]
p <- ggplot(plotdata,aes(Year,Hour,fill=Coverage))+geom_tile()+
  facet_wrap(~Measure,ncol=1)+scale_fill_viridis_c(limits=c(0,1),labels=function(x)paste0(round(100*x),'%'))+
  scale_y_continuous(breaks=c(0,6,12,18,23))+
  geom_vline(xintercept=1996.25,color='white',linetype='dashed',linewidth=.4)+
  labs(title='Tallahassee airport: coverage by year and hour',
    subtitle='March 29, 1961 onward; fixed EST (UTC-5); two ways to assign measured reports to hours',
    x='Year (1961 and latest year are partial)',y='Local standard-time hour',fill='Coverage',
    caption='Each hour can count once, regardless of how many reports occurred. Dashed: 1996 ASOS transition.\nNearest-hour assignment changes time labels; it does not fill missing observations.')
ggsave(file.path(out,'coverage_year_hour.png'),p,width=11,height=7,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
p <- ggplot(bymonth,aes(Year,Month,fill=TemperatureCoverage))+geom_tile()+
  scale_fill_viridis_c(limits=c(0,1),labels=function(x)paste0(round(100*x),'%'))+
  scale_y_continuous(breaks=1:12,labels=month.abb)+
  labs(title='Temperature coverage by year and month',x='Year',y=NULL,fill='Coverage',
    subtitle='Available temperature in actual timestamp hour bins; all 24 hours expected each included day',
    caption='March 1961 begins on March 29. The audit ends with the last completed EST day before the release date.')
ggsave(file.path(out,'coverage_year_month.png'),p,width=11,height=4.8,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
nm <- nearest[,.(Coverage=sum(Temp>0)/.N),by=.(Year,Month)]
p <- ggplot(nm,aes(Year,Month,fill=Coverage))+geom_tile()+
  scale_fill_viridis_c(limits=c(0,1),labels=function(x)paste0(round(100*x),'%'))+
  scale_y_continuous(breaks=1:12,labels=month.abb)+
  labs(title='Temperature coverage by year and month: nearest-hour assignment',x='Year',y=NULL,fill='Coverage',
    subtitle='Measured temperatures within 15 minutes of the closest clock hour; fixed EST (UTC-5)',
    caption='No gap filling. Recent empty hours beyond the source end include archive-update lag.')
ggsave(file.path(out,'coverage_year_month_nominal.png'),p,width=11,height=4.8,dpi=180,bg='white',
  device=grDevices::png,type=if(capabilities('aqua'))'quartz' else getOption('bitmapType'))
pct <- function(x)sprintf('%.2f%%',100*x)
ny <- fread(file.path(out,'nearest_clock_hour_by_year.csv'))
yearcompare <- merge(byyear[,.(Year,ExpectedHours,TemperatureCoverage)],ny,by=c('Year','ExpectedHours'))
periods <- list('1961 (March 29 onward)'=c(1961,1961),'1962-1972'=c(1962,1972),
  '1973-1989'=c(1973,1989),'1990-1995'=c(1990,1995),'1996-1999'=c(1996,1999),
  '2000-2025'=c(2000,2025),'2026 (through December 14)'=c(2026,2026))
periodtable <- rbindlist(lapply(names(periods),function(label) {
  yr <- periods[[label]];a <- byyear[Year>=yr[1]&Year<=yr[2]]
  n <- ny[Year>=yr[1]&Year<=yr[2]]
  data.table(Period=label,ExpectedHours=sum(a$ExpectedHours),
    TemperatureActual=sum(a$temperature_Present)/sum(a$ExpectedHours),
    TemperatureNominal=sum(n$NearClockTemperatureHours)/sum(n$ExpectedHours),
    TemperatureNominalNotRejected=sum(n$NearClockAcceptedHours)/sum(n$ExpectedHours))
}))
fwrite(periodtable,file.path(out,'coverage_period_summary.csv'))
variables <- data.table(Variable=VARIABLES,
  Hours=vapply(VARIABLES,function(v)sum(grid[[paste0(v,'_Present')]]>0),numeric(1)),ExpectedHours=nrow(grid))
variables[,Coverage:=Hours/ExpectedHours]
fwrite(variables,file.path(out,'variable_hour_coverage_overall.csv'))
internal <- ng[ArchiveTail==FALSE][order(-Hours)]
selectedyear <- yearcompare[Year %in% c(1961,1962,1976,1987,1996,1997,1998,1999,2025,2026)]
report <- c('# Tallahassee airport hourly-report coverage audit','',
  paste('Station: USW00093805. Snapshot release:',release),
  paste('Window:',summary$audit_start_est,'through',summary$audit_end_est,'fixed EST (UTC-5).'),'',
  sprintf('Downloaded archive: %s bytes. Original station records are retained unchanged in the local, Git-ignored directory.',
    format(file.info(rawfile)$size,scientific=FALSE,big.mark=',')),'',
  sprintf('The audit contains %s harmonized station/timestamp records spanning %s expected hour bins. Any-record coverage is %s; temperature-present coverage is %s; temperature not rejected under the audited flag rules covers %s.',
    format(summary$raw_records,big.mark=','),format(summary$expected_hours,big.mark=','),
    pct(summary$report_hours/summary$expected_hours),pct(summary$temperature_hours/summary$expected_hours),
    pct(summary$temperature_not_rejected_hours/summary$expected_hours)),'',
  paste('Last report in the requested window (UTC):',summary$last_report_in_window_utc),
  paste('Latest observation anywhere in the downloaded archive (UTC):',summary$archive_last_utc),'',
  sprintf('**Temperature coverage is %s when observations within 15 minutes of a nominal clock hour are counted.** This is a timestamp-assignment sensitivity, not interpolation. The corresponding actual-hour-bin coverage is %s. There are %s unique timestamps and %d excess duplicate timestamp records.',
    pct(summary$nearest_clock_temperature_hours/summary$expected_hours),
    pct(summary$temperature_hours/summary$expected_hours),format(summary$unique_timestamps,big.mark=','),
    summary$duplicate_excess_records),'',
  '## Main findings','',
  '- The archive provides a nearly complete hourly temperature record from the requested start. Beginning March 29, 1961, there are 6,672 expected hours for the remainder of that year, with temperature in 6,671 actual or nominal hour bins. The missing temperature is not filled.',
  '- Reporting-time conventions matter around the 1996 ASOS transition. In 1997, actual hour bins show only 86.82% temperature coverage, while nearest-clock-hour assignment shows 99.99%. Four local hours (00, 06, 12, 18) account for most of the apparent holes. These should not be interpreted as long instrument outages without checking timestamp conventions.',
  '- Older routine reports are predominantly on the hour; modern temperature reports are predominantly around minute 52 or 53 UTC. The minute-distribution and report-type tables preserve the changes. Do not average every raw row equally: special and subhourly reports vary with weather and observing practice.',
  sprintf('- The downloaded object was last modified on December 12, 2026, but its latest report is December 9 at 13:53 EST. The %d empty actual-hour bins from December 9 at 14:00 through December 14 at 23:00 are beyond the source end. They are flagged as an archive tail, rather than automatically attributed to station failure.',summary$archive_tail_hours),
  sprintf('- The longest internal nominal-temperature gap is %d hours, from %s through %s EST. Other gaps, their timing and their lengths are retained in the missing-run tables.',internal$Hours[1],internal$StartEST[1],internal$EndEST[1]),
  '- Quality screening changes total temperature coverage only slightly, but the complete flag/source inventory is retained. The category "not rejected" includes present, unflagged or gross-limit-checked observations and must not be called uniformly fully tested data.','',
  '| Period | Actual-bin temperature coverage | Nearest-hour temperature coverage | Nearest-hour not rejected |',
  '|---|---:|---:|---:|',
  sprintf('| %s | %s | %s | %s |',periodtable$Period,pct(periodtable$TemperatureActual),
    pct(periodtable$TemperatureNominal),pct(periodtable$TemperatureNominalNotRejected)),'',
  'Selected annual details (partial-year denominators are explicit in the CSV):','',
  '| Year | Expected hours in audit window | Actual-bin temperature coverage | Nearest-hour temperature coverage |',
  '|---|---:|---:|---:|',
  sprintf('| %d | %s | %s | %s |',selectedyear$Year,
    format(selectedyear$ExpectedHours,big.mark=','),pct(selectedyear$TemperatureCoverage),
    pct(selectedyear$NearClockTemperatureCoverage)),'',
  '## Variable availability','',
  '| Variable | Actual hour bins with a value | Coverage |','|---|---:|---:|',
  sprintf('| %s | %s | %s |',variables$Variable,format(variables$Hours,big.mark=','),pct(variables$Coverage)),'',
  'These are per-variable availability measures, not a claim of comparable measurement methods or continuous independent rainfall totals. For example, legacy aggregate cloud fields and newer layer fields need a combined harmonization before interpreting a cloud trend.','',
  '## Coverage figures','',
  '![Year and hour](coverage_year_hour.png)','',
  '![Year and month](coverage_year_month.png)','',
  '![Year and month with nearest-hour assignment](coverage_year_month_nominal.png)','',
  '## Interpretation and audit rules','',
  '- NOAA GHCNh harmonizes multiple source reports into station/timestamp rows. Row totals are not necessarily original message totals, and different variables in one row may come from different sources.',
  '- Original timestamps are UTC. The primary audit uses fixed UTC-5 EST, with no daylight-saving clock changes. The start is midnight local standard time on March 29, 1961; station metadata do not identify the exact hour of that relocation.',
  '- Actual timestamps are placed in their containing clock hour. Multiple or special reports cannot raise hour coverage above 100%. A separate sensitivity requires observations within 15 minutes of the nearest clock hour; this exposes shifts such as on-the-hour versus :53 reporting.',
  '- Coverage uses expected calendar hours, including hours with no record. Partial 1961 and the latest year are labeled, and no future time after the audit cutoff enters the denominator.',
  '- Temperature-present coverage requires a finite numeric value other than -9999. Blank QC is not proof that checks were run. The not-rejected comparison screens six core variables for documented GHCNh lowercase failure flags and source-specific legacy failures. Unrecognized combinations remain unclassified; they are not silently accepted.',
  '- Legacy source groups have different numeric QC meanings. In sources 313/314/315/322/335/343/344/346, flags 2/3/6/7 are rejected, while 9 can accompany a present gross-limit-checked value. In sources 220/221/222/223/347/348, flags 2/3/5 are rejected. Numeric availability for precipitation, RH and clouds is tabulated without claiming a universal QC screen.',
  '- Temperature FM15, FM16 and non-FM16 coverage are separate. Non-FM16 does not guarantee routine-only reporting because legacy SAO reports can include specials.',
  '- Precipitation presence is an availability indicator, not evidence of a complete independent hourly rainfall total. Accumulation and special-report conventions require a separate audit before summing rainfall. Humidity may be derived.',
  '- No missing hours are filled and no trends are fitted. This audit alone does not establish an unbiased hourly mean-temperature series.',
  '- Metadata coordinates in the GHCNh inventory are retained as supplied. They must not be treated as a dated station relocation history; the existing HOMR history and 1996 observing transition remain relevant.','',
  '## Files','',
  '- [Annual coverage](coverage_by_year.csv)',
  '- [Year/month coverage](coverage_by_year_month.csv)',
  '- [Year/hour coverage](coverage_by_year_hour.csv)',
  '- [Year/month/hour coverage](coverage_by_year_month_hour.csv)',
  '- [Month/hour pooled coverage](coverage_by_month_hour.csv)',
  '- [Report minute distributions](report_minutes_by_year.csv)',
  '- [Temperature report types and sources](temperature_report_types_sources_by_year.csv)',
  '- [Source station identifiers](temperature_source_stations_by_year.csv)',
  '- [Quality-code inventory](quality_code_inventory.csv)',
  '- [Nearest clock-hour sensitivity](nearest_clock_hour_by_year.csv)',
  '- [Nearest year/month/hour coverage](nearest_clock_hour_by_year_month_hour.csv)',
  '- [Missing-hour runs](missing_hour_runs.csv)',
  '- [Nearest-clock missing runs](nearest_clock_missing_runs.csv)',
  '- [Period summary](coverage_period_summary.csv)',
  '- [Daily hour counts](daily_hour_coverage.csv)',
  '- [Hourly coverage grid](hourly_coverage_grid.csv.gz)',
  '- [Machine-readable summary](audit_summary.json)','',
  '## What this permits next','',
  'The archive is suitable for developing a consistently sampled hourly temperature series, subject to explicit timestamp, flag and source rules. Use at most one selected temperature per nominal hour, compare routine-only versus all eligible reports, and retain complete-hour coverage audits by winter and time of day. The nearest-hour result is a coverage measure only; it does not establish which observation to choose when several are near a clock hour or correct timestamp errors in a source. Further winter means should be compared against the preserved daily-extrema midpoint analysis rather than assumed equivalent.','',
  'Reproduce from the repository root: `python3 hourly-coverage/download.py`, then `Rscript hourly-coverage/run_audit.R`. All downloads and audit outputs reside below `/local-data/`, which is excluded by the repository .gitignore. The scripts, README and ignore rule can be versioned. No remote Git operation is performed.')
writeLines(report,file.path(out,'REPORT.md'))
