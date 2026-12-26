# Project synthesis — December 26, 2026

[REPORT.md](REPORT.md) brings together the project's temperature, rainfall,
modeled dryness, measured soil moisture, humidity, weather-report, wind and
global/spatial relationship analyses. It distinguishes supported changes,
descriptive climatologies and exploratory findings, retaining the individual
analyses' periods, units, coverage rules and observing-system limitations.

The synthesis uses saved results. It does not refit the original models,
refresh observations or change the preserved source reports. Its date is the
synthesis date; each analysis retains its own observation cutoff.

## Build from saved project results

Run from the repository root with Python 3, R, `data.table`, `ggplot2`, and
Pandoc available. The PDF builder additionally requires Python packages
`reportlab`, `pypdf`, and `pymupdf`. It currently uses macOS Arial/Courier fonts.
Install any missing Python packages in a disposable virtual environment.

```sh
python3 climate-summary/prepare_summary.py
Rscript climate-summary/plots.R
python3 climate-summary/build_report.py
```

The final command also runs the first two steps. Preparation checks headline
numbers against saved numerical tables and hashes reports and scripts. Four
new synthesis charts visualize saved estimates or climatologies; no original
climate models are rerun. The PDF build checks page count, text and bounds,
extracts the complete text, and renders every page for visual review.

Outputs stay in Git-ignored `local-data/climate-summary/2026-12-26/`:

| File | Purpose |
|---|---|
| `Tallahassee_Climate_Summary.pdf` | Twelve-page report, with four figures and two source-appendix pages |
| `Tallahassee_Climate_Summary.md` | Editable report; figures are in the adjacent `assets/` folder |
| `Tallahassee_Climate_Summary.html` | Standalone report with embedded figures |
| `key_findings.csv` | Twenty-six estimates extracted directly from saved numerical tables |
| `source_catalog.csv` | Twenty-six numbered source groups, report/runner paths and SHA256 hashes |
| `reviewed_project_inventory.csv` | Current and supporting source reports, scripts and key numerical tables |
| `evidence_checks.json` | Source presence and numerical-check results |
| `document_checks.json` | PDF checks and final PDF hash |
| `qa/` | Rendered pages and extracted text for layout review |

The locally downloaded inputs and analysis outputs needed for this synthesis
are not distributed by a Git clone. Missing required inputs cause the build
to stop; it does not download replacements or substitute another analysis.
