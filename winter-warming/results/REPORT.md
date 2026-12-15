# Are winters in Tallahassee getting warmer?

Frozen source release: October 22, 2026. Daily observations end October 18, 2026; the last complete winter is 2025-26. No new provider observations were downloaded.

**Yes, in the airport record since the 1961 relocation.** Across 65 complete December-February winters, from 1961-62 through 2025-26, winter-average temperature rises by **0.67°F per decade** (95% dependence-robust interval **0.27 to 1.06°F**). Both daily minima and maxima warm, and both cold-event measures decline. The answer is period-specific: the full station history gives a much smaller, inconclusive average-temperature trend.

## Primary results: winters 1961-62 through 2025-26

| Measure | Winters | Trend per decade | 95% interval | p | Holm p |
|----|---:|---:|---:|---:|---:|
| MeanTemp | 65 | +0.665 F/decade | +0.272 to +1.059 | 0.001254 | not adjusted |
| MeanTMIN | 65 | +0.752 F/decade | +0.267 to +1.237 | 0.002925 | 0.008952 |
| MeanTMAX | 65 | +0.579 F/decade | +0.224 to +0.934 | 0.00179 | 0.008952 |
| FreezingDays | 65 | -8.071 percent/decade | -13.341 to -2.480 | 0.005211 | 0.01042 |
| ColdHighs | 65 | -11.723 percent/decade | -18.444 to -4.447 | 0.002031 | 0.008952 |
| NightMinusDay | 65 | +0.173 F/decade | -0.148 to +0.493 | 0.2866 | 0.2866 |

MeanTemp is the primary outcome, defined as the winter average of daily (TMAX + TMIN)/2. MeanTMIN and MeanTMAX are the average daily minima and maxima. They are proxies for nighttime and daytime conditions, not separately measured night/day intervals. The midpoint is not an hourly measured 24-hour mean. No winter average is rounded to a whole degree.

FreezingDays counts daily minima \<=32°F. ColdHighs counts daily maxima strictly \<50°F; exactly 50°F is excluded. Negative count trends mean fewer such days in the expected winter count. Counts use NB2 regression with an exposure offset for the actual 90/91-day season; fitted counts are standardized to 90 days. These percentage changes concern event frequency, not temperature.

The minimum-temperature trend is larger in point estimate, but the paired night-minus-day slope difference is only 0.17°F per decade (95% interval -0.15 to 0.49). Its interval includes zero, so these results do **not** establish that nights warmed faster than days. The four supporting outcomes remain supported after the planned Holm correction across those outcomes plus the slope contrast; the largest adjusted p-value among those four is 0.01042.

![Winter temperature trends](winter_temperatures.png)

![Winter cold-event trends](winter_cold_events.png)

## Magnitude in observed 30-winter blocks

| Winters | Eligible winters | Mean temperature °F | Mean minimum °F | Mean maximum °F | Freezing days/winter | Cold highs/winter |
|----|---:|---:|---:|---:|---:|---:|
| 1961-62 through 1990-91 | 30 | 52.33 | 39.75 | 64.92 | 28.70 | 6.07 |
| 1996-97 through 2025-26 | 30 | 54.53 | 42.27 | 66.79 | 21.43 | 3.97 |

The later block averages **2.19°F warmer**, with 7.27 fewer freezing days and 2.10 fewer cold-high days per winter. These are descriptive, nonoverlapping blocks chosen in the plan; their differences are not independent significance tests or official climate normals.

Winter 2025-26 averaged 53.86°F (minimum 40.86°F; maximum 66.86°F), with 28 freezing days and 3 cold highs. It is cooler than the recent 30-winter mean, illustrating substantial variation around the long-term warming trend. One winter does not determine the trend.

## Coverage, flags and source conventions

| Season | Source | Candidate winters | Full record eligible | Post-move eligible | Recent eligible |
|----|----|---:|---:|---:|---:|
| DJF | Primary | 86 | 86 | 65 | 30 |
| DJF | ProviderRounded | 86 | 83 | 64 | 30 |
| NovMar | Primary | 86 | 85 | 65 | 30 |
| NovMar | ProviderRounded | 86 | 79 | 64 | 30 |

Every primary DJF winter from 1940-41 through 2025-26 has both extrema on all expected dates: 86 winters, including 65 after the 1961 move. All five measures use the same winters. DJF seasons have 90/91 days; November-March has 151/152 days. Zero-event winters remain. Missing days are neither filled nor classified as non-events. The daily mean uses equal weight per day, not per month.

The continuity series is inherited from the heat analysis: the original archive through 2018 and quality-passing GHCN values thereafter, at whole-F precision. It retains historical observations that have quality flags in the frozen GHCN release; it must not be described as uniformly provider-QC-only. The documented historical repairs and August 2025 supplements all fall outside both winter definitions (verified in inherited_repairs_season_audit.csv).

The strict provider-QC DJF sensitivity excludes winters 1947-48, 1948-49 and 1962-63. The first two have extensive D flags; 1947-48 also has I flags. In winter 1962-63, the frozen GHCN file flags the January 20 minimum (52°F) and January 21 maximum (50°F) with I flags. These two temperatures are not cold events at the requested cutoffs, but they matter to winter-mean completeness. Entire affected winters are excluded in this strict sensitivity, without selecting exclusions to improve trends. All raw flags and inherited values remain in the audit.

November-March additionally loses 1941-42 in the continuity series because March 1942 is missing; it remains eligible for DJF. Provider-QC November-March excludes seven winters in total: 1941-42, 1942-43, 1946-47, 1947-48, 1948-49, 1950-51 and 1962-63. Dates and element-specific reasons are in winter_summary_coverage.csv. These are omissions from analysis, not claims that no weather occurred.

![Winter observation coverage](winter_coverage.png)

On overlapping quality-passing dates, rounded provider values agree with the inherited continuity series; source_discrepancies.csv has no rows. Matched-winter comparisons therefore isolate the loss of winters from changed values. Direct unrounded Celsius conversion is also analyzed; exact 0°C and 10°C thresholds give the same cold-event classifications on eligible QC winters.

## Robustness checks

| Winter-average check                   | Winters | °F per decade |   95% interval |
|----------------------------------------|--------:|--------------:|---------------:|
| DJF, continuity, post-move             |      65 |         0.665 | 0.272 to 1.059 |
| DJF, provider-QC, post-move            |      64 |         0.641 | 0.226 to 1.057 |
| DJF, provider-QC unrounded, post-move  |      64 |         0.643 | 0.227 to 1.060 |
| November-March, continuity, post-move  |      65 |         0.647 | 0.348 to 0.945 |
| DJF, continuity, recent 1996-97 onward |      30 |         1.205 | 0.162 to 2.249 |

Both temperature components and both cold-event trends retain their directions with intervals excluding zero in the post-move provider-QC and November-March checks. Temperature intervals using one or eight winter-year covariance lags also retain positive lower bounds; both event-count intervals remain negative. The main conclusion is therefore not dependent on the chosen lag-four covariance, the flagged winter, whole-F conversion or the narrow DJF season.

The recent-era point estimate is larger but has wider uncertainty; no acceleration model or formal slope-break test was planned or fitted. A larger recent slope alone does not establish acceleration. Recent DJF cold-high counts have an interval including zero. Sensitivities are not independent confirmations, and pointwise intervals are not simultaneous intervals.

## Full history and station interpretation

| Measure | Winters | Trend per decade | 95% interval | p | Holm p |
|----|---:|---:|---:|---:|---:|
| MeanTemp | 86 | +0.129 F/decade | -0.284 to +0.542 | 0.536 | not adjusted |
| MeanTMIN | 86 | +0.042 F/decade | -0.467 to +0.552 | 0.8692 | not adjusted |
| MeanTMAX | 86 | +0.216 F/decade | -0.116 to +0.548 | 0.1998 | not adjusted |
| FreezingDays | 86 | +1.601 percent/decade | -5.376 to +9.092 | 0.6618 | not adjusted |
| ColdHighs | 86 | -3.393 percent/decade | -10.227 to +3.961 | 0.3564 | not adjusted |
| NightMinusDay | 86 | -0.173 F/decade | -0.413 to +0.066 | 0.1537 | not adjusted |

Across winters 1940-41 through 2025-26, the continuity DJF midpoint trend is 0.13°F per decade (-0.28 to 0.54), which is inconclusive. The older warm winters, the subsequent colder middle decades, and documented station changes make a single straight trend a poor summary of the entire pattern. Excluding provider-flagged winters increases the full-record DJF estimate to 0.21°F per decade, but its interval still includes zero.

The broader full-record November-March mean is source/coverage-sensitive: the provider-QC estimate is 0.31°F per decade (0.02 to 0.59), with its lower bound just above zero, whereas the continuity version is inconclusive. Excluding the season straddling the 1961 move changes that broader-season result little. The full-record evidence should not be characterized as robust evidence of no change.

HOMR documents relocations on March 1, 1940 (3.5 mi W), June 10, 1946 (3700 ft SE), and March 29, 1961 (3 mi SSW). The station name changes from Dale Mabry Field to Municipal Airport in March 1961. DJF 1960-61 precedes that move; November-March 1960-61 straddles it. The primary period begins with the first full winter after the move, 1961-62. No start date was optimized for trend strength.

The April 1996 platform history begins ASOS reporting and motivates the 1996-97 recent-era sensitivity. Returned daily TEMP entries list HYGR equipment and observation time 2400 from May 1988 onward; earlier entries list MXMN with unknown observation time. The returned TEMP list has an apparent metadata gap from February 1965 to May 1988, which is not a missing-observation gap. No homogenizing correction is inferred from this incomplete history. The November 2021 position change is explicitly documented as a bulk update to ASOS sensor coordinates, rather than independently established physical relocation.

The post-move series still spans equipment, exposure and reporting changes. The analysis does not separate every site effect from regional climate change. Conclusions concern airport-based indicators of Tallahassee climate, not uniform warming in all neighborhoods. Regional corroboration was conditional in the plan and was not added because the claim here is explicitly airport-based. No greenhouse-gas attribution, citywide soil or water inference, or future-winter prediction is made.

## Methods, verification and reproduction

Temperature fits are ordinary least squares against winter ending year, centered at 2000 and scaled to decades. The primary interval uses a calendar-aware four-lag Bartlett/Newey-West score sandwich, finite-sample n/(n-2), and t(n-2) reference. Minimum-minus-maximum is fitted as a paired series, retaining covariance between extrema. The midpoint slope is checked to equal the mean of the two component slopes.

Count fits use NB2, variance = mean + mean²/theta, and offset log(season days / standard days). Standard days are 90 for DJF and 151 for November-March. The joint coefficient/log-dispersion information and calendar-aware score sandwich use n/(n-3) and normal slope intervals. All count models fitted here retain finite NB2 dispersion; no Poisson fallback was needed. Count means in the plots are exposure-standardized; period means in the tables are actual observed season counts.

Lags follow actual winter ending years; omitted winters do not shorten time gaps. Model-based intervals, robust lag-one and lag-eight intervals, residual lag-one correlations, dispersion, optimization gradients and independent coefficient checks are saved. The primary p-value is unadjusted; Holm correction is applied to the five predesignated supporting tests in the primary DJF period. No p-value is interpreted as the probability that a hypothesis is true.

Checks verify frozen hashes; duplicate dates; Celsius conversion and flags; TMIN\<=TMAX; review bounds of -50°F to 130°F (no review cases); complete seasonal calendars and leap days; December assignment; exact threshold inclusivity; direct daily aggregation of example winters; midpoint identities; actual-year HAC calculations against explicit lag-pair sums; and NB likelihood/coefficients against independent MASS fits. calendar_year_reconciliation.csv separates each calendar-year cold count into January-February, December of the following winter, and dates outside DJF. This explains why the earlier annual counts and trends differ from winter results.

The statistical design follows [WINTER_WARMING_PLAN.md](../../docs/WINTER_WARMING_PLAN.md). No primary design deviation was required. Run `Rscript winter-warming/run_analysis.R` from the repository root; requires R, MASS, ggplot2 and jsonlite. The input manifest checks the original design and referenced saved sources. Existing heat, annual cold and drought analyses remain unchanged. No provider refresh or scheduled job is created.

- [Winter measures and coverage](winter_summary_coverage.csv)
- [All trends and sensitivities](trend_estimates.csv)
- [Period averages](period_means.csv)
- [Daily source/flag audit](daily_source_flag_audit.csv)
- [Calendar-year reconciliation](calendar_year_reconciliation.csv)
- [Temperature history](temperature_history.csv) and [relocations](station_relocations.csv)
- [Model diagnostics](model_diagnostics.csv)
- [Temperature figure PDF](winter_temperatures.pdf) and [cold-event figure PDF](winter_cold_events.pdf)

Provider URLs and retrieval dates are retained in the original source manifest: [NOAA GHCN-Daily station file](https://www.ncei.noaa.gov/pub/data/ghcn/daily/all/USW00093805.dly), [GHCN format/QC documentation](https://www.ncei.noaa.gov/pub/data/ghcn/daily/readme.txt), and [NOAA HOMR](https://www.ncei.noaa.gov/access/homr/). The analysis reads the frozen local versions, not current live data.
