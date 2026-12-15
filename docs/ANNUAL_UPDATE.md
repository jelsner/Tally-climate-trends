---

editor_options: 
  markdown: 
    wrap: 72
---

# Tallahassee climate: annual update guide

## Aim

Track how extreme heat and dry conditions are changing in Tallahassee using the airport record as a consistent observational reference. Interpret KBDI as a weather-derived indicator of accumulated moisture deficit. The city's climate is the subject of future updates; the earlier ANF fire application is historical research rather than a required part of the update.

Suggested cadence: once each January or February, subject to availability and quality checks, using the preceding complete calendar year. The first such update would assess the full 2026 record in early 2027. This is a maintenance plan; no scheduled refresh or reminder has been created.

## Indicators to retain

| Theme | Existing indicator | Interpretation for the city project |
|------------------------|------------------------|------------------------|
| Hot days | Annual count with daily maximum ≥100°F | Extreme daytime heat at the airport |
| Hot nights | Annual count with daily minimum ≥77°F | High daily minima at the airport; not a separate sunset-to-sunrise measurement |
| Freezing lows | Annual count with daily minimum ≤32°F | Airport freezing-day frequency; retain station-history sensitivity |
| Cool highs | Annual count with daily maximum <50°F | Days remaining below 50°F; exactly 50°F is excluded |
| Dryness | Annual and calendar-month mean KBDI deficit | Magnitude and seasonality of modeled moisture deficit |
| High deficit | Annual days with KBDI \>650 | Continuity with the existing analysis; not a city impact threshold or official drought category |
| Context | Rainfall totals and mean daily maximum/minimum temperatures | Describe accompanying weather trends without assuming a causal mechanism |

Dry-spell duration, recovery after rain, and coincident heat/high-deficit days are possible later additions. Define their thresholds and missing-data rules before evaluating trends; they are not current combined outputs.

The separate `cold-extremes/` runner analyzes complete calendar years through
2025 from the frozen heat-study inputs. Its report compares the full station
record with 1962-forward observations following the documented March 1961
airport relocation. Keep both periods visible in updates; do not substitute
the heat study's 2026 completion assumption for observed winter temperatures.

The separate `winter-warming/` analysis implements
[`WINTER_WARMING_PLAN.md`](WINTER_WARMING_PLAN.md) using complete winter seasons.
The frozen October 2026 daily snapshot supports winter 2025-26 even though
calendar year 2026 is incomplete. In a future version, update only through the
latest complete December-February season (and separately check November-March).
Keep the post-March-1961, full-record and recent-era comparisons, winter-level
coverage, fixed definitions and provider-quality sensitivities visible.

The separate `annual-rainfall/` runner now sums complete daily precipitation
years from a new December 2026 snapshot, with provider flags, presumed-zero
and sourced-supplement sensitivities, station/gauge periods and trend
uncertainty. It excludes unfinished 2026. Its snapshots and results remain
local-only under `local-data/daily-weather/`; it does not refresh the heat,
winter or KBDI inputs. A future annual release must preserve this version,
audit source revisions and supplements, and keep the full-record and
post-1961 comparisons visible.

KBDI ranges from 0 to 800 and represents modeled cumulative moisture deficit from drying and rainfall. Its historical fire-management origin does not make fire observations necessary to calculate it. It should not be presented as a direct measurement of soil water across Tallahassee, groundwater, or drinking water supply. See [NOAA/NIDIS KBDI documentation](https://www.drought.gov/data-maps-tools/keetch-byram-drought-index) and [NWS computational guidance](https://www.weather.gov/jan/kb_drought_index).

## Present implementation

| Component | What currently works | What an annual refresh still requires |
|------------------------|------------------------|------------------------|
| Heat: `extension-2026/` | Offline reproduction of the October 2026 snapshot with source-hash checks | A separate update run with configurable end year, fresh source snapshots, revised coverage checks, and reports without hard-coded 2026 text |
| Drought: `../KBDI/` | Cached reproduction and a refresh option in the existing research pipeline | A city-focused weather/KBDI entry point independent of fire downloads, forest boundaries, and fire models |
| Shared observations | Both analyses use USW00093805 GHCN-Daily data | One versioned airport source snapshot per update, with each analysis's transformations and supplemental values documented |

The existing heat command, run from this repository root, is:

``` sh
python3 extension-2026/run_analysis.py
```

It reproduces saved results; it does not retrieve current observations. Do not replace its source files with new downloads: that would invalidate the archived hash checks and would not update the hard-coded analysis dates.

The drought repository currently documents `Rscript scripts/run-all.R --refresh` from its own root. That command also refreshes and analyzes fire data and renders the earlier reports. It is not yet a dedicated city-climate updater. Its `scripts/climate.R` consumes prepared daily weather; it is not by itself a complete station refresh command.

## Checklist for each new release

1.  **Freeze the previous release.** Retain its raw observations, retrieval timestamps, source hashes, settings, software versions, tables, and report. Keep the original heat study and October 2026 extension reproducible.
2.  **Acquire a dated airport snapshot.** Use the official [NOAA GHCN-Daily station file](https://www.ncei.noaa.gov/pub/data/ghcn/daily/all/USW00093805.dly) for TMAX, TMIN, and PRCP, retaining the native values and quality flags. Record the retrieval date separately from the last valid date for each element. Check [format documentation](https://www.ncei.noaa.gov/pub/data/ghcn/daily/readme.txt) and station metadata as needed.
3.  **Audit coverage and revisions.** Check duplicate dates, leap years, missing values, rejected quality flags, and changes to older observations. Compare unresolved gaps with official daily/monthly climate reports and record any supplemental values separately. Missing rain is not zero rain; missing temperature is not a non-event. Preserve the heat analysis's documented conversion to integer Fahrenheit near its thresholds. Drought calculations use their documented unit conversions rather than inheriting heat rounding.
4.  **Apply eligibility rules.** Use complete eligible calendar years for the main annual update. Label partial-year summaries separately. The October 2026 heat extension assumes no further primary-threshold events after October 18; replace that assumption with checked observations in a new release, preserving the archived run. It cannot supply missing daily weather for KBDI. Retain the documented historical start-period treatment.
5.  **Recompute KBDI continuously.** Carry its state across year boundaries; do not initialize it afresh every January. Preserve the corrected rain algorithm and current baseline settings (initial KBDI 400, fixed mean annual rain 60 inches, 365 consecutive complete days for eligibility). After an input gap, retain the documented restart and spin-up rules. Keep the same settings across years and retain sensitivity checks. Complete temperature coverage alone does not establish KBDI eligibility.
6.  **Update estimates and figures.** Keep existing primary definitions and uncertainty methods, report each outcome's actual eligible years, and compare with the previous release. Preserve the frozen through-2018 heat models when extending their temporal validation. Distinguish changes from new years, archive revisions, and methodological changes.
7.  **Write a concise city-focused report.** Include the latest year's counts, annual/monthly dryness, long-term trends with intervals, data cutoff and completeness, and changes since the previous update. Report weakening or inconclusive trends as clearly as strengthening ones. Airport-based trends do not by themselves establish neighborhood conditions or causal attribution.

## Next implementation step

Build a versioned station-data refresh shared by the two analyses, parameterize the heat update, and separate weather/KBDI processing from the drought repository's fire workflow. A future combined runner should produce a new release without overwriting past results. The standalone `warming-normalization/` analysis now reproduces fixed 1945-2025 ratios from frozen inputs, but does not refresh weather or recalculate KBDI. This guide records the remaining updater direction; the existing scientific code and results have not been changed by this scope update.
