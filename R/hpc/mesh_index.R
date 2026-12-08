# Compute the missing index of mesh candidates whose Sigma2 task ran out of memory after the fit
# and cross-validation (the index prediction needs more memory than the fit).
#   Rscript R/hpc/mesh_index.R <species> "<cutoff km>" ...
a <- commandArgs(trailingOnly = TRUE)
source(here::here("R", "validation", "stage_lib.R"))
s <- stage_setup(a[1])
for (nm in a[-1]) {
  f <- file.path(s$sel_dir, paste0("mesh-spacetime-", sdmTMBexperiments:::.selection_slug(nm), "-index.rds"))
  if (file.exists(f)) next
  fit <- read_stage(s, "mesh", nm)$fits[[1]]
  t0 <- Sys.time()
  idx <- predict_index(fit, s$grid, area = grid_cell_area_nmi2, bias_correct = FALSE)
  saveRDS(idx, f)
  message(nm, ": index in ", round(as.numeric(difftime(Sys.time(), t0, units = "mins")), 1), " min")
}
cat("MESH INDEX DONE\n")
