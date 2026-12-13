# Tallahassee extreme heat

Data and analysis for Elsner & Elsner (2019), *More hots: Quantifying upward trends in the number of extremely hot days and nights in Tallahassee, Florida, USA: 1892–2018*. [Original paper](https://doi.org/10.1002/joc.6308).

## Extension through 2026

The [2026 research update](extension-2026/REPORT.md) reproduces the original estimates, extends the observations, tests the original model against 2019–2026 counts, and estimates updated trends. It includes the corrected historical reconstruction, uncertainty and station-history checks, and an audit of the original occurrence-probability calculations.

| Annual count trend | Through 2018 | Through 2026 |
|---|---:|---:|
| Hot days: daily maximum ≥100°F | +2.12%/year | +1.97%/year |
| Hot nights: daily minimum ≥77°F | +4.49%/year | +4.63%/year |

**Observation cutoff:** October 18, 2026. The update treats the 2026 primary counts as annual counts under an explicit assumption of no additional threshold events after that date. This is the saved October 2026 analysis, incorporated into this repository in December 2026; it does not contain a December data refresh. The extension has not undergone peer review. See the report for confidence intervals, prediction results and limitations.

![Updated trends and frozen-model validation](extension-2026/results/extension_overview.png)

- [Full research report](extension-2026/REPORT.md)
- [Analysis design](extension-2026/DESIGN.md)
- [Annual counts](extension-2026/data/annual_counts.csv)
- [Historical reconstruction figure](extension-2026/results/historical_counts.png)
- [Reproduction instructions and output guide](extension-2026/README.md)

### Reproduce the extension

Requires Python 3.11 or later and R with the recommended MASS package. In a Python environment containing the [specified dependencies](extension-2026/requirements.txt), run from the repository root:

```sh
python3 extension-2026/run_analysis.py
```

The runner verifies source hashes before rebuilding results. It uses saved observations and makes no network requests. It writes generated tables, figures and the report inside `extension-2026/`. Results and source snapshots are included so the report can also be read without running the analysis.

## Original study

The original `hot-days.Rmd`, `TLH_SOD1892.csv` and other research files remain at the repository root. The extension is separate from those files. Its `data/` directory preserves the exact source snapshots used for the update, including an archived version of the public analysis notebook.
