# Plan: Are winters in Tallahassee getting warmer?

Status: draft analysis design. This document specifies the work; it does not
report newly fitted winter trends. Existing cold-event results use calendar
years and must not be relabeled as winter results.

## 1. Question, season and reference record

Estimate changes in average winter temperature at the Tallahassee airport
reference station, NOAA GHCN-Daily `USW00093805`. Examine daytime and nighttime
components and the frequency of cold events as supporting evidence. Describe
the results as airport-based indicators of local climate, with limitations for
individual neighborhoods and the city as a whole.

Use December-February (DJF) as the primary season. Assign December to the
following January-February: winter **2025-26** has ending year **2026**. Preserve
both a readable season label and its ending year in every output. A winter
contains 90 or 91 calendar days, depending on February's leap-year status.

Use November-March as a fixed season sensitivity, recomputed from daily data.
Its purpose is to test whether changes extend across the broader cold season.
Keep the existing calendar-year cold-event counts as a separate comparison.

Use the preserved October 22, 2026 source release for the first analysis. Its
prepared daily series runs from March 1, 1940 through October 18, 2026, permitting
candidate DJF winters from **1940-41 through 2025-26**. The first full DJF winter
after the March 29, 1961 airport relocation is **1961-62**. Confirm eligibility
from the daily coverage audit rather than assuming every candidate winter is
usable. Incomplete calendar year 2026 does not invalidate winter 2025-26.

## 2. Fixed measures

Calculate each measure from daily observations on the eligible winter dates.

| Role | Measure | Definition | Trend units |
|---|---|---|---|
| Primary | Winter-average temperature | Winter mean of daily `(TMAX + TMIN) / 2` | °F per decade |
| Supporting | Average daily minimum | Winter mean of TMIN | °F per decade |
| Supporting | Average daily maximum | Winter mean of TMAX | °F per decade |
| Supporting | Freezing days | Number of dates with TMIN ≤32°F | Percent change per decade; fitted days per winter |
| Supporting | Cold highs | Number of dates with TMAX <50°F | Percent change per decade; fitted days per winter |

The primary temperature is the midpoint of daily extrema, not a measured
24-hour mean. Daily minima and maxima are proxies for nighttime and daytime
conditions, not separate sunset-to-sunrise or sunrise-to-sunset measurements.
Compute the seasonal mean over all daily midpoints; do not give a 28-day
February the same weight as a 31-day month. Do not round seasonal averages.

The threshold inequalities are intentional: exactly 32°F counts as a freezing
day; exactly 50°F does not count as a cold high. Retain winters with zero events.

Primary daily precision follows the existing heat and cold analyses: whole
degrees Fahrenheit. Preserve those values. Test direct conversion of raw
tenths-Celsius values without whole-F rounding as a separate sensitivity;
use 0°C and 10°C as the exact physical thresholds. Differences in precision
must not be confused with changes in observation coverage.

## 3. Coverage, flags and provenance before fitting

Create an expected daily calendar for each season, then join observations to
it. Verify unique station/date records, expected day counts, leap days,
finite temperatures, plausible ranges and TMIN ≤ TMAX. Flag questionable values
for review; do not remove unusual cold or warm observations merely because
they influence the result.

For the main analysis, require **both TMIN and TMAX on every expected day**.
Use the same eligible winters for all five measures so different coverage
cannot explain their contrasts. Do not interpolate missing days, classify
them as non-events, or scale a partial-winter count into a complete count.

Audit winters independently of calendar years. For example, the missing March
1942 excludes calendar year 1942 from the existing annual analysis but does not
exclude DJF winter 1941-42. It does affect the November-March sensitivity.

Produce a winter coverage table with expected days, valid days for each
extremum, missing dates, QC flag counts, inherited supplements, source labels,
eligibility and exclusion reasons. Plot coverage through time.

Use the existing prepared daily series as the continuity analysis, retaining
its documented archive repairs and LCD supplements. Identify any such values
that fall inside each season; do not assume that an event-threshold audit
establishes their harmlessness for mean temperature. The repairs documented
so far occur outside both proposed winter seasons, but verify this from dates.

Independently decode the frozen GHCN file, retain measurement/quality/source
flags, and exclude missing or nonblank-quality-flagged values in a provider-QC
sensitivity. The inherited archive is not uniformly quality-passing under the
later GHCN flags. In particular, January 1-2 of 1948 and 1949 contain retained
freezing observations flagged in the frozen GHCN release; expose their effect.

For each alternative source or precision convention, report both its own
complete-winter results and results on winters shared with the continuity
series. This separates changes in sample composition from changes in values.
If strict coverage removes many winters or clusters exclusions in one era,
report that limitation explicitly rather than relaxing the rule after seeing
trend estimates. No relaxed-coverage analysis is planned as the primary result.

Verify frozen source hashes before analysis. Record source URLs, retrieval
dates, last observed dates, transformations, repairs and software versions.
Preserve the heat sources and existing results without modification. A future
provider refresh must be a separate version with an explicit revision audit.

## 4. Station history and periods

Compile the existing NOAA HOMR relocation, equipment, exposure and observation-
time history. Keep documentation changes distinct from confirmed physical
changes. Relevant recorded relocations include March 1, 1940; June 10, 1946;
and March 29, 1961. The November 2021 coordinate update alone does not establish
a physical relocation.

| Analysis | Candidate winters | Purpose |
|---|---|---|
| Primary period | 1961-62 through 2025-26 | First full winter after the 1961 airport move through the last covered winter |
| Full-record comparison | 1940-41 through 2025-26 | Show the complete available history and its sensitivity to earlier sites |
| Recent-era sensitivity | 1996-97 through 2025-26 | First full winter after the April 1996 metadata-era boundary |

Choose these periods from documented history, not from the strongest fitted
trend. Mark the 1946 and 1961 relocations and other verified transitions on the
plots. Identify seasons that actually straddle a documented change and examine
their exclusion in the full-record sensitivity. The June 1946 move is outside
both proposed winter seasons. The 1960-61 DJF winter precedes the March 1961
move; the November-March 1960-61 season straddles it. Apply period boundaries to
each season's actual dates, rather than dropping an entire winter solely because
a relocation occurred somewhere in its ending calendar year.

The post-1961 record is not assumed homogeneous simply because it avoids the
largest known move. Review the 1996 transition and observation-time history
before interpretation. Differences among period fits do not by themselves
measure site bias or establish a climatic change point. Do not estimate a site
adjustment solely by forcing the record to have a smooth trend.

If a regional claim is needed, first screen nearby independent station records
for documented history and at least 30 complete, overlapping winters, using
the same season and eligibility rules. Compare each station with the airport
on matched winters. Report the absence of suitable records if none qualify;
regional corroboration is conditional on coverage, not a guaranteed output.

## 5. Trend estimation and uncertainty

For each seasonal temperature measure, fit a linear trend against winter ending
year, centered and scaled to decades. Report the slope in °F per decade,
95% confidence interval, number of eligible winters and fitted endpoint means.
Report a Celsius conversion as an optional companion, not a second test.

Use a Newey-West covariance with four winter-year lags, Bartlett weights,
finite-sample correction n/(n-2), and a t(n-2) reference for the primary
temperature intervals, where n is the number of eligible winters. Lags
must follow actual winter ending years rather than compressing missing winters.
Check one- and eight-year lag choices and residual dependence. A linear trend
summarizes the observed period; it is not evidence of acceleration or a forecast.

For freezing-day and cold-high counts, use the heat study's NB2 log-linear count
family, with an offset `log(expected winter days / 90)` for 90/91-day exposure.
Report percentage changes per decade and fitted counts standardized to a 90-day
winter. Preserve the actual observed 90/91-day counts in tables and figures.
Use calendar-aware lag-four score-sandwich uncertainty, including dispersion
estimation; inspect overdispersion, convergence and residual dependence. If
overdispersion is effectively zero, document the Poisson limit rather than forcing
an unstable negative-binomial fit. Keep model-based intervals as supplementary
results. For November-March, standardize fitted counts to 151 days and state
that convention separately.

Estimate the difference between TMIN and TMAX warming rates directly from the
paired winter series, with its own dependence-robust interval. Do not infer a
significant night/day difference from one slope being significant and the other
not. The midpoint trend is mathematically related to the two extrema trends,
so these are not three independent replications.

Designate the post-1961 DJF midpoint-temperature slope as the primary test.
Present supporting outcomes and period/season/source checks transparently.
Provide pointwise intervals, and Holm-adjusted p-values across the four supporting
post-1961 DJF outcomes plus the night/day slope contrast if significance language
is used. Treat sensitivities as
robustness assessments, not opportunities to select a preferred conclusion.

## 6. Magnitude and interpretation

In addition to slopes, show descriptive averages for **1961-62 through 1990-91**
and **1996-97 through 2025-26**. These are the first and latest post-relocation
30-winter blocks available in the saved record; they do not overlap. Label them
as analysis periods, not official normals. Report actual eligible winters and
coverage; do not label an incomplete block a complete 30-winter average.

These comparisons are descriptive context. They do not replace the trend fit,
and a difference between them is not an independent test of warming. Include
the latest eligible winter's values with historical context without treating
one winter as evidence for or against a long-term trend.

Base the answer on the primary mean-temperature estimate and its uncertainty.
Explain separately whether daytime temperatures, nighttime temperatures and
cold-event frequencies agree. A confidence interval overlapping zero means
the estimated trend is uncertain under the model, not proof of no change.
Report material weakening or disagreement across station periods and source
checks. Do not infer greenhouse-gas attribution, citywide uniformity or future
winter conditions from these station trends alone.

## 7. Deliverables and completion checks

Implement a separate `winter-warming/` module after this plan, leaving existing
analyses reproducible. Planned outputs:

- An offline R runner, frozen input manifest, methodology README and software
  session record.
- A daily source/flag audit and one row per winter with season dates, coverage,
  eligibility and all five measures; keep the broader-season tables separate.
- Trend, uncertainty, period-comparison and source/precision sensitivity CSVs.
- A coverage figure and a temperature figure showing the three winter means,
  observed winters, full-record and post-relocation fits, and station markers.
- A separate count figure for freezing days and cold highs, with observed counts
  and clearly labeled exposure-standardized fitted means and intervals.
- A short report that answers the question, identifies its reference period,
  gives numerical warming estimates, and states station and spatial limitations.

Before interpreting results, independently verify December-to-following-year
assignment, exact season boundaries, leap-year exposure, threshold inclusivity,
daily-to-season aggregation and agreement with source values. Verify interval
and model calculations and that source hashes still match. Reconcile differences
from calendar-year counts by their dates and season definitions. Document any
departures from this design and their reasons before presenting conclusions.
