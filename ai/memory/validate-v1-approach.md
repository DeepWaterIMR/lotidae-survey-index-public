---
name: validate-v1-approach
description: The model selection used for the 2026 benchmark (tag validate-v1): one chain mesh → fields → geometry → fixed (backward from a full model, AIC shortlist) → family → grid; why it is being replaced.
metadata:
  type: decision
  author: Claude Opus 5.5 (supervised by Mikko Vihtakari)
  created: 2026-12-11
---

The selection that produced the 2026 benchmark indices (ling and tusk FINAL_MODEL in `config.yaml`, published 2026-12-11) is preserved at git tag **`validate-v1`** (commit fc261cf plus this note). Code: `R/validation/stage_lib.R`, `run_species.sh`, `run_candidate.R`, `assemble_stage.R`, `sync_final_model.R`; documents `docs/benchmark/sdmtmb/validation/<sp>-5-validate.qmd` and `<sp>-5b-block-comparison.qmd`. Stage caches on Eucleia in `data/output/<sp>/selection/` (until the post-meeting cleanup).

How it worked (one chain for both index types):
1. Mesh (10–50 km ladder, all CV'd; coarsest cutoff whose index is within 5 % of the best-ELPD cutoff that passes sanity).
2. Fields on delta-lognormal + year: SPiCT structure forced to a year factor and IID spatiotemporal fields in both components (only the spatial field varied); the smoothed structure (AR1/RW, no year) chosen in the same stage, among AR1/RW candidates.
3. Geometry (isotropic, anisotropic, barrier).
4. Fixed effects backward from a full model (fyear + fsurvey + month + s(distance) + s(depth)), drop-one and alternative forms; only the full model plus the three best by AIC were cross-validated.
5. Family (delta-lognormal/-gamma, logit and Poisson link, density or catch + offset, Tweedie).
6. Grid (coarsest within 1 % of the 5 km index).
Decision rule everywhere: one-SE rule on paired ΔELPD (kNNDM 100 km space–time blocks, block-level SE); sanity was required only for the mesh reference, not for other stages.

**Why replaced (user decision 2026-12-11):** the family stage dominated (tusk +484 ± 43 ELPD) yet came after fields and fixed effects, which were chosen under delta-lognormal; the forced both-component IID fields plus the Poisson-link family left one spatiotemporal SD collapsed to ~0 in both tusk IID models (index unaffected: those effects ≤ 5×10⁻⁸ on the log scale); the AIC shortlist meant drop-term candidates (e.g. fyear + s(depth)) were never cross-validated; no sanity requirement; the smoothed index borrowed the SPiCT selection's fixed effects and family. Replacement: [[validate-v2-design]].
**How to apply:** to reproduce or cite the 2026 benchmark selection, check out `validate-v1`; do not mix its stage caches with v2 results.
Related: [[validation-cv-design]], [[model-rules-2026-11-26]]
