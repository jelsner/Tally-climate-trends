# Elsner & Elsner (2019): update design

Prepared October 22, 2026 and implemented on that date. See REPORT.md for estimates, predictive scores, numerical checks and limitations; README.md gives the execution order.

## Main question

Do the increases in extremely hot days and warm nights reported through 2018 remain supported by subsequent Tallahassee observations, and how well did the original trend models anticipate those observations?

## Sources and coverage

- Original paper: https://doi.org/10.1002/joc.6308
- Original code/data: https://github.com/jelsner/hot-days ; downloaded `hot-days.Rmd` to `data/hot-days-original.Rmd`.
- Modern station: Tallahassee Regional Airport, USW00093805. NOAA GHCN-Daily raw source: https://www.ncei.noaa.gov/pub/data/ghcn/daily/all/USW00093805.dly ; snapshot in `data/USW00093805.dly`.
- Format and quality flags: https://www.ncei.noaa.gov/pub/data/ghcn/daily/readme.txt . Temperatures are integer tenths Celsius, missing values -9999. Accept blank quality flags; retain measurement and source flags for audit.
- In the retrieved snapshot, both TMAX and TMIN have quality-passing values through October 18, 2026, with 291 valid days each in 2026. The calendar record is partial, but the user has specified treating 2026 as complete for the two primary extreme-count endpoints, assuming no further threshold exceedances after October 18. Retain this assumption and cutoff in all outputs.
- 2019–2024 have full-calendar valid TMAX and TMIN coverage. In 2025, TMAX has 364 and TMIN 363 valid days. Identify missing/flagged dates and corroborate against official daily climate reports before final counts. Missing observations must not become cool days.

## Lock definitions before inspecting new extreme counts

Primary endpoints preserve the paper: annual days with TMAX >=100 F, and annual days with TMIN >=77 F. The latter is a daily-minimum endpoint, not an independently observed sunset-to-sunrise minimum.

Audit unit conversion and source rounding carefully. NOAA's tenths-Celsius archive can encode an original integer-Fahrenheit observation imperfectly; for example, 100 F is 37.777... C and may be archived as 37.8 C. Reproduce the original Fahrenheit counts from the repository snapshot, document the modern-source conversion rule, and test classifications near each threshold. Do not silently change threshold definitions or derive new percentile thresholds from the extension period.

## Stage 1: reproduce the original

Retrieve the repository's archived daily CSV and reproduce 1940–2018 hot-day/night counts, negative-binomial trend slopes, dispersion and main figures. Preserve zeros. Compare modern NOAA values against the archived data across the shared period to distinguish archive revisions from extension effects.

Audit explicit manual replacements in original code (July 8, 2005, and minimum temperature October 8, 2002); preserve them only in a clearly labeled reproduction branch. Check station moves, instrumentation, observation-day conventions and metadata updates since publication.

Audit the original uncertainty calculations and probability examples. The code transforms a slope standard error into a quantity labeled margin of error; derive confidence bounds on the coefficient scale and transform both endpoints for the updated analysis. Some exceedance examples hard-code negative-binomial size=1; use estimated dispersion when calculating model-based probabilities. Determine any impact by reproduction rather than assuming the published conclusions are affected.

## Stage 2: evaluate later observations with the frozen model

Fit the original negative-binomial log-linear model through 2018 and freeze its parameters before scoring later years. Use 2019–2026 as the primary extension, treating 2026 as complete for the two primary count endpoints under the user's no-further-exceedances assumption. Resolve missing observations within the observed period before final counts.

For each endpoint compare the frozen trend model with a frozen constant-rate negative-binomial model and a prespecified recent-climate mean benchmark (1999–2018). Report predictive intervals, individual and cumulative counts, log predictive score, ranked probability score and count error. Include parameter and dispersion uncertainty. With only eight extension years, emphasize effect sizes and wide uncertainty; avoid treating days within a year as independent forecast replications.

Report 2019–2025 as a sensitivity analysis excluding the assumption-dependent 2026 count. This is a retrospective temporal validation, not a newly issued prospective forecast.

## Endpoint-complete 2026 treatment

Use observed counts through October 18 as the 2026 annual counts for TMAX >=100 F and TMIN >=77 F, assuming zero additional events from October 19 through December 31. Compare these counts with the full-year model distributions. Label them "2026: observed through October 18; assumed no subsequent events."

Do not annualize or apply an elapsed-days offset. Do not fabricate daily temperatures for unobserved dates. Audit missingness within January 1–October 18 separately. The endpoint-completion assumption does not establish full-calendar completeness for other temperatures, averages, or lower-threshold sensitivity endpoints; assess those separately.

## Stage 3: estimate updated trends

Refit the prespecified annual negative-binomial trend on 1940–2026 under the endpoint-completion assumption, with a 1940–2025 sensitivity fit. Report percent/year as 100*(exp(beta)-1), uncertainty, absolute expected-count changes and hot-night versus hot-day contrast. Plot the original frozen extrapolation alongside the updated fit.

Retain the corrected 1892–1939 reconstruction as a separate historical-context analysis, propagate its calibration uncertainty, and show 1940-forward results independently. New airport observations do not increase information in the short March 1940–July 1942 downtown/airport calibration overlap.

## Limited secondary checks

- Prespecified neighboring thresholds, for example 99/100/101 F and 76/77/78 F, to check robustness to discretization and threshold choice.
- Residual dependence and sensitivity of uncertainty to dependence across years; persistence and heat-wave duration deserve separate treatment rather than treating all days as independent.
- A small, prespecified comparison with a smooth or piecewise time effect, assessed with temporal validation. Eight extra years alone cannot establish acceleration or a new regime.
- Nearby stations and station-history checks to assess representativeness and possible site artifacts. A single-station trend cannot by itself attribute the change to a particular forcing.

## Deliverables

Versioned source snapshots and metadata; daily quality/coverage audit; reproduced original results; annual counts including zeros and missingness flags; frozen later-period scores and predictive intervals; updated trends with uncertainty; refreshed figures and a concise changes-since-2018 report.
