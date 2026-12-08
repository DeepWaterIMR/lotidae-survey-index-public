# fishable_driver_inputs.R — what drives a rise of the fishable index in the last years
# (reviewer question on tusk, 2026-12-08): the fishable and total index, where the predicted
# density rose, which cruises and hauls carry the fishable catch, and the leave-one-out refits
# of the last years' cruises and hauls (report caches fishable-drivers-cruise.rds and
# fishable-drivers-haul.rds, written by R/report/run_fishable_drivers.R on Eucleia).
# Source after model_deck_inputs.R.

fishable_label <- names(rep_ctx$products)[vapply(rep_ctx$products, `[[`, "", "file") == "fishable-iid"]
total_label <- names(rep_ctx$products)[vapply(rep_ctx$products, `[[`, "", "file") == "total-iid"]

#' The recent years and the base years they are compared with.
#'
#' @param n_recent Number of last data years.
#' @param n_base Number of data years before them.
#' @return List with `recent` and `base` (integer years).
driver_periods <- function(n_recent = 2, n_base = 5) {
  yrs <- sort(unique(rep_ctx$dt_fishable$year))
  recent <- utils::tail(yrs, n_recent)
  list(recent = recent, base = utils::tail(setdiff(yrs, recent), n_base))
}

#' Ratio of the mean over the recent years to the mean over the base years.
period_rise <- function(year, est, per) mean(est[year %in% per$recent]) / mean(est[year %in% per$base])

#' Fishable and total index (plug-in, kg) and the fishable share of the total by year.
driver_index_tab <- function() {
  pick <- function(label) dplyr::select(rep_post(label)$index, "year", "est", "lwr", "upr")
  dplyr::bind_rows(dplyr::mutate(pick(fishable_label), product = "Fishable"),
                   dplyr::mutate(pick(total_label), product = "Total")) |>
    dplyr::mutate(product = factor(.data$product, c("Total", "Fishable")))
}

#' Fishable and total index (top) and the fishable share (bottom), recent years shaded.
#'
#' @param tab Output of `driver_index_tab()`.
#' @param per Output of `driver_periods()`.
#' @param from First year shown.
plot_driver_indices <- function(tab, per, from = 2005, base_size = 20) {
  tab <- dplyr::filter(tab, .data$year >= from)
  shade <- ggplot2::annotate("rect", xmin = min(per$recent) - 0.5, xmax = max(per$recent) + 0.5,
                             ymin = -Inf, ymax = Inf, fill = "#D55E00", alpha = 0.12)
  cols <- c(Total = "grey35", Fishable = "#0072B2")
  top <- ggplot2::ggplot(tab, ggplot2::aes(.data$year, .data$est / 1e6, colour = .data$product, fill = .data$product)) +
    shade +
    ggplot2::geom_ribbon(ggplot2::aes(ymin = .data$lwr / 1e6, ymax = .data$upr / 1e6), alpha = 0.15, colour = NA) +
    ggplot2::geom_line(linewidth = 1) +
    ggplot2::scale_colour_manual(values = cols, aesthetics = c("colour", "fill")) +
    ggplot2::labs(x = NULL, y = "Index (kt)", colour = NULL, fill = NULL) +
    deck_theme(base_size) + ggplot2::theme(legend.position = "inside", legend.position.inside = c(0.02, 0.98),
                                           legend.justification = c(0, 1))
  share <- tidyr::pivot_wider(dplyr::select(tab, "year", "product", "est"), names_from = "product", values_from = "est")
  bottom <- ggplot2::ggplot(share, ggplot2::aes(.data$year, .data$Fishable / .data$Total)) +
    shade +
    ggplot2::geom_line(colour = "#0072B2", linewidth = 1) +
    ggplot2::geom_point(colour = "#0072B2", size = 2) +
    ggplot2::scale_y_continuous(labels = scales::percent) +
    ggplot2::labs(x = "Year", y = "Fishable share") +
    deck_theme(base_size)
  cowplot::plot_grid(top, bottom, ncol = 1, align = "v", rel_heights = c(2, 1.1))
}

#' Predicted fishable density per grid cell: mean of the recent years over the mean of the base
#' years.
#'
#' @return Tibble with `X`, `Y`, `base`, `recent` (kg/nmi²) and `ratio`; attribute `overall`, the
#'   ratio of the summed densities (the index ratio).
driver_cell_ratio <- function(per) {
  out <- rep_post(fishable_label)$pred |>
    dplyr::mutate(period = dplyr::case_when(.data$year %in% per$recent ~ "recent",
                                            .data$year %in% per$base ~ "base")) |>
    dplyr::filter(!is.na(.data$period)) |>
    dplyr::summarise(density = mean(exp(.data$est)), .by = c("X", "Y", "period")) |>
    tidyr::pivot_wider(names_from = "period", values_from = "density") |>
    dplyr::mutate(ratio = .data$recent / .data$base)
  attr(out, "overall") <- sum(out$recent) / sum(out$base)
  out
}

#' Map of the cell ratios on a log colour scale centred on the overall ratio.
plot_driver_ratio_map <- function(cr, base_size = 20) {
  mid <- log(attr(cr, "overall"))
  brk <- c(1, 1.1, 1.2, 1.3, 1.4, 1.5, 1.75, 2)
  brk <- brk[log(brk) >= min(log(cr$ratio)) & log(brk) <= max(log(cr$ratio))]
  suppressMessages(
    plot_random_field(dplyr::transmute(cr, .data$X, .data$Y, year = 1L, epsilon_st1 = log(.data$ratio)),
                      crs = dt_crs, field = "epsilon", base_size = base_size) +
      ggplot2::scale_fill_gradient2(low = "#0072B2", mid = "white", high = "#D55E00", midpoint = mid,
                                    breaks = log(brk), labels = format(brk), name = "Ratio") +
      no_axes + map_transparent(base_size) +
      ggplot2::theme(strip.text = ggplot2::element_blank(), legend.position = "right",
                     legend.key.height = ggplot2::unit(3, "lines"))
  )
}

#' Fishable hauls of the model data with their density and assessment region.
driver_hauls <- function() {
  d <- rep_ctx$dt_fishable
  d$density <- d$value / d$swept_area
  d$unit_effort <- d$swept_area
  d$region <- factor(assessment_region(d, cfg, dt_crs), levels = levels(rep_grid$region))
  d
}

#' Observed mean fishable density per haul by region and year.
#'
#' @param d Output of `driver_hauls()`.
#' @param from First year.
#' @param n_regions The regions with the highest mean density that are kept.
driver_region_obs <- function(d, from, n_regions = 4) {
  x <- dplyr::filter(d, .data$year >= from) |>
    dplyr::summarise(hauls = dplyr::n(), mean = mean(.data$density), .by = c("year", "region"))
  keep <- dplyr::summarise(x, m = mean(.data$mean), .by = "region") |>
    dplyr::slice_max(.data$m, n = n_regions) |>
    dplyr::pull(.data$region)
  dplyr::filter(x, .data$region %in% keep) |> dplyr::mutate(region = droplevels(.data$region))
}

plot_driver_region_obs <- function(x, per, base_size = 20) {
  x$recent <- x$year %in% per$recent
  ggplot2::ggplot(x, ggplot2::aes(.data$year, .data$mean)) +
    ggplot2::geom_line(colour = "grey50") +
    ggplot2::geom_point(ggplot2::aes(size = .data$hauls, colour = .data$recent)) +
    ggplot2::scale_colour_manual(values = c(`FALSE` = "#0072B2", `TRUE` = "#D55E00"), guide = "none") +
    ggplot2::scale_size_area(max_size = 6, name = "Hauls") +
    ggplot2::scale_x_continuous(breaks = scales::breaks_pretty(4)) +
    ggplot2::facet_wrap(~region, nrow = 1, scales = "free_y") +
    ggplot2::labs(x = "Year", y = "Mean fishable density (kg/nmi²)") +
    deck_theme(base_size) + ggplot2::theme(legend.position = "bottom")
}

#' Share of each year's summed fishable density by cruise, with the cruise series.
#'
#' @param d Output of `driver_hauls()`.
#' @param from First year.
driver_cruise_shares <- function(d, from) {
  series <- dplyr::count(d, .data$cruise_id, .data$cruiseseries) |>
    dplyr::slice_max(.data$n, n = 1, by = "cruise_id", with_ties = FALSE) |>
    dplyr::select("cruise_id", "cruiseseries")
  sdmTMBexperiments::density_share(d, "value", "unit_effort", group_col = "cruise_id") |>
    dplyr::filter(.data$year >= from) |>
    dplyr::left_join(series, by = "cruise_id") |>
    dplyr::mutate(cruiseseries = order_cruise_series(.data$cruiseseries, .data$year))
}

plot_driver_cruise_shares <- function(cs, base_size = 20) {
  ggplot2::ggplot(cs, ggplot2::aes(.data$year, .data$share, fill = .data$cruiseseries, group = -.data$share_rank)) +
    ggplot2::geom_col(colour = "white", linewidth = 0.4, width = 0.8) +
    ggplot2::scale_fill_manual(values = cruise_series_colours(levels(cs$cruiseseries)), name = NULL) +
    ggplot2::scale_y_continuous(labels = scales::percent, expand = ggplot2::expansion(mult = c(0, 0.02))) +
    ggplot2::scale_x_continuous(breaks = scales::breaks_pretty(6)) +
    ggplot2::labs(x = "Year", y = "Share of the year's fishable density") +
    deck_theme(base_size) + ggplot2::theme(legend.position = "right")
}

#' Share of each year's summed fishable density in its largest and five largest hauls.
driver_top_hauls <- function(d, from) {
  sdmTMBexperiments::density_share(d, "value", "unit_effort") |>
    dplyr::filter(.data$year >= from) |>
    dplyr::summarise(`Largest haul` = max(.data$share), `Five largest hauls` = sum(sort(.data$share, decreasing = TRUE)[1:5]),
                     .by = "year") |>
    tidyr::pivot_longer(-"year", names_to = "what", values_to = "share") |>
    dplyr::mutate(what = factor(.data$what, c("Five largest hauls", "Largest haul")))
}

plot_driver_top_hauls <- function(th, per, base_size = 20) {
  th$recent <- th$year %in% per$recent
  ggplot2::ggplot(th, ggplot2::aes(.data$year, .data$share, linetype = .data$what)) +
    ggplot2::geom_line(colour = "grey40") +
    ggplot2::geom_point(ggplot2::aes(colour = .data$recent), size = 3) +
    ggplot2::scale_colour_manual(values = c(`FALSE` = "#0072B2", `TRUE` = "#D55E00"), guide = "none") +
    ggplot2::scale_y_continuous(labels = scales::percent, limits = c(0, NA)) +
    ggplot2::scale_x_continuous(breaks = scales::breaks_pretty(6)) +
    ggplot2::labs(x = "Year", y = "Share of fishable density", linetype = NULL) +
    deck_theme(base_size) + ggplot2::theme(legend.position = "bottom", legend.key.width = ggplot2::unit(3, "lines"))
}

#' Leave-one-out refits of the recent years' cruises or hauls (report cache)
#'
#' @param unit "cruise" or "haul".
#' @param per Output of `driver_periods()`; the recent years must match those of the refits.
#' @return The cache with `rise`: one row per left-out unit with its year, its share of that
#'   year's fishable density, the rise of the index without it (`rise`, ratio of the recent to
#'   the base mean) and whether the refit passes the sanity checks (`all_ok`); attribute `full`,
#'   the rise of the final index.
driver_leave_out <- function(unit, per) {
  x <- read_report_cache(rep_ctx, paste0("fishable-drivers-", unit))
  if (is.null(x)) stop("Report cache 'fishable-drivers-", unit, "' missing in ", rep_ctx$rep_dir,
                       ". Run R/report/run_fishable_drivers.R on Eucleia and copy the cache.")
  if (!setequal(x$years, per$recent)) stop("The refits cover ", paste(x$years, collapse = ", "), ", not the recent years.")
  id_col <- if (unit == "cruise") "cruise_id" else "haul_id"
  screen <- dplyr::filter(x$screen, .data[[id_col]] %in% x$ids) |>
    dplyr::transmute(id = .data[[id_col]], year = .data$year, share = .data$share)
  rise <- x$leave_out$index |>
    dplyr::summarise(rise = period_rise(.data$year, .data$est, per), .by = "id") |>
    dplyr::left_join(screen, by = "id") |>
    dplyr::left_join(dplyr::select(x$leave_out$influence, "id", "all_ok"), by = "id")
  x$rise <- rise
  attr(x$rise, "full") <- period_rise(x$leave_out$full$year, x$leave_out$full$est, per)
  x
}

#' Rise of the index without each left-out unit against the rise of the final index.
#'
#' @param lo Output of `driver_leave_out()`.
#' @param label Function giving the y-axis label of a unit from its id, year and share.
plot_driver_leave_out <- function(lo, per, label, base_size = 20) {
  r <- lo$rise
  full <- attr(r, "full")
  r$lab <- label(r$id, r$year, r$share)
  r$ok <- ifelse(is.na(r$all_ok) | !r$all_ok, "Fails a sanity check", "Passes the sanity checks")
  ggplot2::ggplot(r, ggplot2::aes(.data$rise - 1, stats::reorder(.data$lab, .data$rise))) +
    ggplot2::geom_vline(xintercept = full - 1, colour = "black", linewidth = 0.8) +
    ggplot2::geom_vline(xintercept = 0, colour = "grey60", linetype = 2) +
    ggplot2::geom_segment(ggplot2::aes(x = full - 1, xend = .data$rise - 1, yend = stats::reorder(.data$lab, .data$rise)),
                          colour = "grey60") +
    ggplot2::geom_point(ggplot2::aes(shape = .data$ok), colour = "#D55E00", size = 4, stroke = 1.2) +
    ggplot2::scale_shape_manual(values = c("Passes the sanity checks" = 16, "Fails a sanity check" = 1), name = NULL) +
    ggplot2::scale_x_continuous(labels = scales::percent) +
    ggplot2::labs(x = paste0("Rise of the index, ", min(per$recent), "–", max(per$recent), " over ",
                             min(per$base), "–", max(per$base)), y = NULL) +
    deck_theme(base_size) + ggplot2::theme(legend.position = "bottom")
}

# Survey timing ----------------------------------------------------------------------------

#' Month groups of the hauls of one cruise series by year.
#'
#' @param d Output of `driver_hauls()`.
#' @param series Cruise series.
#' @param from First year.
driver_month_mix <- function(d, series = "CoastalS", from = 2010) {
  dplyr::filter(d, .data$cruiseseries %in% series, .data$year >= from) |>
    dplyr::mutate(month = factor(month.abb[as.integer(as.character(.data$fmonth))], month.abb)) |>
    dplyr::count(.data$year, .data$month, name = "hauls") |>
    dplyr::mutate(share = .data$hauls / sum(.data$hauls), .by = "year") |>
    dplyr::mutate(month = droplevels(.data$month))
}

month_colours <- function(lev) {
  pal <- c(Aug = "#999999", Sep = "#56B4E9", Oct = "#0072B2", Nov = "#E69F00", Dec = "#D55E00")
  out <- pal[lev]
  out[is.na(out)] <- "grey80"
  stats::setNames(unname(out), lev)
}

plot_driver_month_mix <- function(mm, base_size = 20) {
  ggplot2::ggplot(mm, ggplot2::aes(.data$year, .data$hauls, fill = .data$month)) +
    ggplot2::geom_col(width = 0.8, colour = "white", linewidth = 0.3, position = ggplot2::position_stack(reverse = TRUE)) +
    ggplot2::scale_fill_manual(values = month_colours(levels(mm$month)), name = NULL) +
    ggplot2::scale_x_continuous(breaks = scales::breaks_pretty(6)) +
    ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0, 0.03))) +
    ggplot2::labs(x = "Year", y = "Coastal-survey hauls") +
    deck_theme(base_size) + ggplot2::theme(legend.position = "right")
}

#' Map of the hauls of one cruise series in the base and the recent years, coloured by month.
plot_driver_month_map <- function(d, per, series = "CoastalS", base_size = 20) {
  x <- dplyr::filter(d, .data$cruiseseries %in% series, .data$year %in% c(per$base, per$recent)) |>
    dplyr::mutate(month = droplevels(factor(month.abb[as.integer(as.character(.data$fmonth))], month.abb)),
                  period = factor(ifelse(.data$year %in% per$recent, paste0(min(per$recent), "–", max(per$recent)),
                                         paste0(min(per$base), "–", max(per$base)))))
  x$period <- stats::relevel(x$period, levels(x$period)[grepl(min(per$base), levels(x$period))])
  ggOceanMaps::basemap(limits = c(range(x$lon) + c(-1, 1), range(x$lat) + c(-0.3, 0.3)), base_size = base_size,
                       rotate = TRUE) +
    ggspatial::geom_spatial_point(data = x, ggplot2::aes(.data$lon, .data$lat, colour = .data$month), crs = 4326,
                                  size = 1.6, alpha = 0.8) +
    ggplot2::scale_colour_manual(values = month_colours(levels(x$month)), name = NULL) +
    ggplot2::facet_wrap(~period, nrow = 1) +
    ggplot2::guides(colour = ggplot2::guide_legend(override.aes = list(size = 5, alpha = 1))) +
    no_axes + map_transparent(base_size) + ggplot2::theme(strip.text = ggplot2::element_text(size = base_size))
}

#' Month effect of a delta Poisson-link model on the density, relative to a reference month:
#' exp of the summed month coefficients of the two components (no interval).
#'
#' @param product Product label.
#' @param ref Reference month (the prediction month of the grid).
driver_month_effect <- function(product, ref) {
  f <- rep_post(product)$fixed
  f <- f[grepl("^fmonth", f$term), ]
  eff <- dplyr::summarise(f, eta = sum(.data$estimate), .by = "term")
  # months without a coefficient are the baseline (0)
  months <- sort(unique(as.integer(as.character(rep_ctx$dt$fmonth))))
  eta <- stats::setNames(rep(0, length(months)), months)
  eta[sub("fmonth", "", eff$term)] <- eff$eta
  tibble::tibble(month = factor(month.abb[months], month.abb), mult = exp(eta - eta[as.character(ref)]))
}

plot_driver_month_effect <- function(me, ref, base_size = 20) {
  ggplot2::ggplot(me, ggplot2::aes(.data$month, .data$mult, fill = .data$product)) +
    ggplot2::geom_hline(yintercept = 1, colour = "grey50") +
    ggplot2::geom_col(position = ggplot2::position_dodge(width = 0.8), width = 0.75) +
    ggplot2::scale_fill_manual(values = c(Total = "grey35", Fishable = "#0072B2"), name = NULL) +
    ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0, 0.05))) +
    ggplot2::labs(x = NULL, y = paste("Catch relative to", month.abb[ref])) +
    deck_theme(base_size) + ggplot2::theme(legend.position = "bottom")
}

#' Refits without the month effect (report cache fishable-drivers-month.rds).
#'
#' @return Tibble with `product`, `year`, `est` and `model` ("Final model", "Without month"),
#'   each index divided by its mean over the years; attribute `rise`: the rise of each.
driver_month_refits <- function(per) {
  x <- read_report_cache(rep_ctx, "fishable-drivers-month")
  if (is.null(x)) stop("Report cache 'fishable-drivers-month' missing in ", rep_ctx$rep_dir,
                       ". Run R/report/run_month_refits.R on Eucleia and copy the cache.")
  short <- c(stats::setNames("Total", total_label), stats::setNames("Fishable", fishable_label))
  out <- purrr::map_dfr(x, function(r) {
    dplyr::bind_rows(dplyr::mutate(dplyr::select(r$full, "year", "est", "lwr", "upr"), model = "Final model"),
                     dplyr::mutate(dplyr::select(as.data.frame(r$index), "year", "est", "lwr", "upr"), model = "Without month")) |>
      dplyr::mutate(product = short[[r$label]])
  })
  rise <- dplyr::summarise(out, rise = period_rise(.data$year, .data$est, per), .by = c("product", "model"))
  out <- dplyr::mutate(out, m = mean(.data$est), dplyr::across(c("est", "lwr", "upr"), ~ .x / m), .by = c("product", "model")) |>
    dplyr::select(-"m") |>
    dplyr::mutate(product = factor(.data$product, c("Total", "Fishable")),
                  model = factor(.data$model, c("Final model", "Without month")))
  attr(out, "rise") <- rise
  attr(out, "fits") <- purrr::map_dfr(x, ~ tibble::tibble(product = short[[.x$label]], delta_aic = .x$delta_aic, all_ok = .x$all_ok))
  out
}

plot_driver_month_refits <- function(mr, per, from = 2005, base_size = 20) {
  mr <- dplyr::filter(mr, .data$year >= from)
  ggplot2::ggplot(mr, ggplot2::aes(.data$year, .data$est, colour = .data$model, fill = .data$model)) +
    ggplot2::annotate("rect", xmin = min(per$recent) - 0.5, xmax = max(per$recent) + 0.5, ymin = -Inf, ymax = Inf,
                      fill = "#D55E00", alpha = 0.12) +
    ggplot2::geom_ribbon(ggplot2::aes(ymin = .data$lwr, ymax = .data$upr), alpha = 0.15, colour = NA) +
    ggplot2::geom_line(linewidth = 1) +
    ggplot2::scale_colour_manual(values = c("Final model" = "black", "Without month" = "#D55E00"),
                                 aesthetics = c("colour", "fill"), name = NULL) +
    ggplot2::facet_wrap(~product, nrow = 1) +
    ggplot2::labs(x = "Year", y = "Index / mean") +
    deck_theme(base_size) + ggplot2::theme(legend.position = "bottom")
}
