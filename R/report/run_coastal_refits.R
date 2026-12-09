# Refits that separate the coastal-survey timing change from the other survey series (reviewer
# question, WKBMSYSPiCT5 2026: what drives the rise of the tusk index in the last two years?).
# In 2024 and 2025 the coastal survey (CoastalS) moved part of its stations from October to
# November and December. Each refit keeps the final model and its mesh and drops one set of
# hauls:
#   no-coastal:      all CoastalS hauls (the index then rests on the other series)
#   no-late-coastal: the CoastalS hauls of November and December in the recent years
#
#   Rscript R/report/run_coastal_refits.R <species> [n_recent]
#
# Writes data/output/<species>/report/fishable-drivers-coastal.rds: per refit the product, the
# variant, the hauls removed, the refit index, the product's index and the sanity result. Run on
# the server in a screen session.
a <- commandArgs(trailingOnly = TRUE)
index_species <- a[1]
n_recent <- if (length(a) >= 2) as.integer(a[2]) else 2L

source(here::here("R", "0_setup.R"))
suppressPackageStartupMessages(library(sdmTMBexperiments))
source(here::here("R", "report_helpers.R"))
source(here::here("R", "compile_functions.R"))
source(here::here("R", "report", "report_lib.R"))
message("sdmTMBexperiments ", packageVersion("sdmTMBexperiments"), "; coastal refits; ", Sys.time())

ctx <- report_context(cfg, out_dir, dt_crs)
report_check_stamp(ctx, cfg)
grid <- report_grid(ctx, cfg, dt_crs)
label_of <- function(file) names(ctx$products)[vapply(ctx$products, `[[`, "", "file") == file]

#' Hauls to drop for one variant
#'
#' @param d The fit data.
#' @param variant "no-coastal" or "no-late-coastal".
#' @param recent Integer vector of the recent years.
#' @return Logical vector, TRUE for the hauls to drop.
drop_hauls <- function(d, variant, recent) {
  coastal <- d$cruiseseries %in% "CoastalS"
  late <- as.integer(as.character(d$fmonth)) %in% c(11L, 12L)
  switch(variant,
         "no-coastal" = coastal,
         "no-late-coastal" = coastal & late & d$year %in% recent,
         stop("Unknown variant ", variant))
}

refit_coastal <- function(job) {
  s <- ctx$products[[job$label]]
  fit <- readRDS(report_fit_file(ctx, s$file))
  if (isTRUE(attr(fit, "year_factor_failed"))) s <- report_no_year_spec(s, ctx)
  recent <- utils::tail(sort(unique(fit$data$year)), n_recent)
  drop <- drop_hauls(fit$data, job$variant, recent)
  d <- fit$data[!drop, , drop = FALSE]
  if (!all(unique(fit$data$year) %in% d$year)) stop(job$variant, " leaves years without hauls.")
  for (v in names(d)) if (is.factor(d[[v]]) && v != "fyear") d[[v]] <- droplevels(d[[v]])
  s$data <- d
  mesh <- sdmTMB::make_mesh(d, xy_cols = c("X", "Y"), mesh = fit$spde$mesh)
  m <- fit_report_product(s, ctx, mesh = mesh)
  g <- grid_for_fit(grid, m)
  for (v in intersect(names(g), names(m$data))) {
    if (is.factor(m$data[[v]]) && v != "fyear") g[[v]] <- factor(as.character(g[[v]]), levels = levels(m$data[[v]]))
  }
  list(label = job$label, variant = job$variant, recent = recent,
       removed = sum(drop), removed_positive = sum(drop & fit$data$value > 0),
       index = predict_index(m, g, area = grid_cell_area_nmi2, bias_correct = FALSE),
       full = readRDS(report_cache(ctx, paste0("post-", s$file)))$index,
       all_ok = report_passes(m), fit_minutes = attr(m, "fit_minutes"))
}

jobs <- list(
  list(label = label_of("fishable-iid"), variant = "no-coastal"),
  list(label = label_of("fishable-iid"), variant = "no-late-coastal"),
  list(label = label_of("total-iid"), variant = "no-late-coastal"))

future::plan(future::multicore, workers = length(jobs))
out <- future.apply::future_lapply(jobs, refit_coastal, future.seed = TRUE)
saveRDS(out, report_cache(ctx, "fishable-drivers-coastal"))
for (x in out) message(x$label, ", ", x$variant, ": ", x$removed, " hauls removed, all_ok ", x$all_ok, ", ",
                       round(x$fit_minutes), " min")
message("Done ", Sys.time())
