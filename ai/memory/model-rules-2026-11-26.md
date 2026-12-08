---
name: model-rules-2026-11-26
description: Rules and fixes decided during the 2026-11-25/26 rerun: family tie-break, temporal-term guard, no-year field structure, survey influence, short series, cv-exclude, pipeline lessons.
metadata:
  type: project
  author: Claude Opus 5.5 (supervised by Mikko Vihtakari)
  created: 2026-11-26
---

Decisions by the user during the first-draft rerun (all in code; ported to index-wise 0.3.2):

- **Family:** Tweedie if within one SE of the best, otherwise the best ELPD. The delta families are equally complex (the Poisson link adds no parameters), so "keep the incoming family" was a status-quo tie-break, not parsimony. Ling changed from delta-lognormal to delta-gamma with Poisson link.
- **Every delta component needs a year factor or a spatiotemporal field** (`check_temporal_terms()`): without either the component is constant over years. Ling's fishable model (no year factor) with ST off in the encounter component gave a flat index.
- **A model without a year factor takes the smoothed-index field structure** (`report_no_year_spec()`), for the fishable fit and its refits.
- **Survey influence** (leave-one-survey-out) = geometric mean absolute change over all index years; leverage = influence / share of all hauls. The signed mean over a series' own years cancelled ups and downs (CoastalS 0.03, really 0.36) and ranked a 2-year series first. Cruise-level influence keeps the signed measure (one year per cruise).
- **Series with fewer than `MIN_SERIES_YEARS` (3) years go to Other** at compile (ling BSS).
- Validate tables sorted by set, then ΔELPD (0 = best, negative = worse); AR1 + year sits in the Smoothed set for comparison only; "No spatiotemporal field" is cross-validated. `selection/cv-exclude.txt` skips CV of listed candidates (tusk AR1 + year, 2026-11-26: a 4 h fit).

- **A collapsed smooth is a sanity pass** (`sanity_collapsed_smooth()`, 2026-11-27): when the only failed check is `se_magnitude_ok` and an `sd__s()` is below 0.01, the smooth is a straight line (tusk smoothed model, positive depth smooth, SD 0.0005, SE of log 323); the report says so. Parameter tables print values outside 0.001–99 999 in scientific notation.

- **Gear-specific effective widths** (2026-11-27): Campelen 25 m; cod trawls scaled by the wing-spread ratio (`GEAR_WIDTHS`: Alfredo 47, Konsum 60 53, other cod 51 m; Alfredo III wing = 10.1 + 0.142 × door, NAFO SCR 20/015); door-spread ratio (78/92/88 m) as the `gear-width-door` sensitivity. A gear term in the model absorbs any remaining difference.

- **ICES 4.a/2.a boundary** (2026-11-27): the BioticExplorerServer polygons (`ICES_AREAS_FILE`) follow 62° N, as does ggOceanMaps ≥ 3.0.19 `ices_areas`. `data/source/ICES_Areas/ICES_Areas_20211101.shp` is an old simplified ggOceanMaps export with a wrong diagonal edge, not the ICES release; do not use it or cite a "diagonal" ICES boundary.

- **Report effort** (2026-11-27, `REPORT_EFFORT: auto`): the selection compares candidates on the swept-area density; the report fits the catch with a log swept-area offset when the selected family has a Poisson link (otherwise density; with a logit link they are the same model). The `offset` sensitivity then refits the density model of the selection. Both species use it (delta-gamma, Poisson link).

- **SPiCT structure = year factor + IID spatiotemporal fields in both components** (2026-11-27, `is_spict_spec()`): with the year factor scaling all cells alike, a component without a spatiotemporal field keeps the same spatial pattern every year, so regional trends were forced to follow the total (r = 1.00 in every area). One-component variants are cross-validated as "Other". Both FINAL_MODELs set to `"iid"`. The regional section also shows the smoothed model's split.
- **Ling fishable keeps the year factor** (`FISHABLE_YEAR_EFFECT: true`, 2026-11-27) — it fit with the one-component structure; with IID in both components the report falls back to no year factor automatically if sanity fails.
- `compare_surveys(offset_col =)` takes the swept area and logs it itself; passing `log_swept_area` made every survey model fail silently.

**Why:** each came from a wrong-looking result the user spotted in the HTMLs.

**How to apply:** pipeline lessons from the same run: R `$` partial-matches list names (`cfg$REFERENCE_GEAR` returned `REFERENCE_GEAR_MODEL`; use `[[ , exact = TRUE]]`); a killed sync leaves `config.yaml.lock` (now broken after 10 min); stale logs of failed steps ended `run_report.sh` wait loops (now removed at start); never sync new data into `data/output/<sp>/` during a run; a cached fit keeps the old data (labels) in `fit$data`, so relabelling needs a report refit. See [[workflow]].

- **Dispersion stays common** (2026-11-30, data review 3.1): survey-specific dispersion (`dispformula = ~ fsurvey`, survey in the dispersion only, not in the mean) is a report sensitivity, not a selection candidate. The final models keep `dispformula = ~ 1`: the simpler model is preferred, the extra parameters per series risk failing sanity (the tusk refit did), and the index trend does not change (about 1 % for both species; tusk ΔAIC −78, ling +0.6). Reconsider only if the trend change reaches ~5 % (the report text switches automatically).
