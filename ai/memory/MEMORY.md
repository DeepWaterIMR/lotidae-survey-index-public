# MEMORY.md — index

One line per memory file. Read this first; open the files you need. See
[`README.md`](README.md) for the format.

## Project

- [scaffold-interview.md](scaffold-interview.md) — the questionnaire answers this project was
  scaffolded from.
- [workflow.md](workflow.md) — document layout, status, and the order of actions for a full rerun.
- [constraints.md](constraints.md) — project-specific hard rules.

- [current-status.md](current-status.md) — short hand-off of where the work stands.
- [data-confidentiality.md](data-confidentiality.md) — reference-fleet and Russian data rules; rsync, not git, for data.

<!-- Add new memories below as you make non-obvious decisions. Newest at the bottom. -->
- [fishable-length.md](fishable-length.md) — ling 67 cm, tusk 39 cm (25 % of mode) from reference-fleet longline lengths; gillnet check 2026-12-07.
- [data-document-structure.md](data-document-structure.md) — fixed names/sections of docs/benchmark/data documents; text before figures.
- [data-report-decisions.md](data-report-decisions.md) — density response, LAST_YEAR, per-stock prediction region, LW outlier rule, data checks.
- [first-fit-diagnostics.md](first-fit-diagnostics.md) — base structures after the 1995 variant run: month term per species, AR1 without spatial field.
- [validation-cv-design.md](validation-cv-design.md) — space–time block CV sized by the Matérn range; stage rules, shortlist, incoming/selected vocabulary.
- [sigma2-selection-plan.md](sigma2-selection-plan.md) — rerun the selection on Sigma2 with fold-level job arrays; test warm-start folds; record cost/time for hpc-wise.
- [sigma2-run-journal.md](sigma2-run-journal.md) — journal of the first Sigma2 run: steps, times, costs, problems; feeds hpc-wise improvements.
- [Sigma2 acknowledgement](sigma2-acknowledgement.md) — superseded 2026-11-26 (current selection on Eucleia); applies only to a future Sigma2 run
- [benchmark-website.md](benchmark-website.md) — GitLab Pages site for the rendered documents; publish-site.sh
- [spict-index-recommendation.md](spict-index-recommendation.md) — ling: total biomass index recommended for SPiCT; tusk: fishable (2026-12-04).
- [tusk-open-issues.md](tusk-open-issues.md) — flag CoastalS cruise G.O.Sars 1998016 (1998 spike); EcoS influence explained 2026-11-25: a level shift through the August reference month, little trend effect.
- [index-trend-not-level.md](index-trend-not-level.md) — user principle: only the index trend matters, not the level; reference month October; level ratio vs shape difference (renamed from trend change 2026-12-08).
- [data-review-2026-11.md](data-review-2026-11.md) — colleague review of the data documents: additions, deferred dispersion test, response draft in ai/reports.
- [model-rules-2026-11-26.md](model-rules-2026-11-26.md) — family tie-break, temporal-term guard, no-year fields, survey influence, short series, pipeline lessons.
- [pending-cleanup.md](pending-cleanup.md) — obsolete archives and caches kept until the author's review; delete in one go on request.
- [presentations.md](presentations.md) — benchmark decks: figures pulled from the rendered HTMLs by label, no hand-typed results; refresh steps; landings-by-area script; locale pitfalls.
- [tow-length-review-2026-12.md](tow-length-review-2026-12.md) — reviewers' tow speed/duration/0.5 nmi questions: new data figures, s(distance) and 0.5 nmi sensitivities; distance not duration.
- [public-mirror.md](public-mirror.md) — public GitHub repo = filtered downstream mirror (tools/public-mirror/sync-public.sh); "sync public" workflow, audit, no force-push.
- [reviewer-size-fishable-2026-12.md](reviewer-size-fishable-2026-12.md) — reviewer follow-up after the tusk talk: size over time (both species); tusk fishable rise 2024–25 vs coastal survey moving to Nov–Dec + month effect.
- [month-variants-2026-12.md](month-variants-2026-12.md) — tusk month variants vs final model: coastal month factor/day-of-year smooth keep the 2024–25 rise; only no-month lowers it (fishable +1 SE CV, +32 AIC); user kept fmonth 2026-12-09.
- [validate-v1-approach.md](validate-v1-approach.md) — 2026 benchmark selection preserved at tag validate-v1; why it is replaced by the A/B selection (2026-12-11).
