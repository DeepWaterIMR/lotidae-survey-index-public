# Exported results

Tables from the final-model report (step 5, `docs/benchmark/sdmtmb/<sp>/<sp>-6-report.qmd`), one folder per species (`ling/`, `tusk/`). `Rscript R/export_results.R [sp]` writes them from the report caches in `data/output/<sp>/report/`, and `R/report/run_report.sh` runs it after the report steps. The fitted model objects (50–200 MB each) are not included; rerun the report steps to recreate them (see the [main README](../../README.md)).

The three products are total biomass with IID spatiotemporal fields (`total-iid`), fishable biomass with IID fields (`fishable-iid`) and total biomass with AR1 fields (`total-ar1`). The `product` column holds their labels. `<sp>-1-summary` names the recommended index for SPiCT. Only the trend of the indices should be used: their level depends on choices such as the reference month and gear.

Numbers are rounded to 8 significant digits, and the density grids to 4.

| File | Content |
|---|---|
| `index.csv` | Annual index per product: estimate (`est`, kg summed over the prediction grid; treat it as relative units), 95 % interval (`lwr`, `upr`), log estimate and its standard error (`se`), and CV. `bias_corrected` is TRUE when the index used sdmTMB's bias correction. |
| `index-regional.csv` | Annual index by region (ICES division) with each region's share of the total. |
| `fit-summary.csv` | Formula, number of hauls and positive hauls, mesh vertices, convergence, maximum gradient, sanity check, negative log-likelihood and AIC. |
| `parameters.csv` | Fixed effects (`type = fixed`) and random-effect parameters such as range and field SDs (`type = random`); `component` 1 is the encounter model and 2 the positive model. |
| `effects.csv` | Conditional effects of the covariates (e.g. depth) on density, with 95 % intervals. |
| `retro.csv` | Retrospective indices; `peel` is the number of years removed. |
| `loso-index.csv`, `loso-influence.csv` | Leave-one-survey-out indices and the influence of each survey series. |
| `sensitivity-index.csv`, `sensitivity-summary.csv` | Indices of the sensitivity runs (`variant`) and their summary (hauls removed, sanity check, ΔAIC). |
| `survey-comparison-index.csv`, `survey-comparison-settings.csv` | Indices fitted to each survey series alone, and their settings. |
| `cruise-screen.csv`, `cruise-influence.csv` | Mean density and haul share per cruise, and the influence of the cruises that were left out one at a time. |
| `density/grid-cells.csv.gz` | Prediction-grid cells: `cell` id, cell centre `X`, `Y` in km (EPSG:32633, UTM 33N), depth (m) and ICES division. |
| `density/<product>.csv.gz` | Predicted log density per cell and year (`log_density`, log of kg nmi⁻², both model components combined), for the reference month, survey and gear in `config.yaml`. |
| `spec.json` | Model specification and hashes of the haul data (`hauls`, `values`) behind the results; matches `data/output/<sp>/report/spec-stamp.rds` of a rerun. |

The results are derived from the survey data in [`data/snapshot/`](../snapshot/README.md) and share its licence, the Norwegian Licence for Open Government Data (NLOD 1.0). Please cite the Institute of Marine Research (Havforskningsinstituttet) as the source.
