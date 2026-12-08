# data/source/

Local **source** data for this project — **git-ignored** (nothing here is committed).

Put here:
- `<sp>-prediction-region.gpkg` — written by `docs/benchmark/data/<sp>-2-survey-selection.qmd`;
  read by the fit, selection and report steps. Copy it to the server together with
  `data/output/` after every recompile.
- `regions.gpkg` (areas of the regional split, `REGIONS_FILE`) and `ICES_Areas_BES/`
  (`ICES_AREAS_FILE`).

The Biotic database itself is **not** here — it lives outside any repo (BAIT default
`~/Fiskwise_data/IMR_biotic_BES_database/`) and is reached via BAIT's `biotic-connect`.
