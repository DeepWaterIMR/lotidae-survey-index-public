---
name: public-mirror
description: The public GitHub repository is a filtered downstream mirror of this private repo, built by tools/public-mirror/sync-public.sh; rules for what may enter either repo.
metadata:
  type: project
  author: Claude Opus 5.5 (supervised by Mikko Vihtakari)
  created: 2026-12-08
---

# Public mirror

- **This private repo is upstream.** The public repository is rebuilt from the committed `main` with `git filter-repo` (`tools/public-mirror/`): `paths-exclude.txt` drops paths from every commit (ai/reports, the mirror tools, site.sh, data and stray rendered files); `replacements.txt` rewrites private identifiers (Sigma2 project and paths, IMR user IDs, login node, deploy key, SSH alias) in files and commit messages.
- **Clean slate (user decision 2026-12-08):** the public history starts with one root commit, "Initial public release" (`tools/public-mirror/base-commit.txt` = upstream 9625f8e; message in `initial-message.txt`). The sync grafts it with the base commit's author and dates, so its hash is the same on every run (first public hash deb9a6a). Upstream commits after the base are mirrored on top; commits that only touch excluded paths disappear. Never change the base after the first push.
- **Sync:** when the user says "sync public", run `tools/public-mirror/sync-public.sh` (filter, audit, list of new commits), show the list and the diff summary, read the diff yourself, and push with `--push` only after the user agrees. Never force-push; the script refuses non-fast-forward pushes.
- **Determinism:** the same history and spec give the same hashes, so the public branch only grows. Editing `paths-exclude.txt` or `replacements.txt` rewrites every public hash: free before the first public release, a force-push decision for the user afterwards. New identifiers found later go into `audit-patterns.txt` first.
- **Audit** (`audit-public.sh`): data/rendered extensions outside `data/snapshot/` and `data/results/`, files over 1 MB (10 MB in the snapshot, 2 MB in `data/results/`), `audit-patterns.txt` in added lines and messages, `check_snapshot.R` on the snapshot, gitleaks when installed. Tested 2026-12-08: the full 158-commit history is clean, and a planted commit with an `.rds` and a Sigma2 path is caught.
- **Rule for the private repo too:** confidential data (reference fleet, Russian hauls, Russian-zone data until cleared) never enter any commit. Machine settings go in git-ignored files (`R/hpc/slurm/site.sh`, template `site.sh.example`).
- Kept on purpose: the work address in author YAML, Eucleia/Olivia server names, `deepwater.pages.imr.no` and `git.imr.no` URLs.

- **Public repo:** `DeepWaterIMR/lotidae-survey-index-public` (name decided 2026-12-08; the CPUE index lives in a separate repo). Code and documents MIT (no IMR licence rule found), data NLOD.
- **Data snapshot** (`data/snapshot/`, tracked, NLOD): `R/build_snapshot.R` writes it from `data/output/` and `data/source/` after a recompile; `R/load_snapshot.R` restores it. Tables are CSV.gz with a column spec; doubles round-trip to within 1 ulp only (R's decimal parser differs between Apple Silicon and x86-64 Linux, tested 2026-12-08). The metadata drop the database-wide `distance_check` and the positions of `positive_observations` (they include other nations' hauls); step 1 (`<sp>-2-survey-selection`) therefore needs the database. Rebuild and commit the snapshot whenever the data are recompiled, then run `tools/public-mirror/check_snapshot.R`.
- **Results** (`data/results/<sp>/`, tracked, NLOD; user request 2026-12-08): CSV tables of the final-model report (indices, regional, parameters, retro, LOSO, sensitivity, survey comparison, cruise influence) and the predicted log-density grids (`density/`, 4 significant digits; tusk ≈ 1.3 MB per product), written by `R/export_results.R` from `data/output/<sp>/report/`; `run_report.sh` runs it at the end. The export is deterministic (no dates or hashes), so an unchanged rerun gives no diff. Fitted model objects are not published. Re-export and commit after every report rerun.
- **Data decision 2026-12-08 (user):** the snapshot keeps all compiled hauls, including the Barents Sea hauls east of 31–35°E (possible Russian zone) and the Icelandic *Arni Fridriksson* EggaN 2019 hauls. Russian-vessel hauls and reference-fleet records stay out. Steps 0, 1 and the data decks stop with an explanation without the database (`open_biotic_db()`).

**Why:** user decision 2026-12-08: the models must be reproducible from a public repo with a data snapshot (Norwegian-state data under NLOD), while the private repo keeps the full working history. **How to apply:** plan in `~/.claude/plans/we-ll-need-to-make-vivid-cook-of-*.md`; open items are listed in `current-status.md`.
