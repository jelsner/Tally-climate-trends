# Warming by winter clock hour

Interpret this follow-up in the context of the preceding winter analysis:
December-February (DJF), beginning with winter 1961-62, fixed EST (UTC-5).
These are winter trends, not annual trends. Save this design before inspecting
the 24 slopes. Preserve the earlier data, rules and analyses.

For each eligible winter and each clock hour, average the saved month/hour
cell means with calendar-day month weights. Use the same primary99-eligible
winters for all 24 hours, with no hour-specific eligibility or gap filling.
The mean across the 24 winter-hour means must equal the earlier all-hour
winter mean. Fixed-hour means measure temperature near a clock hour; they
are not daily extrema or 24-hour temperature integrals.

Fit each hour against winter ending year in degrees F per decade, reusing
the actual-calendar-year lag-four HAC covariance, n/(n-2) correction and
t(n-2) intervals from winter-warming/statistics.R. Save lag-one and lag-eight
uncertainty checks. Rank estimates descriptively; do not interpret the rank
as proof that one clock hour warms more rapidly than its neighbors.

Compare all 276 hour pairs by fitting within-winter temperature differences.
This retains covariance between hours, unlike comparing separate confidence
intervals or significance tests. Adjust two-sided pairwise p-values with Holm
across all 276 primary comparisons; also save Bonferroni simultaneous 95%
intervals. This accounts for choosing the largest/smallest slopes after seeing
all hours, subject to the inherited asymptotic HAC approximation. Save
24-hour Bonferroni intervals for individual slopes as a separate family.

Repeat descriptive hour rankings for strict100 and relaxed95 completeness,
November-March, and the all-report and +/-10-minute selections. Completeness
changes the retained winters; show counts and avoid attributing own-sample
differences entirely to the selection method. These are exploratory sensitivity
checks, not alternate rules chosen to maximize an effect.

Save winter/hour means, ranked estimates, all pairwise comparisons, figures,
hashes, checks and a report in Git-ignored
local-data/hourly-weather/ghcnh-2026-12-15/winter-hour-trends-v1/.
Check prior input hashes and verification, common winter sets, monthly weights,
the earlier seasonal/day/night mean identities, average-slope identity, and
the paired-slope identity. Do not refresh inputs or alter station-history
interpretations. Airport reporting/instrument changes remain limitations.
