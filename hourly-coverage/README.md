# Airport hourly observations, temperature trends and snow reports

This module downloads and audits NOAA GHCNh `USW00093805`, beginning at
**March 29, 1961, 00:00 local standard time (EST, UTC-5)**. Subsequent steps
select one observation per clock hour and compute winter means under fixed
completeness rules. Missing hourly observations are never filled.

All downloaded observations, documentation, manifests, intermediate files,
detailed audit tables, plots and the generated report are saved under:

```text
local-data/hourly-weather/ghcnh-2026-12-15/
```

The repository `.gitignore` excludes the entire `/local-data/` directory.
The downloader verifies that its destination is ignored and untracked before
writing. No downloaded data are staged or pushed. Scripts and this README can
be versioned independently of the approximately 802 MB station archive.

## Reproduce the saved snapshot

Run from the repository root:

```sh
python3 hourly-coverage/download.py
Rscript hourly-coverage/run_audit.R
```

The downloader requires Python 3 standard-library modules, system `curl`, and
Git. It uses curl's normal certificate verification. An existing snapshot is
verified by SHA256 and is not overwritten or refreshed. On initial download,
the archive size and single-object MD5 ETag are checked against NOAA's saved
object listing. Temporary downloads use a `.partial` suffix and become final
files only after curl succeeds. HTTP headers, source URLs, object modification
time and source hashes are retained locally.

The audit requires R, data.table, ggplot2 and jsonlite. No automatic package
installation or remote source refresh occurs during the R analysis. It verifies
the raw snapshot before reading. The generated report is:

```text
local-data/hourly-weather/ghcnh-2026-12-15/audit/REPORT.md
```

The snapshot source object was last modified December 12, 2026 and contains
reports through December 9, 2026 at 18:53 UTC (13:53 EST). The requested audit
window ends December 14, 2026 at 23:59:59 EST, the last completed local day before
this release. Hours beyond the source end are identified as an archive tail;
they are not automatically classified as instrument outages. The full raw
period-of-record file includes earlier observations, while every audit table
starts at the requested March 29, 1961 boundary.

## Audit definitions

- Original timestamps remain UTC. Year, month and hour summaries use fixed
  UTC-5, without daylight-saving transitions.
- GHCNh rows are harmonized station/timestamp records. The original messages
  and variable sources may have been combined by NOAA. A row is not necessarily
  one independent complete original weather report.
- Main hour bins contain each report's actual timestamp. A second view assigns
  measured observations within 15 minutes of the nearest clock hour. Multiple
  reports in one hour count once for coverage. No artificial values are created.
- Summaries distinguish any record, available temperature, source-aware
  not-rejected core variables, report type, report minute and other variable
  availability. Blank flags do not establish that checks ran.
- QC handling follows the downloaded GHCNh v1.1.0 documentation. Lowercase flags
  reject the six core variables. Legacy source groups have different numeric
  codes, notably code 5; code 9 is not automatically a missing value. Unknown
  combinations are unclassified. The full code inventory remains available.
- Precipitation and cloud availability do not establish complete independent
  hourly totals or a consistent cloud measure. Humidity can be derived.
- The 1961 and latest calendar-year summaries are partial and have explicit
  expected-hour denominators. Missing rows are represented in the expected
  calendar, not dropped from the denominator.

## Main output tables

All files below are in the local `audit/` directory:

| File | Content |
|---|---|
| `coverage_by_year.csv` | Annual counts and coverage |
| `coverage_by_year_month.csv` | Monthly counts and coverage |
| `coverage_by_year_hour.csv` | Diurnal coverage for each year |
| `coverage_by_year_month_hour.csv` | Full year × month × hour audit |
| `coverage_by_month_hour.csv` | Pooled month/hour pattern |
| `nearest_clock_hour_by_year.csv` | Timestamp-assignment comparison |
| `nearest_clock_hour_by_year_month_hour.csv` | Full nominal-hour audit |
| `report_minutes_by_year.csv` | Reporting minute and frequency changes |
| `temperature_report_types_sources_by_year.csv` | Variable-specific types and sources |
| `quality_code_inventory.csv` | Codes, source groups and screening status |
| `missing_hour_runs.csv` | Actual-bin gap runs, with archive-tail indicator |
| `nearest_clock_missing_runs.csv` | Nominal-hour gap runs |
| `hourly_coverage_grid.csv.gz` | One row per expected actual hour |
| `verification.json` | Calendar, source, aggregation and storage checks |

The report explains why the apparent 1996-1999 hour-bin holes are largely
timestamp alignment rather than long gaps in the observation sequence.

## Select one observation per clock hour

After the saved download and audit exist, run:

```sh
Rscript hourly-coverage/select_hourly.R
```

The fixed [selection design](SELECTION_DESIGN.md) selects the nearest
QC-eligible temperature within 15 minutes of a fixed-EST clock hour, excluding
explicit FM16 and SAOSP specials. Ties follow fixed report/source-aware quality
priorities and original observation time/identity. Temperature magnitude is
never a ranking criterion. Legacy SAO can mix routine and special reports, so
the main series is not described as purely routine throughout its history.

Comparisons allow specials, tighten the tolerance to 10 minutes, or restrict
report types to identified WMO routine formats. Full candidate ranks, matched-
hour differences and provenance for unusually large differences are retained.
The strict routine-type diagnostic cannot supply historical observations that
used different report codes.

All selection products are local-only under:

```text
local-data/hourly-weather/ghcnh-2026-12-15/selection-v1/
```

The primary dataset is `hourly_temperature_primary.csv.gz`, with one row for
every expected hour, including explicit missing rows. It retains original and
nominal timestamps, offsets, raw Celsius values, Fahrenheit conversion, flags,
sources and raw row IDs. `weather_at_primary_selected_times.csv.gz` copies other
weather variables at those selected raw timestamps, with their own metadata;
their quality is not guaranteed by the temperature screen.

For example, read the primary series in R with:

```r
library(data.table)
h <- fread(
  "local-data/hourly-weather/ghcnh-2026-12-15/selection-v1/hourly_temperature_primary.csv.gz",
  colClasses = c(NominalEST="character", ActualEST="character")
)
```

Use `TargetEpoch` and `ActualEpoch` (seconds since the Unix epoch, UTC) for
unambiguous time arithmetic. EST text columns are fixed-UTC-5 display labels;
do not reinterpret them as UTC or daylight-saving-aware civil time.

The selection report is `selection-v1/REPORT.md`. Coverage is provided by year,
month and hour, together with strict daily/winter completeness. No gaps are
filled and no winter means or trends are fitted at this selection step.

## Compute winter means through time

After selection, run:

```sh
Rscript hourly-coverage/winter_means.R
```

The [winter-mean design](WINTER_MEANS_DESIGN.md) was saved before inspecting
these winter means. A primary eligible winter requires at least 99% of all
expected hours, 98% in every month, 90% in every month × clock-hour cell, and
no missing run longer than six hours. Strict 100% and relaxed 95% rules are
retained as sensitivities rather than chosen by the fitted warming rate.

Within each month, the 24 observed clock-hour cell means receive equal weight;
months receive calendar-day weights. This controls uneven sampling, but still
assumes observed days represent missing days within each cell. The runner
compares the available-hour mean, fixed 12-hour day/night blocks, November-March,
alternative hourly selections, and the preserved daily-extrema midpoint on
matched winters. Trend uncertainty uses actual calendar-year lags even when
winters are excluded. The earlier daily analysis remains unchanged.

All detailed products remain local-only in:

```text
local-data/hourly-weather/ghcnh-2026-12-15/winter-means-v1/
```

`REPORT.md` contains figures, completeness counts, exclusions, seasonal and
block means, trend estimates and sensitivity comparisons.
`winter_means_coverage.csv` retains all 65 candidate winters ending 1962-2026,
with explicit ineligibility and missing seasonal means under failed rules.
`trend_estimates.csv` includes all comparisons and covariance-lag checks.
Hashes, synthetic and real-data verification, and the R session are saved
alongside them. The runner verifies the existing raw snapshot without a refresh
and refuses changed analysis inputs within this release.

## Rank hottest and coldest summers and winters

After hourly selection and the winter means have been saved, run:

```sh
Rscript hourly-coverage/seasonal_temperature_rankings.R
```

Ranks use all-hour, clock-balanced seasonal means from the primary hourly
temperature selection. Summers are June-August, 1961-2026; winters are
December-February, 1961-62 through 2025-26, labelled by ending year.
The unfinished 2026-27 winter is excluded. No daily-extrema means are used.

The main descriptive lists include all completed seasons and flag those that
fail the earlier primary completeness criteria. Available-observation means
are computed with the same equal clock-hour/month weighting as before, without
filling missing temperatures. Every season has observations in all 72
month/hour cells. Flagged estimates and their ranks remain provisional.
The earlier winter trend analysis and its eligibility rules are unchanged.

Separate eligible-only rankings retain the original 99% season, 98% month,
90% month/hour and six-hour-gap requirements. Strict/relaxed coverage and
alternative hourly selections are saved as sensitivities. All DJF means and
eligibility are checked against the preceding winter analysis.

All generated files stay under Git-ignored
`local-data/hourly-weather/ghcnh-2026-12-15/season-rankings-v1/`.
`top_ten_summers_and_winters.csv` and `REPORT.md` provide the main lists;
`top_ten_primary_eligible_seasons.csv` provides the eligible-only comparison.
The full seasonal coverage, available-observation means, rankings and provenance
are retained beside them. Rankings use unrounded means; displayed rounding
can hide small differences and is not evidence of a statistically distinct rank.

For the accompanying complete-calendar-year precipitation rankings, run
`Rscript annual-rainfall/rank_years.R` after the daily rainfall analysis.
See [driest/wettest year rankings](../annual-rainfall/README.md#rank-driest-and-wettest-years).
Rainfall totals use daily observations, independently of these hourly
temperature means.

## Compare warming at each clock hour

After winter means have been computed, run:

```sh
Rscript hourly-coverage/winter_hour_trends.R
```

The [clock-hour design](WINTER_HOUR_TRENDS_DESIGN.md) uses the same eligible
winters for all 24 hours. Each winter/hour mean weights monthly cell means by
calendar days, so the average across hours recovers the earlier seasonal mean.
The main scope remains December-February, beginning with winter 1961-62, with
November-March and the existing selection/completeness rules as sensitivities.

The runner ranks descriptive °F/decade estimates, saves pointwise and
simultaneous uncertainty, and fits all 276 paired within-winter hour contrasts
with a Holm correction. A largest point estimate alone does not identify a
uniquely fastest-warming hour. Counts and rankings under each sensitivity are
saved so changing the winter sample remains visible.

The report, figure, ranked table, winter/hour means, pairwise tests and hashes
stay in Git-ignored
`local-data/hourly-weather/ghcnh-2026-12-15/winter-hour-trends-v1/`.

## Count snow-bearing reports

Run after the frozen selection exists and the NOAA present-weather codebook is
saved as `local-data/hourly-weather/ghcnh-2026-12-15/ghcnh-present-weather-elements.pdf`:

```sh
Rscript hourly-coverage/snow_reports.R
```

The [snow-report design](SNOW_REPORTS_DESIGN.md) uses calendar years, with
partial 1961 and 2026 tabulated separately. Snow, rain/snow mixtures and snow
showers are decoded in the distinct MW/AW/AU namespaces. The previous selected
timestamps remain the primary sample; multiple channels at one timestamp
count once. Source-QC-only counts and a loose air-temperature consistency
screen are both retained, along with all rejected candidates and conflicts.

Annual, monthly and clock-hour coverage distinguish available observations,
nonblank weather codes, and zero snow detections. A zero is not certified
snow-free weather. Changing weather coding and automated reports prevent a
straightforward climatic interpretation of recorded snow-hour trends.
Negative-binomial annual count models, any-snow-year logistic models,
selection/definition comparisons and positive-year influence are descriptive.

All outputs, figures and the report stay local-only under
`local-data/hourly-weather/ghcnh-2026-12-15/snow-reports-v1/`. The main table is
`primary_annual_snow_counts.csv`. Original METAR spot checks for three periods
are cached there separately, with URLs and hashes in `validation_manifest.json`.
`python3 hourly-coverage/validate_snow_metars.py` verifies the cached texts and
matches exact timestamps or reports within 10 minutes, retaining the offsets.
If the validation cache exists, the R runner also verifies it. This checks
transmitted code content, not snowfall on the ground, and never replaces the
main observations. Download URLs for the codebook and validation files are
preserved in the saved manifests; existing snapshots are not refreshed.

## Calendar cycle of daily maximum reported winds

```sh
Rscript hourly-coverage/wind_calendar.R
```

The [wind-calendar design](WIND_CALENDAR_DESIGN.md) pools the record from
March 29, 1961 onward and averages each day's maximum reported wind speed
by calendar date. It does not fit trends or divide the sample into epochs.
The main plot uses thin raw calendar means and thick circular 31-day averages,
with December/January wrapping and February 29 omitted from the common axis.
Native m/s is converted to mph.

Days require source-QC-accepted sustained wind in at least 20 distinct EST
hours, with at least four in each six-hour block. All accepted reports on
those days supply the daily maximum; the value is a report maximum rather
than a continuously monitored daily peak. Source QC, report types and averaging
durations are retained in the audits. Fixed-hour and 18/24-hour coverage
sensitivities accompany the primary curve.

Gusts occur in a separate panel averaging maxima only over qualifying days
with an actual accepted gust report. Their available span begins in 1965;
missing gusts are never zero-filled or replaced by sustained wind. This is a
conditional reported-gust-day curve, not an all-day maximum-gust climatology.
Both panels use mph with separate vertical ranges for readability.

All new files remain in Git-ignored
`local-data/hourly-weather/ghcnh-2026-12-15/wind-calendar-v1/`. Main files are
`annual_calendar_daily_maximum_wind.png`, `annual_calendar_wind_curves.csv`,
`daily_reported_wind_maxima.csv` and `REPORT.md`. Coverage counts, quality/source
inventories, largest retained reports, sensitivity tables and provenance are
saved alongside them. Earlier selection, winter and snow products are unchanged.

### Compare early and later wind epochs

After the pooled wind analysis, run:

```sh
Rscript hourly-coverage/wind_calendar_epochs.R
```

This separate plot compares daily maximum reported sustained winds for
1962-1991 versus 1997-2026, using the temperature-comparison calendar years.
It includes thin raw means and thick circular 31-day means, with no gusts.
Qualifying values per calendar date range from 28-30 earlier and 27-30 later;
the 2026 hourly sample ends December 8. Missing days are not filled.

A companion plot uses one report per clock hour on days passing both daily
coverage screens. All-report and fixed-hour maxima are also saved for those
same matched dates. The apparent summer increase is strongly sensitive to
report sampling. Instrument, exposure and averaging-duration changes further
limit interpreting this descriptive comparison as a wind-climate trend.

New outputs remain in Git-ignored
`local-data/hourly-weather/ghcnh-2026-12-15/wind-calendar-epochs-v1/`, including
`calendar_daily_maximum_wind_epochs.png`,
`calendar_daily_maximum_wind_epochs_fixed_hour.png`, raw/smoothed curves,
coverage counts, descriptive seasonal differences and `REPORT.md`.
The pooled wind release and its input hashes are preserved unchanged.

## Seasonal wind roses

For the initial summer example, run:

```sh
Rscript hourly-coverage/wind_rose.R --season=summer
```

The plot uses the exact fixed-hour wind-speed selection from `wind_calendar.R`,
joining direction and its separate quality/provenance metadata at the original
raw observation rows. It excludes explicit specials and retains one accepted
wind observation within 15 minutes of each fixed-EST hour. All available hours
in complete calendar-season opportunities are pooled; no daily-maxima coverage
filter or missing-hour imputation is applied.

Sixteen petals show meteorological direction **from** true north, clockwise.
Radial length gives percentage of all selected wind hours, with zero at the
inner circle. The center gives the reported-calm percentage (zero sustained
speed). Variable and unavailable/rejected directions remain separate categories
and are not assigned to north. Petals plus these categories sum to 100%.
There are no speed classes or gusts in this initial directional-frequency plot.
Rounded source directions can produce heaping in the 16-sector bins.

The runner also accepts `spring`, `fall` or `winter`. To generate any missing
seasons and assemble the shared-scale 2 x 2 plot, run:

```sh
Rscript hourly-coverage/wind_roses_panel.R
```

Panel order is spring/summer on top and fall/winter below. All four share the
same radial scale and inner circle, with the calm percentage centered in each.
The earlier summer prototype is preserved. The combined PNG, frequency/coverage
summary tables and provenance are saved in the `four-season-panel-v1/` directory
under `wind-roses-v1/`.

Seasonal boundaries omit incomplete initial spring/winter and the unfinished
winter 2026-27. Individual files stay in Git-ignored
`local-data/hourly-weather/ghcnh-2026-12-15/wind-roses-v1/<season>/`, including
the PNG, direction/category frequency tables, yearly coverage, selected-hour
audit, source hashes and `REPORT.md`. Earlier wind analyses are unchanged.

### Direction rounding and cardinal-sector bias

The original 16-sector roses assign mostly 10-degree reported directions to
22.5-degree bins. This creates unequal support: cardinal bins capture three
reporting values while other bins capture two. Under a uniform direction
distribution this produces a +33% cardinal-bin bias and -11% elsewhere.
That plotting artifact must be distinguished from real directional preferences
or an instrument/observer preference for cardinal directions.

```sh
Rscript hourly-coverage/wind_direction_resolution.R
```

This audit quantifies reporting precision before/since 2000, retains the
rare non-10-degree records, tests the bin mapping on a uniform direction grid,
and redraws the since-2000 seasons with both original 22.5-degree sectors and
aligned 30-degree sectors. Every 30-degree sector has three 10-degree reporting
values; this coarser alternative avoids the particular bin/grid mismatch
without jittering or redistributing observations. Percentages have different
angular support between the two bin widths and should be interpreted accordingly.

Modern spring/summer/fall use 2000-2026; winters cover 2000-01 through 2025-26.
The same fixed-hour samples, calm percentages and denominators apply to both
binning methods. Earlier plots are preserved for provenance. Prefer the aligned
bins when assessing the modern directional distribution.

Outputs stay Git-ignored under `wind-roses-v1/direction-resolution-v1/`, including
`seasonal_wind_roses_since_2000_30deg.png`,
`seasonal_wind_roses_since_2000_16sector.png`, resolution/frequency audits and
`REPORT.md`. The report links NOAA reporting documentation and the primary
papers describing the binning bias.

### Corrected full-record 16-sector roses

```sh
Rscript hourly-coverage/wind_rose_correction.R
```

This runner applies the individual-report proportionate-binning method described
in [Applequist (2012)](https://doi.org/10.1175/JAMC-D-11-0193.1) to the full
seasonal record and restores the familiar 16 compass sectors. Each 10-degree
report is treated as a uniform interval five degrees either side of its center,
with fractional contributions determined by overlap with the 22.5-degree output
sectors. For example, 100 degrees contributes 0.625 to E and 0.375 to ESE.

Non-10-degree directions remain in their original sectors, including legacy
compass-point codes; no unsupported reporting interval is assigned to these
values. Legacy cardinal values are also unchanged because their intervals lie
wholly inside the corresponding output sector. No angular jitter is applied.
This removes the methodological reporting-grid bias under the interval model;
it does not correct instrument, exposure or observer preferences.

All selected hourly samples, complete calendar-season boundaries and calm,
variable and unavailable-direction denominators are preserved. Corrected
directional counts are fractional equivalent hours and sum to the original
directional total. The 2 x 2 plot uses the original full-record radial scale.
Uniform-grid, north-wrap and published-example checks accompany the result.

Outputs stay Git-ignored under
`wind-roses-v1/applequist-proportionate-full-record-v1/`, including
`seasonal_wind_roses_applequist_corrected.png`, original/corrected frequencies,
individual-direction allocation weights, annual precision/sample counts,
`REPORT.md` and provenance checks. Use this corrected full-record figure in
place of the original uncorrected 16-sector comparison; earlier files remain
preserved for provenance.

## Calendar timing of thunderstorm reports

```sh
Rscript hourly-coverage/calendar_thunder.R
```

This analysis decodes all nine present-weather channels at the original
fixed-hour temperature-selected timestamps, counts each hour once, and plots
calendar frequencies of current thunderstorm-coded hours and days. It uses
the existing frozen source from March 29, 1961 onward; no report is selected
or replaced because it contains thunder. The separate `thunder_rules.R` keeps
MW/AW/AU namespaces, vicinity, past-hour and lightning-only codes distinct.
Weather QC uses the existing source-aware legacy rules.

The hourly denominator is all selected hours, including blank weather fields.
The daily denominator requires at least 20 selected hours and four in each
six-hour quarter. Missing or blank reports do not certify thunder-free weather.
Thin curves are raw calendar-day frequencies; thick curves pool events and
observed opportunities across centered circular 31-day windows. February 29
is excluded from the plot and retained in monthly/coverage tables.

The runner retains 15/45-day smoothing, broader vicinity/past-hour definitions,
all-report and tighter-hourly selections, 30-year cohort comparisons, source
and quality inventories, annual coverage and event-code provenance. Reported
peak-window centers are descriptive; no precise timing-change or climate-trend
test is made. Observing-system and encoding changes remain limitations.

Outputs stay Git-ignored under
`local-data/hourly-weather/ghcnh-2026-12-15/calendar-thunder-v1/`, including
`calendar_thunder_frequency.png`, `calendar_thunder_frequencies.csv`,
`monthly_thunder_frequencies.csv`, `descriptive_31_day_peak_windows.csv`,
hourly/daily audits, `REPORT.md` and provenance checks.

## Dew point climatology

```sh
Rscript hourly-coverage/dewpoint_climatology.R
```

This descriptive climatology uses dew points at the existing temperature-primary
fixed-hour timestamps from March 29, 1961 through the frozen December 9, 2026
source tail. Dew point receives its own source-aware legacy and integrated
core-variable QC, and explicit dew point FM16/SAOSP specials are excluded.
No replacement report is sought when dew point is absent or rejected. The raw
source hash, selection code hashes, and cached dew point values and metadata
must agree before computation. Source values are already decimal Celsius.

Each calendar-day mean averages its 24 hour-of-day means with equal weights.
Monthly means use the same clock-hour balance. The calendar curve omits February
29 and shows raw and centered circular 31-day means; monthly tables retain leap
days and give pooled hourly 10th/50th/90th percentiles. A separate heatmap shows
monthly means at each fixed EST hour, without daylight saving time shifts.

All 365 calendar dates have observations at all 24 hours. Missing measurements
are not filled. Coverage tables retain the partial 1961 start and 2026 tail.
Sensitivities restrict the calendar-year bounds to 1962–2025, remove four small
dew-point/air-temperature inconsistencies, compare unbalanced pooled means,
and retain 15/45-day smoothing. Instrument and source changes, including ASOS,
limit homogeneous interpretation; no trend or epoch difference is estimated.

Outputs remain Git-ignored under
`local-data/hourly-weather/ghcnh-2026-12-15/dewpoint-climatology-v1/`, including
`calendar_dewpoint_climatology.png`, `monthly_hourly_dewpoint_climatology.png`,
`calendar_dewpoint_curves.csv`, `monthly_dewpoint_summary.csv`, hourly quality
and coverage audits, `REPORT.md`, manifests and verification checks.

## Sources

- [NOAA GHCNh overview](https://www.ncei.noaa.gov/products/global-historical-climatology-network-hourly)
- [Airport period-of-record file](https://www.ncei.noaa.gov/oa/global-historical-climatology-network/hourly/access/by-station/GHCNh_USW00093805_por.psv)
- [GHCNh documentation](https://www.ncei.noaa.gov/oa/global-historical-climatology-network/hourly/doc/ghcnh_DOCUMENTATION.pdf)
- [Present-weather codebook](https://www.ncei.noaa.gov/oa/global-historical-climatology-network/hourly/doc/ghcnh-present-weather-elements.pdf)
- [Station list](https://www.ncei.noaa.gov/oa/global-historical-climatology-network/hourly/doc/ghcnh-station-list.txt)

The existing HOMR station history still governs relocation interpretation.
Static inventory coordinates are not a dated site history. No claim of perfect
homogeneity or citywide representativeness follows from good time coverage.
