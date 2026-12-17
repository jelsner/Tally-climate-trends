# Annual calendar curve of reported daily wind maxima

Use the existing frozen airport GHCNh archive from March 29, 1961 onward,
through the last completed day supported by the source. Days use fixed EST
(UTC-5), matching the preceding hourly analyses. No early/later epochs.

The requested statistic is the average of daily maxima, rather than the
single record maximum for each calendar date. Use all accepted wind reports
on qualifying days to obtain a maximum reported sustained wind. A report
maximum is not a continuously monitored daily peak or a uniform-duration
2-minute sustained-wind maximum. Retain known source-aware quality rules;
reject negative/missing, suspect and erroneous values. Gusts retain legacy
QC, while GHCNh additional core QC applies to sustained wind only.

Require at least 20 distinct observed EST hours with accepted sustained wind
and at least four hours in each six-hour quarter. No missing hour or day is
filled. Save 18/24-hour threshold sensitivities, and a magnitude-independent
one-per-clock-hour sensitivity within 15 minutes, excluding explicit specials.

Gust reporting is intermittent and absent in early years. Its separate panel
averages each qualifying day's largest reported gust only when a gust is
actually recorded. Missing gusts are not zero, and are not replaced by sustained
wind. Clearly label this conditional statistic and its narrower observed span.
It is not an all-day daily-maximum-gust climatology.

Convert m/s to mph using 3600/1609.344. Pool qualifying daily maxima by
month/day over all available years, excluding February 29 from the displayed
365-day calendar and retaining leap-day data separately. Show thin raw means
and a thick circular centered 31-calendar-day mean, wrapping December/January.
Each calendar mean has equal weight in smoothing; save contributing day counts
and 15/45-day sensitivity curves. No trend or peak-date estimate is requested.

Save audits, daily maxima, sensitivity curves, plot and provenance under
Git-ignored local-data/hourly-weather/ghcnh-2026-12-15/wind-calendar-v1/.
Preserve all existing input snapshots and earlier outputs. These are airport
report-based descriptive seasonal curves; reporting frequency, gust thresholds,
instruments, averaging duration and exposure can change the pooled sample.
