# Slide plan — tusk: spatiotemporal GLMM with sdmTMB

Built 2026-12-04 from the ling modelling deck (same 15 slides), adapted to tusk. Concepts are recapped briefly (the ling talk introduces them). Output: `tusk-survey-index-model-wkbmsyspict5-2026-12-07.html`.

Tusk-specific content, all computed from config.yaml, the report caches and the documents:

- Model: year + trawl model + month + depth, anisotropic fields; the selection table shows when the selected candidate is the simplest within one SE rather than the best (stage 4).
- Diagnostics: the total model fails `se_magnitude_ok` and `sigmas_ok` (positive-catch yearly field collapsed to zero; that blank tab is dropped); all retrospective peels fail sanity.
- Influence: CoastalS drives the trend (guarded by `stopifnot`), EggaS shifts the level only, largest cruise change G.O.Sars 1998016.
- Conclusion: the fishable biomass index is proposed for SPiCT (`SPICT_RECOMMENDED_INDEX`, decision 2026-12-04); the fields slide shows the recommended model, whose catch-size yearly field did not collapse.
