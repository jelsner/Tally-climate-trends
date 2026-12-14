# Repository cleanup, 2026-12-14

## Decisions

Removed 6 tracked stale or duplicate files (62,462,556 bytes,
59.6 MiB before adding small reproduction inputs/results).
No published source snapshot, frozen validation model, retained threshold,
weather repair, heat-extension script or result was deleted or changed for
cleanup. The original notebook/data root copies were byte-for-byte duplicates
of preserved, hash-checked heat sources. All twelve root PDFs were archived,
including similar maps that were not exact duplicates. One exact older-notebook
duplicate was removed while its counterpart was archived unchanged.

The three unused weather extracts were SOF_Daily1973.txt, TLH_Daily1970.txt and
TLH_Hourly2009.csv. Searches of tracked current and historical analysis files
found no reads of these files. The current temperature pipeline uses frozen
GHCN/archive inputs in extension-2026/data. This finding does not say the old
observations are scientifically invalid; they are unnecessary for retained
analyses. The removed files remain recoverable from Git history; this cleanup
does not rewrite that history or shrink old repository objects.

Restored the normalization module's missing frozen KBDI/GISTEMP inputs and its
source manifest. The downloaded R script previously could not run because only
the script/report were in the repo. Its original scientific code is unchanged.
The report was moved under results/ and regenerated; normalization README and
reproducible result tables were added.

Moved the annual update guide to docs/, updated its references and documented
that the new normalization runner does not refresh observations. Updated the
root overview and repository instructions. RStudio automatic workspace/history
restore/save were disabled to reduce stale-session state; local caches are
ignored. Existing ignored personal session files were not deleted.

Detailed moves/deletions: [cleanup-file-map.csv](cleanup-file-map.csv).

## Validation

See [the cleanup validation summary](CLEANUP_VALIDATION.md). The cleanup was tested
in a copy before applying it to the live repository. Both current runners and
frozen input checks must pass. No commit or push is part of cleanup.
