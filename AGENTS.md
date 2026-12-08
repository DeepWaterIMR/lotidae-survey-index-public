# AGENTS.md — Ling and tusk survey indices (ICES subareas 1–2)

This project builds a **spatiotemporal sdmTMB survey index** for **ling**
(*Molva molva*, `lin.27.1-2`) and **tusk** (*Brosme brosme*, `usk.27.1-2`) in ICES subareas 1 and 2 for stock assessment, using the method of Vihtakari et al. (2026,
ICES JMS). It was scaffolded from
[index-wise](https://github.com/DeepWaterIMR/index-wise).

> Codex, Cursor, Gemini CLI, Mistral, and other agents read this file. Claude Code reads
> [`CLAUDE.md`](CLAUDE.md).

## The method lives in index-wise

The *how* — data filtering, sdmTMB usage, the helper functions, the four-step workflow,
rendering discipline — is documented in the installed **index-wise** knowledge pack and
its `index-*` skills. **Read those; don't re-derive the method here.** Data access comes from
**BAIT** (`biotic-*` skills). If either is missing, install it (`install
https://github.com/DeepWaterIMR/index-wise`).

## This project's rules

1. **`config.yaml` is the single source of truth.** Species, surveys, response, length
   groups, CRS, map display settings, grid size, mesh cutoff, gear-width policy, and the selected
   index all live there and are read at run time by `R/0_setup.R`. Don't hard-code them in the qmds.
2. **No data or private paths in tracked files.** `data/`, `logs/`, and `ai/review/` are
   git-ignored. Real GIS polygons and data extracts go in `data/source/` only.
3. **Define sampling units and filter correctly.** Follow index-wise's
   `data-filtering.md` for stable haul keys, catchsample aggregation, survey-specific
   `gearcondition`, conditional `samplequality`, `stationtype`, duplicate diagnostics, true
   zeros, and swept-area density. Do not infer code meanings from their numeric order.
4. **Start simple.** First model has no length groups and no temperature term.
5. **Step 1 roles are distinct.** `<sp>-2-survey-selection.qmd` is survey selection and coverage;
   `<sp>-3-data.qmd` is the compiled station/response report and owns length
   products and diagnostics. Do not duplicate length-allocation material in survey selection.
6. **Document provenance is explicit.** Keep the `published-title: "Version"` date label and the
   index-wise/researcher-supervised-AI provenance statement in every main report; add project-specific authors and affiliations in their YAML headers.
7. **Ling and tusk documents are twins.** Edit the ling document, then run
   `Rscript ai/tests/test-species-parity.R write` to regenerate the tusk one; species
   differences belong in `config.yaml`. The report sections are shared
   (`docs/benchmark/sdmtmb/sections/`).
8. **Review before you render.** Renders are slow — code-review changed chunks and fix issues
   first, then render in a screen session with a log in `logs/` (index-wise `index-render`
   skill). Flip compute toggles to `FALSE` once `data/output/` files exist.

## Workflow

Folder layout: index work for an assessment lives under `docs/benchmark/` (later assessment rounds get sibling folders such as `docs/assessment-<year>/`). Inside it: `assets/` (bibliographies, CSL), `background/` (stock background), `data/` (data documents) and `sdmtmb/` (model documents: `fit/`, `validation/`, `<sp>/` final reports, `sections/` shared report sections).

Two-species layout: every document sets `index_species <- "ling"` or `"tusk"` before sourcing `R/0_setup.R`; outputs go to `data/output/<species>/`. `<sp>` = `ling` or `tusk`.

| Step | Document(s) | index-wise skill |
|---|---|---|
| 1. Compile & report data | `docs/benchmark/data/<sp>-2-survey-selection.qmd`, `docs/benchmark/data/<sp>-3-data.qmd`, `docs/benchmark/background/0-stock-background.qmd` | `index-compile-data` |
| 2. Fit first model | `docs/benchmark/sdmtmb/fit/<sp>-4-fit.qmd` | `index-fit-model` |
| 3. Validate / select | `docs/benchmark/sdmtmb/validation/<sp>-5-validate.qmd` | `index-validate-model` |
| 4. Final report + export | `R/report/run_report.sh <sp>`, then `docs/benchmark/sdmtmb/<sp>/<sp>-6-report.qmd` (+ `sections/*-section.qmd`) | `index-final-report` |
| 5. Summary | `docs/benchmark/data/<sp>-1-summary.qmd` (reads the report caches, so last) | — |

Machines: data compilation on the laptop (newest Biotic database); fits, validation and renders on Eucleia. Code syncs via git; `data/` via rsync (see `ai/memory/data-confidentiality.md`).

Full rebuild: follow the order of actions in `ai/memory/workflow.md`. `Rscript docs/render.R <stage> [ling|tusk]` renders the documents of one stage; it does not run the selection or the report computations.

## Project memory

Read [`ai/memory/MEMORY.md`](ai/memory/MEMORY.md) first. Record non-obvious decisions as new memory
files here (this shared `ai/memory/` folder — **not** your local per-machine memory) and add a
pointer to `MEMORY.md`. The questionnaire answers are in `ai/memory/scaffold-interview.md`.

## House style

tidyverse; coordinates in km for sdmTMB; attach `library(sdmTMBexperiments)`; **do not
hard-wrap prose** in qmd files; raster figures `fig-format: jpeg`; keep HTML small.

## wise-writing contract

For every generated project artifact, read the installed `academic-style`,
`academic-conventions`, and `academic-data-report` skills. index-wise supplies the
scientific workflow; wise-writing supplies structure, style, and publishing conventions.
Follow index-wise's `knowledge/wise-writing.md`. The workflow QMDs are HTML data
reports under `docs/benchmark/data/` and `docs/benchmark/sdmtmb/`; shared assets belong in `docs/benchmark/assets/`, project memory in
`ai/memory/`, tests in `ai/tests/`, and reviews in `ai/review/`.
