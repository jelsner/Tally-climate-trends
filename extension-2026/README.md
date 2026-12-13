# Tallahassee extreme-heat update

This analysis implements the Elsner & Elsner (2019) extension design through 2026. Start with [REPORT.md](REPORT.md) for results and limitations, and [DESIGN.md](DESIGN.md) for the agreed design. This is an author-led research update that has not undergone peer review.

The analysis and source snapshots date to October 22, 2026. They were incorporated into the original repository in December 2026 without refreshing observations. The airport daily source snapshot is identical to the original repository's `TLH_SOD1892.csv`. The archived public notebook `data/hot-days-original.Rmd` includes additional exploratory material compared with the root notebook; both versions are retained without overwriting the original.

## Reproduce from saved source snapshots

Requires Python 3.11 or later with NumPy, pandas, SciPy and Matplotlib, plus R with the recommended MASS package. The Python library versions are specified in [requirements.txt](requirements.txt). All numerical random seeds are fixed. From the repository root, run:

```sh
python3 extension-2026/run_analysis.py
```

The runner first verifies the source hashes and required tools, then executes the steps below. To run each step individually, change into `extension-2026/`:

```sh
python3 prepare.py
python3 analyze.py
python3 historical.py
Rscript verify_and_history.R
python3 nearby.py
Rscript nearby.R
python3 summarize.py
```

The original source snapshots are never overwritten by these scripts. `prepare.py` regenerates the core source manifest; the nearby and summary steps add their sources afterward. Scripts do not download or refresh sources. Preserve `data/source_manifest.json` alongside any archived analysis run.

The primary series uses archived airport measurements through 2018 and quality-passing NOAA daily observations thereafter, supplemented by three documented values from NOAA's August 2025 LCD report. In 2026, observed counts through October 18 are treated as annual counts under the explicit no-further-primary-events assumption. No unobserved daily temperatures are imputed. Lower-threshold and regional checks stop in 2025.

## Outputs

- `results/extension_overview.png`: airport counts, original and updated trends, frozen later-period predictions.
- `results/historical_counts.png`: reconstructed historical counts and modern airport observations.
- `data/annual_counts.csv`: annual counts, source coverage and the 2026 assumption flag.
- `results/trend_estimates.csv`, `validation_scores.csv`, `paired_skill_intervals.csv`: estimates, benchmark performance and uncertainty.
- `results/independent_MASS_verification.csv`, `verification.json`: independent numerical checks.
- `results/historical_summary.csv`, `historical_calibration_diagnostics.json`: long-record estimates and reconstruction diagnostics.
- `results/exceedance_probability_audit.csv`: fitted dispersion versus the original code's size=1 examples.
- Other results preserve year-by-year predictions, cumulative predictive distributions, dependence checks, station screening, heat-event runs, and source discrepancies.

Predictive intervals use a joint asymptotic normal approximation for fitted coefficients and log dispersion. Historical logistic models use importance integration under the original prior specification; this replaces the original brms/Stan computation. The report distinguishes these approximations and the several uncertainty summaries.
