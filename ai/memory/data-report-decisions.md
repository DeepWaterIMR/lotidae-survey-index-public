---
name: data-report-decisions
description: Decisions from the 2026-11-12 data-report review: response, prediction region, last year, LW outliers, checks.
metadata:
  type: project
  author: Claude Opus 5.5 (supervised by Mikko Vihtakari)
  created: 2026-11-12
---

# Data-report decisions (2026-11-12)

- **Response: swept-area biomass density** (`EFFORT: density`; first undecided). A sensitivity refit with catch, a log swept-area offset and a Poisson-link family is in the report (data review 2026-11-25).
- **Current year excluded** until its surveys are complete: `LAST_YEAR: null` → year before the current one (data now 1995–2025).
- **Prediction region per stock** (`PREDICTION_REGION_FILE`, built in `docs/benchmark/data/<sp>-2-survey-selection.qmd` by `build_stock_region()` since 2026-11-13; first in the data report): concave hull (ratio 0.1) of positive hauls, buffer (now 100 km, see below), cut to ICES 1–2 plus buffered positives (coastal hauls lie outside the ICES polygons). Excludes zero-only areas. Tusk region has a wide wedge in the deep Norwegian Sea from a few offshore positives; depth limits at grid stage will trim it — revisit concavity if needed.
- **Length–weight outliers**: `ggFishPlots::plot_lw(outlier.sd = 4)` (new argument added to ggFishPlots 0.4.11 on 2026-11-12); percentile rule rejected because it always removes a fixed share.
- **Fishable biomass** = haul catch × weight share ≥ OVER_CM from raised lengths and predicted weight; hauls weighed but not measured get the survey/series mean share (no false zeros). Verified by `ai/tests/test-fishable-biomass.R` (synthetic + independent recomputation). Length-measured catch samples cover the whole haul count in all measured hauls.
- **Fishable length** documented in the *Fishable length* section of `docs/benchmark/background/0-stock-background.qmd`, both species (reference-fleet data read at render time only).
- **Data checks** (`data_checks()`): weight-per-fish vs length prediction, length coverage, fishable ≤ total, density formula, tow speed, positives outside region, empty years, possible duplicate hauls (same date and ~1 km). Early WinterS has vessel pairs at the same station and date (likely vessel comparisons): flagged, not removed.

## 2026-11-13 revisions (user)

- **Tow speed:** distance is assumed correct (it defines the swept area). Implausible speed (distance / duration outside `TOW_SPEED_LIMITS` 1.5–6 kn) → `duration_min` and `tow_speed` set to NA (`clean_tow_speed()`); haul kept.
- **Position errors removed:** GEBCO depth at the position > 1500 m and recorded depth < GEBCO/3 or missing (`flag_position_errors()`, `POSITION_ERROR_*`). Removes the pelagic-looking tusk records near 0°E (mission 1985_49, Raiti: recorded ~280 m, GEBCO ~2850 m) and the one off Lofoten (1989 CoastalS, 126 m vs 2839 m). User: tusk does not occur pelagically. List in `ai/review/<stock>-position-errors.csv`.
- **Same date/position hauls are not duplicates by default:** different vessels = paired/comparison hauls; same vessel at different times = repeated tows (1985 Raiti, 1988 Anny Kræmer 15/30/60-min tows, 1990 Michael Sars gear 3235/3236 pairs look like experiments). Only same vessel within 30 min = possible double entry. Checks flag, never remove (user: use flags to examine record integrity).
- **Prediction region:** `REGION_BUFFER_KM` 50 (merges isolated hauls); grid limited to `MAX_DEPTH` 1000 m via `make_prediction_grid()` already in the data report.
- **Every document needs an AI statement**; `ai/tests/test-ai-statement.R` checks it (user, 2026-11-13).

## 2026-11-13 (afternoon)
- Prediction region buffer 100 km and `MAX_DEPTH` 1500 m (author): the region takes in the deeper zero hauls on the slope toward the Norwegian Sea, which inform the depth effect and near-zero densities. Ling: 6 404 grid cells, 80 % of hauls in region; tusk: 8 538 cells, 80 %.
- Folder layout (author): `docs/benchmark/{assets,background,data,sdmtmb}`; `DOCS_DIR` in config; later assessment rounds get sibling folders. Ported to index-wise 0.2.31 (`docs/sdmtmb`, `DOCS_DIR`, `docs/benchmark/` when `ASSESSMENT_MODEL` is set).
- Fit documents (`sdmtmb/fit/<sp>-4-fit.qmd`) rewritten from the template: model data restricted to the stock prediction region; three products (total IID + year, fishable IID + year, total AR1 without year); fishable model drops years without fishable catches (ling 1984); reference gear/month = most sampled (Shrimp, February).

## 2026-11-13 — first fits (Eucleia)
All six models (ling/tusk × total IID+year, fishable IID+year, total AR1) compile and converge (max gradient ≤ 6e-3), but only tusk fishable IID passes `sanity()`. Collapsing terms:
- Ling `s(month)` SD → 0 in both components in every variant (month effect is linear); this alone fails `se_magnitude_ok` (ln_smooth_sigma SE ~1e4). Tusk month smooth is estimable in the IID models.
- IID spatiotemporal SD → 0: ling both components at 60 km mesh (positive component estimable at 30 km: σE2 0.24, range 100 km); tusk positive component.
- AR1 smoothed: ρ ≈ 0.99 absorbs the spatial field (σO → 0; ling encounter, tusk both) → non-PD Hessian; `spatial = off` in those components fixes PD (ling test).
- Ling fishable positive component: spatial field and depth smooth collapse (863 positive hauls).
Diagnostic variants: `data/output/ling/diag-ling-variants.rds` (Eucleia). Structure choice pending the author.
- **First year 1995** (2026-11-16, user decision): the Norwegian coast was not sampled regularly before 1995, so no trustworthy index can be made for ling or tusk before then. `FIRST_YEAR: 1995` (was 1981); this also removes the sparse early years that destabilised the first fits.
