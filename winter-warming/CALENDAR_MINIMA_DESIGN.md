# Dates of the coldest average daily low and high

The user selected winters ending 1962-1991 versus winters ending 1997-2026,
matching the preceding winter-temperature study. Each block has 30 winters.
December is assigned to the following winter-ending year. These are winter
cohorts, not complete-calendar-year 30-year blocks from the rainfall analysis.
Fix this design before examining calendar-day averages or minimum dates.

## Daily source and calendar

Reuse the preserved continuity daily TMIN/TMAX series in
extension-2026/data/airport_daily_analysis.csv, with the existing frozen source
hashes, provider flags, provenance and inherited temperature repairs. Preserve
the earlier winter results. Both periods follow the March 1961 airport move.

Read November-March for each winter to provide padding for centered smoothers.
Require complete paired daily extrema for an included winter over this extended
window. Verify the original December-February winter means against the prior
study before excluding leap days from calendar-date averages. Use the same
winters for TMIN and TMAX within each source/period.

Calendar-day comparisons use the common November 1-March 31 grid with February
29 removed: every included calendar date has the same 30 observations in the
primary series. Save leap-day observations and their separate means as a
diagnostic, without allowing the smaller leap-day sample to determine minima.
Use an unrolled winter calendar with December followed by January and February,
so differences across New Year are signed correctly.

## Minimum definitions

Calculate the unrounded mean TMIN and mean TMAX for every calendar date.
The literal raw minimum is the lowest such mean within December-February.
Report all ties within 1e-10 F; do not round before selecting a minimum.

Also calculate a centered 31-common-calendar-day moving average of those daily
means. Its DJF minimum estimates the coldest part of the seasonal cycle with
less calendar-day weather noise. Padding extends into November/March, so the
full window exists even at the DJF edges. Repeat with 15 and 45 days. These
are deliberately defined seasonal averages, not official daily climate normals
or estimates with day-level physical precision. Report both raw and smoothed
dates; distinguish a descriptive change from evidence of a shift.

For numerical date differences and bootstrap draws, use the earliest tied
minimum date, while retaining all point-estimate ties in tables. Later minus
earlier calendar position is positive for a shift later in winter. This is a
calendar-date difference; remove February 29 consistently in every winter.

## Uncertainty and sensitivities

Resample whole winters within each 30-winter period, independently between
periods, with the same draw applied to both extrema and all calendar dates.
This preserves within-winter cold-spell and day/night associations. Use 9,999
independent-winter pairs draws as the main variability assessment and 4,999
circular three-winter block draws as interannual-dependence sensitivity. Save
fixed seeds and draw indices. For every draw recompute the daily climatology,
the raw and each smoothed curve, each minimum date, and the later-minus-earlier
date change. Save empirical 2.5/97.5 percentile date/shift windows (quantile type
1 for discrete dates). Treat these as approximate bootstrap uncertainty, not
exact calendar-date confidence guarantees. Do not manufacture p-values from
date sign proportions or compare separate-period intervals as a shift test.

The inherited provider QC flags January 20 TMIN and January 21 TMAX in winter
1962-63. Retain that winter in the same primary continuity series used earlier,
but show date sensitivities excluding the full affected winter, using primary
values on matched QC-eligible winters, provider-rounded Fahrenheit, and exact
provider conversion. Apply provider eligibility to the complete padded window.
Display actual winter counts for these sensitivity comparisons. Do not select
the source/smoothing definition according to whether a shift appears significant.

## Outputs and interpretation

Save source hashes, dates, temperatures, calendar-day sample counts, curves,
bootstrap indices and draws, date-change summaries, QC sensitivities, plots,
checks and report in Git-ignored local-data/temperature-calendar-minima/
winter-periods-v1/. Version new code/design separately from data and outputs.
Check calendar membership, 30 observations per date, leap-day handling,
independent smoother calculations, earlier winter-mean agreement, paired
resampling, signs across New Year, ties and seeded reproduction. Date minima
are estimates of a broad cold-season trough, not fixed dates of annual frost
risk, individual-year coldest events, causal attribution, or a homogenized
citywide climatology.
