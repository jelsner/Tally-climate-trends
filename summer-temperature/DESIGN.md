# June-August temperatures and hottest calendar dates

The requested summer is June 1-August 31 (92 days). Analyze trends from the
first full year after the airport move, 1962, through 2026 (65 summers), and
compare the user-selected 30-summer cohorts 1962-1991 and 1997-2026.
The inherited October 2026 daily record already includes the full 2026 summer;
audit it against the separately preserved December 15 daily snapshot. Do not
apply an unfinished-calendar-year exclusion to a fully observed summer.
Fix this design before inspecting means, quantile slopes or hottest dates.

## Data and coverage

Primary is the continuity temperature series used in the earlier winter study,
with paired daily highs/lows and documented inherited repairs. Require all 92
paired days for a summer. May 1-September 30 (153 days) supplies padding for
calendar smoothers; check its completeness separately. Hash every input and
verify the previous source manifests. Preserve all earlier analyses.

The five inherited summer values are both extrema on July 8, 2005, and both
extrema on August 18, 2025 plus TMIN August 28, 2025. The 2025 values come
from the preserved NOAA LCD daily summary. Do not invent further repairs.
Show strict provider-QC/exact Fahrenheit, provider-rounded Fahrenheit, and
primary values on the matched provider-complete summers. Those sensitivities
exclude 2005 and 2025, leaving 63 summers overall and 28 in the recent cohort.

## Mean trends

For each summer compute the mean of daily Tmax, mean of daily Tmin, and their
paired difference (Tmin minus Tmax). Fit those annual summer means against
(year-2000)/10 with OLS. Use the inherited actual-calendar-year lag-four
Bartlett/Newey-West covariance, n/(n-2) correction and t(n-2) intervals, with
lag-one/eight checks. Same-sample daily OLS slopes must reproduce seasonal-mean
slopes because all summers have 92 days. Report the 1997-2026 slope separately
as a shorter-period sensitivity, not a replacement for the full post-move fit.
Give cohort means and counts. Test a night/day slope difference from the paired
series rather than separate significance tests. These are daily extrema, not
fixed nighttime/daytime clock blocks.

## Quantile interpretations

Distinguish two possible meanings rather than conflate them:

1. Daily-temperature distribution within JJA: linear conditional quantiles
   of individual daily Tmax/Tmin against year at tau=.50,.75,.90,.95. All
   5,980 daily observations enter each primary fit; each summer contributes
   the same 92 calendar dates. These describe summer hot-day and warm-night
   percentiles, with year as covariate and equal June-August date weighting.
2. Summer-average distribution across years: the same four quantile
   regressions on the 65 annual summer-average Tmax/Tmin values, analogous
   to the annual-rainfall analysis. These describe typical versus unusually
   hot summers, not upper percentiles of daily heat.

Compute and label both units; the user's clarification determines presentation
priority. Save empirical within-summer daily percentiles by year as descriptive
data, without mislabelling their OLS trends as a quantile regression.

Use quantreg Barrodale-Roberts fits and verify original objectives against
Frisch-Newton. For daily fits, group identical (year,temperature) observations
with integer frequency weights and verify equivalence to the expanded daily
fit. Integer Fahrenheit quantization is retained, without artificial jitter.
Record nonunique-solution warnings; equal objective values need not imply
unique coefficients. Exact-provider conversion is an explicit sensitivity.

Main uncertainty uses 9,999 circular four-calendar-year pairs-block draws,
with 4,999 draws each for block lengths one and eight. Resample whole summers
and retain original year covariates; every sampled year carries all of its
daily observations. Use the same draws for highs/lows, all tau values and
both quantile interpretations, preserving their association. Save all indices
and coefficients. Percentile (type 7) 2.5/97.5 bounds are approximate pointwise
95% intervals. Save Bonferroni bounds for the eight slopes within each model,
and paired upper-minus-median and low-minus-high slope comparisons separately.
Do not treat 5,980 days as independent years for inference.

Assess individual-year influence for both quantile models. The 95th percentile
of 65 summer averages has only about 3.25 upper-tail years, whereas daily fits
have more within-season tail observations but still only 65 year clusters.
Do not select block lengths, data variants or exclusions by significance.
Check and retain any quantile-line crossings without silently rearranging fits.

## Hottest calendar dates

For each cohort, average Tmax and Tmin separately by calendar date, with 30
values for every primary date. Search June-August for the maxima of the raw
means and centered 31-day means; 15/45-day windows are fixed sensitivities.
Padding uses May/September so all searched dates have full windows. Save all
ties (1e-10 F tolerance); the earliest tied date defines numerical shifts.
Later minus earlier calendar position is positive for a later summer peak.

Resample whole summers within each cohort, independently between cohorts and
jointly for both extrema and all dates. Use 9,999 independent-summer draws and
4,999 circular three-summer-block draws. Recompute each peak and paired date
shift; save empirical type-1 95% date/shift windows. These are approximate
sampling-variability assessments for a broad seasonal crest, not precise
physical peak-date confidence guarantees. Apply the same source-QC/rounding
checks as for winter. Plot both extrema on one shared Fahrenheit axis, retaining
the earlier-period blue/recent-period orange colors and thin/raw versus
thick/31-day-smoothed styling requested for the winter plot.

## Outputs and limitations

Keep new data and generated outputs in Git-ignored local-data/summer-temperature/
summer-1962-2026-v1/. Code and this design can be versioned separately.
Verify native-source revisions, 2026 coverage, all calendar denominators,
means and quantile weights, common samples, solver objectives, resampling
pairing, seeds, smoothers, ties and signs. Station/source/exposure changes,
the 1996 ASOS transition and citywide representativeness remain limitations.
Summer date shifts, daily upper-tail changes and unusually hot-summer changes
are distinct findings; none alone establishes causal attribution.
