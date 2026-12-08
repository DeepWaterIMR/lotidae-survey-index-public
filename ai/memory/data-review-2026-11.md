---
name: data-review-2026-11
description: Colleague's review of the data documents (2026-11-25): what was added, what was deferred, where the response is.
metadata:
  type: project
  author: Claude Opus 5.5 (supervised by Mikko Vihtakari)
  created: 2026-11-25
---

A colleague reviewed the data documents (sections 1–5: confounding, coverage, Other surveys, trawl vs longline, gear, catchability, raising, heterogeneity, zeros, density vs offset, length sampling, sample sizes, length–weight, sensitivities). The draft response is `ai/reports/2026-11-25_data-review-response.md`.

Added (user decision 2026-11-25):
- Data report: annual coverage maps by series, annual zero share by series, sample sizes by series × year, length-sampling text (complete counts), length–weight test by sex.
- Survey selection: confounding table (series × quarter, trawl, position, depth), text on the Other surveys before 2004.
- Selection: trawl-model candidate (`fgear`, `gear_model_group()`).
- Report: residual and zero-share diagnostics by series; sensitivity refits (`run_report_sensitivity()`: CoastalS sample-quality 2, major series only, catch with swept-area offset and Poisson-link family, fishable threshold at the 50 % rule) with level ratio and trend change.
- Summary: Limitations section.

Deferred: survey-specific dispersion (`dispformula`, needs sdmTMB ≥ 1.2 on the servers), to be decided from the residual diagnostics by series after the rerun.

Short answers with the rerun results filled in (2026-11-30): `ai/reports/2026-11-30_data-review-short-answers.md`. Tusk residual SD 0.63–1.10 by series, so survey-specific dispersion was added as report sensitivity `survey-dispersion` (`dispformula = ~ fsurvey`, ΔAIC and CV per series; sdmTMB 1.2.0 on Eucleia supports it), run 2026-11-30 on Eucleia (clone: `~/Eucleia git projects/lotidae-assessment-index`; ling 27 min, tusk 114 min). Ling ΔAIC +0.6, trend change 0.9 %; tusk ΔAIC −78, trend change 1.1 % (sanity failed, indicative). Common dispersion kept: it does not move the trend ([[index-trend-not-level]]).

**Why:** the reviewer's central concern is survey differences mistaken for abundance change; the answer is trend-based sensitivity ([[index-trend-not-level]]). **How to apply:** fill the *(rerun)* items of the response from the rerun results.
