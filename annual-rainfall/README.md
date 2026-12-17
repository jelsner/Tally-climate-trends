# Annual rainfall from daily precipitation

This module sums NOAA GHCN-Daily `USW00093805` precipitation for complete
January-December calendar years. It compares the longer airport-station record
with full years after the 1961 airport move, a 1966-forward gauge-history
sensitivity, and the shorter 1997-forward period. The [design](DESIGN.md) was
fixed before computing annual totals or trends.

Run from the repository root:

```sh
python3 annual-rainfall/download.py
Rscript annual-rainfall/run_analysis.R
```

The downloader uses Python standard-library modules, system curl with normal
TLS verification, and Git. The analysis uses R with data.table, ggplot2 and
jsonlite, plus the existing verified OLS functions in
`winter-warming/statistics.R`. It does not run or alter the earlier winter study.
The Python and independent R parsers compare every native precipitation value
and flag. No package installation occurs in the runners.

## Source and output boundaries

The fresh dated snapshot is separate from the preserved October 2026 heat
inputs. Existing downloads and analysis inputs are hash-verified; they are
not refreshed or silently replaced. Refreshes require a new version.

All new downloaded and generated files remain under Git-ignored:

```text
local-data/daily-weather/ghcnd-2026-12-15/
```

The primary output directory is `annual-rainfall-v1/` inside that snapshot.
Its `REPORT.md` includes figures, annual totals, completeness exclusions,
station/gauge history, uncertainty and sensitivity comparisons. The main
table is `primary_annual_rainfall_inches.csv`; `annual_rainfall_trends.csv`
contains all variants and lag choices. Data and generated products are not
included in a repository clone and are never staged or pushed by these scripts.

## Completeness and supplemental observation

Primary annual totals require all 365/366 daily precipitation amounts, blank
quality flags, and ordinary or trace measurement flags. Native integer tenths
of millimeters are summed before conversion to inches. Missing rain is never
zero-filled or scaled by observed-day coverage. The source is liquid-equivalent
precipitation, which includes melted frozen precipitation.

The source marks some 1946-47 values as missing presumed zero. The main series
excludes those years; an explicit sensitivity accepts only the provider's
zero-valued P flags. The runners stop if multiday precipitation accumulations
or unsupported measurement flags need interval accounting.

A separate ledger documents the sole supplement: August 18, 2025, reported as
a trace in the saved NOAA LCD v2 August daily summary. Its original missing
GHCN-Daily value remains intact. The supplemented month is checked against
the printed 7.18-inch monthly total. The provider-only sensitivity excludes
2025. No temperature repairs are inherited as precipitation observations.

Partial years 1940 and 2026 are displayed with coverage and observed partial
sums but have no annual-total estimate. Complete-year trend fits retain actual
calendar spacing across excluded years. Station history is the separately
preserved October 2026 HOMR snapshot, with metadata gaps stated explicitly.

The source files in `extension-2026/data/` remain required for prior-source
verification, the official supplemental observation and station metadata.

## Quantile regression of annual totals

After the annual analysis has been saved, run:

```sh
Rscript annual-rainfall/run_quantile_analysis.R
```

This separate [quantile design](QUANTILE_DESIGN.md) fits linear trends at the
50th, 75th, 90th and 95th conditional annual-total percentiles for 1962-2025.
All four fits use the same 63 complete years. It additionally requires the
installed R package `quantreg`; it does not install or update packages.

Slope uncertainty uses 9,999 four-calendar-year circular pairs-block bootstrap
draws, with block lengths one and eight as fixed sensitivities. All quantiles
share resampling indices; the missing 2004 calendar position is preserved.
Paired upper-minus-median slope intervals, multiple-comparison bounds,
year influence, solver nonuniqueness and quantile crossings are saved.
Independent optimizers and enumeration of two-point lines check the main
quantile objective minima. The 95th-percentile fit is particularly sensitive
to the few observed extremely wet years; its inference remains approximate.

Outputs stay Git-ignored in the snapshot's `annual-quantiles-v1/` sibling
directory. `quantile_trend_estimates.csv` is the main table and `REPORT.md`
contains plots, assumptions, uncertainty and sensitivity comparisons. Full
bootstrap indices and coefficients are saved for reproducibility. The earlier
annual totals, OLS results and data inputs remain unchanged.

## Rank driest and wettest years

After the annual totals have been saved, run:

```sh
Rscript annual-rainfall/rank_years.R
```

This separate script complements the hourly summer/winter temperature rankings
with the ten driest and ten wettest calendar years from 1961 onward. It uses
complete daily precipitation totals rather than overlapping hourly accumulations.
It rechecks coverage and native integer totals against the saved daily audit,
then ranks before rounding to inches. No source or preceding report is changed.

The current release includes 64 complete years, 1961-2025. The year 2004 is
excluded for three missing daily amounts; 2026 is unfinished. The year 1961
spans the March airport move and is flagged. The previously documented official
2025 trace supplement remains in the primary total. Provider-only and
1962-forward sensitivity rankings are also saved.

All generated products stay in Git-ignored
`local-data/daily-weather/ghcnd-2026-12-15/annual-rankings-v1/`, including
`top_ten_driest_and_wettest_years.csv`, `all_annual_rainfall_rankings.csv`,
the coverage/exclusion tables, `REPORT.md` and provenance checks. No incomplete
year is scaled or zero-filled to create a total.

## Interpretation

Annual total trends do not establish changes in rainfall intensity, dry-spell
duration, seasonality, evaporation, soil moisture or KBDI. These are airport
records rather than a homogenized citywide precipitation analysis. Keep
the dependence on start period and observing history visible.
