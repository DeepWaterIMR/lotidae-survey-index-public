# Month-effect variants of the final model (reviewer question, WKBMSYSPiCT5 2026: in 2024 and
# 2025 the coastal survey fished its northern stations in November-December instead of October,
# and the month factor scales those catches to October; how much of the 2024-25 rise of the tusk
# index is the month correction?). Each variant is the final model (config.yaml FINAL_MODEL:
# family, offset, fields, anisotropy, mesh) with a different month term, fitted to the total and
# the fishable product of the report:
#
#   final           the FINAL_MODEL terms (fmonth: one month effect for all cruise series)
#   no-month        fmonth dropped
#   month-coastal   a month factor of its own for the coastal survey (CoastalS) and one shared
#                   by the other series; both predicted for REFERENCE_MONTH
#   yday-coastal    a smooth of day of year for the coastal survey (other series at the
#                   reference day) and a month factor shared by the other series; predicted for
#                   the middle of REFERENCE_MONTH
#
# Full-data fits give AIC, sanity and the index; cross-validation uses the space-time block folds
# of the model selection (CV_BLOCK_KM, 100 km; reused from selection/ or selection-cv100km/ when
# saved there, so the held-out hauls are those of the selection). Caches go to
# data/output/<species>/selection-month/.
#
#   Rscript R/validation/run_month_variant.R <species> <total|fishable> <variant> <fit|cv> [n_workers]
#   Rscript R/validation/run_month_variant.R <species> assemble

month_variant_names <- c("final", "no-month", "month-coastal", "yday-coastal")
month_variant_labels <- c("final" = "Final model (one month factor)", "no-month" = "No month effect",
                          "month-coastal" = "Month factor, coastal survey separate",
                          "yday-coastal" = "Day-of-year smooth for the coastal survey")
month_rise_periods <- list(base = 2019:2023, recent = 2024:2025)

month_setup <- function(species) {
  index_species <<- species
  source(here::here("R", "0_setup.R"), local = globalenv())
  suppressPackageStartupMessages(library(sdmTMBexperiments))
  source(here::here("R", "report_helpers.R"), local = globalenv())
  source(here::here("R", "compile_functions.R"), local = globalenv())
  source(here::here("R", "report", "report_lib.R"), local = globalenv())
  ctx <- report_context(cfg, out_dir, dt_crs)
  dir <- file.path(out_dir, "selection-month")
  # Smoke test: SMOKE=1 fits a 3000-haul subset, isotropic, on a coarse mesh into a temporary cache.
  if (nzchar(Sys.getenv("SMOKE"))) {
    dir <- file.path(tempdir(), "smoke-month")
    ctx$final$ANISOTROPY <- FALSE
  }
  dir.create(dir, showWarnings = FALSE)
  ref_month <- reference_month(ctx$dt, cfg)
  # The middle of the reference month, as the index timing (ASSESSMENT_INDEX_TIMING).
  ref_yday <- as.numeric(format(as.Date(sprintf("2023-%02d-15", ref_month)), "%j"))
  list(cfg = cfg, ctx = ctx, dir = dir, ref_month = ref_month, ref_yday = ref_yday)
}

# Month columns of the variants: the coastal survey's month (or day of year) and the other
# series' month, each set to the reference for the hauls of the other group.
add_month_columns <- function(x, ref_month, ref_yday) {
  coast <- as.character(x$fsurvey) == "CoastalS"
  lev_c <- sort(unique(c(ref_month, x$month[coast])))
  lev_o <- sort(unique(c(ref_month, x$month[!coast])))
  x$fmonth_coast <- factor(ifelse(coast, x$month, ref_month), levels = lev_c)
  x$fmonth_other <- factor(ifelse(coast, ref_month, x$month), levels = lev_o)
  x$yday_coast <- ifelse(coast, x$yday, ref_yday)
  x
}

month_variant_spec <- function(m, product, variant) {
  s <- m$ctx$products[[c(total = "Total biomass (IID)", fishable = "Fishable biomass (IID)")[[product]]]]
  if (is.null(s)) stop("Unknown product ", product)
  fit0 <- readRDS(report_fit_file(m$ctx, s$file))
  if (isTRUE(attr(fit0, "year_factor_failed"))) s <- report_no_year_spec(s, m$ctx)
  s$data <- add_month_columns(fit0$data, m$ref_month, m$ref_yday)
  terms <- attr(stats::terms(s$formula), "term.labels")
  if (!"fmonth" %in% terms) stop("The final formula has no fmonth term.")
  base <- setdiff(terms, "fmonth")
  new <- switch(variant,
    "final" = terms,
    "no-month" = base,
    "month-coastal" = c(base, "fmonth_coast", "fmonth_other"),
    "yday-coastal" = c(base, "s(yday_coast, k = 5)", "fmonth_other"),
    stop("Unknown variant ", variant))
  int <- if (attr(stats::terms(s$formula), "intercept") == 0) "0" else NULL
  s$formula <- stats::as.formula(paste("value ~", paste(c(int, new), collapse = " + ")))
  s$mesh <- sdmTMB::make_mesh(s$data, xy_cols = c("X", "Y"), mesh = fit0$spde$mesh)
  s$fit0 <- fit0
  if (nzchar(Sys.getenv("SMOKE"))) {
    set.seed(1)
    s$data <- s$data[sort(sample(nrow(s$data), 3000)), ]
    s$data$fyear <- droplevels(s$data$fyear)
    s$data <- add_month_columns(s$data, m$ref_month, m$ref_yday)
    s$mesh <- sdmTMB::make_mesh(s$data, xy_cols = c("X", "Y"), cutoff = 150)
    s$fit0 <- NULL
  }
  s
}

month_cache <- function(m, product, variant, what) {
  file.path(m$dir, paste0(product, "-", variant, "-", what, ".rds"))
}

# The selection's folds, matched to the product's hauls by haul_id.
month_folds <- function(m, data) {
  cand <- file.path(out_dir, c("selection", "selection-cv100km"), "cv-folds.rds")
  block <- as.numeric(m$cfg$CV_BLOCK_KM %||% 100)  # the selection design (decision 2026-12-08)
  for (f in cand[file.exists(cand)]) {
    fo <- readRDS(f)
    if (identical(as.numeric(attr(fo, "block_km")), block) && all(data$haul_id %in% attr(fo, "haul_id"))) {
      out <- fo[match(data$haul_id, attr(fo, "haul_id"))]
      attr(out, "block_km") <- block
      attr(out, "source") <- f
      return(out)
    }
  }
  stop("No saved ", block, " km folds covering the model data in selection/ or selection-cv100km/.")
}

run_month_variant <- function(species, product, variant, phase, n_workers = 10L) {
  m <- month_setup(species)
  s <- month_variant_spec(m, product, variant)
  message(product, " / ", variant, ": ", deparse1(s$formula), " (", phase, ") ", Sys.time())
  if (phase == "fit") {
    f <- month_cache(m, product, variant, "fit")
    if (file.exists(f)) return(invisible(readRDS(f)))
    fit <- if (variant == "final" && !is.null(s$fit0)) s$fit0 else fit_report_product(s, m$ctx, mesh = s$mesh)
    grid <- report_grid(m$ctx, m$cfg, dt_crs)
    # The grid already carries the reference month and survey; the new columns get the
    # reference levels too.
    g <- grid_for_fit(grid, fit)
    if ("fmonth_coast" %in% names(fit$data)) {
      g$fmonth_coast <- factor(m$ref_month, levels = levels(fit$data$fmonth_coast))
      g$fmonth_other <- factor(m$ref_month, levels = levels(fit$data$fmonth_other))
      g$yday_coast <- m$ref_yday
    }
    for (v in intersect(names(g), names(fit$data))) {
      if (is.factor(fit$data[[v]]) && v != "fyear") g[[v]] <- factor(as.character(g[[v]]), levels = levels(fit$data[[v]]))
    }
    out <- list(product = product, variant = variant, formula = deparse1(s$formula),
                aic = stats::AIC(fit), sanity = report_passes(fit),
                converged = fit$model$convergence == 0, pdHess = isTRUE(fit$pos_def_hessian),
                index = predict_index(fit, g, area = grid_cell_area_nmi2, bias_correct = FALSE),
                fixed = suppressMessages(rbind(
                  cbind(model = 1, sdmTMB::tidy(fit, "fixed", model = 1)),
                  cbind(model = 2, sdmTMB::tidy(fit, "fixed", model = 2)))),
                fit_minutes = attr(fit, "fit_minutes") %||% NA_real_)
    saveRDS(out, f)
    message("AIC ", round(out$aic, 1), ", sanity ", out$sanity, ", ", round(out$fit_minutes), " min")
    return(invisible(out))
  }
  f <- month_cache(m, product, variant, "cv")
  if (file.exists(f)) return(invisible(readRDS(f)))
  folds <- month_folds(m, s$data)
  k <- max(folds)
  future::plan(future::multicore, workers = min(n_workers, k))
  t0 <- Sys.time()
  cv <- rlang::inject(sdmTMB::sdmTMB_cv(
    !!s$formula, data = s$data, mesh = s$mesh, fold_ids = folds, k_folds = k,
    family = !!m$ctx$family, offset = !!m$ctx$offset,
    spatial = !!s$spatial, spatiotemporal = !!s$spatiotemporal,
    anisotropy = !!isTRUE(m$ctx$final$ANISOTROPY), time = "year",
    control = sdmTMB::sdmTMBcontrol(newton_loops = 1), parallel = TRUE
  ))
  out <- list(product = product, variant = variant, formula = deparse1(s$formula),
              haul_id = s$data$haul_id, fold = folds, cv_loglik = cv$data$cv_loglik,
              X = s$data$X, Y = s$data$Y, year = s$data$year,
              converged = cv$converged, fold_converged = vapply(cv$models, function(x) x$model$convergence == 0, logical(1)),
              fold_pdHess = cv$pdHess, block_km = attr(folds, "block_km"), folds_from = attr(folds, "source"),
              minutes = as.numeric(difftime(Sys.time(), t0, units = "mins")))
  saveRDS(out, f)
  message("ELPD ", round(sum(out$cv_loglik), 1), "; folds converged ", sum(out$fold_converged), "/", k,
          "; ", round(out$minutes), " min")
  invisible(out)
}

# Table per product: AIC, sanity, paired ΔELPD ± block-level SE against the final model, and the
# rise of the 2024-25 index over 2019-23 (ratio of means - 1).
assemble_month_variants <- function(species) {
  m <- month_setup(species)
  per <- month_rise_periods
  rows <- list()
  for (product in c("total", "fishable")) {
    fits <- lapply(month_variant_names, function(v) {
      f <- month_cache(m, product, v, "fit"); if (file.exists(f)) readRDS(f)
    })
    cvs <- lapply(month_variant_names, function(v) {
      f <- month_cache(m, product, v, "cv"); if (file.exists(f)) readRDS(f)
    })
    names(fits) <- names(cvs) <- month_variant_names
    ref_cv <- cvs[["final"]]
    for (v in month_variant_names) {
      ft <- fits[[v]]; cv <- cvs[[v]]
      rise <- if (!is.null(ft)) with(ft$index, mean(est[year %in% per$recent]) / mean(est[year %in% per$base]) - 1) else NA_real_
      d_elpd <- se <- NA_real_
      if (!is.null(cv) && !is.null(ref_cv)) {
        stopifnot(identical(cv$haul_id, ref_cv$haul_id))
        d <- cv$cv_loglik - ref_cv$cv_loglik
        d_elpd <- sum(d, na.rm = TRUE)
        se <- if (v == "final") 0 else paired_se(d, paste(floor(cv$X / cv$block_km), floor(cv$Y / cv$block_km), cv$year))
      }
      rows[[length(rows) + 1]] <- tibble::tibble(
        product, variant = v, label = month_variant_labels[[v]],
        formula = ft$formula %||% NA_character_,
        delta_aic = if (!is.null(ft) && !is.null(fits$final)) ft$aic - fits$final$aic else NA_real_,
        sanity = ft$sanity %||% NA, elpd = if (!is.null(cv)) sum(cv$cv_loglik, na.rm = TRUE) else NA_real_,
        delta_elpd = d_elpd, se_delta = se,
        folds_converged = if (!is.null(cv)) sum(cv$fold_converged) else NA_integer_,
        rise = rise)
    }
  }
  tab <- dplyr::bind_rows(rows)
  idx <- dplyr::bind_rows(lapply(c("total", "fishable"), function(p) dplyr::bind_rows(lapply(month_variant_names, function(v) {
    f <- month_cache(m, p, v, "fit")
    if (file.exists(f)) dplyr::mutate(readRDS(f)$index, product = p, variant = v)
  }))))
  # Check: the final variant reproduces the report's index (same fit and grid).
  check <- lapply(c(total = "total-iid", fishable = "fishable-iid"), function(file) {
    rep <- read_report_cache(m$ctx, paste0("post-", file))$index
    p <- names(which(c(total = "total-iid", fishable = "fishable-iid") == file))
    fin <- idx[idx$product == p & idx$variant == "final", ]
    if (is.null(rep) || !nrow(fin)) return(NA_real_)
    j <- merge(fin[c("year", "est")], rep[c("year", "est")], by = "year")
    max(abs(j$est.x / j$est.y - 1))
  })
  res <- list(table = tab, index = idx, final_vs_report = unlist(check), periods = per, reference_month = m$ref_month,
              reference_yday = m$ref_yday, assembled = Sys.time())
  saveRDS(res, file.path(m$dir, "month-variants.rds"))
  print(tab, width = Inf)
  invisible(res)
}
