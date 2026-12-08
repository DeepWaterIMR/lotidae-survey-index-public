---
name: data-document-structure
description: User-specified fixed structure and naming of the data documents (docs/benchmark/data/<stock>-1-summary, -2-survey-selection, -3-data); ported to index-wise.
metadata:
  type: feedback
  author: Claude Opus 5.5 (supervised by Mikko Vihtakari)
  created: 2026-11-06
---

# Data-document structure (user decision 2026-11-06)

- Files in `docs/benchmark/data/`: `<stock>-1-summary.qmd` (abstract ≤300 words, purpose, document list, AI statement, data/model/index overview; model and index parts are placeholders until the end), `<stock>-2-survey-selection.qmd`, `<stock>-3-data.qmd`. The number is the reading order.
- Survey selection, modelled on ahl-index `docs/benchmark/data/compile-data-n62`: Purpose → Data (stock-area map: ICES 1+2 combined with all positive bottom-trawl hauls in the NE Atlantic inside/outside, no absences, no prediction region; Haul filter with criteria table + filter listing; Surveys and cruise series; Dataset overview) → Analysis → Results and recommendations.
- Text referring to a figure/table comes before it. Fixed Okabe–Ito colours from `R/plot_helpers.R`.
- The prediction-region map belongs to the fit document.
- The structure is codified in index-wise `knowledge/data-documents.md` and the project template; apply the same to ahl-index later.

**Why:** too much LLM variation between projects. **How to apply:** keep names, headings and figures fixed; change content only. Keep ling and tusk documents identical apart from `index_species`, title and bib name.
