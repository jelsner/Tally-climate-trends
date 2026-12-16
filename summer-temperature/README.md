# Summer temperatures and hottest calendar dates

June-August daily airport temperatures at NOAA USW00093805. Trend fits use
65 complete summers, 1962-2026; calendar-date and mean-level comparisons use
1962-1991 versus 1997-2026, 30 complete summers each.

Run from the repository root:

```sh
Rscript summer-temperature/run_analysis.R
```

Requires R packages `data.table`, `jsonlite`, `ggplot2` and `quantreg`, Python 3,
Git, and the separately preserved December 15, 2026 daily snapshot under
`local-data/daily-weather/ghcnd-2026-12-15/`. See
[`../annual-rainfall/README.md`](../annual-rainfall/README.md) for snapshot
preparation; its downloader verifies an existing release rather than refreshing
it. The summer runner is offline and verifies all input hashes. A fresh download
on another date is not guaranteed to reproduce the frozen source bytes.

All generated data, source audits, draws, figures, manifests and the report go
to Git-ignored `local-data/summer-temperature/summer-1962-2026-high-quantiles-v1/`.
They are intentionally absent from a clone. Nothing is staged or pushed by the
runner. Existing heat, winter and rainfall releases remain unchanged.

The original [design](DESIGN.md) is retained with the explicit
[high-only quantile clarification](HIGH_ONLY_SCOPE.md), which supersedes its
low-temperature quantile provisions. The final analysis computes:

- Trends in summer-average daily highs and lows using annual summer means,
  with actual-calendar-year HAC covariance and lag sensitivities.
- High-temperature quantiles at the median, 75th, 90th and 95th percentiles.
  `Daily` means individual daily JJA highs (5,980 cases, 65 year clusters).
  `SummerMean` means the distribution of 65 summer-average highs, analogous
  to the annual-rainfall quantile analysis. These answer different questions.
  Neither model computes low-temperature quantile trends.
- Whole-summer calendar-block quantile resampling, paired upper-minus-median
  comparisons, source/rounding checks, objective verification using independent
  optimizers, nonunique-solution counts and leave-one-summer-out diagnostics.
- Raw and centered 31-day hottest calendar dates for both highs and lows,
  with 15/45-day sensitivities, whole-summer resampling and May/September
  padding. Both temperature curves share one Fahrenheit axis in the figure.

Every primary summer has 92 paired days. The newer native snapshot confirms
all 184 JJA 2026 temperature fields and no overlapping May-September native
revisions. Five inherited repairs affect 2005 and 2025. Strict provider analyses
exclude both whole summers and include matched-year and unit-rounding checks.
The audit and repair ledger are saved beside the report.

Main outputs are `REPORT.md`, `summer_mean_trends.csv`,
`main_summer_quantile_trends.csv`, `hottest_calendar_date_comparison.csv`,
`summer_mean_trends.png`, `summer_daily_quantile_trends.png`,
`summer_average_quantile_trends.png` and `hottest_calendar_dates.png`.
`verification.json`, `input_manifest.csv`, `analysis_manifest.json` and
`sessionInfo.txt` record checks and provenance.

All summers follow the 1961 airport relocation. These are airport-based
indicators; later station changes, including ASOS, are not removed through
homogenization. Seasonal peak dates lie on broad crests and have substantial
sampling uncertainty. The 95th percentile of 65 summer means has very few
upper-tail years; resampling does not increase the number of observed summers.
