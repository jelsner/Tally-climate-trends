# Tallahassee climate project

## Purpose

Maintain evidence on climate trends relevant to the city of Tallahassee, with
extreme hot days/nights and drought/dry conditions as the primary themes.
The airport station (NOAA GHCN-Daily USW00093805) is the observational reference.
Describe its results as airport-based indicators of local climate, with spatial
limitations stated when drawing conclusions about the city.

## Scope and continuity

- Future KBDI work concerns Tallahassee dryness, rather than ANF wildfire
  occurrence, burned area, or fire prediction. Preserve earlier research as
  historical material; do not treat it as a requirement for the city analysis.
- KBDI is modeled moisture deficit, not measured neighborhood soil moisture,
  municipal water availability, or an official drought declaration.
- Prefer a yearly update after the preceding calendar year's observations are
  available and checked. Follow `docs/ANNUAL_UPDATE.md`; no recurring job is enabled.
- Preserve published analyses, frozen validation models, source snapshots,
  thresholds, and documented repairs. Save subsequent updates separately.
- Check coverage, quality flags, unit conversion, source revisions, station
  history, and KBDI gap/spin-up handling before interpreting updated trends.
- Report uncertainty and distinguish a single year's weather from long-term
  change. New data may strengthen, weaken, or leave a trend inconclusive.

## Current layout

- `extension-2026/`: preserved heat study, source snapshots, scripts and results.
- `warming-normalization/`: offline annual/monthly climate-per-degree analysis,
  frozen KBDI/GISTEMP inputs and generated Markdown report.
- `docs/`: annual update guide, repository map and cleanup decisions.
- `archive/`: older exploratory notebooks and publication-era figures.
- The full drought index/weather processing and historical ANF fire application
  remain in the separate neighboring `../KBDI/` repository. The normalization
  snapshots permit reproduction here without importing its fire dependencies.

Do not delete or move frozen heat source snapshots just because their dates are
old. They are inputs to the preserved study. Do not alter saved source hashes
to bypass a failed check; prepare a separate version for refreshed observations.
