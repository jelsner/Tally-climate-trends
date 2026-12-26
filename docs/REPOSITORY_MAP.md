# Repository map

## Supported entry points

Run from the repository root:

```sh
Rscript warming-normalization/run_analysis.R
Rscript soil-moisture-memory/run_analysis.R
Rscript cold-extremes/run_analysis.R
Rscript winter-warming/run_analysis.R
Rscript summer-temperature/run_analysis.R
Rscript seasonal-calendar/plot_spring_fall.R
python3 extension-2026/run_analysis.py
```

The R analysis requires MASS and sandwich; Python/R requirements for the heat
extension are described in `../extension-2026/README.md` and `requirements.txt`.
Reports are `../warming-normalization/results/REPORT.md` and
`../extension-2026/REPORT.md`.

## Source and result boundaries

- `climate-summary/` synthesizes the saved findings across the project without
  refitting original models or refreshing observations. Its editable report,
  evidence extractor and document/plot builders are versionable source files;
  generated PDF/HTML/Markdown copies, figures, evidence tables, source hashes
  and page-review images stay in Git-ignored `local-data/climate-summary/`.
  See the module README for dependencies and local build instructions.
- `hourly-coverage/` downloads and verifies the NOAA GHCNh airport archive and
  audits reporting coverage from March 29, 1961. All downloaded and generated
  data are in Git-ignored `local-data/hourly-weather/`; they are not included
  in a clone. See the module README for download and reproduction commands.
  `select_hourly.R` then selects one QC-eligible temperature per fixed clock
  hour, with special-report/tolerance comparisons and strict winter coverage.
  `winter_means.R` applies the prespecified winter-completeness rules and
  computes clock-balanced winter means, fixed day/night blocks and trends,
  with threshold and matched-daily-record comparisons. The selected data,
  means, reports, figures and provenance also remain local-only. Run
  `Rscript hourly-coverage/winter_means.R` after selection.
  `seasonal_temperature_rankings.R` ranks all-hour JJA and DJF means,
  preserving the prior estimator and explicitly flagging seasons that fail
  the earlier completeness criteria. Available-observation and eligible-only
  top-ten lists, full coverage and sensitivities remain local-only.
  `winter_hour_trends.R` then compares all 24 clock-hour trends on identical
  eligible winter sets, with paired differences and multiple-comparison
  uncertainty. These outputs also remain local-only.
  `snow_reports.R` decodes present weather at selected times, counts snow-bearing
  hours by calendar year, audits code/temperature conflicts and weather-code
  availability, and estimates descriptive rare-count trends. Original METAR
  spot checks and source manifests accompany the local-only snow report.
  `calendar_thunder.R` uses the selected timestamps to count current
  thunderstorm-coded hours and days by calendar date, with circular smoothing,
  source/QC and coverage checks, and separate vicinity/past-hour sensitivities.
  Detailed flags, frequency curves and the report remain local-only.
  `dewpoint_climatology.R` separately checks dew point at those selected
  timestamps against the frozen raw archive and its own source/QC metadata.
  Calendar and monthly means balance the 24 clock hours; monthly quantiles,
  a month/hour heatmap, coverage and physical-consistency sensitivities are
  saved with the annual smoothed curve under Git-ignored `local-data/`.
  `wind_calendar.R` separately averages daily maximum reported winds by
  calendar date with circular smoothing and daily coverage checks. Sustained
  wind and conditional reported-gust-day curves are explicitly distinguished;
  missing gusts are never zero-filled. Wind outputs also remain local-only.
  `wind_calendar_epochs.R` adds a separate sustained-wind comparison for
  1962-1991 versus 1997-2026, with matched fixed-hour sampling sensitivity.
  The pooled wind release remains unchanged; generated epoch plots, curves
  and coverage checks also stay under the ignored hourly-weather directory.
  `wind_rose.R --season=summer` produces an individual directional-frequency rose
  with a calm-report percentage in the center, using the exact selected wind
  hours and separately checked directions. Variable/missing directions remain
  outside the compass sectors. Its plots, counts and audits also stay local-only.
  `wind_roses_panel.R` verifies all four seasonal products and assembles them
  in a 2 x 2 figure with a common radial scale, preserving the summer prototype.
  `wind_direction_resolution.R` diagnoses the cardinal-sector aliasing caused
  by placing 10-degree reports into 22.5-degree bins. It saves modern roses
  with original and aligned 30-degree bins, without overwriting prior figures.
  `wind_rose_correction.R` applies Applequist's individual-report proportionate
  binning to the full seasonal record: 10-degree reports receive fractional
  sector weights, while other-resolution directions retain their sectors.
  The corrected 16-sector panel preserves all sample/category totals and the
  original radial scale; it and its validation/weight tables remain local-only.

- `annual-rainfall/` freezes a separate December 2026 daily snapshot and sums
  complete calendar-year precipitation. It checks daily quality/measurement
  flags, one sourced trace supplement, station/gauge eras, actual-year trend
  covariance and source revisions. New data, ledgers and generated annual
  tables/reports remain in Git-ignored `local-data/daily-weather/`. Run
  `python3 annual-rainfall/download.py`, then
  `Rscript annual-rainfall/run_analysis.R`. Older source files are preserved.
  `run_quantile_analysis.R` then estimates conditional annual-total percentile
  trends on the same complete 1962-2025 years, with joint calendar-block
  resampling, paired slope comparisons and upper-tail influence diagnostics.
  Quantile data, figures, bootstrap draws and reports also remain local-only.
  `rank_years.R` separately lists the ten driest and wettest complete calendar
  years from 1961 onward, rechecking daily sums and annual coverage. Incomplete
  2004 and 2026 are excluded; 1961 is flagged for spanning the airport move.
  Rankings, sensitivities and provenance remain local-only in the snapshot's
  `annual-rankings-v1/` directory.

The seasonal winter analysis follows the preserved design in
[`WINTER_WARMING_PLAN.md`](WINTER_WARMING_PLAN.md). Its implemented runner and
[results](../winter-warming/results/REPORT.md) are in `winter-warming/`.

- Heat `data/` contains both required frozen sources and prepared derivatives.
  `run_analysis.py` verifies the saved source hashes. Retain the whole heat
  module: old dates and apparently redundant derived tables are not evidence
  that they can be deleted safely.
- Normalization `data/` freezes GISTEMP plus annual/monthly KBDI summaries and a
  hash manifest. Its heat inputs are read from the existing heat module.
- Normalization `results/` is regenerated by its R script; CSVs and the Markdown
  report are included so results can be read without installing R packages.
- `soil-moisture-memory/` freezes the prepared Wakulla SCAN / airport KBDI
  observations, provider metadata and provenance manifests. Its separate R
  runner tests matched dates and trailing means with year-block uncertainty;
  the generated report is `../soil-moisture-memory/results/REPORT.md`.
- `cold-extremes/` references the frozen heat sources and daily derivative by
  hash. Its separate runner counts freezing lows and cool daytime highs using
  complete calendar years, with trend and station-history sensitivities.
- `winter-warming/` references the same frozen source release and the saved
  winter plan by hash. Its runner recomputes full December-February and
  November-March seasons, rather than relabeling annual cold-event counts.
  It includes winter coverage, provider-QC checks and station-era comparisons.
  `calendar_minima.R` separately compares coldest calendar-day and smoothed
  seasonal-cycle dates for winters ending 1962-1991 and 1997-2026. It retains
  the source/QC checks, common-calendar sample counts and whole-winter
  bootstrap uncertainty; its generated outputs are local-only under
  `local-data/temperature-calendar-minima/`, preserving earlier winter results.
- `summer-temperature/` uses complete June-August seasons, 1962-2026, and
  compares 1962-1991 with 1997-2026. Mean trends and calendar peaks cover
  both daily extrema; quantile trends cover highs only, separately for daily
  values and summer-average highs. It audits JJA 2026 against the newer daily
  snapshot, retains source/QC sensitivities and resamples whole summers.
  All generated tables, draws, shared-axis plots, reports and provenance stay
  under Git-ignored `local-data/summer-temperature/`. See the module README
  for requirements and the final high-only output release path.
- `seasonal-calendar/` produces spring and fall calendar-average high/low
  plots for 1962-1991 versus 1997-2026, with raw and centered 31-day curves.
  Every raw calendar mean uses 30 values. Recent fall smoothing ends November
  27 because its December padding is incomplete. New native observations,
  audits and figures stay in Git-ignored `local-data/temperature-calendar-seasons/`.
  No extreme-date estimate or trend fit is computed by this separate runner.
- `global-temperature/` compares airport monthly daily-midpoint means with
  Berkeley Earth's global land/ocean series for 1962–2025. Separate calendar-month
  trends are removed before correlations and conditional warm proportions are
  calculated. Paired year-block intervals, NASA and hourly/native-QC checks,
  nonlinear controls and station-era sensitivities accompany the local report.
  All new source files, hashes, detailed audits, plots and results remain
  Git-ignored under `local-data/global-temperature/`.
  The separate `temperature_antipode.R` searches the Berkeley 5° field for
  strongest negative counterparts, with individual-month and pooled maps,
  split-period selection/validation, geographic-antipode comparison and a
  search-wide circular-shift diagnostic. Its separate local-only release
  preserves the preceding global-average correlation analysis.
- `global-precipitation/` repeats the spatial-counterpart search with complete
  airport monthly rainfall totals and GPCC Monthly V2025 land precipitation.
  It excludes incomplete 2004 from primary pooled calculations, retains all
  otherwise valid months as a sensitivity, audits station support, and checks
  square-root/rank alternatives and split-period stability. Sources and outputs
  remain Git-ignored under `local-data/global-precipitation/`; existing rainfall
  and temperature analyses are unchanged.
- `archive/` contains historical figures and exploratory notebooks. It is not
  part of either runner. Source bytes are preserved after the moves.
- `docs/ANNUAL_UPDATE.md` describes the checks and work needed for future yearly
  updates. These runners do not retrieve fresh observations.

The full KBDI and historical wildfire project remains in a separate neighboring
checkout. This repository includes snapshots for climate normalization and the
measured-moisture comparison; it does not run fire models.
