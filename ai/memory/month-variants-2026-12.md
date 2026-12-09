---
name: month-variants-2026-12
description: Tusk month-effect variants of the final model (no month, coastal-specific month factor, coastal day-of-year smooth) compared by 100 km block CV, AIC, sanity and the 2024–25 rise; scripts, run and results.
metadata:
  type: project
  author: Claude Opus 5.5 (supervised by Mikko Vihtakari)
  created: 2026-12-08
---

Follow-up of [[reviewer-size-fishable-2026-12]]: how should month enter the tusk model, given that the coastal survey moved its northern stations to Nov–Dec in 2024–25?

- Code: `R/validation/month_variants.R` (definitions, fit/CV/assemble), `run_month_variant.R` (one job), `run_month_variants.sh` (driver). Variants on top of FINAL_MODEL (family, offset, IID fields, anisotropy, mesh of the report fit): `final` (fmonth), `no-month`, `month-coastal` (`fmonth_coast` for CoastalS + `fmonth_other` for the other series, both at the reference level October for the other group's hauls), `yday-coastal` (`s(yday_coast, k = 5)` for CoastalS, other hauls at day 288 = 15 Oct, + `fmonth_other`). Index predicted for October / day 288. Products: total and fishable of the report (`report_context()`).
- CV: the selection's 100 km kNNDM folds (`selection-cv100km/cv-folds.rds`, matched by haul_id), 10 folds, paired ΔELPD vs the final model with the block-level SE. Rise = mean 2024–25 / mean 2019–23 − 1 (as in the reviewer deck).
- Cache: `data/output/tusk/selection-month/` (per product × variant `-fit.rds`, `-cv.rds`; summary `month-variants.rds`). Logs `logs/month-variants/tusk/`.
- Run: Eucleia, screen `month-variants`, started 2026-12-08 19:22 (3 CVs × 10 workers + 8 fits). The scripts were copied there untracked (main checkout not pulled because `blocks100`/`tusk-knndm` run); remove them before the next `git pull` there if they are committed meanwhile. A detached screen drops LD_LIBRARY_PATH (sf cannot load GDAL): start with `env RENDER_LD_LIBRARY_PATH="$LD_LIBRARY_PATH"`.

**Why:** a third of the 2024–25 rise came from the month correction, and the month contrast is confounded with area; the user decides the final model.
**How to apply:** results below; still to be written into the tusk validate document if the user wants it there.

**Results (run finished 2026-12-09 06:16; all 10 folds converged everywhere; the final variant reproduces the report index exactly).** ΔAIC and ΔELPD ± block SE against the final model; rise 2024–25 over 2019–23:

| Product | Variant | ΔAIC | ΔELPD ± SE | Sanity | Rise |
|---|---|---|---|---|---|
| Total | Final (fmonth) | 0 | 0 | fail | 36 % |
| Total | No month | +71.7 | −28.8 ± 13.2 | fail | 20 % |
| Total | Month, coastal separate | −8.9 | −27.0 ± 29.5 | fail | 33 % |
| Total | Day-of-year smooth, coastal | −5.2 | −21.7 ± 27.4 | fail | 36 % |
| Fishable | Final (fmonth) | 0 | 0 | pass | 35 % |
| Fishable | No month | +32.4 | +13.0 ± 12.9 | pass | 21 % |
| Fishable | Month, coastal separate | −8.3 | −28.0 ± 28.8 | pass | 31 % |
| Fishable | Day-of-year smooth, coastal | −5.6 | −25.2 ± 29.3 | pass | 36 % |

Reading: a coastal-specific month effect (factor or smooth) lowers AIC slightly but predicts no better, and it keeps the rise (31–36 %); the November scaling is not an artefact of pooling the coastal survey with the other series. Only dropping month lowers the rise (to ~20 %): for the fishable index it is about 1 SE better by CV but 32 AIC worse; for the total it is worse by both (2.2 SE). The total final model fails a sanity check (`report_passes()`), as do all total variants. Suggested: keep `fmonth` (final model); report the no-month index as a sensitivity for the reviewers. Not yet written into the validate documents (user closed the thread 2026-12-09); the summary is in `data/output/tusk/selection-month/month-variants.rds` (laptop and Eucleia).

**Decision 2026-12-09 (user): keep `fmonth`** (final model unchanged); the no-month index can be shown to the reviewers as a sensitivity.
