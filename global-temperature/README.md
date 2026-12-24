# Airport and global monthly temperature correlations

Run from the repository root:

```sh
python3 global-temperature/download.py
Rscript global-temperature/run_analysis.R
python3 global-temperature/validate.py
```

Sources and outputs stay Git-ignored under
`local-data/global-temperature/berkeley-2026-12-23/`. Existing source hashes must
pass on rerun; refreshes require a separate release. Earlier climate analyses
and their source snapshots are unchanged.

The primary sample is January 1962–December 2025, after the airport move:
64 pairs for each calendar month. Tallahassee's monthly temperature averages
all daily high/low midpoints from the preserved continuity series, including
its documented historical repairs. Each primary month has all calendar days.
This daily midpoint estimator differs slightly from the mean of all 24 hours;
a separate fixed-hour sensitivity checks that choice. The global series is
Berkeley Earth's current global land/ocean monthly anomaly (BEST-HR beta,
December 2026 snapshot). Berkeley Earth labels this updated series preliminary;
the frozen NASA GISTEMP v4 record provides an independent-product sensitivity.
The global records can share station inputs, so they are not wholly independent
observing systems and Tallahassee has not been removed from their construction.

For each calendar month, regress both temperatures separately on an intercept
and year, then correlate the two residual series across years. This is the
partial Pearson correlation controlling linear time, rather than a correlation
inflated by the shared seasonal cycle or long-term linear warming. The supplied
global anomalies are relative to 1951–1980; an additive baseline change cannot
affect these residual correlations. Also save raw within-calendar-month
correlations and Spearman correlations of the detrended values.

The conditional proportion is the observed fraction of years with a positive
Tallahassee residual among years with a positive global residual. Compare it
with Tallahassee's positive-residual fraction across all years and its fraction
when the global residual is negative. Positive residual means warmer than the
fitted expectation for that calendar month/year, **not** warmer than a fixed
1991–2020 normal. The event fraction need not be exactly 50%: OLS centers means,
not medians. These are concurrent descriptive associations, not forecast skill,
causal effects, or a measure of the airport's contribution to global warming.

Pointwise 95% uncertainty intervals resample paired circular blocks of entire
years, preserving the twelve-month vector together. The main intervals use
four-year blocks and 4,999 replicates, refitting both trends in every replicate.
One- and eight-year blocks use 1,999 replicates each. These intervals are not
simultaneous intervals over twelve months. HAC tests of the global coefficient
in `local ~ global + year` use Bartlett calendar-year lag 3, a finite-sample
covariance correction and a t reference with n−3 degrees of freedom. Holm
adjustment covers the twelve primary month tests; the annual-mean comparison
is supporting and excluded from that family. Autocorrelation treatment remains
an approximation for these short records.

Sensitivity tables check quadratic and natural-cubic-spline (df=4) time controls,
a linear trend plus a post-1996 ASOS indicator, the 1997–2025 period, available
complete 2026 months, provider-QC-only daily extrema, strict and relaxed hourly
coverage, NASA GISTEMP, and the legacy Berkeley Earth product (air over sea ice
section only). Matched primary estimates distinguish changed values/products
from changed sample years. Hourly means give the 24 clock-hour cell means equal
weight; strict months require a full expected grid, ≥98% observed hours and
≥90% coverage at every clock hour, and relaxed months require ≥90% and ≥80%.
Provider-QC monthly means require paired, unflagged extrema on every day.
Missing months/days are never filled or replaced from another station.

Main outputs in `monthly-correlation-v1/`:

- `monthly_temperature_correlations.png`: raw and detrended correlations.
- `monthly_conditional_warm_probabilities.png`: observed conditional proportions.
- `monthly_detrended_scatterplots.png`: paired departures for each month.
- `monthly_correlations_and_probabilities.csv`: estimates, event counts,
  intervals and twelve-test adjustment.
- `source_and_detrending_sensitivities.csv`: estimator/sample comparisons.
- `REPORT.md`: results and limitations.
- Monthly/daily source and coverage audits, frozen input manifests, bootstrap
  draws, verification and session information support reproduction.

The airport record is not homogenized by this analysis. The 1961 move is avoided,
but exposure, instrument and reporting changes (including ASOS in 1996) remain
potential influences. Linear detrending removes linear time dependence only;
nonlinear detrending and source sensitivities govern how broadly to interpret
the residual association. Global reconstruction uncertainty is not propagated
through the sampling intervals; Berkeley Earth's published monthly uncertainty
is retained in the paired source table.

Sources: [Berkeley Earth data](https://berkeleyearth.org/data/),
[BEST-HR global monthly summary](https://storage.googleapis.com/berkeley-earth-temperature-hr/global/Global_TAVG_monthly.txt),
[BEST-HR description, under review](https://doi.org/10.5194/essd-2026-412),
[legacy land/ocean methods](https://doi.org/10.5194/essd-12-3469-2020),
[NASA GISTEMP](https://data.giss.nasa.gov/gistemp/), and the project's preserved
NOAA airport source and station-history snapshots.

## Temperature-anomaly counterparts (statistical antipode exploration)

```sh
python3 global-temperature/download_antipode.py
Rscript global-temperature/temperature_antipode.R
python3 global-temperature/validate_antipode.py
```

This separate exploration finds the most negative same-month detrended
temperature correlation with Tallahassee across the Berkeley Earth BEST-HR beta
5° land/ocean grid, using the same complete 1962–2025 monthly airport sample.
Only the 2,314 cells with every month observed enter the search. A separate
majority-land search uses the 765 cells with land fraction ≥0.5. Missing cells
are excluded; no spatial or temporal values are filled.

Twelve individual month maps are accompanied by a year-round map and four
season-month maps. Pooled summaries standardize within each calendar month
before pooling, giving the constituent months equal weight; they are not
correlations of annual or seasonal means. Separate trends are fit at every
location. Quadratic controls are a sensitivity. The geometric antipode is
evaluated separately at the nearest eligible grid cell.

The minimum found on the full map is a selected statistic, not a preselected
point estimate. Discovery in 1962–1993 and evaluation at the unchanged point
in 1994–2025 (and the reverse) check stability. A circular whole-year shift
diagnostic repeats the entire spatial search; its 64-shift reference fractions
assume approximate stationarity and are not exact p values. No naive confidence
interval is claimed for a winner selected from thousands of cells.

Results, source hashes, gridded cell series, all map values, split validation,
search diagnostics, figures and a literature/interpretation report remain under
Git-ignored `local-data/global-temperature/antipode-2026-12-23/analysis-v1/`.
The western United States is the strongest year-round candidate region, but
the location changes with month and discovery period. This is an application
of existing one-point-correlation / teleconnectivity ideas. Independent gridded
data and finer regional aggregation are needed before treating one selected
center as definitive. Ocean cells primarily represent SST; the local airport
is not homogenized and the field can share input data with it.
