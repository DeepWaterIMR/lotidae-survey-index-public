---
name: scaffold-interview
description: Questionnaire answers and user decisions this two-species (ling, tusk) ICES 1-2 index project was scaffolded from.
metadata:
  type: project
  author: Claude Opus 5.5 (supervised by Mikko Vihtakari)
  created: 2026-11-05
---

# Scaffold interview — ling and tusk, ICES subareas 1 and 2

*Historical record of the starting decisions. Superseded since: Russian hauls excluded (2026-11-20, [[data-confidentiality]]), first year 1995 (2026-11-16), mesh and model from the selection ([[validation-cv-design]]), reference month October ([[index-trend-not-level]]).*

Config holds the machine-readable values; this file holds the reasoning. Decisions by Mikko Vihtakari, 2026-11-04/05.

- **Purpose**: survey indices for the ICES benchmark WKBMSYSPiCT5 (data meeting 7–11 Dec 2026, benchmark 8–12 Feb 2027) and following annual assessments of ling `lin.27.1-2` and tusk `usk.27.1-2`. SPiCT is the target model for both stocks.
- **Domain**: ICES subareas 1 and 2 only, because the assessment uses these areas regardless of the populations extending beyond them. `REGION_SLUG: ices12`, CRS 32633, grid 10 km, mesh cutoff 60 km to start.
- **Species / filter_sp**: ling = `lange`, tusk = `brosme`. Use the **encountered-on-a-cruise filter separately for each species** (all valid hauls of missions where that species was recorded).
- **Gear**: bottom trawls in research surveys; decide which trawl types to include in Step 1. Common 25 m effective width, `geartype` as fixed effect. Other data types in Biotic may be highlighted but not used for the indices.
- **Products** (per species):
  1. Smoothed total biomass — AR1 spatiotemporal, no year effect.
  2. Unsmoothed total biomass for SPiCT — IID spatiotemporal + year fixed effect.
  3. Unsmoothed fishable-length biomass for SPiCT — IID + year fixed effect, length ≥ species threshold.
- **Fishable length threshold**: derived from Norwegian reference-fleet longline length distributions. Reference-fleet data are confidential: compute locally on the laptop, do not save the data; only the threshold goes into config/report.
- **Model**: test fits with at least `s(depth)` and `s(month)`; add gear or survey terms if clear differences appear. Delta-lognormal, spatial on/on.
- **Validation**: every stage except "Random-field structure" uses the base model **IID + year fixed effect + spatial on/on** (monitors the model likely used in assessment). The random-field stage compares structures; user expects AR1 to win (used for the smoothed index). Validate each species separately.
- **SPiCT evaluation** (total vs fishable index): done in a **separate spict-wise project**; this repo exports both candidate indices as hand-offs.
- **Reports**: main annual-update document with the indices, rendered to PDF as a benchmark attachment; separate benchmark-report sections for ling and tusk survey indices.
- **Russian data**: included; confidential, never pushed to GitHub. Other IMR survey data are not confidential.
- **Machines**: laptop for data (newer BES database); Eucleia for modelling and renders. Code synced via private GitHub repo `DeepWaterIMR/lotidae-assessment-index`; `data/` git-ignored, compiled data moved with rsync.
- **Basis**: earlier exploratory work in `lotidae-index` (DeepWaterIMR/lotidae-index; OneDrive "Brosme og lange analyser").
- **Years**: from 1981. **SPD**: decide in Step 1.

## Authorship and reporting

- Human author: Mikko Vihtakari, Institute of Marine Research (Tromsø, Norway); co-authors to be added.
- AI: Claude Opus 5.5 (Anthropic) for code, data compilation and draft text, supervised by the author; Claude Sonnet subagent for web literature search. Confirm the final model list before reporting.
