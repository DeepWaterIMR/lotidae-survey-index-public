# Smoke test of the stage runner on a small subset: one candidate per stage type, fit and CV,
# then assemble. Run on the server: SMOKE=1 Rscript R/validation/smoke_test.R <species>
a <- commandArgs(trailingOnly = TRUE)
source(here::here("R", "validation", "stage_lib.R"))
sp <- a[1]
s <- stage_setup(sp)
for (st in c("fields", "geometry", "fixed", "family")) {
  nm <- names(stage_candidates(st, s, read_decisions(s)))
  cat("==", st, ":", paste(nm, collapse = " | "), "\n")
}
pick <- list(fields = c("IID, spatial on (base)", "IID in encounter only", "AR1, no year, no spatial field"),
             geometry = c("Anisotropic", "Barrier mesh"),
             fixed = c("Full model", "Full model, linear log distance"),
             family = c("Tweedie", "Delta-gamma, Poisson link"))
for (st in names(pick)) for (nm in pick[[st]]) {
  r <- try(run_candidate(sp, st, nm, "fit", 1)); cat(st, nm, if (inherits(r, "try-error")) "FIT ERROR" else "fit ok", "\n")
}
r <- try(run_candidate(sp, "fields", "IID, spatial on (base)", "cv", 4)); cat("cv", if (inherits(r, "try-error")) "ERROR" else "ok", "\n")
r <- try(run_candidate(sp, "fields", "IID in encounter only", "cv", 4))
writeLines(c("IID, spatial on (base)", "IID in encounter only"), file.path(s$sel_dir, "stage-fields-shortlist.txt"))
s2 <- s
res <- try({
  st <- read_stage(s, "fields", pick$fields)
  print(st$table)
  stc <- read_stage(s, "fields", c("IID, spatial on (base)", "IID in encounter only"), with_cv = TRUE)
  cvp <- cv_paired(list(cv = stc$cv)); print(cvp)
  cands <- stage_candidates("fields", s, read_decisions(s))
  decide_stage("fields", cands, cvp, cvp$model[1], st$table)
})
print(res)
cat("SMOKE DONE\n")
