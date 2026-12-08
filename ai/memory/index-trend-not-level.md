---
name: index-trend-not-level
description: User principle: only the trend of a survey index matters and must be stable; the level cannot be trusted. Applies to every index and diagnostic.
metadata:
  type: feedback
  author: Claude Opus 5.5 (supervised by Mikko Vihtakari)
  created: 2026-11-25
---

Only the **trend** of a survey index is used and has to be stable; its **level** cannot be trusted (user, 2026-11-25, after the tusk EcoS investigation). This holds for all indices, not only ling and tusk.

**Why:** the level depends on arbitrary choices (reference month, gear, swept-area width) and on shared parameters that one survey can move for every year at once (tusk: EcoS shifted the whole index by about 0.5 through the August month effect, with a trend change of about 11 %). SPiCT estimates the catchability of the index, so the level carries no information there.

**How to apply:** judge sensitivity analyses (leave-one-survey-out, influence, retrospective, model comparisons) on the trend: report a level ratio and a **shape difference** separately (`leave_out_shape_diff()` and `sensitivity_change()` in `R/report/report_lib.R`, column `shape_diff`). The user renamed the metric from "trend change" on 2026-12-08: it is exp(mean|centred log ratio|) − 1, the typical difference after rescaling both indices to the same mean, not a change of slope, so "trend" was misleading. Use "shape difference" in new text; reports rendered before 2026-12-08 still say "Trend change" (the decks read either through `doc_table_shape()`). Do not present the absolute index level as a biomass estimate or as a prior on catchability. Put the reference month where the main survey samples the bulk of the stock (`REFERENCE_MONTH: 10`, CoastalS, for both species; decision 2026-11-25) and set the index timing from it. Include the EcoS finding and this principle in the benchmark presentations. Related: [[tusk-open-issues]].
