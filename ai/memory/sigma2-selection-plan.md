---
name: sigma2-selection-plan
description: Plan for rerunning the model selection on Sigma2 with fold-level job arrays; what to record and feed back to hpc-wise.
metadata:
  type: project
  author: Claude Opus 5.5 (supervised by Mikko Vihtakari)
  created: 2026-11-20
---

# Sigma2 rerun of the model selection (agreed 2026-11-20; done 2026-11-20/21, see [[sigma2-run-journal]])

The full selection is rerun on Sigma2 once the validate documents are settled (Russian hauls removed, one-SE rule, joint mesh/grid rule, mesh ladder down to 10 km for tusk, grid 5–200 km with timing).

Design: every CV fold fit is independent, so one Slurm array task per candidate × fold (single core), plus a small assemble job per stage; both species, the mesh ladder and the grid stage run side by side; stages 2–5 stay sequential. Estimate core-hours first with `hpc-estimate` from the Eucleia fit times in `logs/validate/` (tusk 15 km ≈ 114 min per full fit, 20 km ≈ 48 min; ling 20 km ≈ 17 min).

Test before relying on it: warm-starting folds (`sdmTMB_cv(use_initial_fit = TRUE)`) against cold starts on one candidate per species — compare fold log-likelihoods, convergence and time. Risk is a different local optimum; accept only if the fold log-likelihoods match within numerical noise.

Record per run: job layout, wall time and core-hours per stage, queue waits, failures and fixes, and the cost against quota (`sigma2-report`). Feed the improvements back into hpc-wise (user request).

**Update 2026-11-26:** the unattended Eucleia pipeline (`R/run_models.sh`) ran the whole selection in 7–20 h per species without monitoring, so Sigma2 is no longer needed for this project.

**Why:** Eucleia renders took 10–15 h and were slowed by other users. **How to apply:** do not rerun the selection on Eucleia without asking; prepare the Sigma2 job scripts when the user says the documents are ready.
