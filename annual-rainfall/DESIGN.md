# Annual precipitation totals and trends

Fix this design before calculating annual totals or trend estimates. Use NOAA
GHCN-Daily USW00093805 as a daily accumulation record, rather than summing
overlapping hourly precipitation intervals. This measures total liquid-equivalent
precipitation (including melted frozen precipitation), commonly described here
as annual rainfall. Interpret it as an airport-based indicator.

## Sources and calendar

Freeze a separate daily snapshot dated 2026-12-15 under Git-ignored
local-data/daily-weather/ghcnd-2026-12-15/. Keep the previous October 2026 heat
inputs and all other analyses unchanged. Retain source hashes, URLs, headers,
retrieval time, original integer tenths of millimeters, and all three flags.
Compare all overlapping PRCP values and flags against the frozen October file.
Use the existing archived HOMR station/precipitation-equipment history, labelled
as the October metadata snapshot rather than newly verified complete history.

Calendar years are January-December using daily reporting dates. Leap years
have 366 expected dates. March-December 1940 and unfinished 2026 are partial
years; never extrapolate their annual totals or include them in annual models.
The current daily file extends through December 11, 2026. A future refresh
requires a separate version; an existing snapshot is verified, not overwritten.

## Daily and annual completeness

Primary: require numeric nonnegative PRCP, a blank quality flag, and measurement
flag blank or T. Missing -9999 values, failed QC and unsupported flags are not
zero rain. Treat trace T as zero at the archive's accumulation precision, retaining
trace-day counts. Do not round individual days to hundredths of inches before
summing. Convert the final integer sum using 254 tenths-mm per inch.

Inspect MDPR/DAPR/DWPR multi-day accumulation elements and A-G/H/I measurement
flags. None are present in the audited airport snapshot. If they appear, stop
and resolve interval accounting before summing; never add overlapping totals
to daily PRCP or assign an accumulation crossing a year boundary to one year.

The archive marks 372 days in 1946-47 with P (missing presumed zero). These
do not enter primary complete-year totals. An explicitly labelled provider-zero
sensitivity accepts P only when its stored value is zero and QC is blank.

Primary supplemental input: the existing NOAA Local Climatological Data daily
summary for August 2025, generated April 1, 2026, explicitly lists a trace on
August 18, the one missing 2025 PRCP day. Supplement that single date as a trace
at zero numeric precision, preserving its original missing value and separately
recording source, units and reason. This is a sourced observation, not an assumed
dry day. Check the supplemented August total against the printed 7.18-inch
monthly total, allowing for daily metric-versus-inch rounding. Never replace
an existing different valid value without review.

Report provider-only and supplemented series, plus the P-flag sensitivity.
Every annual total must have all 365/366 dates covered under its stated rule.
Incomplete years retain observed partial sums as explicitly incomplete, but
their annual-total fields are missing. No scaling by valid-day fraction, weather
interpolation, automatic nearby-station filling, or general repair inherited
from the temperature analysis. Save all missing/flagged dates and reasons.

## Trends and comparisons

Main comparison: 1962-2025, the full calendar years after the March 1961 airport
move. Also report the longer station record (candidate years 1941-2025), the
1966-forward period after the documented 1965 precipitation-equipment transition,
and 1997-forward as a shorter-period sensitivity. A year that straddles the
1961 move remains in the long series but is excluded in an additional check.
Do not splice the older downtown station into the airport record.

Fit annual totals versus year using OLS, in inches per decade, reusing verified
linear-model methods from winter-warming/statistics.R. Use actual-calendar-year
lag-four Bartlett/Newey-West covariance, n/(n-2) scaling and t(n-2) intervals.
Check lags 1 and 8. Omitted years must not compress time. Retain all real wet
and dry years. Add the median of all pairwise year slopes (Theil-Sen point
estimate) and leave-one-year-out OLS influence as descriptive robustness checks,
without inventing confidence intervals or selecting exclusions to improve fits.

Compare observed annual means for 1962-1991 and 1996-2025, giving their actual
complete-year counts. Describe incomplete blocks as eligible-year means,
rather than official climate normals. Show wettest/driest eligible years,
interannual variability, recent complete-year totals and any excluded years.
The longer versus post-move contrasts address station eras but do not homogenize
gauges, exposure or daily observation-time changes. Do not infer rain intensity,
dry-spell behavior, drought or KBDI changes from annual totals alone.

## Outputs and checks

Save daily provenance, flags, monthly/annual totals and coverage, source revision
audit, metadata extracts, comparisons, model estimates, fitted curves, figures,
verification and report under the snapshot's annual-rainfall-v1/ directory.
Keep data and generated results Git-ignored; code and design may be versioned.
Check fixed-width parsing with an independent parser, unique dates, leap-day
denominators, integer-unit sums, trace handling, all monthly/annual sum identities,
the known August 2025 supplement, missing/P-flag exclusions and source hashes.
