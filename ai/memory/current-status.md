---
name: current-status
description: Short hand-off of where the work stands; update at the end of each session.
metadata:
  type: project
  author: Claude Opus 5.5 (supervised by Mikko Vihtakari)
  created: 2026-11-05
---

# Current status (2026-11-05)

Project scaffolded for two species. Next: background document, then Step 1 data compilation on the laptop. Deadline: WKBMSYSPiCT5 data meeting 7–11 Dec 2026.

## 2026-11-06

Survey-selection documents (`docs/benchmark/data/<sp>-2-survey-selection`) reviewed and accepted by the author after three revision rounds. Data reports (`<sp>-3-data`) are next (week of 2026-11-09); summary documents remain partly placeholders.

## 2026-11-06 (evening)

Data reports `docs/benchmark/data/<sp>-3-data.qmd` written for ling and tusk (station-level and length-based data going into the models; no overlap with survey selection). Awaiting author review. index-wise template now produces all three data documents; verified end to end with a scaffolded tusk test project (same 38 404 hauls / 5 652 positives as this project).
Next: author review of the data reports, then Step 2 model fits on Eucleia (rsync data/output first).

## 2026-11-25

All steps have run once: data (Russian hauls removed 2026-11-20), first fits, the model selection on Sigma2, and the reports with bias-corrected indices. A project review (2026-11-24/25) fixed bugs (bias-corrected hand-offs, mesh and grid rules, one grid builder, per-species mesh, cache guards, render order), stale text and dead code. Next: the tusk EcoS investigation (`tusk-open-issues.md`), the scientific decisions from the review (block-level SE of ΔELPD, a cruise-series term, index timing for SPiCT, CoastalS sample-quality-2 sensitivity), then the full rerun in the order of `workflow.md`.

## 2026-11-25 (afternoon)

EcoS investigation done ([[tusk-open-issues]]): a level shift through the August reference month. Decisions: trend not level ([[index-trend-not-level]]); REFERENCE_MONTH 10 and REFERENCE_SURVEY CoastalS for both species, index timing from the reference month; block-level SE in the selection; cruise-series candidate in stage 4; CoastalS sample-quality-2 sensitivity in the report (see [[validation-cv-design]]). Review items done; next: the full rerun in the order of [[workflow]], after sdmTMBexperiments 0.1.12 is installed everywhere.

## 2026-11-26

First draft of the analysis: Fiskwise and the Biotic database updated, all data documents re-rendered on the laptop, and all model documents rerun on Eucleia with `R/run_models.sh` (no Sigma2). Selection results: ling 20 km mesh, `s(depth)`, delta-gamma with Poisson link, spatial field, IID spatiotemporal field in the positive component only, RW smoothed index; tusk see `config.yaml`. Rules changed during the run, see [[model-rules-2026-11-26]]. Lessons were ported to index-wise 0.3.2 and sdmTMBexperiments 0.1.14. Next: the author's review of the HTMLs, then the benchmark deliverables.

## 2026-11-28

Reports rerun 27 Nov with gear-specific widths, the offset report rule and IID fields in both SPiCT components (tusk indices vs. before: cor ≥ 0.995). Full selection rerun started on Eucleia 28 Nov 13:50 in screen `rerun-all` (ling, then tusk; `run_models.sh <sp> 10 2`, two CVs at a time because another user holds ~425 GB of RAM): stages fields → family from cached candidates plus the new offset candidates, the no-ST and tusk AR1 + year CVs; then sync, report (caches moved aside automatically if FINAL_MODEL changes), report and summary renders. Old stage results and validate logs: `~/lotidae-archive-20261125/selection-before-rerun-20261128/` on Eucleia. Progress: `logs/pipeline/models-<sp>.log`, `logs/validate/<sp>/status.log`. Next: check the run, copy HTMLs (incl. the validate documents) to the laptop, author review on Monday 30 Nov.
Run finished 29 Nov 11:48 without errors. Both species selected delta-gamma, Poisson link, catch + offset (sync only added `EFFORT: "offset"`); report indices identical to the 27 Nov ones (the report already used the offset). All 13 HTMLs current in `docs/` and `~/Desktop/lotidae-review-html`.

## 2026-11-30

Short answers to the data review: `ai/reports/2026-11-30_data-review-short-answers.md`. Survey-specific dispersion refit added and run (common dispersion kept, see [[model-rules-2026-11-26]]). **Pending:** re-render `ling-6-report` and `tusk-6-report` on Eucleia (`git pull`, then `./render.sh` in screens) for the dispersion-rule paragraph of commit a75bca6, then copy the HTMLs to `docs/` and `~/Desktop/lotidae-review-html`. Not done because the VPN dropped.

## 2026-12-04

Laptop clone moved off OneDrive (sync restored deleted files, flipped file modes, showed stale HTMLs, moved the folder) to `~/ownCloud/Workstuff/Assessment/lotidae-assessment-index`, with the website clone `../lotidae-benchmark` beside it; `core.fileMode false` in both. Git-ignored `data/`, `logs/`, `ai/review/` and rendered HTMLs copied over. The new path has no "å", so GDAL reads files without `LANG=en_US.UTF-8`, but the deck renders still need it (a non-breaking-space regex fails in a C locale). The old OneDrive copies are left in place until the user deletes them.
2026-12-07: `R/catch_comparison.R` compares ICES SAG landings (icesSAG, 2025 assessment), Table 7 of the 2025 advice sheets (parsed from `data/source/ICES_advice/`; tusk also by country) and the Norwegian sales notes by ICES area. Sales notes are within about 1 % of the ICES totals in every year 2005–2024 and 0–2 % above the Norwegian columns of the tusk table; the exception is tusk 2018 (−7 %; 731 t Icelandic catch in 2.a). Tusk Table 7 has sum errors in 2011 (24 t) and 2014 (2 t). Figure: `ai/review/catch-comparison.png`.
2026-12-07 (afternoon): Biotic database updated today; data documents recompiled — compiled data identical (same hauls and values, so all model caches stay valid), only the database date changed. Data HTMLs on the site (lotidae-benchmark 254f62b). Block-size sensitivity running on Eucleia since 12:26 in screen `blocks100` (`R/validation/run_block_sensitivity_all.sh 100 10 3`): full selection mesh → family with 100 km blocks in `data/output/<sp>/selection-cv100km/`, reusing the main full-data fits where a stage's candidates are identical. Progress `logs/validate/block-sensitivity-100km.log`; results `logs/validate/block-comparison-<sp>-100km.txt`. Main selection and config unchanged.
2026-12-08: 100 km sensitivity for ling done (all decisions as before except family: delta-lognormal Poisson link offset ahead of delta-gamma by 9 ± 28). User decision: kNNDM 100 km blocks become the main CV design (see [[validation-cv-design]]). Ling promoted on Eucleia 08:11 and rerunning fixed (new full-model candidates of 7cb67f3), family, grid, then rendering `ling-5-validate` and `ling-5b-block-comparison`, in screen `ling-knndm` run from a second worktree `~/Eucleia git projects/lai-knndm` (data/ and logs/ entries symlinked to the main checkout) because the main checkout must not be pulled while `blocks100` runs tusk. Screen `tusk-knndm` waits for `blocks100` to finish, then pulls the main checkout, promotes tusk and reruns it the same way (log `logs/tusk-knndm.log`). Afterwards: `sync_final_model.R` and the report runs (family may change), copy HTMLs, publish. Remove the `lai-knndm` worktree when both are done. Ling kNNDM rerun done 2026-12-08 19:47: fixed best by CV 'Full model', carried 'Full model, drop s(month)'; family delta-gamma Poisson link + offset (unchanged from the main selection); grid done. `ling-5-validate` and `ling-5b-block-comparison` copied to the laptop and published (lotidae-benchmark 1f5f441). Ling `sync_final_model.R` and report rerun still to do. index-wise 0.4.1 (af807b9) carries the kNNDM rule (largest block of the flat mismatch part, tol 10 %). 2026-12-08 22:41: `sync_final_model.R ling` CHANGED TERMS to fsurvey + s(distance) + s(depth) (config 48716a5); old report caches moved to `data/output/ling/report-before-sync-20261208-2241`; `R/run_models.sh ling` runs in screen `models-ling` from the `lai-knndm` worktree (report computations, then `ling-6-report` and `ling-1-summary` renders; progress `logs/pipeline/models-ling.log`, ends with `LING MODELS EXIT`). The worktree has an unpushed local commit 4ffc357 with the same config change; discard it with the worktree. When done: copy `ling-6-report.html` and `ling-1-summary.html` to the laptop, publish the site, check the report text against the new terms. 2026-12-09: ling report fixed (effects panels for fsurvey and distance, c49aca2) and published; ling validate revised (merged block-size figure, Stage 4 equation and table) and published. Selection changes (f26d040, 1512ba7, 9d19aae): the fixed stage starts from the full model (incoming fixed effects not a candidate; full + three other best by AIC cross-validated); stage tables give ΔAIC, ΔELPD and MARD from the selected model; random-field variants with a spatiotemporal field in one component retired (`drop_retired()` hides them in old results); no-spatiotemporal-field model labelled Null. Ling selection rerun from the fixed stage (screen `ling-fullstart`, lai-knndm worktree, log `logs/ling-fullstart.log`): reuses cached fits, adds the CV of quadratic depth, then renders 5-validate and 5b; if the decision is unchanged the report needs no rerun. Tusk chain replaced by `run_tusk_knndm2.sh` (screen `tusk-knndm`): it removes untracked files identical to origin/main before `git pull --ff-only` and stops if the pull fails, so tusk reruns with the new code; tusk validate text is a synced twin, nothing to redo by hand.
