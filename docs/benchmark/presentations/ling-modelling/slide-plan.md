# Slide plan — ling: spatiotemporal GLMM with sdmTMB

## Presentation brief

- Audience: WKBMSYSPiCT5 data-meeting participants; mixed familiarity with spatiotemporal models.
- Duration: 30-min slot, about 25–27 min talking (first time the concepts are explained; tusk will be shorter).
- Meeting or event: WKBMSYSPiCT5 data meeting, 7–11 December 2026.
- Purpose or decision: explain the model concepts, how the model was selected and checked, and which index is recommended for SPiCT.
- One-sentence story: A spatiotemporal GLMM turns uneven survey coverage into a standardised biomass index whose trend is robust across model alternatives.
- HTML output filename: `ling-survey-index-model-wkbmsyspict5-2026-12-07.html`
- Data rule: all figures, the model specification, selection tables, indices and the recommendation come from `config.yaml` (`FINAL_MODEL`, `SPICT_RECOMMENDED_INDEX`, …) and the caches in `data/output/ling/{selection,report}/`, read through `../R/deck_inputs.R` with the report's stamp check. A model change → rerun the documents → rerender the deck.

## Proposed slides

| ID | Time | Message title | Primary evidence or explanation | Layout | Draft visible text | Speaker notes | Status |
|---|---:|---|---|---|---|---|---|
| 01 | 0:30 | A spatiotemporal survey index for ling | Final index figure | `Title slide` / `.title-slide` | Title, subtitle, author, IMR, date | Fit → validate → report; detail in the HTML documents. | draft |
| 02 | 1:30 | The index is predicted density summed over the stock area | Hauls → model → prediction grid → sum per year | `Process flow` / `.process-flow` | 4 steps | Index = Σ cells (density × cell area), reference gear and month. | draft |
| 03 | 1:30 | A model is needed because the surveys change over time | Coverage by year (shared helper with data deck) | `Text + figure` / `.text-figure` | Series start, stop and move | A design-based mean confounds coverage change with stock change. | draft |
| 04 | 2:00 | A delta model splits catches into encounter and positive catch | Response distribution (zeros + positive densities) | `Concept image` / `.concept-image` | Encounter (yes/no) × catch if present; family `r family_label` | Why a delta model: many zeros + skewed positives; Poisson-link variant explained in one line. | draft |
| 05 | 2:00 | Depth, gear and month are standardised to a reference | Conditional effects | `Text + figure` / `.text-figure` | Reference gear and month (computed) | Fixed effects from `FINAL_MODEL`; gear term absorbs width differences. | draft |
| 06 | 2:30 | A spatial field captures where ling are persistently dense | Tabs: mesh · ω (spatial field) map | `Figure tabs` / `.figure-tabs` | Mesh cutoff `r mesh_km` km | Gaussian random field approximated on a triangle mesh (SPDE); range = distance at which hauls stop being alike. | draft |
| 07 | 2:30 | Spatiotemporal fields let the distribution change between years | Tabs: ε maps · IID vs random-walk index | `Figure tabs` / `.figure-tabs` | IID: years independent · RW: years borrow from neighbours | Year factor + IID fields in both components (SPiCT structure rule); smoothed RW index for comparison. | draft |
| 08 | 1:30 | The index is predicted on a `r grid_km` km grid for the reference month and gear | Prediction grid | `Text + figure` / `.text-figure` | Depth-limited grid inside the stock area | Grid stage of the selection; bias correction. | draft |
| 09 | 1:00 | The first fit showed that the method works | First-fit index; Matérn range → CV block size | `Text + figure` / `.text-figure` | Range `r range_km` km → blocks `r block_km` km | Fit is a feasibility step only. | draft |
| 10 | 2:00 | Candidates are compared on how well they predict unseen hauls | Space–time block fold map | `Text + figure` / `.text-figure` | Leave blocks out · score held-out hauls (ELPD) | ELPD in plain words; differences judged against their SE; tie-breaks favour simpler/Tweedie. | draft |
| 11 | 2:30 | Selection went stage by stage to the final specification | `stage_summary()` table; `describe_spec(cfg$FINAL_MODEL)` | `Table density` / `.table-density` | One row per stage: varied → chosen | Mesh, fields, geometry, fixed effects, family, grid. | draft |
| 12 | 1:30 | Residuals and simulated data check the fit | QQ + simulated vs observed | `Diagnostic grid` / `.diagnostic-grid` | — | Sanity checks passed (computed); what deviations remain. | draft |
| 13 | 2:00 | Total, fishable and smoothed biomass indices | `plot_report_indices()` | `Full figure` / `.full-figure` | — | Trend description checked at each rerender. | draft |
| 14 | 2:30 | The index trend is robust, and only the trend is used | Tabs: retrospective · leave-one-survey-out (shape difference) | `Figure tabs` / `.figure-tabs` | Level ratio vs shape difference | Level depends on arbitrary choices; SPiCT estimates catchability, so only the trend carries information. | draft |
| 15 | 1:00 | We recommend the `r spict_index` index for SPiCT | `SPICT_RECOMMENDATION_NOTE`; links to documents 4–6 and 1 | `Conclusion cards` / `.conclusion-cards` | 3 cards + links; credit line | Fishable index shown alongside. | draft |

Total ≈ 27:00.

## Approval

- [ ] Audience, duration, purpose, story, and filename are agreed.
- [ ] Each content slide has one declarative message title without a closing full stop.
- [ ] Each content slide has one primary source of evidence or explanation.
- [ ] Layouts are named using the learning-hub catalogue.
- [ ] The plan is explicitly approved before the presentation is built or rendered.
