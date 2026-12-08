---
name: workflow
description: Progress through the index workflow for ling and tusk (ICES 1-2), the two-species file layout, and the order of actions for a full rerun.
metadata:
  type: project
  author: Claude Opus 5.5 (supervised by Mikko Vihtakari)
  created: 2026-11-05
---

# Workflow — ling and tusk

## Two-species layout

Each document sets `index_species <- "ling"` or `"tusk"` before sourcing `R/0_setup.R`, which merges `config.yaml → SPECIES_SETTINGS[[species]]` over the shared settings and sets `out_dir` to `data/output/<species>/`. The tusk documents are generated from the ling ones (`Rscript ai/tests/test-species-parity.R write`); the report sections are shared in `docs/benchmark/sdmtmb/sections/`.

| No. | Document | Machine |
|---|---|---|
| 0 | `docs/benchmark/background/0-stock-background.qmd` (both species) | laptop (reference fleet) |
| 1 | `docs/benchmark/data/<sp>-1-summary.qmd` | after the report |
| 2 | `docs/benchmark/data/<sp>-2-survey-selection.qmd` | laptop (Biotic database) |
| 3 | `docs/benchmark/data/<sp>-3-data.qmd` | laptop |
| 4 | `docs/benchmark/sdmtmb/fit/<sp>-4-fit.qmd` | Eucleia |
| 5 | `docs/benchmark/sdmtmb/validation/<sp>-5-validate.qmd` | Eucleia |
| 6 | `docs/benchmark/sdmtmb/<sp>/<sp>-6-report.qmd` | Eucleia |

## Status (2026-11-26)

- [x] Scaffold (2026-11-05), background, data documents, first fits, model selection (Sigma2 2026-11-20), report with bias-corrected indices (2026-11-24/25).
- [x] Review of the whole project (2026-11-24/25): bugs and text fixed; see the plan of that session.
- [x] Full rerun of all documents and models on Eucleia, unattended with `R/run_models.sh` (2026-11-25/26; first draft of the analysis).
- [ ] Benchmark deliverables: PDF annual-update document and benchmark-report sections.

## Order of actions for a full rerun (agreed 2026-11-25)

1. Investigate open issues that need the current caches first (`tusk-open-issues.md`).
2. Decide scientific changes that alter the selection or the data before deleting anything.
3. Fix code and text; run `ai/tests/*.R` and `/code-review`; commit and push. Eucleia pulls with `git pull` through a read-only deploy key (set up 2026-11-25: key `<deploy-key>`, SSH alias `<ssh-alias>` in `~/.ssh/config`, remote `git@<ssh-alias>:DeepWaterIMR/lotidae-assessment-index.git`). Until then the clone used HTTPS with an in-memory credential cache, which expires; code went by git bundle. Package versions (2026-11-26): one library on Eucleia, the IMR R 4.6.1 snapshot plus the user library `~/local/module/gcc-14/rlib/4.6` with sdmTMB 1.2.0 (TMB 1.9.25) and sdmTMBexperiments 0.1.12; compiling there needs `/opt/rh/gcc-toolset-14/root/usr/bin` first in PATH. The separate `~/local/rlib-report` library is retired. `R/0_setup.R` stops on older sdmTMBexperiments.
4. Move away the caches on Eucleia: `data/output/<sp>/{report,selection}/` (with `cv-folds.rds` and `barrier-land.rds`), the fit-document outputs (`model-fit-*.rds`, `mesh.rds`, `prediction-grid*.rds`, `index-*.rds`, `conditional-effects.rds`) and `logs/validate/<sp>/` (the driver skips candidates whose logs say DONE). The report steps stop on a changed specification (`report_check_stamp()`), and the folds on changed hauls, but other caches are reused silently.
5. Laptop: `<sp>-2-survey-selection` (`recompile: true`), then `<sp>-3-data`, then `0-stock-background` (reads both species' length data).
6. rsync `data/output/` and `data/source/` (prediction regions) to Eucleia.
7. Eucleia: `<sp>-4-fit` (writes the base fit that sets the CV block size, and `prediction-grid.rds`).
7–11 in one go: `RENDER_LD_LIBRARY_PATH="$LD_LIBRARY_PATH" screen -dmS models-<sp> bash -c "export MESH_PARALLEL=5; R/run_models.sh <sp> 10 3"` runs the fit document, the selection with the validate document, `R/validation/sync_final_model.R` (writes the selection into `config.yaml`; commit that change afterwards), the report computations, the report and the summary. Progress in `logs/pipeline/models-<sp>.log`; each step writes `logs/pipeline/<sp>-<step>.done`, so deleting a flag reruns that step and the later ones resume from caches. Ling took about 16 h, tusk about 30 h (2026-11-25/26). Never change `data/output/<sp>/` while a run reads it: the report stamp stops the run.
8. Selection: mesh stage, mesh decision, then fields → geometry → fixed → family, then the grid stage on Eucleia (compute nodes cannot download bathymetry; `barrier-land.rds` is built on the server). Driver: `R/hpc/slurm/driver.sh` (Sigma2; copy back and run `R/hpc/rename_caches.R`) or `R/validation/run_species.sh` (Eucleia). Render `<sp>-5-validate`.
9. `sync_final_model.R` updates `config.yaml` (by hand only if needed): `FINAL_MODEL` (mesh, terms, family, fields, anisotropy), `MESH_CUTOFF_KM` and `GRID_KM` from the stage results.
10. Eucleia: `R/report/run_report.sh <sp>`, then render `<sp>-6-report`.
11. Render `<sp>-1-summary` last (on Eucleia, or after copying `data/output/<sp>/report/` back).
12. Check the hand-off metadata against the CSV, the threshold table of the background, the summary key points.
13. `./publish-site.sh`, push the Pages repository; update this file and `current-status.md`.

Survey qualification is mission-level: build the qualifying `missionid` set from positive target catches first, then retain all valid hauls from those missions. Never backfill an entire cruise series merely because one of its surveys qualifies.
- Eucleia clone: `~/Eucleia git projects/lotidae-assessment-index` (set up by user 2026-11-05).
