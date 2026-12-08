---
name: constraints
description: Project-specific hard rules for the ling and tusk indices.
metadata:
  type: decision
  author: Claude Opus 5.5 (supervised by Mikko Vihtakari)
  created: 2026-11-05
---

# Constraints — ling and tusk

- **No data / no private paths in tracked files.** `data/`, `logs/`, `ai/review/` are git-ignored; GIS polygons and extracts live in `data/source/` only.
- **Filtering is fixed by method.** Reproduce index-wise `data-filtering.md` exactly (documented `gearcondition` set, conditional `samplequality`, `stationtype` keep-list, `EXCLUDE_CRUISES`, inconsistent and incomplete records removed, true zeros, swept-area density). Don't improvise.
- **Config-driven.** Settings change in `config.yaml`, not in the qmds; the ling and tusk documents stay identical apart from the species (`ai/tests/test-species-parity.R`).
- **Review before render; render in screen with a log; toggle compute off after outputs exist.**
- **SPiCT indices need IID spatiotemporal fields and a year factor**; the selection keeps that structure. The index used by SPiCT is chosen in the separate spict-wise project (`SELECTED_INDEX`); the recommendation per species is `SPICT_RECOMMENDED_INDEX` (see [[spict-index-recommendation]]).
