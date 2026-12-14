# Airport cold-event counterpart to the heat analysis

Read [the report](results/REPORT.md). Reproduce offline from the repository root:

```sh
Rscript cold-extremes/run_analysis.R
```

Requires R, MASS, ggplot2 and jsonlite. No automatic installs or downloads.
Inputs are referenced by frozen hashes in `data/source_manifest.csv`, including
the preserved heat study's daily derivative, raw GHCN, original archive, NOAA
LCD supplements and station metadata. Keep the referenced `extension-2026/data/`
files. Existing analyses and sources are not rewritten.

Primary endpoints are annual counts of daily minima <=32 F and daily maxima
strictly <50 F, at the heat study's whole-F precision. Complete calendar years
through 2025 are eligible; 1940, 1942 and 2026 are incomplete. NB2 trends and
dependence-robust intervals accompany additive count trends, coverage audits,
provider-QC/precision checks and metadata-informed period sensitivities.

The full station record and the 1962-forward era give different conclusions.
Station relocation and other observing changes preclude interpreting every
historical difference as climate change or as conditions across the entire city.
