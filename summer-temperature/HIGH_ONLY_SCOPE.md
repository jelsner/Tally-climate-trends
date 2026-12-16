# User clarification: quantile trends only for high temperatures

The user explicitly confirmed 1962-1991 versus 1997-2026 and requested quantile
trends only for high temperatures. This clarification supersedes the TMIN
quantile and paired low-minus-high quantile portions of DESIGN.md. Mean trends,
paired mean-rate comparisons, and hottest calendar dates still cover both
TMAX and TMIN. No low-temperature quantile trend is computed in this release.

For TMAX retain both clearly labelled interpretations: percentiles of individual
JJA daily highs, and percentiles across the 65 summer-average daily highs.
Main pointwise intervals still use 9,999 four-year block bootstrap draws.
Bonferroni percentile bounds now cover four high-temperature slopes within
each model; upper-minus-median contrasts form a three-contrast family per model.
There are no low-minus-high quantile contrasts in this release.

Save the final clarified release separately in Git-ignored
local-data/summer-temperature/summer-1962-2026-high-quantiles-v1/.
The interrupted exploratory outputs are not used as the final report. Daily
sources, repairs, complete-summer rules and the original design remain preserved.
