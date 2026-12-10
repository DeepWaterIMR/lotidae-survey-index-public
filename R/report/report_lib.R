# Final survey-index models and their sensitivity analyses for the report documents
# (docs/benchmark/sdmtmb/<species>/<species>-6-report.qmd). Every slow step runs on a server as its own
# process and caches its result in data/output/<species>/report/, which the report reads:
#
#   Rscript R/report/report_compute.R <species> grid
#   Rscript R/report/report_compute.R <species> fit <total-iid|fishable-iid|total-ar1>
#   Rscript R/report/report_compute.R <species> post <total-iid|fishable-iid|total-ar1>
#   Rscript R/report/report_compute.R <species> index-bc <total-iid|fishable-iid|total-ar1>
#   Rscript R/report/report_compute.R <species> retro <total-iid|fishable-iid> [n_workers]
#   Rscript R/report/report_compute.R <species> surveys [n_workers]
#   Rscript R/report/report_compute.R <species> loso [n_workers]
#   Rscript R/report/report_compute.R <species> sens <coastal-sq2|major-series|offset|gear-width-door|fishable-threshold>
#   Rscript R/report/report_compute.R <species> influence [n_workers]
#   R/report/run_report.sh <species>          # all steps, in dependency order
#
# The model specification comes from config.yaml (FINAL_MODEL, selected in the validate
# documents; SMOOTHED_* for the smoothed index). The final indices (index-bc step) are
# bias-corrected; the diagnostics and sensitivity analyses use indices without bias correction.

#' Shared settings of the report: model data, products and model settings
#'
#' @param cfg Species configuration from R/0_setup.R.
#' @param out_dir Species output folder.
#' @param crs Projected CRS of the model coordinates.
#' @return A list with the configuration (`cfg`), the model data (`dt`, `dt_fishable`), the three `products` (formula,
#'   data, fields and file stem of each), the `family`, the `final` specification, the
#'   `extra_time` years and the cache folder `rep_dir`.
report_context <- function(cfg, out_dir, crs) {
  final <- cfg$FINAL_MODEL
  if (is.null(final)) stop("config.yaml has no FINAL_MODEL for ", cfg$SPECIES_NAME, ": run the model selection first.")
  final$MESH_CUTOFF_KM <- as.numeric(final$MESH_CUTOFF_KM)
  # The report's response and offset (report_effort()); the selection used the density.
  effort <- report_effort(cfg, final$FAMILY)
  cfg_eff <- cfg
  cfg_eff$EFFORT <- effort
  dt <- load_model_data(cfg_eff, out_dir, crs)
  offset <- offset_column(cfg_eff)
  # Cruise numbers are reused by different vessels: a cruise is a platform and a cruise number.
  dt$cruise_id <- paste(dt$platformname, dt$cruise)
  years <- sort(unique(dt$year))
  pos_year <- dt |>
    dplyr::group_by(.data$year) |>
    dplyr::summarise(hauls = dplyr::n(), total = sum(.data$value > 0),
                     fishable = sum(.data$value_fishable > 0), .groups = "drop")
  years_no_fishable <- pos_year$year[pos_year$fishable == 0]
  dt_fishable <- dplyr::filter(dt, !.data$year %in% years_no_fishable) |>
    dplyr::mutate(value = .data$value_fishable, fyear = droplevels(.data$fyear),
                  fmonth = droplevels(.data$fmonth))
  term_txt <- paste(final$TERMS, collapse = " + ")
  form_year <- stats::as.formula(paste("value ~ 0 + fyear +", term_txt))
  form_smooth <- stats::as.formula(paste("value ~ 0 +", term_txt))
  as_component <- function(x) if (length(x) == 1L) x[[1]] else as.list(unlist(x))
  products <- list(
    "Total biomass (IID)" = list(file = "total-iid", data = dt, formula = form_year, offset = offset,
                                 spatial = as_component(final$SPATIAL),
                                 spatiotemporal = as_component(final$SPATIOTEMPORAL)),
    "Fishable biomass (IID)" = list(file = "fishable-iid", data = dt_fishable, formula = form_year, offset = offset,
                                    spatial = as_component(final$SPATIAL),
                                    spatiotemporal = as_component(final$SPATIOTEMPORAL)),
    "Total biomass (smoothed)" = list(file = "total-ar1", data = dt, formula = form_smooth, offset = offset,
                                      spatial = as_component(cfg$SMOOTHED_SPATIAL %||% "off"),
                                      spatiotemporal = as_component(cfg$SMOOTHED_SPATIOTEMPORAL %||% "ar1"))
  )
  rep_dir <- file.path(out_dir, "report")
  dir.create(rep_dir, showWarnings = FALSE, recursive = TRUE)
  list(cfg = cfg, dt = dt, dt_fishable = dt_fishable, pos_year = pos_year, years = years,
       years_no_fishable = years_no_fishable, products = products, final = final,
       family = report_family(final$FAMILY), form_year = form_year, form_smooth = form_smooth,
       extra_time = setdiff(seq(min(dt$year), max(dt$year)), years), rep_dir = rep_dir,
       effort = effort, offset = offset)
}

#' sdmTMB family object from the FINAL_MODEL family name
#'
#' @param x Family name as in config.yaml.
#' @return An sdmTMB family.
report_family <- function(x) {
  switch(x,
    delta_lognormal = sdmTMB::delta_lognormal(),
    delta_gamma = sdmTMB::delta_gamma(),
    delta_lognormal_poisson_link = sdmTMB::delta_lognormal(type = "poisson-link"),
    delta_gamma_poisson_link = sdmTMB::delta_gamma(type = "poisson-link"),
    tweedie = sdmTMB::tweedie(),
    stop("Unknown FINAL_MODEL$FAMILY: ", x))
}

#' Fit one product
#'
#' The settings are injected as values, so that `fit$call` can be re-evaluated by the refit
#' helpers of sdmTMBexperiments (leave-one-out, survey comparison) in a fresh session.
#'
#' @param s Product from `report_context()$products`; `s$data` may be replaced (retrospective,
#'   sensitivity refits), `s$family` and `s$offset` override the report family and offset, and
#'   `s$dispformula` adds a dispersion formula (positive component of a delta family).
#' @param ctx Report context.
#' @param mesh Optional mesh; by default a new mesh with the FINAL_MODEL cutoff.
#' @return A fitted sdmTMB model with the fit time (minutes) in `attr(, "fit_minutes")`.
fit_report_product <- function(s, ctx, mesh = NULL) {
  check_temporal_terms(s$formula, s$spatiotemporal)
  m <- mesh %||% sdmTMB::make_mesh(s$data, xy_cols = c("X", "Y"), cutoff = ctx$final$MESH_CUTOFF_KM)
  yrs <- seq(min(s$data$year), max(s$data$year))
  gaps <- setdiff(yrs, unique(s$data$year))
  dyn <- any(unlist(s$spatiotemporal) %in% c("ar1", "rw")) && length(gaps)
  t0 <- Sys.time()
  fit <- rlang::inject(sdmTMB::sdmTMB(
    !!s$formula, data = s$data, mesh = m,
    family = !!(s$family %||% ctx$family), offset = !!(if (isFALSE(s$offset)) NULL else s$offset %||% ctx$offset),
    spatial = !!s$spatial, spatiotemporal = !!s$spatiotemporal,
    anisotropy = !!isTRUE(ctx$final$ANISOTROPY), time = "year",
    extra_time = !!(if (dyn) gaps else NULL),
    control = sdmTMB::sdmTMBcontrol(newton_loops = 1),
    !!!(if (!is.null(s$dispformula)) list(dispformula = s$dispformula))
  ))
  attr(fit, "fit_minutes") <- as.numeric(difftime(Sys.time(), t0, units = "mins"))
  fit
}

#' Guard the report caches against a changed specification or changed data
#'
#' The report steps skip any result whose cache file exists, and the influence step reuses
#' earlier refits, so caches made with another FINAL_MODEL, grid or model data would be
#' silently mixed with new results. The first step writes a stamp of the inputs; every later
#' step stops if the stamp differs.
#'
#' @param ctx Report context.
#' @param cfg Species configuration.
#' @return The stamp (invisibly); stops when the cached stamp differs.
report_check_stamp <- function(ctx, cfg) {
  stamp <- list(final = ctx$final, effort = ctx$effort, grid_km = cfg$GRID_KM, max_depth = cfg$MAX_DEPTH,
                reference = list(cfg$REFERENCE_MONTH, cfg$REFERENCE_SURVEY, cfg[["REFERENCE_GEAR", exact = TRUE]], cfg$REFERENCE_GEAR_MODEL),
                smoothed = list(cfg$SMOOTHED_SPATIAL, cfg$SMOOTHED_SPATIOTEMPORAL),
                fishable_year = cfg$FISHABLE_YEAR_EFFECT, hauls = rlang::hash(ctx$dt$haul_id),
                values = rlang::hash(list(ctx$dt$value, ctx$dt$value_fishable)))
  f <- report_cache(ctx, "spec-stamp")
  if (!file.exists(f)) {
    saveRDS(stamp, f)
  } else if (!identical(readRDS(f), stamp)) {
    stop("The caches in ", ctx$rep_dir, " were made with another specification or other model ",
         "data. Move the folder away (or delete it) and rerun R/report/run_report.sh.")
  }
  invisible(stamp)
}

# Converged with a positive-definite Hessian, so that the index has standard errors.
report_converged <- function(fit) {
  !is.null(fit) && identical(as.integer(fit$model$convergence), 0L) && isTRUE(fit$pos_def_hessian)
}

report_passes <- function(fit) {
  if (is.null(fit)) return(FALSE)
  san <- suppressMessages(sdmTMB::sanity(fit, silent = TRUE))
  isTRUE(san$all_ok) ||
    sanity_collapsed_smooth(san, purrr::map_dfr(seq_len(1 + isTRUE(fit$family$delta)), function(k) {
      suppressMessages(sdmTMB::tidy(fit, "ran_pars", model = k))
    }))
}

report_fit_file <- function(ctx, file) file.path(ctx$rep_dir, paste0("fit-", file, ".rds"))
report_cache <- function(ctx, name) file.path(ctx$rep_dir, paste0(name, ".rds"))
read_report_cache <- function(ctx, name) {
  f <- report_cache(ctx, name)
  if (file.exists(f)) readRDS(f)
}

#' Prediction grid of the report (GRID_KM cells), with the ICES division and region of each cell
#'
#' @param ctx Report context.
#' @param cfg Species configuration.
#' @param crs Projected CRS.
#' @return The grid (all years), cached in the report folder.
report_grid <- function(ctx, cfg, crs) {
  f <- report_cache(ctx, "prediction-grid")
  if (file.exists(f)) {
    grid <- readRDS(f)
    return(add_reference_levels(grid, ctx$dt, cfg))  # current reference levels for an older cache
  }
  region <- sf::read_sf(here::here(cfg$PREDICTION_REGION_FILE)) |> sf::st_transform(crs)
  grid <- build_model_grid(region, ctx$dt, cfg)
  cells <- unique(grid[c("X", "Y")])
  cells$division <- ices_division(cells, cfg, crs)
  cells$region <- assessment_region(cells, cfg, crs)
  grid <- dplyr::left_join(grid, cells, by = c("X", "Y"))
  saveRDS(grid, f)
  grid
}

#' Areas of the regional split (REGIONS_FILE), in model coordinates
#'
#' @param cfg Species configuration.
#' @param crs Projected CRS.
#' @return An sf object with a factor column `region` on the levels of `cfg$REGIONS`.
read_assessment_regions <- function(cfg, crs) {
  old <- sf::sf_use_s2(FALSE)
  on.exit(sf::sf_use_s2(old))
  sf::read_sf(here::here(cfg$REGIONS_FILE)) |>
    dplyr::filter(.data$region %in% cfg$REGIONS) |>
    sf::st_make_valid() |>
    sf::st_transform(crs) |>
    dplyr::mutate(region = factor(.data$region, levels = cfg$REGIONS))
}

#' Region of points in model coordinates (km); points outside the polygons go to the nearest
#'
#' @param xy Data frame with X and Y (km) in `crs`.
#' @param cfg Species configuration.
#' @param crs Projected CRS.
#' @return Factor of regions on the levels of `cfg$REGIONS`.
assessment_region <- function(xy, cfg, crs) {
  regions <- read_assessment_regions(cfg, crs)
  pts <- sf::st_as_sf(data.frame(x = xy$X * 1000, y = xy$Y * 1000), coords = c("x", "y"), crs = crs)
  regions$region[sf::st_nearest_feature(pts, regions)]
}

#' ICES division of points in model coordinates (km)
#'
#' Uses the ICES polygons the survey selection uses (ICES_AREAS_FILE), so that the divisions
#' agree with the area codes of the hauls. Points on a boundary gap go to the nearest polygon.
#'
#' @param xy Data frame with X and Y (km) in `crs`.
#' @param cfg Species configuration.
#' @param crs Projected CRS.
#' @return Character vector of divisions such as "1.b" and "2.a".
ices_division <- function(xy, cfg, crs) {
  old <- sf::sf_use_s2(FALSE)
  on.exit(sf::sf_use_s2(old))
  areas <- read_ices_area_polygons(cfg) |>
    dplyr::filter(.data$SubArea %in% c("1", "2")) |>
    dplyr::mutate(division = paste(.data$SubArea, .data$Division, sep = ".")) |>
    dplyr::group_by(.data$division) |>
    dplyr::summarise(.groups = "drop") |>
    sf::st_transform(crs)
  pts <- sf::st_as_sf(data.frame(x = xy$X * 1000, y = xy$Y * 1000), coords = c("x", "y"), crs = crs)
  areas$division[sf::st_nearest_feature(pts, areas)]
}

read_ices_area_polygons <- function(cfg) {
  f <- cfg$ICES_AREAS_FILE
  if (is.null(f)) return(sf::st_as_sf(BioticExplorerServer::icesAreas))
  sf::read_sf(here::here(f))
}

# --- Products -------------------------------------------------------------------------------

#' Product specification without the year factor
#'
#' Without the year factor only the spatiotemporal fields carry the change between years, so the
#' model takes the field structure selected for models without a year factor (the smoothed
#' index). The IID structure of the total model can leave a component with no temporal term at
#' all (ling, 2026-11-26: IID in the positive component only gave a flat fishable index).
#'
#' @param s Product specification (element of `ctx$products`).
#' @param ctx Report context.
#' @return The specification with the formula and the fields of the smoothed index.
report_no_year_spec <- function(s, ctx) {
  sm <- ctx$products[["Total biomass (smoothed)"]]
  s$formula <- ctx$form_smooth
  s$spatial <- sm$spatial
  s$spatiotemporal <- sm$spatiotemporal
  s
}

#' Fit one product and cache the model
#'
#' The fishable data are sparse in some years. With `FISHABLE_YEAR_EFFECT: false` in
#' config.yaml the fishable model is fitted without the year factor; otherwise the model with
#' the year factor is kept if it converged with a positive-definite Hessian, even when other
#' sanity checks fail (decision 2026-12-09: without the year factor the fishable index follows
#' the smoothed index and is not comparable with the total biomass index), and refitted
#' without it only if it did not. Without the year factor it takes the field structure of the
#' smoothed index, and the fit is flagged with `attr(, "year_factor_failed")`.
#'
#' @param ctx Report context.
#' @param label Product name.
#' @return The fit (invisibly).
run_report_fit <- function(ctx, label) {
  s <- ctx$products[[label]]
  no_year <- label == "Fishable biomass (IID)" && !isTRUE(ctx$cfg$FISHABLE_YEAR_EFFECT %||% TRUE)
  fit <- if (no_year) NULL else try(fit_report_product(s, ctx))
  if (inherits(fit, "try-error")) fit <- NULL
  if (label == "Fishable biomass (IID)" && !report_converged(fit)) {
    message("Refitting ", label, " without the year factor")
    s <- report_no_year_spec(s, ctx)
    fit2 <- try(fit_report_product(s, ctx))
    if (!inherits(fit2, "try-error")) {
      attr(fit2, "year_factor_failed") <- TRUE
      fit <- fit2
    }
  }
  if (is.null(fit)) stop(label, " failed to fit.")
  saveRDS(fit, report_fit_file(ctx, s$file))
  invisible(fit)
}

#' Everything the report shows about one fitted product
#'
#' @param ctx Report context.
#' @param label Product name.
#' @param grid Report grid.
#' @param nsim Number of simulations from the fitted model.
#' @return A list (cached as post-<file>.rds) with the sanity checks, the index, the fixed and
#'   random parameters, the residuals, simulation summaries, the grid predictions, the
#'   conditional effects and, for the total biomass (IID), the regional index.
run_report_post <- function(ctx, label, grid, nsim = 100) {
  s <- ctx$products[[label]]
  fit <- readRDS(report_fit_file(ctx, s$file))
  san <- suppressMessages(sdmTMB::sanity(fit, silent = TRUE))
  g <- grid_for_fit(grid, fit)
  if ("fmonth" %in% names(g)) g$fmonth <- factor(g$fmonth, levels = levels(fit$data$fmonth))
  t0 <- Sys.time()
  index <- predict_index(fit, g, area = grid_cell_area_nmi2, bias_correct = FALSE)
  index_minutes <- as.numeric(difftime(Sys.time(), t0, units = "mins"))
  delta <- isTRUE(fit$family$delta)
  comps <- if (delta) 1:2 else 1
  tidy_comp <- function(effects) {
    dplyr::bind_rows(lapply(comps, function(k) {
      x <- try(sdmTMB::tidy(fit, effects = effects, conf.int = TRUE, model = k), silent = TRUE)
      if (inherits(x, "try-error")) return(NULL)
      dplyr::mutate(tibble::as_tibble(x), component = k)
    }))
  }
  resid <- lapply(comps, function(k) {
    r <- try(stats::residuals(fit, type = "mle-mvn", model = k), silent = TRUE)
    if (inherits(r, "try-error")) NULL else r
  })
  set.seed(1)
  sims <- try(stats::simulate(fit, nsim = nsim, type = "mle-mvn"), silent = TRUE)
  sim_sum <- if (!inherits(sims, "try-error")) simulation_summary(fit$data, sims)
  pred <- suppressMessages(stats::predict(fit, newdata = g, offset = rep(0, nrow(g))))
  keep <- intersect(c("X", "Y", "year", "depth", "division", "est", "est1", "est2", "omega_s",
                      "omega_s1", "omega_s2", "epsilon_st", "epsilon_st1", "epsilon_st2"), names(pred))
  pred <- pred[keep]
  if (delta) pred$est <- delta_log_density(pred, fit)
  effects <- report_effects(ctx, fit, g)
  region <- if (label == "Total biomass (IID)") {
    index_by_region(fit, newdata = g, region_col = "division", area = grid_cell_area_nmi2)
  }
  out <- list(
    label = label, file = s$file, hauls = nrow(fit$data), positive = sum(fit$data$value > 0),
    formula = deparse1(fit$formula[[1]]),
    converged = fit$model$convergence == 0, max_gradient = max(abs(fit$gradients)),
    pdHess = isTRUE(fit$pos_def_hessian), sanity = san, all_ok = isTRUE(san$all_ok),
    nll = fit$model$objective, aic = stats::AIC(fit), vertices = fit$spde$mesh$n,
    fit_minutes = attr(fit, "fit_minutes"), index_minutes = index_minutes,
    year_factor_failed = isTRUE(attr(fit, "year_factor_failed")),
    index = index, fixed = tidy_comp("fixed"), ran_pars = tidy_comp("ran_pars"),
    resid = resid, sims = sim_sum, pred = pred,
    effects = if (!inherits(effects, "try-error")) effects, region = region
  )
  saveRDS(out, report_cache(ctx, paste0("post-", s$file)))
  invisible(out)
}

# Conditional effects of one fit at the references of the index (last year, reference month,
# gear, cruise series and tow distance of the grid); the try-error if they fail.
report_effects <- function(ctx, fit, g) {
  ref <- list(year = max(fit$data$year), month = unique(g$month)[1],
              geartype = reference_gear(ctx$dt, ctx$cfg), gear_model = ctx$cfg$REFERENCE_GEAR_MODEL,
              survey = if ("fsurvey" %in% names(g)) as.character(unique(g$fsurvey))[1],
              distance = if ("distance" %in% names(g)) unique(g$distance)[1])
  effects <- try(conditional_effects(fit, ref = ref), silent = TRUE)
  if (inherits(effects, "try-error")) message("conditional_effects() failed: ", conditionMessage(attr(effects, "condition")))
  effects
}

#' Recompute the conditional effects in an existing post-<file> cache (after a change to
#' conditional_effects(); the other post results stay as they are).
run_report_effects <- function(ctx, label, grid) {
  s <- ctx$products[[label]]
  f <- report_cache(ctx, paste0("post-", s$file))
  out <- readRDS(f)
  fit <- readRDS(report_fit_file(ctx, s$file))
  g <- grid_for_fit(grid, fit)
  if ("fmonth" %in% names(g)) g$fmonth <- factor(g$fmonth, levels = levels(fit$data$fmonth))
  effects <- report_effects(ctx, fit, g)
  out["effects"] <- list(if (!inherits(effects, "try-error")) effects)
  saveRDS(out, f)
  invisible(out)
}

#' Bias-corrected index of one product
#'
#' The final indices are computed with the bias correction of the retransformation of the random
#' effects (`bias_correct = TRUE` in `sdmTMB::get_index()`; Thorson and Kristensen 2016). The
#' other results of the report use the uncorrected index of `run_report_post()`.
#'
#' @param ctx Report context.
#' @param label Product name.
#' @param grid Report grid.
#' @return The index (cached as index-bc-<file>.rds) with the fitting time in minutes.
run_report_index_bc <- function(ctx, label, grid) {
  s <- ctx$products[[label]]
  fit <- readRDS(report_fit_file(ctx, s$file))
  g <- grid_for_fit(grid, fit)
  if ("fmonth" %in% names(g)) g$fmonth <- factor(g$fmonth, levels = levels(fit$data$fmonth))
  t0 <- Sys.time()
  index <- predict_index(fit, g, area = grid_cell_area_nmi2, bias_correct = TRUE)
  attr(index, "minutes") <- as.numeric(difftime(Sys.time(), t0, units = "mins"))
  saveRDS(index, report_cache(ctx, paste0("index-bc-", s$file)))
  invisible(index)
}

#' Observed and simulated catches, summarised for the predicted-distribution figures
#'
#' @param d Model data (`fit$data`).
#' @param sims Matrix of simulated responses (hauls x simulations).
#' @return A list: `year` (observed and simulated share of zero catches and mean density per
#'   year, with 95 % intervals over simulations), `overall` (the same over all years) and
#'   `haul` (observed and mean simulated density per haul).
simulation_summary <- function(d, sims) {
  q <- function(x) stats::quantile(x, c(0.025, 0.975), na.rm = TRUE, names = FALSE)
  by_year <- lapply(split(seq_len(nrow(d)), d$year), function(i) {
    zero <- colMeans(sims[i, , drop = FALSE] == 0)
    mn <- colMeans(sims[i, , drop = FALSE])
    tibble::tibble(year = d$year[i[1]], obs_zero = mean(d$value[i] == 0),
                   sim_zero = mean(zero), sim_zero_lwr = q(zero)[1], sim_zero_upr = q(zero)[2],
                   obs_mean = mean(d$value[i]), sim_mean = mean(mn), sim_mean_lwr = q(mn)[1],
                   sim_mean_upr = q(mn)[2])
  })
  zero <- colMeans(sims == 0)
  mn <- colMeans(sims)
  list(year = dplyr::bind_rows(by_year),
       overall = tibble::tibble(obs_zero = mean(d$value == 0), sim_zero = mean(zero),
                                sim_zero_lwr = q(zero)[1], sim_zero_upr = q(zero)[2],
                                obs_mean = mean(d$value), sim_mean = mean(mn),
                                sim_mean_lwr = q(mn)[1], sim_mean_upr = q(mn)[2]),
       haul = tibble::tibble(year = d$year, depth = d$depth, obs = d$value,
                             sim = rowMeans(sims), sim_zero = rowMeans(sims == 0)))
}

# --- Sensitivity analyses -------------------------------------------------------------------

#' Drop hauls in factor levels without any positive catch
#'
#' A subset of the data (a retrospective peel, a leave-out refit) can leave a level of a
#' factor covariate with hauls but no positive catch. Its coefficient in the positive
#' component then has no data, and in the encounter component it tends to minus infinity,
#' so the Hessian is not positive definite. Such hauls carry no information on either
#' coefficient beyond "always empty", so they are removed and the level dropped.
#'
#' @param data Model data with the response in `value`.
#' @param cols Factor columns to check.
#' @return `data` without those hauls; the number of removed hauls in `attr(, "n_dropped")`.
drop_empty_levels <- function(data, cols = "fmonth") {
  n0 <- nrow(data)
  for (v in intersect(cols, names(data))) {
    has_pos <- tapply(data$value > 0, data[[v]], any)
    data <- data[as.character(data[[v]]) %in% names(has_pos)[has_pos %in% TRUE], , drop = FALSE]
  }
  data <- droplevels(data)
  attr(data, "n_dropped") <- n0 - nrow(data)
  data
}

#' Retrospective analysis with the year factor re-levelled in each peel
#'
#' `sdmTMBexperiments::sdmTMB_retro()` keeps the removed years as empty levels of a year
#' factor, which leaves their coefficients without data; this version drops them, and the hauls
#' of month levels left without a positive catch (`drop_empty_levels()`). Each peel
#' keeps the mesh of the full model, so the peels differ only in the data.
#'
#' @param ctx Report context.
#' @param label Product name.
#' @param grid Report grid.
#' @param nyears Number of peels including the full model (peel 0).
#' @param n_workers Parallel peels.
#' @return An object of class `sdmTMB_retro` (one element per peel with its `index`), with
#'   the sanity result and fit time of each peel in `attr(, "peels")`.
run_report_retro <- function(ctx, label, grid, nyears = 6, n_workers = 6) {
  s <- ctx$products[[label]]
  fit <- readRDS(report_fit_file(ctx, s$file))
  if (isTRUE(attr(fit, "year_factor_failed"))) s <- report_no_year_spec(s, ctx)
  years <- rev(sort(unique(fit$data$year)))[seq_len(nyears)]
  future::plan(future::multicore, workers = n_workers)
  on.exit(future::plan(future::sequential), add = TRUE)
  res <- future.apply::future_lapply(years, function(k) {
    sk <- s
    sk$data <- drop_empty_levels(fit$data[fit$data$year <= k, , drop = FALSE])
    mesh <- sdmTMB::make_mesh(sk$data, xy_cols = c("X", "Y"), mesh = fit$spde$mesh)
    m <- try(fit_report_product(sk, ctx, mesh = mesh), silent = TRUE)
    if (inherits(m, "try-error")) {
      return(list(index = data.frame(year = sort(unique(sk$data$year)), est = NA_real_,
                                     lwr = NA_real_, upr = NA_real_, se = NA_real_, type = "crashed"),
                  ok = FALSE, minutes = NA_real_, n_dropped = attr(sk$data, "n_dropped")))
    }
    g <- grid_for_fit(grid, m)
    if ("fmonth" %in% names(g)) g$fmonth <- factor(g$fmonth, levels = levels(m$data$fmonth))
    idx <- predict_index(m, g, area = grid_cell_area_nmi2, bias_correct = FALSE)
    idx$type <- "ok"
    list(index = idx, ok = report_passes(m), minutes = attr(m, "fit_minutes"),
         n_dropped = attr(sk$data, "n_dropped"))
  }, future.seed = TRUE)
  out <- lapply(res, function(r) list(index = r$index))
  names(out) <- paste0("peel ", seq_along(years) - 1, ": ", years)
  class(out) <- "sdmTMB_retro"
  attr(out, "peels") <- tibble::tibble(peel = names(out), year = years,
                                       all_ok = vapply(res, `[[`, logical(1), "ok"),
                                       minutes = vapply(res, `[[`, numeric(1), "minutes"),
                                       n_dropped = vapply(res, function(r) as.integer(r$n_dropped %||% 0L), integer(1)))
  saveRDS(out, report_cache(ctx, paste0("retro-", s$file)))
  invisible(out)
}

#' Indices fitted to single survey series, compared with the compiled total biomass index
#'
#' Each survey model has the specification of the compiled total biomass (IID) model: a year
#' factor, a depth smooth, the spatial field and the IID spatiotemporal field of FINAL_MODEL,
#' and the compiled family. The month term is left out, because each series samples one season.
#' The survey indices are therefore comparable with the compiled index year by year and could
#' serve as alternative indices. Years in which a series caught no fish are left out of its
#' model (a year factor cannot be estimated from zeros only). A survey model that fails to fit
#' or does not pass the sanity checks is simplified in steps (`survey_model_ladder()`) until one
#' passes; the step used is recorded.
#'
#' @param ctx Report context.
#' @param grid Report grid.
#' @param surveys Cruise series to compare.
#' @param n_workers Parallel survey fits.
#' @return An `sdmTMB_survey_comparison` object with the attributes `steps` (ladder step of each
#'   survey), `families`, `years_dropped` and `attempts` (every attempt and its outcome).
run_report_surveys <- function(ctx, grid, surveys = c("CoastalS", "WinterS", "EcoS"), n_workers = 3) {
  fit <- readRDS(report_fit_file(ctx, "total-iid"))
  index <- readRDS(report_cache(ctx, "post-total-iid"))$index
  g <- grid_for_fit(grid, fit)
  if ("fmonth" %in% names(g)) g$fmonth <- factor(g$fmonth, levels = levels(fit$data$fmonth))
  ladder <- survey_model_ladder(ctx)
  one_survey <- function(sv) {
    d <- fit$data[fit$data$cruiseseries == sv, ]
    pos_years <- sort(unique(d$year[d$value > 0]))
    dropped <- setdiff(sort(unique(d$year)), pos_years)
    attempts <- list()
    best <- NULL
    for (step in names(ladder)) {
      st <- ladder[[step]]
      spec <- sdmTMBexperiments::survey_spec(
        sv, formula = st$formula, family = st$family, spatial = st$spatial,
        spatiotemporal = st$spatiotemporal,
        filter = function(x) droplevels(x[x$year %in% pos_years, , drop = FALSE]))
      comp <- try(sdmTMBexperiments::compare_surveys(
        data = fit$data, compiled_index = index, compiled_model = fit,
        surveys = stats::setNames(list(spec), sv), newdata = g, object_crs = sf::st_crs(dt_crs),
        mesh_cutoff = ctx$final$MESH_CUTOFF_KM, area = grid_cell_area_nmi2, bias_correct = FALSE,
        n_workers = 1, reference_label = "Compiled", verbose = FALSE,
        # compare_surveys() takes the log itself, so it gets the swept area, not its log.
        offset_col = if (!is.null(ctx$offset)) "swept_area"), silent = TRUE)
      fitted <- !inherits(comp, "try-error") && !all(is.na(comp$sanity[[sv]]))
      ok <- fitted && isTRUE(comp$sanity[[sv]][rownames(comp$sanity) == "all_ok"])
      attempts[[step]] <- tibble::tibble(survey = sv, step = step, fitted = fitted, all_ok = ok,
                                         error = if (inherits(comp, "try-error")) conditionMessage(attr(comp, "condition")) else NA_character_)
      if (fitted && is.null(best)) best <- list(comp = comp, step = step)
      if (ok) {
        best <- list(comp = comp, step = step)
        break
      }
    }
    if (is.null(best)) best <- list(comp = comp, step = NA_character_)
    list(comp = best$comp, step = best$step, family = if (is.na(best$step)) NA_character_ else ladder[[best$step]]$family_name,
         dropped = dropped, attempts = dplyr::bind_rows(attempts))
  }
  future::plan(future::multicore, workers = n_workers)
  on.exit(future::plan(future::sequential), add = TRUE)
  res <- future.apply::future_lapply(surveys, one_survey, future.seed = TRUE)
  names(res) <- surveys
  comp <- merge_survey_comparisons(lapply(res, `[[`, "comp"), surveys)
  attr(comp, "steps") <- vapply(res, `[[`, character(1), "step")
  attr(comp, "families") <- vapply(res, `[[`, character(1), "family")
  attr(comp, "years_dropped") <- lapply(res, `[[`, "dropped")
  attr(comp, "attempts") <- dplyr::bind_rows(lapply(res, `[[`, "attempts"))
  attr(comp, "ladder") <- vapply(ladder, `[[`, character(1), "description")
  saveRDS(comp, report_cache(ctx, "surveys"))
  invisible(comp)
}

#' Simplification steps of the single-survey models
#'
#' @param ctx Report context.
#' @return A named list of steps, each with formula, family, fields and a description.
survey_model_ladder <- function(ctx) {
  form <- value ~ 0 + fyear + s(depth)
  as_component <- function(x) if (length(x) == 1L) x[[1]] else as.list(unlist(x))
  list(
    compiled = list(formula = form, family = ctx$family, family_name = ctx$final$FAMILY,
                    spatial = as_component(ctx$final$SPATIAL),
                    spatiotemporal = as_component(ctx$final$SPATIOTEMPORAL),
                    description = "the specification of the compiled model"),
    spatial_only = list(formula = form, family = ctx$family, family_name = ctx$final$FAMILY,
                        spatial = "on", spatiotemporal = "off",
                        description = "without the spatiotemporal field"),
    tweedie = list(formula = form, family = sdmTMB::tweedie(), family_name = "tweedie",
                   spatial = "on", spatiotemporal = "off",
                   description = "with the Tweedie family and without the spatiotemporal field")
  )
}

#' Combine single-survey comparisons into one `sdmTMB_survey_comparison` object
#'
#' @param comps Named list of `compare_surveys()` results, one survey each.
#' @param surveys Survey labels, in order.
#' @return An `sdmTMB_survey_comparison` object.
merge_survey_comparisons <- function(comps, surveys) {
  ok <- stats::setNames(!vapply(comps, inherits, logical(1), "try-error"), surveys)
  first <- comps[[which(ok)[1]]]
  ref <- attr(first, "reference_label")
  sanity <- do.call(cbind, lapply(surveys, function(sv) {
    x <- if (ok[[sv]]) comps[[sv]]$sanity[, sv, drop = FALSE]
    if (is.null(x)) x <- stats::setNames(data.frame(rep(NA, nrow(first$sanity)), row.names = rownames(first$sanity)), sv)
    x
  }))
  out <- list(
    sanity = sanity,
    settings = dplyr::bind_rows(lapply(comps[ok], `[[`, "settings")),
    index = dplyr::bind_rows(
      dplyr::filter(first$index, .data$model == ref, .data$domain == "full"),
      dplyr::bind_rows(lapply(comps[ok], function(x) dplyr::filter(x$index, !(.data$model == ref & .data$domain == "full"))))),
    grid = stats::setNames(lapply(surveys[ok], function(sv) comps[[sv]]$grid[[sv]]), surveys[ok])
  )
  class(out) <- "sdmTMB_survey_comparison"
  attr(out, "crs") <- attr(first, "crs")
  attr(out, "coord_multiplier") <- attr(first, "coord_multiplier")
  attr(out, "reference_label") <- ref
  attr(out, "surveys") <- surveys
  out
}

#' Leave-one-survey-out refits of the total biomass (IID) model
#'
#' @param ctx Report context.
#' @param grid Report grid.
#' @param n_workers Parallel refits.
#' @return An `sdmTMB_leave_out` object over the cruise series.
#' Rescale leave-out indices predicted for another series to the level of the full index
#'
#' A refit without the reference series is predicted for another series (`ref_moved`), so its
#' level is not comparable. Its index and ratio are multiplied by one factor so that the
#' geometric mean ratio is 1: the plots and the shape difference then show its shape only.
#'
#' @param index_out Leave-out index rows with `id`, `est`, `lwr`, `upr`, `ratio` and `ref_moved`.
#' @return `index_out` with the moved refits rescaled.
rescale_moved_reference <- function(index_out) {
  if (!"ref_moved" %in% names(index_out)) return(index_out)
  index_out |>
    dplyr::mutate(
      k = if (any(.data$ref_moved %in% TRUE)) {
        exp(-mean(log(.data$ratio[!is.na(.data$ratio) & .data$ratio > 0])))
      } else 1,
      dplyr::across(dplyr::any_of(c("est", "lwr", "upr", "se_natural", "ratio")), ~ .x * k),
      dplyr::across(dplyr::any_of("log_est"), ~ .x + log(k)),
      .by = "id") |>
    dplyr::select(-"k")
}

#' Leave-out refits with unused factor levels dropped
#'
#' Replaces `sdmTMBexperiments::sdmTMB_leave_out()` for the report. The package refit keeps
#' factor levels that vanish with the removed rows, so a year-factor model whose removed rows
#' carry the only records of a level becomes unidentifiable and the whole run stops. Here each
#' refit drops unused levels, reuses the mesh of the full model, and a failed refit is recorded
#' instead of stopping the others. The full-data index is the cached index of the product. The
#' result has the structure and class of `sdmTMB_leave_out()`.
#'
#' @param ctx Report context.
#' @param label Product label in `ctx$products`.
#' @param grid Report grid.
#' @param id_col Column identifying the units left out.
#' @param ids Units to leave out (all by default).
#' @param n_workers Parallel refits.
#' @return An `sdmTMB_leave_out` object.
report_leave_out <- function(ctx, label, grid, id_col, ids = NULL, n_workers = 7) {
  s <- ctx$products[[label]]
  fit <- readRDS(report_fit_file(ctx, s$file))
  if (isTRUE(attr(fit, "year_factor_failed"))) s <- report_no_year_spec(s, ctx)
  dat <- fit$data
  full <- readRDS(report_cache(ctx, paste0("post-", s$file)))$index
  ids <- unique(as.character(ids %||% dat[[id_col]]))
  data_years <- unique(dat$year)
  future::plan(future::multicore, workers = n_workers)
  on.exit(future::plan(future::sequential), add = TRUE)
  res <- future.apply::future_lapply(ids, function(k) {
    keep <- as.character(dat[[id_col]]) != k
    sk <- s
    sk$data <- drop_empty_levels(dat[keep, , drop = FALSE])
    removed_years <- setdiff(data_years, sk$data$year)
    out <- try({
      mesh <- sdmTMB::make_mesh(sk$data, xy_cols = c("X", "Y"), mesh = fit$spde$mesh)
      m <- fit_report_product(sk, ctx, mesh = mesh)
      g <- grid_for_fit(grid, m)
      ref_moved <- FALSE
      for (v in intersect(names(g), names(m$data))) {
        if (is.factor(m$data[[v]]) && v != "fyear") {
          g[[v]] <- factor(as.character(g[[v]]), levels = levels(m$data[[v]]))
          # Leaving out the reference series (REFERENCE_SURVEY) removes the level the grid is
          # predicted for: predict for the most common remaining series. The index is then on
          # that series' scale, so only its shape is comparable with the full index.
          if (anyNA(g[[v]])) {
            g[[v]][] <- names(which.max(table(m$data[[v]])))
            ref_moved <- TRUE
          }
        }
      }
      idx <- predict_index(m, g, area = grid_cell_area_nmi2, bias_correct = FALSE)
      list(idx = idx, ok = report_passes(m), ref_moved = ref_moved)
    }, silent = TRUE)
    if (inherits(out, "try-error")) {
      message("Leave-out refit without ", k, " failed: ", conditionMessage(attr(out, "condition")))
      return(list(id = k, index = NULL, all_ok = NA, ref_moved = NA))
    }
    idx <- as.data.frame(out$idx)
    idx$removed <- idx$year %in% removed_years
    idx$ref_moved <- out$ref_moved
    list(id = k, index = dplyr::mutate(idx, id = k, .before = 1), all_ok = out$ok)
  }, future.seed = TRUE)
  index_out <- dplyr::bind_rows(lapply(res, `[[`, "index"))
  if (nrow(index_out) > 0) {
    index_out <- index_out |>
      dplyr::left_join(dplyr::select(full, "year", est_full = "est"), by = "year") |>
      dplyr::mutate(ratio = .data$est / .data$est_full) |>
      dplyr::select(-"est_full") |>
      rescale_moved_reference()
  }
  rows_by_year <- table(dat$year)
  id_info <- tibble::tibble(id = as.character(dat[[id_col]]), year = dat$year) |>
    dplyr::filter(.data$id %in% ids) |>
    dplyr::summarise(n_removed = dplyr::n(), id_years = list(sort(unique(.data$year))), .by = "id")
  id_info$haul_share <- id_info$n_removed /
    vapply(id_info$id_years, function(y) sum(rows_by_year[as.character(y)]), numeric(1))
  influence <- dplyr::left_join(
    id_info,
    tibble::tibble(id = vapply(res, `[[`, character(1), "id"),
                   all_ok = vapply(res, function(r) as.logical(r$all_ok), logical(1))),
    by = "id")
  stats_by_id <- if (nrow(index_out) > 0) {
    index_out |>
      dplyr::left_join(dplyr::select(id_info, "id", "id_years"), by = "id") |>
      dplyr::summarise(
        influence = {
          r <- .data$ratio[.data$year %in% .data$id_years[[1]] & !is.na(.data$ratio)]
          if (length(r) == 0) NA_real_ else 1 - exp(mean(log(r)))
        },
        max_abs_change = if (all(is.na(.data$ratio))) NA_real_ else max(abs(.data$ratio - 1), na.rm = TRUE),
        year_max_change = if (all(is.na(.data$ratio))) NA else .data$year[which.max(abs(.data$ratio - 1))],
        .by = "id")
  } else {
    tibble::tibble(id = character(), influence = numeric(), max_abs_change = numeric(),
                   year_max_change = integer())
  }
  influence <- dplyr::left_join(influence, stats_by_id, by = "id")
  # Without the reference series the refit index has another scale: its level is not comparable.
  moved <- influence$id %in% if (nrow(index_out) > 0) unique(index_out$id[index_out$ref_moved %in% TRUE]) else character()
  influence$influence[moved] <- NA_real_
  influence$max_abs_change[moved] <- NA_real_
  influence$year_max_change[moved] <- NA
  influence$leverage <- influence$influence / influence$haul_share
  influence <- influence |>
    dplyr::relocate("leverage", .after = "influence") |>
    dplyr::relocate("all_ok", .after = dplyr::last_col()) |>
    dplyr::arrange(dplyr::desc(.data$influence))
  structure(list(full = full, index = index_out, influence = influence),
            class = "sdmTMB_leave_out", id_col = id_col, index_type = "plugin")
}

#' Sensitivity refits of the report indices
#'
#' Each variant refits one product with the same specification and mesh after changing the data,
#' the response or the family, and compares its index with the product's index. Only the shape
#' of the index is interpreted (level ratio and shape difference in the sensitivity section).
#'
#' * `coastal-sq2`: total biomass without the CoastalS hauls with sample-quality code 2, which
#'   were placed on acoustic registrations.
#' * `major-series`: total biomass from the three major survey series only (CoastalS, WinterS,
#'   EcoS).
#' * `offset`: the other way of entering swept area. With a density report (`ctx$effort`):
#'   total biomass as catch (kg) with a log swept-area offset and the Poisson-link version of
#'   the selected delta family, so that tow length also enters the encounter probability. With
#'   an offset report: the swept-area density without an offset, the response of the model
#'   selection.
#' * `gear-width-door`: total biomass with the cod-trawl widths scaled by the door-spread ratio
#'   (`GEAR_WIDTHS_DOOR` in config.yaml) instead of the wing-spread ratio.
#' * `fishable-threshold`: fishable biomass with the threshold of the 50 %-of-mode rule
#'   (`SENSITIVITY_OVER_CM` in config.yaml), the fishable share recomputed from the length data.
#' * `survey-dispersion`: total biomass with a dispersion parameter per cruise series
#'   (`dispformula = ~ fsurvey`, positive component), item 3.1 of the data review. The result also
#'   holds the AIC difference from the product's fit (same data and response) and the dispersion
#'   of each series (`disp`).
#' * `distance-smooth`: total biomass with a penalised smooth of tow distance, `s(distance)`, in
#'   both components, on top of the swept-area offset (or density). The offset assumes catch
#'   proportional to tow length; the smooth picks up any effect of distance left after it, and
#'   collapses to a straight line (or to nothing) when the data do not support more (reviewers'
#'   question on tow duration, 2026-12-07; distance rather than duration, because the swept area
#'   is built from it, it is never missing, and log distance and log duration correlate at
#'   r = 0.96). When the product's model already contains `s(distance)` (selected in the model
#'   selection), the refit instead drops it, so the test compares the model with and without the
#'   smooth either way. Holds the AIC difference (refit minus product, `delta_aic`), the AIC of
#'   the model with the smooth minus the model without it (`aic_smooth`), the linear part and SDs
#'   of the smooth (`smooth`) and the effect along distance (`effect`, from
#'   [report_distance_effect()]), both from the model with the smooth.
#' * `min-distance-0.5`: total biomass without the hauls shorter than 0.5 nmi (lower distance
#'   limit 0.5 instead of 0.3 nmi).
#' * `no-offset-power` and `no-offset-smooth`: catch models in which tow distance is not part of
#'   the offset (reviewers' question, 2026-12-09). The offset keeps only the trawl width, at a
#'   tow of median length (log(width x median distance), so the index level stays a density),
#'   and distance enters as a fixed effect: `log(distance)` (catch proportional to distance^b,
#'   b = 1 being the swept-area offset) or `s(log(distance))` (any shape, shrunk towards the power
#'   law). Any `s(distance)` or `log(distance)` of the product is removed. Requires a catch model with an offset.
#'   Hold the AIC difference from the product (same catch response), the exponent b per component
#'   and summed (`power`, for `no-offset-power`), and the refit is saved for the expected-catch
#'   curve.
#'
#' @param ctx Report context.
#' @param grid Report grid.
#' @param variant One of the variants above.
#' @return A list (cached as sens-<variant>.rds) with the refit index, the product's index, the
#'   label, the product, the number of hauls removed, and the sanity result.
run_report_sensitivity <- function(ctx, grid, variant) {
  product <- if (variant == "fishable-threshold") "Fishable biomass (IID)" else "Total biomass (IID)"
  s <- ctx$products[[product]]
  fit <- readRDS(report_fit_file(ctx, s$file))
  if (isTRUE(attr(fit, "year_factor_failed"))) s <- report_no_year_spec(s, ctx)
  full <- readRDS(report_cache(ctx, paste0("post-", s$file)))$index
  d <- fit$data
  removed <- 0L
  label <- switch(variant,
    "coastal-sq2" = {
      drop <- d$cruiseseries == "CoastalS" & d$samplequality %in% "2"
      removed <- sum(drop)
      d <- d[!drop, , drop = FALSE]
      "Without CoastalS sample-quality 2"
    },
    "major-series" = {
      keep <- d$cruiseseries %in% c("CoastalS", "WinterS", "EcoS")
      removed <- sum(!keep)
      d <- d[keep, , drop = FALSE]
      "Major series only"
    },
    "offset" = if (identical(ctx$effort, "offset")) {
      d$value <- d$rho_biomass
      s$offset <- FALSE
      "Density response (as in the model selection)"
    } else {
      d$value <- d$biomass
      d$log_swept_area <- log(d$swept_area)
      s$offset <- "log_swept_area"
      s$family <- switch(ctx$final$FAMILY,
        delta_lognormal = , delta_lognormal_poisson_link = sdmTMB::delta_lognormal(type = "poisson-link"),
        delta_gamma = , delta_gamma_poisson_link = sdmTMB::delta_gamma(type = "poisson-link"),
        stop("No Poisson-link version of ", ctx$final$FAMILY))
      "Catch with swept-area offset"
    },
    "gear-width-door" = {
      if (is.null(ctx$cfg$GEAR_WIDTHS_DOOR)) stop("Set GEAR_WIDTHS_DOOR in config.yaml.")
      w_door <- gear_width_m(d$gearname, d$geartype, ctx$cfg, ctx$cfg$GEAR_WIDTHS_DOOR)
      if (identical(ctx$effort, "offset")) {
        d$log_swept_area <- log(d$distance * w_door / 1852)
      } else {
        d$value <- d$value * d$gear_width / w_door
      }
      "Cod-trawl width from the door spread"
    },
    "fishable-threshold" = {
      over_cm <- as.numeric(ctx$cfg$SENSITIVITY_OVER_CM)
      if (!length(over_cm)) stop("Set SENSITIVITY_OVER_CM for ", ctx$cfg$SPECIES_NAME, " in config.yaml.")
      lengths <- readRDS(file.path(out_dir, "length-data.rds"))
      lw <- readRDS(file.path(out_dir, "compile-metadata.rds"))$lw
      all <- dplyr::select(ctx$dt, -dplyr::any_of(c("fishable_fraction", "fishable_imputed", "n_measured",
                                                    "biomass_fishable", "rho_biomass_fishable")))
      all <- add_fishable_biomass(all, lengths, lw, over_cm)
      all$value <- if (identical(ctx$effort, "offset")) all$biomass_fishable else all$rho_biomass_fishable
      pos_years <- unique(all$year[all$value > 0])
      d <- droplevels(all[all$year %in% pos_years, , drop = FALSE])
      paste0("Fishable threshold ", over_cm, " cm")
    },
    "survey-dispersion" = {
      d$fsurvey <- factor(d$cruiseseries)
      s$dispformula <- ~ fsurvey
      "Survey-specific dispersion"
    },
    "distance-smooth" = if (has_distance_smooth(s$formula)) {
      s$formula <- stats::update(s$formula, . ~ . - s(distance))
      "Without the smooth of tow distance"
    } else {
      s$formula <- stats::as.formula(paste(deparse1(s$formula), "+ s(distance)"))
      "Smooth of tow distance"
    },
    "no-offset-power" = , "no-offset-smooth" = {
      if (!identical(ctx$effort, "offset")) stop("The no-offset variants need a catch model with a swept-area offset.")
      d$log_distance <- log(d$distance)
      d$log_width_med <- log(d$swept_area / d$distance * stats::median(d$distance))
      s$offset <- "log_width_med"
      # Remove the product's own distance terms: with log(distance) kept, log_distance would be
      # collinear with it (no standard errors).
      f <- s$formula
      if (has_distance_smooth(f)) f <- stats::update(f, . ~ . - s(distance))
      if ("log(distance)" %in% attr(stats::terms(f), "term.labels")) f <- stats::update(f, . ~ . - log(distance))
      term <- if (variant == "no-offset-power") "log_distance" else "s(log_distance)"
      s$formula <- stats::as.formula(paste(deparse1(f), "+", term))
      if (variant == "no-offset-power") "Distance as a power, not in the offset" else "Smooth of log distance, not in the offset"
    },
    "min-distance-0.5" = {
      drop <- d$distance < 0.5
      removed <- sum(drop)
      d <- d[!drop, , drop = FALSE]
      "Tow distance at least 0.5 nmi"
    },
    stop("Unknown sensitivity variant ", variant))
  s$data <- drop_empty_levels(d)
  mesh <- sdmTMB::make_mesh(s$data, xy_cols = c("X", "Y"), mesh = fit$spde$mesh)
  m <- fit_report_product(s, ctx, mesh = mesh)
  g <- grid_for_fit(grid, m)
  for (v in intersect(names(g), names(m$data))) {
    if (is.factor(m$data[[v]]) && v != "fyear") g[[v]] <- factor(as.character(g[[v]]), levels = levels(m$data[[v]]))
  }
  # Distance smooth: predict for a tow of median length (the choice only moves the level)
  if (variant == "distance-smooth") g$distance <- stats::median(fit$data$distance)
  if (startsWith(variant, "no-offset")) g$log_distance <- log(stats::median(fit$data$distance))
  out <- list(variant = variant, label = label, product = product,
              index = predict_index(m, g, area = grid_cell_area_nmi2, bias_correct = FALSE),
              full = full, removed = removed, removed_positive = NA_integer_,
              all_ok = report_passes(m), fit_minutes = attr(m, "fit_minutes"))
  if (variant == "coastal-sq2") out$removed_positive <- sum(fit$data$cruiseseries == "CoastalS" &
                                                             fit$data$samplequality %in% "2" & fit$data$value > 0)
  if (variant == "survey-dispersion") {
    out$delta_aic <- stats::AIC(m) - stats::AIC(fit)
    out$disp <- report_dispersion_by_series(m)
  }
  if (variant == "distance-smooth") {
    with_smooth <- if (has_distance_smooth(m$formula[[1]])) m else fit
    out$delta_aic <- stats::AIC(m) - stats::AIC(fit)
    out$aic_smooth <- if (identical(with_smooth, m)) out$delta_aic else -out$delta_aic
    out$smooth_in_final <- !identical(with_smooth, m)
    out$smooth <- report_distance_smooth_pars(with_smooth)
    out$effect <- report_distance_effect(with_smooth, g)
    if (identical(with_smooth, m)) saveRDS(m, report_fit_file(ctx, "sens-distance-smooth"))  # for follow-up analyses
  }
  if (variant == "min-distance-0.5") out$removed_positive <- sum(fit$data$distance < 0.5 & fit$data$value > 0)
  if (startsWith(variant, "no-offset")) {
    out$delta_aic <- stats::AIC(m) - stats::AIC(fit)
    if (variant == "no-offset-power") out$power <- report_distance_power(m)
    saveRDS(m, report_fit_file(ctx, paste0("sens-", variant)))
  }
  saveRDS(out, report_cache(ctx, paste0("sens-", variant)))
  invisible(out)
}

#' Exponent of tow distance in a catch model with `log_distance` as a fixed effect
#'
#' In a Poisson-link delta model the expected catch is the product of the two components, so the
#' exponent of distance is the sum of the two coefficients; its SE uses their joint covariance.
#'
#' @param m An sdmTMB fit with the linear term `log_distance`.
#' @return A tibble: component (encounter, positive, catch), estimate, std.error, conf.low,
#'   conf.high.
report_distance_power <- function(m) {
  est <- m$sd_report$par.fixed
  v <- m$sd_report$cov.fixed
  pos <- function(k) {
    j <- match("log_distance", colnames(m$tmb_data$X_ij[[k]]))
    if (is.na(j)) stop("No log_distance term in component ", k, ".")
    which(names(est) == c("b_j", "b_j2")[k])[j]
  }
  i <- c(pos(1), pos(2))
  e <- c(est[i], sum(est[i]))
  se <- c(sqrt(diag(v)[i]), sqrt(sum(v[i, i])))
  tibble::tibble(component = c("encounter", "positive", "catch"), estimate = unname(e),
                 std.error = unname(se), conf.low = .data_ci(e, se, -1), conf.high = .data_ci(e, se, 1))
}

.data_ci <- function(e, se, sgn) unname(e + sgn * stats::qnorm(0.975) * se)

#' Does a model formula contain a smooth of tow distance?
#'
#' @param f A formula (or a list of formulas, of which the first is used).
#' @return TRUE when `s(distance)` is a term.
has_distance_smooth <- function(f) {
  if (is.list(f)) f <- f[[1]]
  "s(distance)" %in% attr(stats::terms(f), "term.labels")
}

#' Linear part and wiggliness of the distance smooth in each component of a delta model
#'
#' `s(distance)` is split into a linear fixed effect (`sdistance`) and a penalised wiggly part
#' with an SD. A wiggly SD near zero means the smooth collapsed to the straight line; a linear
#' part near zero as well means no effect of distance left after the offset.
#'
#' @param m An sdmTMB fit with `s(distance)`.
#' @return A tibble: component, estimate, std.error, conf.low, conf.high (linear part, link
#'   scale per unit distance) and `smooth_sd` (SD of the wiggly part).
report_distance_smooth_pars <- function(m) {
  comps <- if (isTRUE(m$family$delta)) c("encounter" = 1, "positive" = 2) else c("single" = 1)
  sds <- tryCatch(exp(as.list(m$sd_report, "Estimate")$ln_smooth_sigma), error = function(e) NULL)
  sds <- if (is.null(sds)) rep(NA_real_, length(comps)) else { s_mat <- matrix(sds, ncol = length(comps)); s_mat[nrow(s_mat), ] }  # s(distance) is the last smooth
  purrr::imap_dfr(comps, function(k, nm) {
    sdmTMB::tidy(m, model = k, conf.int = TRUE) |>
      dplyr::filter(grepl("distance", .data$term)) |>
      dplyr::transmute(component = nm, .data$estimate, .data$std.error, .data$conf.low, .data$conf.high,
                       smooth_sd = unname(sds[k]))
  })
}

#' Effect of tow distance on the predicted density after the swept-area offset
#'
#' Predicts the model along tow distance (0.5–99.5 % quantiles of the data), all other
#' covariates at the first row of the prediction grid, and scales it to the tow of median length.
#' A flat line at 1 means the offset accounts for tow length; above 1, a tow of that length
#' catches more per swept area than a median tow, below 1, less. The intervals come from draws of
#' the joint precision matrix, each draw scaled to its own value at the median tow, so they hold
#' only the uncertainty of the distance effect (the rows share location and year, so the level,
#' year effects and random fields cancel).
#'
#' @param m An sdmTMB fit with `s(distance)` and a joint precision matrix.
#' @param g Prediction grid of the fit (covariate references).
#' @param n Points along distance.
#' @param nsim Number of draws for the intervals.
#' @return A tibble: `distance`, `rel` (combined density relative to the median tow) with its 95 %
#'   interval `lwr`, `upr`, and for a delta model `rel1`, `rel2` (each component's linear
#'   predictor relative to the median tow, exponentiated) with intervals `lwr1`, `upr1`, `lwr2`,
#'   `upr2`.
report_distance_effect <- function(m, g, n = 100, nsim = 1000) {
  q <- stats::quantile(m$data$distance, c(0.005, 0.995))
  x <- sort(unique(c(seq(q[1], q[2], length.out = n), stats::median(m$data$distance))))
  nd <- g[rep(1, length(x)), , drop = FALSE]
  nd$distance <- x
  i0 <- which.min(abs(x - stats::median(m$data$distance)))
  off <- rep(0, nrow(nd))
  rel_ci <- function(est, model) {
    draws <- predict(m, newdata = nd, nsim = nsim, model = model, offset = off)
    r <- exp(sweep(draws, 2, draws[i0, ]))
    list(exp(est - est[i0]), apply(r, 1, stats::quantile, 0.025), apply(r, 1, stats::quantile, 0.975))
  }
  p <- predict(m, newdata = nd, re_form = NA, model = NA, offset = off)
  out <- tibble::tibble(distance = x)
  out[c("rel", "lwr", "upr")] <- rel_ci(p$est, NA)
  if (isTRUE(m$family$delta)) {
    out[c("rel1", "lwr1", "upr1")] <- rel_ci(p$est1, 1)
    out[c("rel2", "lwr2", "upr2")] <- rel_ci(p$est2, 2)
  }
  out
}

#' Dispersion of the positive component by survey series
#'
#' @param m An sdmTMB fit with `dispformula = ~ fsurvey`.
#' @return A tibble with the series, its number of hauls with catch, the dispersion parameter
#'   `phi` (gamma: shape; lognormal: SD of the log) and `cv`, the coefficient of variation of a
#'   positive catch implied by it (gamma: 1 / sqrt(phi); lognormal: sqrt(exp(phi^2) - 1)).
report_dispersion_by_series <- function(m) {
  b <- as.list(m$sd_report, "Estimate")$b_disp_k
  X <- m$tmb_data$Xdisp_ij
  pos <- m$data$value > 0   # the dispersion applies to the hauls with catch (response `value`)
  fam <- m$family$family[length(m$family$family)]
  tibble::tibble(series = as.character(m$data$fsurvey), phi = exp(as.vector(X %*% b)), pos = pos) |>
    dplyr::summarise(positive = sum(pos), phi = phi[1], .by = "series") |>
    dplyr::mutate(cv = if (fam == "lognormal") sqrt(exp(phi^2) - 1) else 1 / sqrt(phi)) |>
    dplyr::arrange(dplyr::desc(positive))
}

#' Level ratio and shape difference of a sensitivity refit against the product's index
#'
#' @param sens Result of `run_report_sensitivity()`.
#' @return A one-row tibble: `level_ratio` (geometric mean ratio over the shared years),
#'   `shape_diff` (geometric mean absolute deviation of the centred log ratios: the typical
#'   difference after rescaling both indices to the same mean) and the year
#'   of the largest deviation.
sensitivity_change <- function(sens) {
  r <- dplyr::inner_join(dplyr::select(as.data.frame(sens$full), "year", full = "est"),
                         dplyr::select(as.data.frame(sens$index), "year", "est"), by = "year") |>
    dplyr::filter(is.finite(.data$est), .data$est > 0)
  lr <- log(r$est / r$full)
  dev <- lr - mean(lr)
  tibble::tibble(level_ratio = exp(mean(lr)), shape_diff = exp(mean(abs(dev))) - 1,
                 year_max = r$year[which.max(abs(dev))])
}

run_report_loso <- function(ctx, grid, n_workers = 7) {
  out <- report_leave_out(ctx, "Total biomass (IID)", grid, id_col = "cruiseseries", n_workers = n_workers)
  saveRDS(out, report_cache(ctx, "loso"))
  invisible(out)
}

#' Influence of individual cruises and hauls on the total biomass (IID) index
#'
#' Candidates are screened without refitting with `density_share()`: the cruises with the
#' largest share of a year's summed density relative to their share of the hauls (candidates
#' for a positive influence), the cruises with the smallest such ratio among those holding at
#' least 10 % of a year's hauls (candidates for a negative influence: many hauls with little
#' fish), and the hauls with the largest share of a year's summed density. Each candidate is
#' then left out in turn and the model refitted. Refits already in the cache are reused, so
#' adding candidates refits only the new ones.
#'
#' @param ctx Report context.
#' @param grid Report grid.
#' @param n_cruises,n_low_cruises,n_hauls Number of candidates refitted.
#' @param n_workers Parallel refits.
#' @return A list with the screens and the two leave-out results.
run_report_influence <- function(ctx, grid, n_cruises = 10, n_low_cruises = 5, n_hauls = 10, n_workers = 10) {
  fit <- readRDS(report_fit_file(ctx, "total-iid"))
  d <- fit$data
  # Density shares: catch per swept area with an offset report; the response is already a
  # density otherwise.
  d$unit_effort <- if (identical(ctx$effort, "offset")) d$swept_area else 1
  cruise_screen <- sdmTMBexperiments::density_share(d, value_col = "value", effort_col = "unit_effort",
                                                    group_col = "cruise_id") |>
    dplyr::mutate(ratio = .data$share / .data$haul_share)
  high_ids <- cruise_screen |>
    dplyr::filter(.data$share >= 0.1, .data$haul_share < 1) |>
    dplyr::arrange(dplyr::desc(.data$ratio)) |>
    dplyr::distinct(.data$cruise_id) |>
    utils::head(n_cruises) |>
    dplyr::pull(.data$cruise_id)
  low_ids <- cruise_screen |>
    dplyr::filter(.data$haul_share >= 0.1, .data$haul_share < 1, !.data$cruise_id %in% high_ids) |>
    dplyr::arrange(.data$ratio) |>
    dplyr::distinct(.data$cruise_id) |>
    utils::head(n_low_cruises) |>
    dplyr::pull(.data$cruise_id)
  haul_screen <- sdmTMBexperiments::density_share(d, value_col = "value", effort_col = "unit_effort")
  haul_ids <- haul_screen |>
    dplyr::arrange(dplyr::desc(.data$share)) |>
    utils::head(n_hauls) |>
    dplyr::pull(.data$haul_id)
  old <- read_report_cache(ctx, "influence")
  lo <- function(ids, col, previous) {
    ids <- as.character(ids)
    done <- if (!is.null(previous)) intersect(ids, previous$influence$id) else character()
    todo <- setdiff(ids, done)
    new <- if (length(todo)) report_leave_out(ctx, "Total biomass (IID)", grid, id_col = col, ids = todo, n_workers = n_workers)
    merge_leave_out(previous, new, ids)
  }
  out <- list(cruise_screen = cruise_screen, haul_screen = haul_screen,
              cruise = lo(c(high_ids, low_ids), "cruise_id", old$cruise),
              haul = lo(haul_ids, "haul_id", old$haul),
              low_cruises = low_ids)
  saveRDS(out, report_cache(ctx, "influence"))
  invisible(out)
}

#' Combine cached and new leave-out refits, keeping the units in `ids`
#'
#' @param a,b `sdmTMB_leave_out` objects (either may be NULL).
#' @param ids Units to keep.
#' @return An `sdmTMB_leave_out` object.
merge_leave_out <- function(a, b, ids) {
  parts <- purrr::compact(list(a, b))
  out <- parts[[1]]
  out$index <- dplyr::bind_rows(lapply(parts, `[[`, "index")) |> dplyr::filter(.data$id %in% ids)
  out$influence <- dplyr::bind_rows(lapply(parts, `[[`, "influence")) |>
    dplyr::filter(.data$id %in% ids) |>
    dplyr::distinct(.data$id, .keep_all = TRUE) |>
    dplyr::arrange(dplyr::desc(.data$influence))
  out
}

#' Shape difference of the index without each unit of a leave-out analysis
#'
#' A unit can move the level of the index without changing its shape, when it informs a
#' parameter shared by all years (for example the month effect at the reference month). The
#' shape difference removes the level: the yearly log ratios are centred on their mean over all
#' years, so a pure level shift gives zero.
#'
#' @param lo An `sdmTMB_leave_out` object (with `ratio` in `index`).
#' @return A tibble with `id`, `level_ratio` (geometric mean ratio over all years) and
#'   `shape_diff`, the geometric mean absolute deviation `exp(mean(abs(d))) - 1` of the
#'   centred log ratios `d`. `level_ratio` is `NA` for a refit predicted for another series
#'   because the reference series was left out.
leave_out_shape_diff <- function(lo) {
  lo$index |>
    dplyr::filter(!is.na(.data$ratio), .data$ratio > 0) |>
    dplyr::summarise(level_ratio = if (any(.data$ref_moved %in% TRUE)) NA_real_ else exp(mean(log(.data$ratio))),
                     shape_diff = exp(mean(abs(log(.data$ratio) - mean(log(.data$ratio))))) - 1,
                     .by = "id")
}

#' Mean absolute change of the index without each unit of a leave-out analysis
#'
#' @param lo An `sdmTMB_leave_out` object (with `ratio` in `index` and `id_years` in
#'   `influence`).
#' @return A tibble with `id` and `mean_abs_change`, the geometric mean absolute change
#'   `exp(mean(abs(log(ratio)))) - 1` over the years the unit has data.
leave_out_mean_change <- function(lo) {
  lo$index |>
    dplyr::left_join(dplyr::select(lo$influence, "id", "id_years"), by = "id") |>
    dplyr::filter(purrr::map2_lgl(.data$year, .data$id_years, ~ .x %in% .y),
                  !is.na(.data$ratio), .data$ratio > 0) |>
    dplyr::summarise(mean_abs_change = exp(mean(abs(log(.data$ratio)))) - 1, .by = "id")
}
