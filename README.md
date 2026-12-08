# Ling and tusk survey indices, ICES subareas 1 and 2

Spatiotemporal [sdmTMB](https://github.com/pbs-assess/sdmTMB) biomass indices from bottom-trawl surveys for ling (*Molva molva*, `lin.27.1-2`) and tusk (*Brosme brosme*, `usk.27.1-2`) in the Barents Sea and Norwegian Sea. The indices are prepared for the ICES benchmark WKBMSYSPiCT5, which evaluates SPiCT for both stocks. The method follows Vihtakari et al. (2026, ICES Journal of Marine Science), and the project was scaffolded from [index-wise](https://github.com/DeepWaterIMR/index-wise).

## Results

The rendered documents are published on the IMR GitLab Pages site [lotidae-benchmark](https://deepwater.pages.imr.no/public/lotidae-benchmark/), which requires an IMR GitLab login. Start with the summary document of each species (`<sp>-1-summary`). It gives the recommended index for SPiCT and links to the documents behind it.

The index values and other results of the final models (regional indices, parameters, retrospective, leave-one-survey-out, sensitivity runs and predicted density grids) are in [`data/results/`](data/results/README.md) as CSV files.

## Workflow

Each step is a Quarto document. `<sp>` is `ling` or `tusk`.

| Step | Document | Content |
|---|---|---|
| 0 | `docs/benchmark/background/0-stock-background.qmd` | Stock background: landings and commercial length distributions |
| 1 | `docs/benchmark/data/<sp>-2-survey-selection.qmd` | Survey selection, coverage and prediction region |
| 2 | `docs/benchmark/data/<sp>-3-data.qmd` | Compiled station data, response variables and length products |
| 3 | `docs/benchmark/sdmtmb/fit/<sp>-4-fit.qmd` | First model fits and prediction grid |
| 4 | `docs/benchmark/sdmtmb/validation/<sp>-5-validate.qmd` | Model selection by space–time block cross-validation (mesh, fields, geometry, covariates, family, grid) |
| 5 | `docs/benchmark/sdmtmb/<sp>/<sp>-6-report.qmd` | Final model: indices, diagnostics, regional indices, retrospective, survey comparison, influence and sensitivity |
| 6 | `docs/benchmark/data/<sp>-1-summary.qmd` | Summary and recommended index |

Presentations for the benchmark are in `docs/benchmark/presentations/`.

## Repository layout

- `config.yaml` holds every species- and model-specific setting, including the selected final model. `R/0_setup.R` reads it, and the documents take their settings from there.
- `R/` holds the helper functions, model selection drivers (`R/validation/`), report computations (`R/report/`) and server and HPC scripts (`R/hpc/`).
- `docs/benchmark/` holds the documents, shared report sections (`sdmtmb/sections/`), bibliographies (`assets/`) and presentations.
- `ai/` holds the project memory (`ai/memory/`, decisions and their reasons), tests (`ai/tests/`) and the compute ledger.
- `data/results/` holds the exported results as CSV files (`R/export_results.R`).
- `data/` is not tracked, except the data snapshot in `data/snapshot/`. `logs/` and `ai/review/` (except its README) are not tracked.

## Reproducing

The analysis needs R (the models were run with R 4.6.1 and sdmTMB 1.2.0) with sdmTMB, [sdmTMBexperiments](https://github.com/DeepWaterIMR/sdmTMBexperiments), the tidyverse and the packages listed in `R/package_setup.R`. You also need Quarto.

1. **Data.** `Rscript R/load_snapshot.R` restores the frozen compiled survey data from [`data/snapshot/`](data/snapshot/README.md) into `data/output/<sp>/` and `data/source/`. Start from `docs/benchmark/data/<sp>-3-data.qmd`. The stock background (step 0) and the survey selection (step 1) read the IMR Biotic database, built with [BioticExplorerServer](https://github.com/DeepWaterIMR/BioticExplorerServer) on the IMR intranet, and the background also reads confidential reference-fleet data. Without that access they stop with an explanation; their outputs are the snapshot and the fishable-length thresholds (`OVER_CM` in `config.yaml`).
2. **Models.** Steps 3–5 are computationally heavy and were run on a terminal server: the model selection took about 16 h (ling) and 30 h (tusk). `R/run_models.sh <sp>` runs the fit document, the selection, the report computations and the reports in one go. `R/validation/run_species.sh <sp>` runs the model selection alone and `R/report/run_report.sh <sp>` the report computations. Both cache each fit, so an interrupted run resumes where it stopped. To reproduce only the final indices, skip the selection: the selected model is recorded in `config.yaml` (`FINAL_MODEL`).
3. **Rendering.** `./render.sh <document.qmd>` renders one document with a log in `logs/`, and `Rscript docs/render.R <stage> [ling|tusk]` renders a whole stage. The documents only read the cached results.

The full order of actions for a rerun is in [`ai/memory/workflow.md`](ai/memory/workflow.md). Restored numbers can differ from the compiled ones in the last bit (relative 1e-16; see the snapshot README), so refitted results agree with the published ones to numerical precision, not bit for bit.

## Data and licences

The code and documents are licensed under the MIT licence ([`LICENSE`](LICENSE)); the data in `data/snapshot/` have their own licence. Survey data come from the IMR Biotic database. The snapshot in `data/snapshot/` contains the compiled survey hauls, length records and annual landings totals used for the indices, under the Norwegian Licence for Open Government Data ([`data/snapshot/LICENSE.md`](data/snapshot/LICENSE.md)). The derived results in `data/results/` share that licence. Commercial reference-fleet data and Russian survey hauls are confidential and are not included. The xkcd-script font in the presentations (`docs/benchmark/presentations/*/assets/fonts/`) is from [ipython/xkcd-font](https://github.com/ipython/xkcd-font), licensed CC BY-NC 3.0.

## History

This public repository starts from the state of the analysis on 8 December 2026 and is updated from IMR's internal repository, which keeps the full development history (dated decisions, reruns and AI records).

## Contact and use of AI

The project is maintained by the Deep-water species group at the Institute of Marine Research (Havforskningsinstituttet), Norway. The code and documents were written with AI assistance (Claude, Anthropic) under researcher supervision. The researchers are responsible for all methods, decisions and results. AI tools are not authors. For the guidelines for AI agents working on this repository, see [`AGENTS.md`](AGENTS.md).
