# index_helpers.R — project-side helpers for effort, index years, prediction references, design
# balance and index checks. Sourced by R/0_setup.R after `cfg` is read. Generic sdmTMB helpers
# belong in sdmTMBexperiments; these encode this project template's conventions only.

`%||%` <- function(a, b) if (is.null(a)) b else a

# "density": response = catch / swept area, no offset (the Step 2 default).
# "offset":  response = catch, offset = log(swept area in nmi^2), prediction at offset 0.
effort_mode <- function(cfg) {
  mode <- cfg$EFFORT %||% "density"
  if (!mode %in% c("density", "offset"))
    stop("EFFORT in config.yaml must be \"density\" or \"offset\", not \"", mode, "\".")
  mode
}

# The offset as a column NAME. sdmTMB and sdmTMB_selection() accept a column name, which keeps
# the offset attached to its rows when a fit is updated on a subset (robustness refits).
# R/0_setup.R stores it as `model_offset`; pass that object, not a call, to sdmTMB().
offset_column <- function(cfg) {
  if (identical(effort_mode(cfg), "offset")) "log_swept_area" else NULL
}

# --- Index year -------------------------------------------------------------------------
# The index year an observation belongs to. With start_month = 1 it is the calendar year. With
# start_month = 7, a July-June season is labelled by the calendar year it starts ("start") or
# ends ("end"), so that, e.g., an autumn survey and the following winter survey share one step.
index_year <- function(year, month, start_month = 1L, label = "start") {
  start_month <- as.integer(start_month %||% 1L)
  if (!label %in% c("start", "end"))
    stop("INDEX_YEAR_LABEL must be \"start\" or \"end\", not \"", label, "\".")
  if (start_month == 1L) return(as.integer(year))
  if (anyNA(month[!is.na(year)]))
    stop("An index year not starting in January needs a month for every observation.")
  season_start <- ifelse(month >= start_month, year, year - 1L)
  as.integer(if (identical(label, "end")) season_start + 1L else season_start)
}

# The modelling frame shared by Steps 2-4: lon/lat, calendar and index year, month, the response
# implied by RESPONSE and EFFORT, the offset column, a survey factor and UTM coordinates (km).
prepare_model_data <- function(dt, cfg) {
  catch_col <- if (identical(cfg$RESPONSE, "abundance")) "count" else "biomass"
  density_col <- if (identical(cfg$RESPONSE, "abundance")) "rho_abundance" else "rho_biomass"
  value_col <- if (identical(effort_mode(cfg), "offset")) catch_col else density_col
  if (!value_col %in% names(dt)) stop("The compiled data have no `", value_col, "` column.")

  out <- dt |>
    dplyr::rename(lon = longitudestart, lat = latitudestart) |>
    dplyr::mutate(
      calendar_year = as.integer(startyear),
      month = as.integer(month),
      year = index_year(calendar_year, month, cfg$INDEX_YEAR_START_MONTH %||% 1L,
                        cfg$INDEX_YEAR_LABEL %||% "start"),
      value = .data[[value_col]]
    ) |>
    dplyr::filter(!is.na(value))

  if (identical(effort_mode(cfg), "offset")) {
    if (!"swept_area" %in% names(out) || any(!is.finite(out$swept_area) | out$swept_area <= 0))
      stop("EFFORT: offset needs a positive, finite `swept_area` (nmi^2) for every haul.")
    out$log_swept_area <- log(out$swept_area)
  }
  if ("cruiseseries" %in% names(out)) out$fsurvey <- factor(out$cruiseseries)
  if ("gearname" %in% names(out)) out$fgear <- gear_model_group(out$gearname)
  out$fmonth <- factor(out$month)
  sdmTMB::add_utm_columns(out, ll_names = c("lon", "lat"), utm_crs = cfg$CRS)
}

# Trawl models grouped for the gear-model candidate of the model selection: the Campelen shrimp
# trawl with rockhopper (Rs) or bobbins (Rg) ground gear, the Alfredo and Konsumtrål 60 ("Konsum 60") cod
# trawls, and the rest. Most models are nested in one survey series.
gear_model_group <- function(gearname) {
  g <- dplyr::case_when(
    grepl("^Reketr", gearname) & grepl("Rs", gearname) ~ "Campelen Rs",
    grepl("^Reketr", gearname) & grepl("Rg", gearname) ~ "Campelen Rg",
    grepl("Alfredo", gearname) ~ "Alfredo",
    grepl("Konsumtr", gearname) ~ "Konsum 60",   # ASCII: level names reach file names and logs
    TRUE ~ "Other trawl")
  factor(g)
}

# Reference gear and month for the prediction grid: config values, else the most sampled level.
# They set the level of the index, not its trend. A month outside the surveyed season
# extrapolates the month term. With a month factor confounded with the survey series, the
# reference month ties the level to the series that sample in it (tusk: August = EcoS).
# Exact match: `cfg$REFERENCE_GEAR` would partially match REFERENCE_GEAR_MODEL (a trawl model).
reference_gear <- function(dt, cfg) cfg[["REFERENCE_GEAR", exact = TRUE]] %||% names(which.max(table(dt$geartype)))
reference_month <- function(dt, cfg) {
  as.integer(cfg$REFERENCE_MONTH %||% names(which.max(table(dt$month))))
}

# Grid rows for the years a fit was given, with the year factor on that fit's levels (a fit can
# lack years, e.g. a fishable-length model without positive catches in a year).
grid_for_fit <- function(grid, fit) {
  g <- grid[grid[[fit$time]] %in% unique(fit$data[[fit$time]]), , drop = FALSE]
  if ("fyear" %in% names(fit$data)) g$fyear <- factor(g[[fit$time]], levels = levels(fit$data$fyear))
  g
}

# --- Prediction reference ---------------------------------------------------------------
# Reference levels for the survey factor and the catchability covariates. The index level
# depends on these, not its shape; every one must be a level with good coverage in the data.
add_reference_levels <- function(grid, dt, cfg) {
  if ("fsurvey" %in% names(dt)) {
    ref <- cfg$REFERENCE_SURVEY %||% names(which.max(table(dt$fsurvey)))
    if (!ref %in% levels(dt$fsurvey)) stop("REFERENCE_SURVEY '", ref, "' is not in the data.")
    grid$fsurvey <- factor(ref, levels = levels(dt$fsurvey))
  }
  # Tow distance, a catchability covariate on top of the swept area if the selection adds it:
  # the index is predicted for a tow of median length.
  if ("distance" %in% names(dt)) grid$distance <- stats::median(dt$distance, na.rm = TRUE)
  refs <- cfg$CATCHABILITY_REFERENCE %||% list()
  for (v in unlist(cfg$CATCHABILITY_TERMS)) {
    if (!v %in% names(dt)) stop("Catchability term `", v, "` is not in the compiled data.")
    grid[[v]] <- refs[[v]] %||% stats::median(dt[[v]], na.rm = TRUE)
  }
  grid
}

# Prediction grid for the model data: cells of `resolution` km inside the prediction region
# between land and MAX_DEPTH (MIN_DEPTH if set), repeated for every year from the first to the
# last year of the data, with the year factor on the levels of the data and the reference gear,
# month and catchability levels. Predictions on it are densities (log_swept_area = 0).
# Cells without any neighbour (slivers of the region) are dropped (sdmTMBexperiments >= 0.1.12).
build_model_grid <- function(region, dt, cfg, resolution = cfg$GRID_KM) {
  grid_base <- sdmTMBexperiments::make_prediction_grid(region, resolution = resolution,
                                                       max_depth = cfg$MAX_DEPTH, drop_isolated = TRUE)
  if (!is.null(cfg$MIN_DEPTH)) grid_base <- grid_base[grid_base$depth >= cfg$MIN_DEPTH, ]
  grid <- tidyr::crossing(as.data.frame(grid_base), year = seq(min(dt$year), max(dt$year)))
  grid$fyear <- factor(grid$year, levels = levels(dt$fyear))
  ref_month <- reference_month(dt, cfg)
  grid$geartype <- reference_gear(dt, cfg)
  if ("fgear" %in% names(dt)) {
    grid$fgear <- factor(cfg$REFERENCE_GEAR_MODEL %||% names(which.max(table(dt$fgear))), levels = levels(dt$fgear))
  }
  grid$month <- ref_month
  grid$fmonth <- factor(ref_month, levels = levels(dt$fmonth))
  grid <- add_reference_levels(grid, dt, cfg)
  grid$log_swept_area <- 0
  attr(grid, "grid_km") <- resolution
  grid
}

# Grid cells outside the depth range the model was trained on. The depth smooth extrapolates
# there; report the share, and either trim the grid or justify keeping the cells.
depth_extrapolation <- function(grid, dt, depth_col = "depth") {
  rng <- range(dt[[depth_col]], na.rm = TRUE)
  d <- grid[[depth_col]]
  data.frame(
    observed_min = rng[1], observed_max = rng[2],
    cells = length(d),
    shallower = sum(d < rng[1], na.rm = TRUE),
    deeper = sum(d > rng[2], na.rm = TRUE),
    missing_depth = sum(is.na(d))
  )
}

# --- Prediction and index ---------------------------------------------------------------
# Predict on the grid years the model was fitted to, at offset 0 (one unit of swept area), and
# integrate with the grid cell area. Predictions are then densities in the response's area unit
# whatever the effort mode, and `area` scales them exactly once.
predict_index <- function(fit, newdata, area, bias_correct = FALSE, ...) {
  years <- sort(unique(fit$data[[fit$time]]))
  newdata <- newdata[newdata[[fit$time]] %in% years, , drop = FALSE]
  zero <- rep(0, nrow(newdata))
  # sdmTMB >= 1.2.0 takes the fit and newdata directly (return_tmb_object is deprecated there).
  if ("newdata" %in% names(formals(sdmTMB::get_index))) {
    return(sdmTMB::get_index(fit, newdata = newdata, offset = zero, area = area,
                             bias_correct = bias_correct, ...))
  }
  pred <- predict(fit, newdata = newdata, return_tmb_object = TRUE, offset = zero)
  sdmTMB::get_index(pred, area = area, bias_correct = bias_correct, ...)
}

# Two checks of the absolute index scale.
# (1) Units, independent of coverage: the model's density at the sampled hauls (prediction at
#     offset 0) against the observed density there. A wrong swept-area unit in the offset, or an
#     offset on the wrong scale, moves this ratio by the size of the error; `ok` is based on it.
#     It needs `fit` and the density column in `fit$data`.
# (2) Design comparison: the model index against an unstratified swept-area estimate (mean
#     observed density per year times the grid area). The two legitimately differ when coverage
#     is uneven (the grid includes cells the survey rarely samples), so read this ratio as
#     context, not as a pass/fail: only a large departure (e.g. > 10x) suggests a cell area or a
#     tow-distance division in the wrong place.
check_index_scale <- function(index, dt, total_area, density_col = "rho_biomass",
                              time_col = "year", fit = NULL, tolerance = 1.5) {
  design <- dt |>
    dplyr::group_by(.data[[time_col]]) |>
    dplyr::summarise(mean_density = mean(.data[[density_col]], na.rm = TRUE),
                     hauls = dplyr::n(), .groups = "drop") |>
    dplyr::mutate(design_est = mean_density * total_area)
  out <- dplyr::inner_join(index[, c(time_col, "est")], design, by = time_col) |>
    dplyr::mutate(design_ratio = est / design_est)
  design_med <- stats::median(out$design_ratio[is.finite(out$design_ratio)])

  unit_med <- NA_real_
  if (!is.null(fit)) {
    obs <- fit$data
    if (!density_col %in% names(obs)) stop("`fit$data` has no `", density_col, "` column.")
    obs$fitted_density <- predict(fit, newdata = obs, type = "response",
                                  offset = rep(0, nrow(obs)))$est
    units <- obs |>
      dplyr::group_by(.data[[time_col]]) |>
      dplyr::summarise(unit_ratio = mean(fitted_density) / mean(.data[[density_col]]),
                       .groups = "drop")
    out <- dplyr::left_join(out, units, by = time_col)
    unit_med <- stats::median(out$unit_ratio[is.finite(out$unit_ratio)])
  }
  list(table = out, unit_ratio = unit_med, design_ratio = design_med,
       ok = if (is.null(fit)) NA else
         is.finite(unit_med) && unit_med >= 1 / tolerance && unit_med <= tolerance)
}


#' Stop when a model component has no temporal term
#'
#' The index changes between years only through the year factor and the spatiotemporal fields.
#' A delta component with neither (e.g. no year factor and the spatiotemporal field switched off
#' in the encounter component) is constant over the years, and its index loses the trend (the
#' flat ling fishable index, 2026-11-26). Such models are not allowed.
#'
#' @param formula Model formula, or a list of two (one per delta component).
#' @param spatiotemporal Spatiotemporal field: one value for all components or a list of two.
#' @param stop_on_fail Stop with an error (`TRUE`) or return `FALSE`.
#' @return `TRUE` (invisibly) when every component has a temporal term.
check_temporal_terms <- function(formula, spatiotemporal, stop_on_fail = TRUE) {
  forms <- if (is.list(formula)) formula else list(formula, formula)
  st <- unlist(spatiotemporal)
  if (length(st) == 1L) st <- rep(st, 2)
  has_year <- vapply(forms, function(f) "fyear" %in% all.vars(f), logical(1))
  ok <- has_year | tolower(st) != "off"
  if (all(ok)) return(invisible(TRUE))
  if (!stop_on_fail) return(FALSE)
  stop("Component ", paste(c("1 (encounter)", "2 (positive)")[!ok], collapse = " and "),
       " has neither a year factor nor a spatiotemporal field, so the index would have no trend.",
       call. = FALSE)
}
