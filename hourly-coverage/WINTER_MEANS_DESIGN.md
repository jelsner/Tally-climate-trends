# Completeness and winter means, version 1

This design is fixed before examining temperatures or fitted winter trends.
It follows the fixed-hour selection, without replacing its source data or the
earlier daily-extrema winter study.

## Seasons and input

Use the local GHCNh snapshot `ghcnh-2026-12-15` and the existing primary hourly
selection: nearest eligible temperature within 15 minutes of a fixed EST
(UTC-5) clock hour, excluding explicit FM16/SAOSP specials. Keep original UTC
timestamps, time offsets, values and provenance. Do not apply daylight-saving
changes or fill missing hours.

Analyze December-February (DJF) as the main winter and November-March as a
season sensitivity. December belongs with the following January-February;
the 65 complete candidate winters end in 1962 through 2026. December 2026 is
part of an unfinished winter and does not enter these winter-mean fits.

## Completeness rules

An eligible winter must satisfy every condition in the applicable row:

| Rule | Winter hours | Each month | Each month × clock-hour cell | Longest missing run |
|---|---:|---:|---:|---:|
| Primary 99% | ≥99% | ≥98% | ≥90% | ≤6 hours |
| Strict complete | 100% | 100% | 100% | 0 hours |
| Relaxed 95% sensitivity | ≥95% | ≥90% | ≥80% | ≤24 hours |

Denominators are the full expected calendar hours, including leap days, for
each completed season. A month/hour cell has one opportunity per day in that
month. Thresholds are checked against integer counts, not rounded percentages.
Record every failed condition. A high season-wide fraction cannot substitute
for the month or diurnal checks. The gap check limits entire missing stretches
that could omit a frontal passage or part of a cold spell; it does not prove
that shorter missing stretches are weather-independent.

Use the strict and relaxed rules as sensitivity analyses, not as alternatives
selected after seeing the warming estimate. Their observed winter sets can
differ and must be reported and compared on shared winters.

## Mean definition

For each eligible winter, calculate the mean selected temperature separately
within each month and each of the 24 clock hours. Average those 24 cell means
equally within each month, then average the monthly means weighted by the
number of calendar days in each month. This targets equal representation of
each expected winter hour rather than overweighting better-observed hours.

Also save the simple available-hour mean and its difference from this balanced
mean. The two must agree in fully observed winters. Seasonal means are not
rounded during computation; preserve Celsius and Fahrenheit values.

This is weighting of observed samples, not interpolation or a reconstruction
of individual missing temperatures. It assumes observed days represent missing
days within a month/hour cell. Coverage rules and alternative thresholds test
some sensitivity but cannot establish that assumption.

For context, split the same cells into fixed **18:00-05:00 EST** nighttime and
**06:00-17:00 EST** daytime blocks (12 hours each). These are clock blocks, not
sunrise/sunset definitions, and are not the earlier study's daily minima/maxima.
Their average must equal the all-hour seasonal mean. Apply the whole-winter
completeness rule jointly, rather than different eligibility for day and night.

## Comparisons and estimates over time

- Plot all eligible DJF winter means with explicit gaps for excluded winters,
  and a coverage panel. Retain all 65 candidate winter labels in the tables.
- Fit a linear trend versus winter ending year, in °F per decade. Reuse the
  verified temperature-regression methods from `winter-warming/statistics.R`:
  four actual-year covariance lags, Bartlett/Newey-West sandwich, n/(n-2)
  correction and t(n-2) intervals. Check lag 1 and 8 choices. Omitted winters
  must not compress calendar lags.
- Report first and last eligible winters and their fitted means. Do not claim
  acceleration from a linear model. Estimate the night-minus-day slope from the
  paired series and distinguish it from the two individual slope tests.
- Use the DJF all-hour primary-99% slope as the main trend. Day/night/block
  contrast estimates are supporting descriptive checks, with pointwise intervals;
  do not claim a night/day difference unless its paired interval supports it.
- Compare the first and latest post-relocation 30-winter blocks (ending years
  1962-1991 and 1997-2026), giving their actual eligible counts. Incomplete blocks
  are eligible-winter averages within the block, not complete 30-winter normals.
- Repeat the primary coverage rule for the saved all-report and ±10-minute
  selection variants. Compare both their own eligible winters and shared winters
  with the primary series. Do not use the WMO-only type diagnostic as a full
  1961-forward series because the historical report coding differs.
- Compare the hourly all-hour mean with the earlier daily-extrema midpoint
  mean on the same winter set, and show the daily record's result on all 65
  winters separately. A difference between the two mean definitions is not
  automatically an error. Distinguish a changed sample from a changed measure.
- Summarize the large primary/all-report selection differences already identified;
  do not remove more observations based on whether the warming result improves.

## Outputs and limitations

Store winter coverage, exclusion reasons, cell means, weighted seasonal means,
trend tables, matched comparisons, figures and report under Git-ignored
`local-data/hourly-weather/ghcnh-2026-12-15/winter-means-v1/`. Version the scripts
and this design separately from the data. Preserve all previous analyses.

Check source/provenance manifests, unique hourly slots, leap-year denominators,
time bounds, exact threshold boundaries, weighting identities, gap lengths,
night/day pairing and matched-winter comparisons. Use synthetic examples to
demonstrate that concentrated clock-hour gaps fail even when overall coverage
is high and that the missing-run condition works independently of coverage.

The primary period follows the March 1961 relocation, but still spans later
equipment/reporting changes. High coverage and weighting do not establish
homogeneity, exact clock-time measurements, continuous 24-hour integrals,
causal attribution, or conditions across every Tallahassee neighborhood.
