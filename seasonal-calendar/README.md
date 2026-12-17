# Spring and fall calendar-temperature plots

Compare average daily highs and lows in March-May and September-November,
using calendar years 1962-1991 versus 1997-2026. Each plot shows both extrema
on one Fahrenheit axis. Blue is earlier, orange is later; thin lines are raw
calendar-day means and thick lines are centered 31-day means. Spring and fall
also share the same vertical limits. No extreme-day estimates are computed.

```sh
Rscript seasonal-calendar/plot_spring_fall.R
```

Requires R packages `data.table`, `ggplot2`, `jsonlite`, Python 3 and Git.
The runner preserves the previous continuity series through October 18, 2026
and extends it only for this separate product with rounded QC-passing native
observations. All sources are verified against saved hashes. Earlier heat,
winter and summer analyses are not changed.

The separately frozen new source and all generated files stay in Git-ignored
`local-data/temperature-calendar-seasons/spring-fall-epochs-v1/`. A clone does
not contain this source; restore it with its original manifest for reproduction.
`source/download_manifest.json` records its URL, retrieval time and SHA-256.
The current fixed release has native paired data through December 12, 2026.

All raw calendar means use exactly 30 observations per epoch. Spring 2026 has
92 paired days; fall 2026 has 91. The inherited October 8, 2002 minimum of
69 F is documented, along with three inherited August 2025 values used only
in fall smoothing support. No new missing temperature is repaired.

Spring 31-day means have complete February/June padding; February 29 is
excluded from the common calendar. Recent fall smoothing stops November 27
because December 13-15, 2026 padding is unavailable. The raw fall curves still
cover November 30. No curve uses fewer years or shortened smoothing windows.

Main files are `spring_calendar_temperatures.png`,
`fall_calendar_temperatures.png`, `calendar_temperature_curves.csv` and
`REPORT.md`. Daily audits, seasonal and smoothing coverage, native revisions,
input hashes, renderer hash and verification accompany them. These are
descriptive airport period means, rather than homogenized citywide normals.
