# Public data snapshot

The compiled survey data and polygons that the data documents (`<sp>-3-data.qmd`) and the model steps read, frozen so that the indices can be reproduced without access to the IMR Biotic database. Restore them with `Rscript R/load_snapshot.R`, which writes `data/output/<species>/*.rds` and `data/source/*` where the documents expect them. Rebuild the snapshot after a recompile with `Rscript R/build_snapshot.R` (needs the compiled data, i.e. IMR-internal access).

- **Extracted:** IMR Biotic database updated 2026-12-07, compiled 2026-12-07 by `docs/benchmark/data/<sp>-2-survey-selection.qmd`.
- **Licence:** see [LICENSE.md](LICENSE.md).

## Contents

| File | Content |
|---|---|
| `<sp>/compiled-data.csv.gz` | One row per bottom-trawl survey haul used for the index (`haul_id`), with position, date, gear, tow distance, swept area, depth, and the species' catch (`biomass` kg, `count`), densities (`rho_*`, per km²) and the fishable fraction. Ling 13 462 hauls, tusk 21 093 hauls, 1995–2025. |
| `<sp>/length-data.csv.gz` | Length (and where measured, weight, sex, maturity) records of the species from those hauls, with the raising factor to the catch. |
| `<sp>/landings-by-area.csv.gz` | Norwegian landings of the species (tonnes) by year and Directorate of Fisheries main area, with the ICES division used. Annual totals from sales notes. |
| `<sp>/*-columns.csv` | Column specification of each table (`class`, `tzone`) used by the loader to restore the original R classes. |
| `<sp>/compile-metadata.rds` | Data-preparation diagnostics read by the data documents (length–weight fit, counts of removed hauls and records). Database-wide tables are reduced to counts (see `snapshot_note` inside). |
| `<sp>/prediction-region.gpkg` | Prediction region of the stock (built by the survey-selection document). |
| `source/regions.gpkg` | Areas of the regional split of the index. |
| `source/ICES_Areas_BES/ICES_Areas_BES.gpkg` | ICES statistical areas as used by BioticExplorerServer to assign `icesarea`. |

Codes (`nation`, `gear`, `gearcondition`, `samplequality`, `stationtype`, `missiontype`) follow the NMD Biotic v3 reference tables. Timestamps are UTC. Doubles are stored with up to 17 significant digits; a restored value can differ from the compiled one in its last bit (relative 1e-16).

## What is not included

- Hauls of Russian research vessels (nation codes 140 and 90), excluded from the indices (`INCLUDE_RUSSIAN: false` in `config.yaml`).
- Commercial reference-fleet (Referanseflåten) records. The fishable-length thresholds derived from them are given in `config.yaml` (`OVER_CM`), and step 0 (stock background) needs IMR-internal access to redraw its figures.
- Raw sales notes; only the annual totals by area above.
