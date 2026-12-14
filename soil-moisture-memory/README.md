# Soil-moisture memory comparison

An offline, separate follow-up to the preserved Wakulla SCAN / airport KBDI
comparison. It tests matched observation dates and fixed trailing averages of
in-ground moisture, with calendar-year bootstrap uncertainty.

Read [the generated report](results/REPORT.md), or run from the repository root:

```sh
Rscript soil-moisture-memory/run_analysis.R
```

Requires R, ggplot2, and jsonlite. No network requests or automatic installs.
The script resolves inputs relative to itself. Existing climate and historical
fire analyses are not modified or run. No index is recalculated here.

`data/` contains unmodified copies of the prepared paired observations and
original metadata/manifests from `../KBDI/`, copied December 14, 2026. The source
observations were retrieved October 15, 2026. `source_manifest.csv` freezes the
copies' MD5 hashes; these permit reproduction without the neighboring checkout.
The prepared file retains QC/QA flags, midnight dates, paired KBDI dates and
365-day weather gap/spin-up eligibility. It is a derivative snapshot; original
provider URLs and hashes are retained in the accompanying manifests.

The main comparison was specified before inspecting results: 5.08-cm moisture,
28-day trailing average versus instantaneous measurement, month-of-year
anomalies, all eligible common dates. The other windows, depths, periods,
adjustments and block lengths describe sensitivity. All intervals are
pointwise. Sensor maintenance history and conversion issues remain unresolved.
