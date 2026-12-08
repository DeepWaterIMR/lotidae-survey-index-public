---
name: data-confidentiality
description: Which data are confidential in this project and how they may move between machines.
metadata:
  type: project
  author: Claude Opus 5.5 (supervised by Mikko Vihtakari)
  created: 2026-11-05
---

# Data confidentiality and sync

- **Reference-fleet (Referanseflåten) data are confidential.** Use them only on the laptop, only to derive the fishable-length thresholds; do not save extracts to disk or git. Only the derived thresholds and aggregated figures without positions may be reported.
- **Russian survey data are confidential**: allowed in compiled data on IMR machines (laptop, Eucleia), never pushed to GitHub.
- **Russian hauls are excluded from the indices since 2026-11-20** (`INCLUDE_RUSSIAN: false`, nation codes 140 and 90). Ling had none; tusk lost 3 542 compiled hauls (1 020 in the model data) with 39 tusk catches, 1–3 per cruise, so whole cruises entered on single catches. Fit, validate and report outputs from before this date include them and need rerunning.
- Other IMR survey data are not confidential.
- Consequence: `data/` stays git-ignored. Compiled data go laptop → Eucleia with `rsync -av data/output/ Eucleia:"~/Eucleia git projects/lotidae-assessment-index/data/output/"` **and** `rsync -av data/source/ Eucleia:"~/Eucleia git projects/lotidae-assessment-index/data/source/"` (the survey selection rewrites the prediction regions there); model outputs return the same way.

**Why:** user decision 2026-11-04. **How to apply:** before any commit, check that no `.rds`/`.csv` with station records is staged.
