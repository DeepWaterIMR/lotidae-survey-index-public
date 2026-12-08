---
name: spict-index-recommendation
description: Which survey index is recommended for SPiCT per species, and why
metadata:
  type: project
  author: Claude Opus 5.5 (supervised by Mikko Vihtakari)
  created: 2026-11-24
---

- **Ling (decision 2026-11-24, user):** recommend the total biomass (IID) index for SPiCT; present the fishable biomass index alongside it and export both hand-offs. The fishable model cannot be fitted with the year factor (too few hauls with fishable ling), and without it the fishable index exceeds the total index in 10 years.
- **Tusk (decision 2026-12-04, user):** recommend the fishable biomass (IID) index; total presented alongside. Enough hauls with fishable tusk (16.8 %) for the fishable model with the year factor, and its catch-size yearly field did not collapse (σE2 0.25 vs ≈ 0 in the total model). The summary and report word either choice from `SPICT_RECOMMENDED_INDEX` (`rec_other`); the tusk deck's field maps follow the recommended model.
- 2026-12-07: both summaries and reports rerendered on Eucleia and published; the tusk report recommends the fishable index.

**Why:** too little data for a robust fishable index; a year-factor-free IID index pulls weak years toward the mean.

**How to apply:** set per species in `config.yaml` (`SPICT_RECOMMENDED_INDEX`); the summary and report documents word the recommendation from it. Related: [[fishable-length]].
