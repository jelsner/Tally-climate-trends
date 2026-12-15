# Conditional quantile trends in annual precipitation, 1962-2025

This is a separate follow-up to the annual-rainfall study. Fix this design
before inspecting quantile slopes or confidence intervals. Use the same
primary complete annual totals from 1962-2025: 63 years, excluding 2004.
Retain the sourced August 18, 2025 trace supplement and all prior daily flags
and completeness rules. Do not alter the earlier study or its inputs.

Fit four linear conditional quantile models at tau=0.50,0.75,0.90,0.95:

    Q_tau(annual precipitation in inches | year)
      = intercept_tau + slope_tau * (year - 2000)/10

Each slope is inches per decade. Fit all years at every tau, rather than
regressing just the wettest years or fixed unconditional percentile groups.
Use quantreg's Barrodale-Roberts solver. Check each main solution against
the Frisch-Newton solver and an independent enumeration of all lines through
two observations, comparing the quantile check-loss objectives.

Main uncertainty: 9,999 circular four-calendar-year pairs-block bootstrap
replicates. Resample (original year, annual total) together, retaining original
year values in the regression. Start from the full 64-position calendar grid,
with the unavailable 2004 position retained. Circular blocks can wrap the end
of that grid. Sample enough blocks to span 64 positions and discard unavailable
2004 positions after resampling; do not compress 2003 and 2005 into adjacent
calendar positions. Thus usable resample size can vary. This case-block method
is an approximate dependence/heteroskedasticity sensitivity for the linear
trend model, not a guarantee of stationary climate or valid small-tail coverage.

Use the same resampling indices for all four tau values to preserve their
association. Save 2.5/97.5 percentile slope bounds as pointwise approximate
95% confidence intervals. Also save Bonferroni percentile bounds across the
four slopes as an approximate simultaneous family. Compare each of the three
upper-quantile slopes with the median using paired bootstrap differences,
with pointwise and three-contrast Bonferroni bounds. Separate coefficient
significance tests or overlapping individual intervals do not test differences.

Sensitivity: 4,999 replicates each for calendar block lengths 1 and 8, with
fixed recorded seeds. Do not choose the block length according to significance.
Save failed/nonunique-solution diagnostics. Unexpected solver failures stop
the analysis; known nonuniqueness warnings are counted, not silently erased.
Verify an objective-based sample of resampled fits with the independent solver.

Repeat point estimates leaving out each eligible year once, and excluding 2025
(the provider-only complete-year sample), reporting changes rather than choosing
exclusions. Inspect year-specific influence, especially the wettest years.
Check whether independently fitted quantile lines cross within 1962-2025;
save any crossings and do not silently rearrange the fitted coefficients.

The 90th and especially 95th percentile fits have little upper-tail information
in 63 observations: n*(1-tau) is about 6.3 and 3.15, respectively. Treat tail
intervals and percentile-difference comparisons as exploratory, even with many
bootstrap draws. More resampling does not create more observed wet years.
These are conditional annual-total quantiles, not trends in daily storm
intensity or return levels. Station/gauge/exposure limitations still apply.

Save estimates, fitted values, bootstrap indices and coefficients, paired
contrasts, influence tables, diagnostics, hashes, plots, report and verification
under Git-ignored local-data/daily-weather/ghcnd-2026-12-15/annual-quantiles-v1/.
Verify previous source hashes and annual checks, exact sample membership,
objective minima, response/year scaling, missing-calendar-position handling,
the shared resampling design, solver agreement and deterministic reproduction.
