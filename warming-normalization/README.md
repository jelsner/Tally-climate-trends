# Tallahassee climate per degree of global warming

Reproduces the descriptive annual and monthly trend ratios discussed on December 14, 2026. It generates a Markdown report with tables, definitions, actual coverage, source links and limitations. The generated report is [results/REPORT.md](results/REPORT.md).

Place this `warming-normalization` directory at the root of the existing Tallahassee climate repository, alongside `extension-2026`.

From the repository root:

```sh
Rscript warming-normalization/run_analysis.R
```

Requires R, MASS and sandwich. MASS is a recommended R package. If needed, install missing packages in your own R environment before running:

```r
install.packages(c("MASS", "sandwich"))
```

The script performs no downloads, package installations, source updates, fire analyses or website publishing. It writes only its generated results. An explicit alternate output directory can preserve a previous run:

```sh
Rscript warming-normalization/run_analysis.R --output-dir=/tmp/tally-warming-results
```

Paths are resolved relative to the script, so running from another working directory works. When the script is outside the repo, give the repository location explicitly:

```sh
Rscript /path/to/warming-normalization/run_analysis.R --repo-root=/path/to/Tally-climate-trends
```

Use `--help` for usage. Options accept `--name=value` syntax; quote the entire argument when its value contains spaces.

## Inputs

Frozen files in `data/`:

- `gistemp_global_snapshot.csv`: unaltered NASA GISTEMP v4 global CSV downloaded December 14, 2026; the fit uses only annual J-D observations from 1945 through 2025.
- `kbdi_annual_snapshot.csv` and `kbdi_monthly_snapshot.csv`: unaltered processed summaries copied from the neighboring KBDI repository on December 14, 2026. A sibling checkout is not required to run this analysis.
- `source_manifest.csv`: expected MD5 checksums and source identifiers for these three snapshots and the two existing heat inputs.

Existing repository inputs, not duplicated here:

- `extension-2026/data/annual_counts.csv`
- `extension-2026/data/airport_daily_analysis.csv`

The script stops if a source hash changes. Freeze any subsequent release separately rather than editing snapshots or updating these hashes to silence an error. This is a fixed 1945–2025 reproduction; it is not a general annual weather updater.

## Results

- `results/REPORT.md`: generated report with annual results, monthly appendix and interpretation.
- `results/annual_per_degree.csv`: additive annual estimates and conditional intervals.
- `results/monthly_per_degree.csv`: monthly deficit estimates and 12-month BH-adjusted p-values.
- `results/global_reference.csv`: global warming slope, interval and fitted change.
- `results/global_annual_1945_2025.csv`: global observations used in the fit.
- `results/negative_binomial_check.csv`: refitted earlier log-link count models and historical average count changes per degree.
- `results/denominator_sensitivity.csv`: global slopes matched to each local endpoint or exact eligible years.
- `results/heat_count_audit.csv`: recalculated annual counts from daily observations.
- `results/input_manifest.csv`: actual input locations and MD5 checksums for this run.
- `results/session-info.txt`: R and package versions.

Main checks: exact full-year daily heat coverage, unique dates, finite temperatures, threshold counts agreeing with saved annual counts, complete eligible KBDI months, and day-weighted monthly means agreeing with annual KBDI summaries. Only after all checks and fits pass does the script write outputs. The supplied results were independently compared with the previously computed annual/monthly slopes, intervals and negative-binomial values.

The main annual estimates are approximately 17.5 mm more annual mean KBDI-equivalent deficit, 2.8 more hot days/year, and 7.7 more hot nights/year per 1°C global warming. See the generated report for coverage and uncertainty. The moisture indicator is a mean modeled deficit, not annual water loss as a flux. Ratios describe historical co-trends, not causal attribution or future climate sensitivity.
