# Airport snow-report counts since March 29, 1961

Use the frozen GHCNh USW00093805 snapshot and fixed EST (UTC-5), retaining
all earlier inputs and analyses. This is a full-calendar-year snow-report
analysis, rather than the preceding December-February temperature analysis.
March-December 1961 and incomplete 2026 are tabulated but excluded from
complete-calendar-year models. The snapshot ends on December 9, 2026.

## Weather definitions

Decode all nine present-weather fields with NOAA's downloaded
ghcnh-present-weather-elements.pdf, keeping the MW/AW/AU namespaces distinct.
For falling snow (including mixtures and showers), use MW codes 68-75,83-86;
AW codes 67,68,70-73,85-87; and AU precipitation token SN, including compound
rain/snow tokens. Exclude AU vicinity, blowing and drifting descriptors from
falling snow at the station. Codes for sleet/ice pellets, freezing rain,
snow grains, isolated crystals, blowing snow and preceding-hour-only snow
are separate categories. Generic thunderstorm rain-and/or-snow codes do not
establish snow and must not be counted as positive snow reports.

Weather variables retain legacy QC; do not automatically transplant the new
six-core-variable temperature QC tests to them. Reject legacy suspect/error
codes using their source-specific meanings; retain untested blanks as such.
Save unclassified flags and every snow-like code with source provenance.
Deduplicate MW/AW/AU descriptions within the same harmonized timestamp.

The preliminary code/quality audit found SN codes paired with air temperatures
18.3,26.1,27.0 degrees C and wet bulbs 17.3,14.6,15.6 degrees C. Save these
as unresolved code/temperature conflicts. Report both source-QC-accepted snow
counts and a conservative temperature-consistent series requiring a valid
not-rejected air temperature <=10 degrees C (50 F). This loose physical screen
does not require freezing air, verify every retained snow report, or prove the
weather code rather than the temperature was wrong. It is fixed here before
examining annual totals or trends; never change it to obtain a preferred slope.
Counts adding snow grains/isolated crystals are a separate sensitivity.

## Sampling and coverage

Main hourly counts attach these weather flags to the previously selected
primary original timestamps, one per fixed clock hour, without selecting a
replacement because it reports snow. Count each selected hour at most once.
Weather is classified independently of temperature QC; temperature consistency
is a separately labelled screen. Weather report type and temperature report
type can differ within a harmonized GHCNh row, so excluding explicit special
temperature reports does not certify all weather came from routine messages.

Also count the all-reports and +/-10-minute selected variants, total accepted
snow-bearing harmonized timestamps, and distinct actual EST hour bins with any
accepted snow-bearing timestamp. The last two are discovery diagnostics:
specials and changing reporting frequency alter detection opportunities.
Any-report hour bins and nominal fixed-hour samples have different boundaries.

Save annual and year/month/hour availability, explicit weather-code availability,
blank-code hours, source/report-type changes, and snow dates. Blank weather
fields are not certified snow-free observations: the archive can omit clear
weather codes, and coding conventions change. Zero means no accepted snow
code in this sample, not a demonstrated absence of snow. Do not divide snow
counts by the number of nonblank weather codes; that conditions on weather.

## Change over time

Show every year's integer counts and numbers of years with/without snow codes.
Compare equal 32-year blocks 1962-1993 and 1994-2025, with available-hour
denominators and coverage eligibility. For descriptive trend fits, require a
complete calendar window, >=95% selected hours overall and >=90% within each
calendar-year cold month (January-March and November-December). Keep failed
years visible. This is report-availability screening, not weather completeness.

Fit negative-binomial annual recorded snow-hour counts versus year, with an
available-selected-hour exposure offset, using the existing verified count
method and actual-year lag-four HAC covariance. Compare accepted-only and
temperature-consistent counts, broader frozen-particle definition and selected
variants; check lag 1/8 for the main model. Show influence by leaving out each
positive-snow year individually. Also fit the annual probability of any coded
snow with logistic regression and the same calendar-lag covariance. Do not
interpret reporting-code trends as a homogeneous climatic snowfall trend.
Snow hours cluster within storms; years, not individual hours, are the trend
analysis units. Hour counts do not measure snow accumulation or exact duration.

Store raw-code inventories, provenance, annual tables, event-date tables,
model estimates, plots, checks, hashes and report under Git-ignored
local-data/hourly-weather/ghcnh-2026-12-15/snow-reports-v1/.
