# Tallahassee climate trends

Airport-based evidence on extreme heat and modeled moisture deficit in
Tallahassee, Florida. The observational reference is NOAA station USW00093805.
The project focuses on local climate; wildfire occurrence and prediction are
outside its current scope.

## Current analyses

The [December 26, 2026 project synthesis](climate-summary/REPORT.md) brings
together the important changes and relationships across these analyses,
with a source appendix and explicit coverage and interpretation limits.
See the [synthesis build guide](climate-summary/README.md) for the local PDF,
standalone HTML, figures and evidence tables.

| Analysis | Report | Reproduce from the repository root |
|---|---|---|
| Climate trends per degree of global warming, 1945-2025 | [Annual results and monthly KBDI supplement](warming-normalization/results/REPORT.md) | `Rscript warming-normalization/run_analysis.R` |
| Soil-moisture memory versus airport KBDI | [Matched-date and averaging test](soil-moisture-memory/results/REPORT.md) | `Rscript soil-moisture-memory/run_analysis.R` |
| Freezing lows and cool daytime highs | [Cold-event trends and station-history sensitivity](cold-extremes/results/REPORT.md) | `Rscript cold-extremes/run_analysis.R` |
| Winter warming, 1940-41 through 2025-26 | [Seasonal temperature and cold-event report](winter-warming/results/REPORT.md) | `Rscript winter-warming/run_analysis.R` |
| Calendar timing of the coldest average low/high | [Two 30-winter cohorts, raw and smoothed minima](winter-warming/README.md#calendar-dates-of-the-coldest-averages) | `Rscript winter-warming/calendar_minima.R` |
| Summer temperature means, high-temperature quantiles and hottest calendar dates, 1962-2026 | [Complete summers and two 30-year cohorts](summer-temperature/README.md) | `Rscript summer-temperature/run_analysis.R` |
| Spring and fall calendar-average highs and lows | [1962-1991 versus 1997-2026, shared-axis plots](seasonal-calendar/README.md) | `Rscript seasonal-calendar/plot_spring_fall.R` |
| Hourly airport coverage and fixed-hour selection from March 29, 1961 | [Local-only archive, audit and hourly series](hourly-coverage/README.md) | `Rscript hourly-coverage/select_hourly.R` after download and audit |
| Winter means from hourly observations, 1961-62 onward | [Completeness, weighted means and comparisons](hourly-coverage/README.md#compute-winter-means-through-time) | `Rscript hourly-coverage/winter_means.R` after selection |
| Hottest/coldest summers and winters from hourly observations | [Seasonal rankings with coverage flags](hourly-coverage/README.md#rank-hottest-and-coldest-summers-and-winters) | `Rscript hourly-coverage/seasonal_temperature_rankings.R` after winter means |
| Winter warming by clock hour, 1961-62 onward | [Matched winters and paired hour comparisons](hourly-coverage/README.md#compare-warming-at-each-clock-hour) | `Rscript hourly-coverage/winter_hour_trends.R` after winter means |
| Snow-bearing hourly reports since March 29, 1961 | [Snow coding, annual counts and reporting limitations](hourly-coverage/README.md#count-snow-bearing-reports) | `Rscript hourly-coverage/snow_reports.R` after selection and codebook download |
| Calendar timing of thunderstorm reports | [Hourly and daily frequencies with circular smoothing](hourly-coverage/README.md#calendar-timing-of-thunderstorm-reports) | `Rscript hourly-coverage/calendar_thunder.R` after selection and codebook download |
| Calendar-day dew point climatology | [Annual cycle, monthly distributions and hour-of-day means](hourly-coverage/README.md#dew-point-climatology) | `Rscript hourly-coverage/dewpoint_climatology.R` after selection |
| Airport versus global monthly temperature, controlling time trends | [Calendar-month correlations and conditional warm proportions](global-temperature/README.md) | `Rscript global-temperature/run_analysis.R` after global source download |
| Tallahassee temperature-anomaly counterparts | [Spatial negative-correlation search and split-period checks](global-temperature/README.md#temperature-anomaly-counterparts-statistical-antipode-exploration) | `Rscript global-temperature/temperature_antipode.R` after gridded source download |
| Tallahassee precipitation-anomaly counterparts | [Land precipitation search, skewness and split-period checks](global-precipitation/README.md) | `Rscript global-precipitation/run_analysis.R` after GPCC download |
| Calendar cycle of daily maximum reported winds since 1961 | [Sustained-wind and conditional reported-gust curves](hourly-coverage/README.md#calendar-cycle-of-daily-maximum-reported-winds) | `Rscript hourly-coverage/wind_calendar.R` |
| Calendar daily maximum sustained winds, early and later epochs | [1962-1991 versus 1997-2026 with sampling sensitivity](hourly-coverage/README.md#compare-early-and-later-wind-epochs) | `Rscript hourly-coverage/wind_calendar_epochs.R` after pooled wind analysis |
| Seasonal hourly wind-direction frequencies | [Four-panel wind roses with calm-report percentages](hourly-coverage/README.md#seasonal-wind-roses) | `Rscript hourly-coverage/wind_roses_panel.R` after pooled wind analysis |
| Corrected full-record seasonal wind roses | [Applequist proportionate binning, 16 compass sectors](hourly-coverage/README.md#corrected-full-record-16-sector-roses) | `Rscript hourly-coverage/wind_rose_correction.R` after seasonal roses |
| Direction-rounding audit and modern wind roses | [Cardinal-sector bias and aligned 30-degree bins](hourly-coverage/README.md#direction-rounding-and-cardinal-sector-bias) | `Rscript hourly-coverage/wind_direction_resolution.R` after seasonal roses |
| Annual precipitation from daily observations | [Complete annual totals, station eras and trend checks](annual-rainfall/README.md) | `Rscript annual-rainfall/run_analysis.R` after daily snapshot download |
| Ten driest and wettest calendar years, 1961 onward | [Complete-year rainfall rankings and exclusions](annual-rainfall/README.md#rank-driest-and-wettest-years) | `Rscript annual-rainfall/rank_years.R` after annual totals |
| Quantile trends in annual precipitation, 1962–2025 | [Median and upper-percentile regressions](annual-rainfall/README.md#quantile-regression-of-annual-totals) | `Rscript annual-rainfall/run_quantile_analysis.R` after annual totals |
| Preserved 2026 extreme-heat extension | [Heat study report](extension-2026/REPORT.md) | `python3 extension-2026/run_analysis.py` |

The warming-normalization report expresses annual mean moisture deficit and
annual hot-day/night counts relative to the historical global warming rate.
Its KBDI/GISTEMP snapshots are included; the neighboring drought repository is
not required. See its [input and dependency guide](warming-normalization/README.md).
These are descriptive ratios, not causal attribution or future climate sensitivity.

Hot days have maximum temperature at least 100 F; hot nights have daily minimum
at least 77 F. KBDI is a modeled water-equivalent moisture deficit, not a measured
annual water-loss flux or a citywide soil-moisture survey. Annual KBDI eligibility
ends in 2024; the 2025 weather gap and spin-up exclusion are documented in the report.

**Heat extension cutoff:** October 18, 2026. Its 2026 counts use the explicit
assumption of no additional primary-threshold events after that date. This is
the preserved October analysis, not a complete December 2026 weather refresh.
The extension has not undergone peer review. Source snapshots, original frozen
validation models and documented repairs are retained unchanged.

## Repository layout

| Directory | Contents |
|---|---|
| `climate-summary/` | Project synthesis, evidence extraction and document builders; generated report formats and figures stay in Git-ignored `local-data/` |
| `warming-normalization/` | Current R analysis, frozen inputs and generated results |
| `soil-moisture-memory/` | Independent measured-moisture comparison, matched dates and trailing averages |
| `cold-extremes/` | Annual freezing-low and cool-high counts, trends and source checks |
| `winter-warming/` | Complete winter temperatures and cold-event counts, station eras and coverage checks |
| `summer-temperature/` | Summer means, high-only quantile trends and calendar peaks; generated data and results stay in Git-ignored `local-data/` |
| `seasonal-calendar/` | Spring and fall calendar-mean plots; new observations and generated figures stay in Git-ignored `local-data/` |
| `hourly-coverage/` | Hourly download, audit, selection and winter-mean scripts; data and generated outputs stay in Git-ignored `local-data/` |
| `annual-rainfall/` | Daily precipitation download, completeness and annual-trend scripts; new data and results stay in Git-ignored `local-data/` |
| `global-temperature/` | Detrended airport/global monthly correlations, conditional warm proportions and source sensitivities; downloaded data and outputs stay in Git-ignored `local-data/` |
| `global-precipitation/` | Monthly rainfall counterpart maps, GPCC source checks, skewness and discovery/validation; sources and outputs stay in Git-ignored `local-data/` |
| `extension-2026/` | Reproducible heat extension, snapshots and results |
| `docs/` | [Repository map](docs/REPOSITORY_MAP.md), [annual update guide](docs/ANNUAL_UPDATE.md), [cleanup record](docs/CLEANUP.md) |
| `archive/` | Older exploratory notebooks and publication-era figures |

The historical ANF wildfire application and full KBDI weather/index pipeline
remain in the separate `../KBDI/` checkout; this cleanup does not modify it.
The analysis runners are offline reproductions, not combined annual updaters.

## Original study

Elsner & Elsner (2019), *More hots: Quantifying upward trends in the number of
extremely hot days and nights in Tallahassee, Florida, USA: 1892-2018*.
[Paper](https://doi.org/10.1002/joc.6308).

The exact original [notebook snapshot](extension-2026/data/hot-days-original.Rmd)
and [daily source snapshot](extension-2026/data/TLH_SOD1892-original.csv) are
preserved in the heat extension. Duplicate root copies were removed. Original
figures and older exploratory material are retained under [archive](archive/README.md).
The legacy notebook is historical source material, not the current offline runner;
it includes old external data/package dependencies and relative filenames.
