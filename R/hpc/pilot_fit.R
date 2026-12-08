# Pilot for the Sigma2 estimate: one base-model fit (the cost of one CV fold fit) for a species
# and mesh cutoff, on the current model data. Run under /usr/bin/time -v.
#   Rscript R/hpc/pilot_fit.R <species> <cutoff_km>
args <- commandArgs(trailingOnly = TRUE)
index_species <- args[1]
cutoff <- as.numeric(args[2])
source(here::here("R", "0_setup.R"))
source(here::here("R", "report_helpers.R"))
dt <- load_model_data(cfg, out_dir, dt_crs)
final <- cfg$FINAL_MODEL
terms <- unlist(final$TERMS)
family <- switch(final$FAMILY,
  delta_lognormal = sdmTMB::delta_lognormal(),
  delta_gamma_poisson_link = sdmTMB::delta_gamma(type = "poisson-link"))
mesh <- sdmTMB::make_mesh(dt, xy_cols = c("X", "Y"), cutoff = cutoff)
t0 <- Sys.time()
fit <- sdmTMB::sdmTMB(
  stats::as.formula(paste("value ~ 0 + fyear +", paste(terms, collapse = " + "))),
  data = dt, mesh = mesh, family = family, spatial = "on",
  spatiotemporal = list("iid", "off"), time = "year",
  control = sdmTMB::sdmTMBcontrol(newton_loops = 1)
)
mins <- as.numeric(difftime(Sys.time(), t0, units = "mins"))
s <- sdmTMB::sanity(fit, silent = TRUE)
cat(sprintf("PILOT species=%s cutoff=%g vertices=%d hauls=%d minutes=%.2f converged=%s sanity=%s object_mb=%.1f\n",
            index_species, cutoff, mesh$mesh$n, nrow(dt), mins, fit$model$convergence == 0,
            isTRUE(s$all_ok), as.numeric(utils::object.size(fit)) / 2^20))
