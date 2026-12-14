# Does soil-moisture memory help explain agreement with KBDI?

Analysis date: December 14, 2026. Exploratory, offline analysis of frozen observations.

**The main test supports the memory explanation at 5 cm.** On 3,978 identical dates, the correlation between airport KBDI and 5.08-cm moisture changes from -0.195 for instantaneous moisture to -0.373 for a 28-day trailing average after removing the month-of-year cycle.
The gain in the expected negative direction is 0.178 (pointwise 95% whole-year bootstrap interval 0.108 to 0.243). This establishes an improvement in this descriptive association, not the physical cause or a calibrated soil-water estimate.

## Matched-date depth comparison

First compare the five instantaneous sensors on the same 6,046 dates, spanning April 29, 1997 through September 23, 2024 (24 years with observations; substantial gaps). Month-of-year means are removed separately from soil moisture and KBDI on those paired dates.

| Depth (cm) | Seasonal-anomaly correlation |
|---|---:|
| 5.08 | -0.142 |
| 10.16 | -0.074 |
| 20.32 | -0.295 |
| 50.80 | -0.311 |
| 101.60 | -0.403 |

The broad advantage of deeper observations remains after controlling for differing observation dates. It is not perfectly monotonic at all periods or under all adjustments.

## Averaging test

The main averaging comparison uses 3,978 dates spanning June 23, 1997 through September 23, 2024, with observations in 22 years. Every depth and every window uses exactly these dates. Requiring 56 consecutive valid observations at every depth reduces the sample relative to the instantaneous comparison. These dates are not a continuous 22-year record.

| 5.08-cm averaging window | Seasonal-anomaly r | Gain toward expected negative association | 95% interval for gain |
|---|---:|---:|---:|
| 1 day | -0.195 | 0.000 | 0.000 to 0.000 |
| 7 days | -0.335 | 0.140 | 0.110 to 0.174 |
| 14 days | -0.364 | 0.169 | 0.126 to 0.215 |
| 28 days | -0.373 | 0.178 | 0.108 to 0.243 |
| 56 days | -0.348 | 0.153 | 0.042 to 0.251 |

The 28-day comparison was designated as the main test before inspecting these results. The other fixed windows describe sensitivity; their intervals are pointwise and not adjusted for multiple comparisons. No optimal averaging period is claimed.

| Depth (cm) | Instantaneous r | 28-day mean r |
|---|---:|---:|
| 5.08 | -0.195 | -0.373 |
| 10.16 | -0.094 | -0.108 |
| 20.32 | -0.277 | -0.328 |
| 50.80 | -0.268 | -0.221 |
| 101.60 | -0.358 | -0.299 |

Averaging helps the shallowest sensor most. Adding a long trailing window to already persistent deeper moisture can delay its response relative to the current KBDI, weakening rather than improving agreement. This is a plausible interpretation, not a diagnosed process at Wakulla.

![Averaging-window comparison](smoothing_comparison.png)

## Robustness and direct memory diagnostics

The 5.08-cm, 28-day comparison has the following results. Positive gain means the smoothed correlation is more negative than the instantaneous correlation on identical dates.

| Period | Adjustment | Resampling block | Gain | 95% interval |
|---|---|---|---:|---:|
| Full | Raw | 1 year(s) | 0.188 | 0.120 to 0.246 |
| Full | MonthAnomaly | 1 year(s) | 0.178 | 0.108 to 0.243 |
| Full | WithinYearMonth | 1 year(s) | 0.168 | 0.041 to 0.305 |
| Full | Raw | 2 year(s) | 0.188 | 0.135 to 0.258 |
| Full | MonthAnomaly | 2 year(s) | 0.178 | 0.112 to 0.268 |
| Full | WithinYearMonth | 2 year(s) | 0.168 | 0.017 to 0.333 |
| 2007-2024 | Raw | 1 year(s) | 0.204 | 0.130 to 0.271 |
| 2007-2024 | MonthAnomaly | 1 year(s) | 0.197 | 0.121 to 0.276 |
| 2007-2024 | WithinYearMonth | 1 year(s) | 0.154 | 0.017 to 0.312 |
| 2007-2024 | Raw | 2 year(s) | 0.204 | 0.138 to 0.287 |
| 2007-2024 | MonthAnomaly | 2 year(s) | 0.197 | 0.113 to 0.304 |
| 2007-2024 | WithinYearMonth | 2 year(s) | 0.154 | -0.029 to 0.338 |

Raw uses original values. MonthAnomaly subtracts each variable's paired-date month-of-year mean. WithinYearMonth subtracts each year/month mean, reducing the influence of persistent offsets and slow changes. It also removes some of the slow drought signal the memory hypothesis concerns. The shorter-period, two-year-block interval for WithinYearMonth includes zero; the result is less decisive under that stricter adjustment.

The direct lag diagnostic uses actual calendar-day lags, common endpoints for all five sensors and KBDI, and month anomalies. At a 7-day lag, KBDI correlation is about 0.81, 5-cm moisture about 0.31, and 102-cm moisture about 0.83. That is consistent with greater persistence at 102 cm than at 5 cm. The 10-cm record also has very high persistence despite weak KBDI correspondence, demonstrating that persistence alone is insufficient and can reflect offsets or other processes. These descriptive lag correlations are not estimates of a single physical memory constant.

The less restrictive 28-day-coverage sample retains 4,740 dates: the 5-cm seasonal-anomaly correlation changes from -0.178 to -0.305 with 28-day averaging. Same-date KBDI pairing on the main sample changes the corresponding correlations to -0.262 and -0.371; thus the improvement remains, though its magnitude is smaller. Details are in [window_coverage_sensitivity.csv](window_coverage_sensitivity.csv) and [smoothing_correlations.csv](smoothing_correlations.csv). The timing comparison uses an identical shared subset for both conventions.

## Methods and provenance

- Source: USDA NRCS Wakulla #1 SCAN (`2009:FL:SCAN`, 30.30585 N, 84.42477 W), approximately 12.03 km southwest of the Tallahassee airport reference station (`USW00093805`). In-ground volumetric moisture is percent; KBDI-equivalent deficit is millimeters. No unit conversion or index recalculation is performed here.
- The prepared paired snapshot and original metadata/manifests were copied unchanged from the neighboring KBDI project. Original provider retrieval: October 15, 2026; requested data end: October 12, 2026. The primary V-only pairs end September 23, 2024. No current provider refresh or maintenance-history retrieval was performed for this test.
- Use only V-flagged, finite 0-100% moisture. Retain the original airport index and its minimum 365 consecutive weather-day spin-up requirement. N, E, and other flags are excluded. No missing moisture or weather is filled.
- DAILY SMS is an instantaneous midnight reading. Observation D is paired with nominal end-of-day KBDI D-1, retaining the previous analysis's alignment. A k-day mean uses midnight D and the preceding k-1 calendar days, with no future observations. All k measurements must be valid. Target-day KBDI must pass spin-up; a preceding moisture-only day need not have an eligible KBDI.
- Windows: 1 (instantaneous), 7, 14, 28, and 56 days at all five depths. No gap is compressed. The main common sample requires all 25 depth/window combinations. All reported correlations are Pearson correlations.
- Primary uncertainty: 2,000 paired calendar-year bootstrap replicates, seed 20261214 (deterministic offsets for period/block). Keep all dates from sampled years together, including the effects of overlapping trailing windows, and reestimate centering in each replicate. Two-year non-circular moving blocks are a sensitivity; empty calendar years remain in the sampling frame. Windows are computed on the true sequence before resampling, never across artificial bootstrap joins. Dependence extending beyond the selected blocks and structural sensor changes remain limitations.
- Gain is r_instantaneous minus r_smoothed: positive means stronger agreement in the expected negative direction. Intervals use percentile bootstrap quantiles. Do not treat paired-day counts as independent sample sizes.
- The runner checks frozen hashes, duplicates, depth units and dates, QC/spin-up agreement, consistent airport values across depths, rolling means against direct calculations including gaps, anomaly correlations against regression residuals, and bootstrap sufficient-statistic calculations against literal row replication.

## Interpretation limits

These results support temporal smoothing as one contributor to the depth pattern. They do not show that KBDI measures moisture at a specific depth, that depth alone causes stronger correlation, or that smoothing removes sensor problems. NRCS documents a loam conversion equation; sensor history and apparent level changes remain unresolved. Differing soil texture, roots, drainage, water-table influences, and the 12-km rainfall separation can also affect correspondence.

Requiring complete windows selects a subset of the record; missingness may be informative. Month centering does not fully remove day-of-year seasonality. The 2007-2024 and within-year/month comparisons address some sensitivity without resolving those limitations. No exclusions or adjustments were chosen to improve agreement.

The result is an exploratory check on airport-based indicators of local Tallahassee dryness. It does not establish citywide moisture conditions or validate the full historical KBDI trend. The analysis is in-sample and does not evaluate predictive skill.

## Reproduce and inspect

Run `Rscript soil-moisture-memory/run_analysis.R` from the repository root. Requires R, ggplot2 and jsonlite. All inputs are local and hashed; the neighboring repository is not required.

- [Matched daily data](matched_daily.csv)
- [Matched depth correlations](matched_depth_correlations.csv)
- [All averaging correlations and timing sensitivities](smoothing_correlations.csv)
- [Bootstrap intervals](bootstrap_intervals.csv)
- [Primary bootstrap draws](primary_bootstrap_draws.csv)
- [Sample coverage](sample_coverage.csv) and [annual coverage](annual_coverage.csv)
- [Calendar-lag diagnostic](calendar_lag_correlations.csv)
- [Window-coverage sensitivity](window_coverage_sensitivity.csv)
- [Figure PDF](smoothing_comparison.pdf)

Provider documentation: [station](https://wcc.sc.egov.usda.gov/nwcc/site?sitenum=2009), [sensors and midnight timing](https://wcc.sc.egov.usda.gov/nwcc/sensors?sitenum=2009), [loam conversion notes](https://wcc.sc.egov.usda.gov/nwcc/sitenotes?sitenum=2009).
