# Tallahassee freezing lows and cool daytime highs

Analysis date: December 14, 2026. Uses the preserved October 22, 2026 source snapshot; no new observations downloaded. Complete calendar years end in 2025.

**The answer depends on the period.** Across the full available record, neither cold-event trend is clearly different from zero under dependence-robust uncertainty. Over 1962-2025, after the documented move to the current airport, both counts decline. The cold record is not a simple mirror of steadily increasing hot extremes.

## Definitions and eligible years

- Freezing lows: count dates whose daily minimum is **32 F or below** (inclusive). This is a daily minimum, not a separately measured nighttime interval.
- Cool highs: count dates whose daily maximum is **strictly below 50 F**. A maximum of exactly 50 F is not counted.
- Primary precision matches the heat analysis: nearest whole degree Fahrenheit. The raw GHCN record is in tenths Celsius; unrounded comparisons are a sensitivity.
- Primary full record: 84 complete calendar years from 1941 through 2025, excluding 1942 (March is absent). Both daily extrema must be available on every date. All zero-count years remain.
- Exclude 1940 (record starts March 1), 1942 (31 missing March days), and 2026 (observed only through October 18). The heat study's assumption about no further hot events cannot complete cold-event counts. No missing day is classified as a non-event.

## Trend estimates

Negative-binomial NB2 annual counts with log mean linear in calendar year. Percent changes below are multiplicative changes in expected annual counts **per decade**, not temperature changes. Intervals use the joint coefficient/dispersion information and a four-calendar-year-lag Newey-West score sandwich.

| Endpoint | Period | Years | Change per decade | Dependence-robust 95% interval | Fitted first-year count | Fitted 2025 count |
|----|----|---:|---:|---:|---:|---:|
| FreezingLows | 1941-2025 | 84 | +0.57% | -7.36% to +9.18% | 27.3 | 28.7 |
| CoolHighs | 1941-2025 | 84 | -5.06% | -12.00% to +2.43% | 6.3 | 4.0 |
| FreezingLows | 1945-2025 | 81 | +0.96% | -8.37% to +11.25% | 26.9 | 29.0 |
| CoolHighs | 1945-2025 | 81 | -5.20% | -13.22% to +3.57% | 6.2 | 4.0 |
| FreezingLows | 1962-2025 | 64 | -10.36% | -16.02% to -4.32% | 42.6 | 21.4 |
| CoolHighs | 1962-2025 | 64 | -12.54% | -19.79% to -4.63% | 7.6 | 3.3 |
| FreezingLows | 1997-2025 | 29 | -21.22% | -30.35% to -10.90% | 34.6 | 17.7 |
| CoolHighs | 1997-2025 | 29 | -18.15% | -34.75% to +2.67% | 5.2 | 3.0 |

The 1962 start is the first full calendar year after the March 29, 1961 relocation, rather than a fitted change point or a start date optimized for trend strength. The 1945 start matches the climate-normalization era; 1997 follows the 1996 metadata-era boundary. These are sensitivity analyses, not independent replications or homogenization. All intervals are pointwise, without multiple-comparison adjustment.

![Annual counts and trends](cold_trends.png)

## Absolute count trends and period means

A separate ordinary least-squares trend estimates change in days per decade, with four-year-lag calendar-aware robust intervals. This additive model summarizes the observed range; it is not extrapolated to negative counts. See [linear_trends.csv](linear_trends.csv).

| Period    | Complete years | Mean freezing lows/year | Mean cool highs/year |
|-----------|---------------:|------------------------:|---------------------:|
| 1962-1991 |             30 |                   36.33 |                 6.27 |
| 1996-2025 |             30 |                   25.77 |                 4.13 |

These two 30-year samples describe the record; their difference is not a separate significance test. Annual winter weather remains highly variable. Calendar-year counts combine parts of two winters; a July-June cold-season analysis would answer a different question.

## Source checks and station history

The primary daily series is the same derivative used by the preserved heat extension: archived airport observations through 2018, then quality-passing GHCN values rounded to integer F, with three documented August 2025 LCD supplements. It is an inherited station record, not a newly homogenized or uniformly provider-QC-only series.

The documented historical repairs are July 8, 2005 (96/71 F) and October 8, 2002 minimum (69 F carried from the preceding day). August 2025 supplements are August 18 (94/75 F) and August 28 minimum (66 F). None can be a cold event at the requested thresholds. They remain documented repairs, not independent observations or unnoticed imputation.

On overlapping quality-passing dates, archived whole-F values are checked against the frozen GHCN source; [source_discrepancies.csv](source_discrepancies.csv) records differences. Older archived values can have flags in modern GHCN. Four retained freezing-low events have D flags (January 1-2, 1948 and 1949); one retained cool-high event has an I flag (March 13, 1951, 47 F). The primary analysis preserves the heat series, while [historical_flag_audit.csv](historical_flag_audit.csv) exposes every flagged/missing provider value with an archived counterpart.

Provider-QC-only complete-year fits and matching primary-year fits appear in [source_precision_sensitivity.csv](source_precision_sensitivity.csv), for both rounded F and exact Celsius-to-F conversion. The same official August 2025 supplements are retained. This separates changes in coverage from changes in classification; no flagged value is silently replaced by a non-event. Adjacent 31/33 F freezing and 49/51 F cool-high cutoffs are in [neighbor_thresholds.csv](neighbor_thresholds.csv).

On eligible provider-QC years, rounded and unrounded classifications and the matching primary counts are identical at the requested thresholds. For 1962-2025, the QC-only fits retain 61 freezing-low years and 62 cool-high years, with changes of -10.38% and -11.73% per decade; both robust intervals remain below zero. Across the full historical span, the QC-only cool-high trend is -6.48% per decade (95% interval -12.34% to -0.22%), a marginal result that differs from the inconclusive primary full-record fit because the eligible years differ. Thus the full-span cool-high inference is coverage-sensitive; it should not be characterized as robust evidence of no change. The full-span freezing-low trend remains inconclusive. All adjacent-threshold post-1961 trends remain negative with robust intervals below zero.

Frozen NOAA HOMR records relocations on March 1, 1940 (3.5 mi W), June 10, 1946 (3700 ft SE), and March 29, 1961 (3 mi SSW). The station name changes from Tallahassee Dale Mabry Field to Tallahassee Municipal Airport on March 29, 1961. The 2021 coordinate update is not by itself evidence of a physical move.

The older segment has fewer freezing days than the 1960s-1980s, making a single full-record log-linear trend inadequate as a description of the entire pattern. The 1961 relocation could contribute to that contrast; these data alone cannot separate its influence from climate variability. The post-1961 fit still spans equipment and observing changes and is not proven homogeneous. No site correction is estimated or applied.

## Reproduction and interpretation

Run `Rscript cold-extremes/run_analysis.R` from the repository root. Requires R, MASS, ggplot2 and jsonlite. The script verifies all frozen input hashes, daily coverage, duplicates, threshold aggregation, Celsius conversion and QC flags; joint NB estimates are checked against independent MASS likelihood/coefficient results. No heat source, threshold, result or frozen validation model is overwritten.

The main regression uses the same NB2 family as the heat study. Model-based intervals are also saved. Robust covariance uses four actual calendar-year lags, so missing 1942 does not compress the lag spacing; the finite-sample factor is n/(n-3) for the two coefficients and log dispersion. There is no retrospective forecast or causal attribution analysis.

Airport-based cold-event indicators do not measure every Tallahassee neighborhood. These results show fewer cold events over the post-relocation era, while the full-record trend remains inconclusive. A high count in a single year is compatible with a declining long-term mean.

- [Annual counts and coverage](annual_counts_coverage.csv)
- [Trend estimates](trend_estimates.csv) and [absolute trends](linear_trends.csv)
- [Fitted means](fitted_means.csv)
- [Daily primary series](daily_primary.csv) and [GHCN threshold audit](ghcn_threshold_audit.csv)
- [Provider and precision sensitivities](source_precision_sensitivity.csv)
- [Threshold sensitivities](neighbor_thresholds.csv)
- [Figure PDF](cold_trends.pdf)

Source URLs and retrieval dates remain in `extension-2026/data/source_manifest.json`; this module's `data/source_manifest.csv` freezes the referenced local files. Official provider resources: [GHCN-Daily station file](https://www.ncei.noaa.gov/pub/data/ghcn/daily/all/USW00093805.dly), [format and QC](https://www.ncei.noaa.gov/pub/data/ghcn/daily/readme.txt), [HOMR](https://www.ncei.noaa.gov/access/homr/).
