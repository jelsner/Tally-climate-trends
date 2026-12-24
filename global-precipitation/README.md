# Monthly precipitation counterparts for Tallahassee

This repeats the temperature spatial-counterpart search using monthly total
precipitation, separate calendar-month detrending, pooled standardized month
summaries, split-period checks and a search-aware circular-shift diagnostic.

```sh
python3 global-precipitation/download.py
Rscript global-precipitation/run_analysis.R
python3 global-precipitation/validate.py
```

Requirements: Python standard library and system curl; R packages data.table,
ggplot2, jsonlite, ncdf4 and maps. Existing GPCC and airport snapshot hashes must
pass; new source versions require a separate release rather than overwritten
hashes. All downloaded and generated files stay Git-ignored under
`local-data/global-precipitation/gpcc-2026-12-23/`.

The airport input is the previous daily-rainfall analysis's complete-month
series, including its documented August 2025 trace supplement. No new missing
precipitation is filled or scaled. The primary sample uses 63 complete years,
1962–2025 excluding 2004 because March and July have unsupported daily values.
An available-month sensitivity retains the other ten valid 2004 months.

The spatial source is GPCC Precipitation Analysis Monthly V2025 at 2.5°, using
`precip` in mm/month, not the climatologically infilled `precip_infill` field.
The 25 historical/monthly packages all pass the publisher's MD5 checksums;
compressed sources, checksum files and unpacked NetCDF files are SHA256-frozen.
This is a land precipitation search: ocean counterparts and the geographic
antipode in the Indian Ocean are not evaluated. Coastal cells may have their
centers offshore while containing land.

Primary eligibility requires all 768 GPCC months in 1962–2025 and nonconstant
calendar-month precipitation after detrending within the full period and each
half. All 3,574 eligible cells use the same primary 756 local/global monthly
pairs. Grid availability is distinct from gauge support: counts and mean
interpolation distance are saved. Separate searches restrict mean interpolation
distance to ≤500 km in ≥90% of months, or mean annual precipitation to ≥100 mm.
These sensitivity restrictions do not hide sparse/arid cells in the primary
search.

Each month gets independent intercept/year controls at both locations. Pooled
YearRound/DJF/MAM/JJA/SON values standardize within each calendar month and then
pool the residuals, equivalently averaging the constituent monthly correlations.
They are not correlations of annual or seasonal totals; DJF pools month
anomalies rather than constructing winters across calendar-year boundaries.
Square-root totals before detrending, rank correlations of detrended raw totals,
quadratic trends and available-month sampling are saved as sensitivities.

Select a minimum in 1962–1993 (32 years), then evaluate its unchanged cell in
1994–2025 excluding 2004 (31 years), with trends fitted separately. Repeat in
reverse. Same-cell half-period values at a full-period winner are descriptive
and are not independent validation. The circular-shift reference repeats the
full spatial search for all 64 calendar-year rotations; the missing 2004 vector
rotates with the local data and both trends are refit under each rotated mask.
These reference fractions assume approximate stationarity, are coarse, and are
not exact p values or corrections for every choice of month/domain/transform.

The initial year-round minimum is weak (r≈−0.143, western Venezuela), and
split-discovery locations are unstable. Some monthly candidates, particularly
June in the Upper Mississippi Valley, warrant closer investigation. The
analysis does not establish a permanent precipitation antipode.

The `antipode-v1/` output directory includes `REPORT.md`, annual-calendar and
seasonal/monthly world maps, all selected cells, split checks, full correlation
fields, skewness sensitivities, station-support and coverage audits, source
manifests and independent arithmetic verification. The validator parses native
daily precipitation independently and checks all linear maps using scalar
partial-correlation identities rather than the matrix residual calculation.

Source: Rustemeier, E.; Finger, P.; Schirmeister, Z.; Ziese, M. (2025),
[GPCC Monthly V2025 at 2.5°](https://doi.org/10.5676/DWD_GPCC/MONTHLY_V2025_250).
[Product description](https://opendata.dwd.de/climate_environment/GPCC/html/gpcc_precipitation_analysis_monthly_v2025_doi_download.html).
The frozen airport precipitation/gauge sources are documented in
[annual-rainfall/DESIGN.md](../annual-rainfall/DESIGN.md).
