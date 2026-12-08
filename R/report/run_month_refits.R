# Refits of the total and fishable biomass (IID) indices without the month effect (reviewer
# question, WKBMSYSPiCT5 2026: what drives the rise of the tusk fishable index in the last two
# years?). In 2024 and 2025 the coastal survey moved part of its stations from October to
# November and December. The final model predicts the index at the reference month (October),
# so catches of later months are scaled by the month effect; this refit shows how much of the
# rise depends on that correction.
#
#   Rscript R/report/run_month_refits.R <species>
#
# Writes data/output/<species>/report/fishable-drivers-month.rds: per product the refit index
# without fmonth, the product's index, the sanity result and the AIC difference (same data and
# response, so the AICs are comparable). Run on the server in a screen session.
a <- commandArgs(trailingOnly = TRUE)
index_species <- a[1]

source(here::here("R", "0_setup.R"))
suppressPackageStartupMessages(library(sdmTMBexperiments))
source(here::here("R", "report_helpers.R"))
source(here::here("R", "compile_functions.R"))
source(here::here("R", "report", "report_lib.R"))
message("sdmTMBexperiments ", packageVersion("sdmTMBexperiments"), "; month refits; ", Sys.time())

ctx <- report_context(cfg, out_dir, dt_crs)
report_check_stamp(ctx, cfg)
grid <- report_grid(ctx, cfg, dt_crs)
labels <- names(ctx$products)[vapply(ctx$products, `[[`, "", "file") %in% c("total-iid", "fishable-iid")]

refit_no_month <- function(label) {
  s <- ctx$products[[label]]
  fit <- readRDS(report_fit_file(ctx, s$file))
  if (isTRUE(attr(fit, "year_factor_failed"))) s <- report_no_year_spec(s, ctx)
  if (!"fmonth" %in% all.vars(s$formula)) stop("The ", label, " formula has no fmonth term.")
  s$formula <- stats::update(s$formula, . ~ . - fmonth)
  s$data <- fit$data
  mesh <- sdmTMB::make_mesh(s$data, xy_cols = c("X", "Y"), mesh = fit$spde$mesh)
  m <- fit_report_product(s, ctx, mesh = mesh)
  g <- grid_for_fit(grid, m)
  for (v in intersect(names(g), names(m$data))) {
    if (is.factor(m$data[[v]]) && v != "fyear") g[[v]] <- factor(as.character(g[[v]]), levels = levels(m$data[[v]]))
  }
  list(label = label, formula = deparse1(s$formula),
       index = predict_index(m, g, area = grid_cell_area_nmi2, bias_correct = FALSE),
       full = readRDS(report_cache(ctx, paste0("post-", s$file)))$index,
       delta_aic = stats::AIC(m) - stats::AIC(fit), all_ok = report_passes(m),
       fit_minutes = attr(m, "fit_minutes"))
}

future::plan(future::multicore, workers = length(labels))
out <- future.apply::future_lapply(labels, refit_no_month, future.seed = TRUE)
names(out) <- labels
saveRDS(out, report_cache(ctx, "fishable-drivers-month"))
for (x in out) message(x$label, ": dAIC ", round(x$delta_aic, 1), ", all_ok ", x$all_ok, ", ", round(x$fit_minutes), " min")
message("Done ", Sys.time())
