# Fixed-hour observation selection, version 1

This specifies the next step after the coverage audit. It constructs a
temperature-based hourly series; it does not estimate winter warming.

## Input, time and storage

Use the unchanged GHCNh snapshot `ghcnh-2026-12-15`, verified against its saved
SHA256 hashes. Keep all observations and generated tables below the Git-ignored
`local-data/hourly-weather/ghcnh-2026-12-15/selection-v1/` directory.

The target grid is one clock hour at fixed EST (UTC-5), beginning March 29,
1961 at 00:00 EST and ending December 14, 2026 at 23:00 EST. Retain UTC and
fixed-EST labels for both the target and actual observation. Daylight saving
does not change the grid. Retain the archive tail beyond December 9 separately
from historical gaps.

Only original observations inside the audit's actual-time window are eligible.
An observation before the requested March 29 boundary is not brought forward
to the first target hour. No observation may be used for two target hours.

## Main selection rule

1. Require a present, finite temperature other than the missing sentinel -9999.
2. Apply the same documented, source-aware temperature flag rules as the audit.
   Reject failed general checks and relevant legacy suspect/error codes; leave
   unknown combinations out. Unflagged/gross-limit-checked does not mean fully
   tested. Preserve accepted edited/manual flags rather than concealing them.
3. Assign each observation to its nearest clock hour and require an absolute
   offset of at most 15 minutes. Keep the signed offset and original timestamp.
4. Exclude explicitly identified special temperature reports: FM16 and SAOSP.
   SAO and mixed legacy report types remain eligible, with their uncertainty
   disclosed. This is not a claim of purely routine reports throughout history.
5. Among remaining candidates for an hour, choose smallest absolute time offset.
   On an exact distance tie, use report priority: FM15, then FM12, then legacy
   SAO/SYSA/SYMT, then other automatic/unknown types. A final quality tie favors
   passed-all flags over gross-check flags, then accepted edited/manual values,
   then blank/not-checked/other understood flags. Interpret codes by source:
   legacy group B code 4 is calculated and belongs with edited values, whereas
   group A code 4 means gross-check-passing. If still tied, choose the earlier actual
   timestamp, then the stable original raw row number. Temperature value and
   availability of other weather variables never influence this ranking.
6. Leave an explicit missing row if no candidate qualifies. Do not interpolate,
   average competing reports, carry values forward, or select warmer/colder values.

The stable raw row number, raw timestamp, temperature report type, source code,
source station identifier, measurement flag and quality flag follow the winner.
All competing candidate identities and their selection ranks remain auditable.

## Comparisons fixed before selecting

- **All eligible reports, ±15 minutes:** same ranking and QC, allowing FM16 and
  SAOSP; quantify added hours, changed winners and paired temperature differences.
- **Specials excluded, ±10 minutes:** same rule with a narrower clock window;
  quantify lost hours and changes among shared hours.
- **Identified WMO routine reports only, ±15 minutes:** FM15/FM12 only, as a
  diagnostic. It cannot replace the main long series when historical report
  types do not identify routine observations in this way.

No winner is chosen by which comparison gives the greatest coverage or most
favorable climate trend. A nearest-clock rule harmonizes sampling labels, not
source timestamp errors, measurement precision, or station changes.

## Outputs and validation

Save one row for every expected hour, with missingness reasons, selected
temperature in Celsius and Fahrenheit, original provenance, candidate counts
and timing offsets. Provide a companion weather table from the selected raw
timestamp, retaining each variable's own flags and source information; other
variables are not substituted from different timestamps or claimed QC-passing.

Compare coverage by year, month and hour; summarize selection timing, source
and report-type changes, and comparisons on matched hours. Save strict 24/24
day counts and complete December-February and November-March winter coverage,
including missing hours by month/hour. Do not calculate partially observed
winter means or infer new temperature trends at this stage.

Verify source hashes, unchanged raw values/provenance, unique target hours and
raw observations, all offsets within tolerance, deterministic ties, no selection
based on temperature magnitude, and agreement of the all-report ±15-minute
candidate count with the preceding audit. Check window boundaries, midnight,
year transitions, missing and flagged candidates, explicit specials and input
row-order invariance using examples independent of the real-data results.
