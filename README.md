# Tallahassee climate: extreme heat and dry conditions

This project tracks climate trends relevant to the city of Tallahassee using
the long-term airport weather record. Its two main themes are extremely hot
days and nights, and drought/dry conditions estimated with the Keetch–Byram
Drought Index (KBDI). The focus of future KBDI work is Tallahassee's climate;
ANF wildfire occurrence and prediction are outside the current scope.

The heat analysis is maintained in this repository. The drought analysis is
currently in the neighboring `../KBDI/` repository, whose existing reports and
runner still include the earlier forest/fire application. Their inclusion in
the wider Tallahassee climate project does not yet provide a combined updater.

See the [annual update guide](ANNUAL_UPDATE.md) for the shared scope, indicators,
data checks, and work needed to support a yearly refresh. Airport observations
provide a consistent reference for Tallahassee; they do not measure conditions
in every neighborhood. KBDI is a modeled moisture-deficit indicator rather than
a direct measurement of urban soil moisture or water supplies.

## Extreme-heat study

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
