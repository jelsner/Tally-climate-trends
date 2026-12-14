# Tallahassee climate trends per degree of global warming

This report expresses historical airport climate trends relative to global warming. The ratios describe co-trends; they do not attribute all local change to global warming or estimate a response to the next degree of warming.

The NASA GISTEMP v4 annual global land-ocean record gives a linear warming rate of **0.1498 degrees C per decade** over 1945-2025 (81 years; 95% interval 0.1249 to 0.1747). Fitted warming over the 80 elapsed years is **1.199 degrees C**. This is a fitted change, not a raw endpoint difference.

## Annual indicators

| Annual indicator | Local trend per decade | Increase per global degree C | Conditional 95% interval | Eligible years |
| --- | --- | --- | --- | --- |
| Annual mean KBDI-equivalent moisture deficit | 2.626 mm | 17.53 mm | 3.85 to 31.20 | 1945-2024 (n=69) |
| Annual hot days: Tmax >=100 F | 0.417 days/year | 2.78 days/year | 1.08 to 4.48 | 1945-2025 (n=81) |
| Annual hot nights: Tmin >=77 F | 1.152 nights/year | 7.69 nights/year | 4.30 to 11.07 | 1945-2025 (n=81) |

Hot days have daily maximum temperature at least 100 degrees F (approximately 37.8 degrees C); hot nights have daily minimum at least 77 degrees F (25 degrees C). A hot night here is a high daily minimum, not a separate sunset-to-sunrise measurement. All 81 heat years from 1945 through 2025 have complete calendar coverage. Saved counts were independently recalculated from daily observations, retaining the earlier integer-Fahrenheit processing and documented repairs. No partial 2026 counts enter these calculations.

Suggested communication: "Relative to global warming since 1945, Tallahassee airport trends correspond to approximately 18 mm more annual mean modeled moisture deficit, 3 additional very hot days per year, and 8 additional very hot nights per year for each 1 degree C of global warming. This normalization does not attribute all local change to warming."

## What the water indicator means

KBDI is modeled moisture deficit rather than directly measured soil moisture or an annual water-loss flux. One KBDI point is equivalent to 0.254 mm of water deficit. Larger values mean drier modeled conditions. Annual mean deficit is the day-weighted average of 12 complete eligible months. Do not sum the monthly trends or multiply the mean deficit by 365 and label the result annual water loss. It does not measure municipal water supply, groundwater, or conditions in every neighborhood.

The annual KBDI fit retains 69 eligible years spanning 1945-2024. The August 18, 2025 weather gap and required 365-day restart/spin-up period exclude the 2025 annual mean. Existing KBDI settings, flags and exclusions are preserved (initial KBDI 400, fixed mean annual rainfall 60 inches). No missing rain was filled and the index was not recalculated here.

Using a global reference ending with the last eligible annual KBDI year changes its normalized estimate from 17.53 to 17.83 mm per degree C. The full exact-eligible-year and endpoint sensitivity results are in [denominator_sensitivity.csv](denominator_sensitivity.csv).

## Method and uncertainty

For an additive summary, each local linear time slope is divided by the global linear time slope. Both are ordinary least squares. This is a ratio of temporal trends, not a regression of local conditions on global temperature. The global anomaly baseline (1951-1980) does not affect the slope. Each monthly index uses the same annual-mean global reference. Warming has not been linear throughout the period; the results are period-dependent historical summaries. Station history and other local influences can contribute to local trends.

Local and global trend intervals use lag-3 Newey-West covariance, without prewhitening, finite-sample adjustment n/(n-2), and a t(n-2) reference. As in the existing KBDI analysis, covariance lags operate on retained annual observations when years are missing. Conditional local intervals divide the local limits by the observed positive global slope; they exclude uncertainty in that denominator and its covariance with local slopes. The global interval is reported separately above. These are pointwise intervals. The three annual comparisons are not multiplicity-adjusted.

## Check against the earlier heat count models

The earlier heat scripts use negative-binomial NB2 counts with a log-linear time trend. That multiplicative model differs from the primary additive linear summary above. Refit over 1945-2025, retaining zero-count years, it gives:

| Indicator | Fitted annual count in 1945 | Fitted annual count in 2025 | Average annual count increase per degree C |
| --- | --- | --- | --- |
| TMAX_100 | 0.393 | 4.528 | 3.45 |
| TMIN_77 | 0.211 | 10.521 | 8.60 |

The last column is the fitted 2025-minus-1945 annual count change divided by fitted global warming over that same period. It is a full-period secant average, not a constant instantaneous count response. Linear fits are descriptive additive summaries, not nonnegative count-generating forecast models. No original or frozen validation model is overwritten.

## Monthly moisture-deficit supplement

| Month | mm per global degree C | Conditional 95% interval | Adjusted p | Last eligible year |
| --- | --- | --- | --- | --- |
| January | 8.5 | -25.0 to 42.0 | 0.670 | 2025 |
| February | 4.2 | -28.5 to 36.9 | 0.798 | 2025 |
| March | 6.2 | -18.0 to 30.5 | 0.670 | 2025 |
| April | 15.3 | -7.1 to 37.7 | 0.265 | 2025 |
| May | 31.0 | 11.2 to 50.8 | 0.031 | 2025 |
| June | 17.6 | -7.2 to 42.4 | 0.265 | 2025 |
| July | 13.0 | -7.6 to 33.6 | 0.284 | 2025 |
| August | 26.3 | 4.8 to 47.7 | 0.100 | 2024 |
| September | 21.2 | 2.6 to 39.9 | 0.100 | 2024 |
| October | 26.7 | 2.2 to 51.3 | 0.100 | 2024 |
| November | 20.3 | -1.0 to 41.6 | 0.146 | 2024 |
| December | 17.7 | -5.9 to 41.3 | 0.265 | 2024 |

Monthly intervals use the same fixed-denominator convention. Adjusted p-values use Benjamini-Hochberg correction across the twelve local monthly tests; normalization by a positive fixed global slope does not change these tests. August-December have no eligible 2025 KBDI mean and end in 2024. Earlier missing or spin-up-affected months are also excluded.

## Sources and reproduction

- GISTEMP Team (2026), GISS Surface Temperature Analysis, version 4, NASA Goddard Institute for Space Studies. Frozen download accessed 2026-12-14: [NASA GISTEMP](https://data.giss.nasa.gov/gistemp/), [annual/monthly global CSV](https://data.giss.nasa.gov/gistemp/tabledata_v4/GLB.Ts+dSST.csv). Only 1945-2025 annual J-D values enter the analysis.
- Lenssen et al. (2024), A GISTEMPv4 observational uncertainty ensemble, Journal of Geophysical Research: Atmospheres, 129, e2023JD040179. [DOI](https://doi.org/10.1029/2023JD040179).
- KBDI annual/monthly processed snapshots copied without alteration from the neighboring KBDI repository. Its documented quality control and spin-up rules determine eligibility. [Index documentation](https://www.drought.gov/data-maps-tools/keetch-byram-drought-index).
- Heat inputs are the existing `extension-2026/data/annual_counts.csv` and `airport_daily_analysis.csv`. See `extension-2026/README.md` and `REPORT.md` for source history, rounding, station checks, and documented NOAA LCD repairs. This script does not refresh weather observations.

From the repository root, run:

```sh
Rscript warming-normalization/run_analysis.R
```

Dependencies are R, MASS and sandwich. The script runs offline; it verifies frozen source hashes before computing results. It checks full daily heat coverage, threshold counts and KBDI monthly-to-annual aggregation. Outputs include this generated report, annual and monthly result CSVs, the global reference, negative-binomial comparison, denominator sensitivities, a coverage audit, input hashes and R session information.

