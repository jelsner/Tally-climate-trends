# Cleanup validation

- Full `python3 extension-2026/run_analysis.py` completed successfully in the
  cleaned copy, including all 11 frozen-source hash checks, independent R/MASS
  verification, historical reconstructions and nearby-station checks.
- Reproduced heat trend estimates agree with the live baseline at 1e-9 tolerance.
- `Rscript warming-normalization/run_analysis.R` passed before and after the
  full heat run. Annual ratios are 17.525737 mm, 2.782551 hot days/year and
  7.688945 hot nights/year per global degree C. Input-hash checks, daily calendar
  coverage, heat threshold recounts and KBDI aggregation checks all passed.
- Every tracked heat-module file in the cleanup payload is excluded from edits;
  the tested copy was restored to its original frozen bytes after reproduction.
- All 17 archived/moved sources retain their original content, except the
  relocated maintenance guide and generated report, which are documented edits.
- The normalization R script remains byte-identical to the downloaded script.
- The live checkout remains unchanged; its session permissions still name the
  old `hot-days` folder. A guarded installer is supplied for the prepared cleanup.

- The guarded installer was exercised on a disposable checkout fixture. It
  rejected a concurrent source edit before touching files, then applied every
  planned move, deletion and write successfully to the restored fixture. All
  protected heat sources and the normalization script retained their hashes.
- The installed normalization runner passed in the resulting fixture with the
  same estimates. All relative links in the maintained documentation resolve.
