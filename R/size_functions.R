# size_functions.R — size of the fish over time: raised length distribution, mean length and
# relative condition by year, from the measured fish of the retained hauls
# (data/output/<species>/length-data.rds) joined to the hauls (compiled-data.rds).
# Used by the reviewer decks (docs/benchmark/presentations/); WKBMSYSPiCT5 2026 reviewer request.

#' Measured fish with the year and cruise series of their haul
#'
#' @param lengths Length data (`length-data.rds`): one row per measured fish, with `haul_id`,
#'   `length_cm`, `weight_kg` and `raising` (fish represented by the measured fish).
#' @param dt Compiled haul data (`compiled-data.rds`) with `haul_id`, `year`, `cruiseseries`.
#' @return `lengths` with `year` and `cruiseseries`; fish without a haul in `dt` are dropped.
size_data <- function(lengths, dt) {
  hauls <- dplyr::distinct(dt, .data$haul_id, .data$year, .data$cruiseseries)
  lengths |>
    dplyr::inner_join(hauls, by = "haul_id") |>
    dplyr::filter(!is.na(.data$length_cm), .data$length_cm > 0)
}

#' Raised length distribution by year
#'
#' @param sz Output of `size_data()`.
#' @param bin Bin width (cm).
#' @param min_fish Years with fewer measured fish are dropped.
#' @return Tibble with `year`, `bin` (lower edge, cm), `share` (raised share of the year's fish)
#'   and `n` (measured fish in the year).
length_dist_by_year <- function(sz, bin = 5, min_fish = 10) {
  sz |>
    dplyr::mutate(n = dplyr::n(), .by = "year") |>
    dplyr::filter(.data$n >= min_fish) |>
    dplyr::mutate(bin = floor(.data$length_cm / bin) * bin) |>
    dplyr::summarise(w = sum(.data$raising), n = .data$n[1], .by = c("year", "bin")) |>
    dplyr::mutate(share = .data$w / sum(.data$w), .by = "year") |>
    dplyr::select("year", "bin", "share", "n") |>
    dplyr::arrange(.data$year, .data$bin)
}

#' Raised mean length by year with a haul bootstrap
#'
#' Fish of one haul are not independent, so the confidence interval resamples hauls within
#' each year.
#'
#' @param sz Output of `size_data()`.
#' @param series Cruise series to keep (NULL: all).
#' @param n_boot Bootstrap replicates.
#' @param min_fish Years with fewer measured fish are dropped.
#' @param seed Random seed.
#' @return Tibble with `year`, `mean`, `lwr`, `upr` (95 % interval), `n` (fish), `hauls`.
mean_length_by_year <- function(sz, series = NULL, n_boot = 500, min_fish = 10, seed = 1) {
  if (!is.null(series)) sz <- dplyr::filter(sz, .data$cruiseseries %in% series)
  by_haul <- sz |>
    dplyr::summarise(sw = sum(.data$raising * .data$length_cm), w = sum(.data$raising), n = dplyr::n(),
                     .by = c("year", "haul_id"))
  set.seed(seed)
  one_year <- function(h) {
    boot <- replicate(n_boot, {
      k <- sample.int(nrow(h), replace = TRUE)
      sum(h$sw[k]) / sum(h$w[k])
    })
    tibble::tibble(mean = sum(h$sw) / sum(h$w), lwr = stats::quantile(boot, 0.025, names = FALSE),
                   upr = stats::quantile(boot, 0.975, names = FALSE), n = sum(h$n), hauls = nrow(h))
  }
  by_haul |>
    dplyr::filter(sum(.data$n) >= min_fish, .by = "year") |>
    dplyr::arrange(.data$year) |>
    dplyr::group_by(.data$year) |>
    dplyr::group_modify(~ one_year(.x)) |>
    dplyr::ungroup()
}

#' Relative condition by year
#'
#' Fits log(weight) = a + b log(length) + year effect to the weighed fish, after removing the
#' length-weight outliers with the rule of the compiled data (absolute standardised residual
#' of the common fit above `outlier_sd`). The year effects, centred on their mean and
#' exponentiated, give the weight relative to the average weight at the same length (1 = average).
#' Unlike Fulton's K, this does not change with the size composition when b differs from 3.
#'
#' @param sz Output of `size_data()`.
#' @param outlier_sd Outlier threshold (compile-metadata.rds `lw_outlier_sd`).
#' @param n_boot Bootstrap replicates (hauls resampled within years).
#' @param min_fish Years with fewer weighed fish are flagged `thin`.
#' @param seed Random seed.
#' @return Tibble with `year`, `rel` (relative condition), `lwr`, `upr`, `n`, `hauls`, `thin`;
#'   attribute `b` (the common length exponent).
condition_by_year <- function(sz, outlier_sd = 4, n_boot = 500, min_fish = 20, seed = 1) {
  w <- dplyr::filter(sz, !is.na(.data$weight_kg), .data$weight_kg > 0)
  m0 <- stats::lm(log(weight_kg) ~ log(length_cm), w)
  w <- w[abs(stats::rstandard(m0)) <= outlier_sd, ]
  w$fyear <- factor(w$year)
  year_effects <- function(d) {
    m <- stats::lm(log(weight_kg) ~ log(length_cm) + fyear - 1, d)
    e <- stats::coef(m)[paste0("fyear", levels(d$fyear))]
    stats::setNames(e - mean(e, na.rm = TRUE), levels(d$fyear))
  }
  est <- year_effects(w)
  set.seed(seed)
  hauls_by_year <- split(unique(w[c("year", "haul_id")])$haul_id, unique(w[c("year", "haul_id")])$year)
  rows_by_haul <- split(seq_len(nrow(w)), w$haul_id)
  boot <- replicate(n_boot, {
    k <- unlist(lapply(hauls_by_year, function(h) sample(h, length(h), replace = TRUE)), use.names = FALSE)
    year_effects(w[unlist(rows_by_haul[k], use.names = FALSE), ])
  })
  out <- dplyr::summarise(w, n = dplyr::n(), hauls = dplyr::n_distinct(.data$haul_id), .by = "year") |>
    dplyr::arrange(.data$year) |>
    dplyr::mutate(rel = exp(est[as.character(.data$year)]),
                  lwr = exp(apply(boot, 1, stats::quantile, 0.025, na.rm = TRUE)[as.character(.data$year)]),
                  upr = exp(apply(boot, 1, stats::quantile, 0.975, na.rm = TRUE)[as.character(.data$year)]),
                  thin = .data$n < min_fish)
  attr(out, "b") <- unname(stats::coef(m0)[2])
  out
}

#' Heatmap of the raised length distribution by year
#'
#' @param dist Output of `length_dist_by_year()`.
#' @param threshold Fishable length (cm), drawn as a dashed line; NULL for none.
#' @param base_size Base font size.
plot_length_dist_year <- function(dist, threshold = NULL, base_size = 20) {
  bin <- min(diff(sort(unique(dist$bin))))
  p <- ggplot2::ggplot(dist, ggplot2::aes(.data$year, .data$bin + bin / 2, fill = .data$share)) +
    ggplot2::geom_tile(width = 1, height = bin) +
    ggplot2::scale_fill_viridis_c(option = "mako", direction = -1, labels = scales::percent,
                                  name = "Share of\nfish") +
    ggplot2::scale_x_continuous(expand = ggplot2::expansion(add = 0.5)) +
    ggplot2::scale_y_continuous(expand = ggplot2::expansion(add = 0)) +
    ggplot2::labs(x = "Year", y = "Length (cm)")
  if (!is.null(threshold)) p <- p + ggplot2::geom_hline(yintercept = threshold, linetype = 2, colour = "#D55E00", linewidth = 0.9)
  p
}

#' Mean length by year, all cruise series and a single series
#'
#' @param all,one Outputs of `mean_length_by_year()` for all series and for one series.
#' @param one_label Legend label of `one`.
#' @param threshold Fishable length (cm); NULL for none.
plot_mean_length_year <- function(all, one, one_label, threshold = NULL) {
  d <- dplyr::bind_rows(dplyr::mutate(all, what = "All cruise series"), dplyr::mutate(one, what = one_label)) |>
    dplyr::mutate(what = factor(.data$what, c("All cruise series", one_label)))
  cols <- stats::setNames(c("#0072B2", "#E69F00"), levels(d$what))
  p <- ggplot2::ggplot(d, ggplot2::aes(.data$year, .data$mean, colour = .data$what, fill = .data$what)) +
    ggplot2::geom_ribbon(ggplot2::aes(ymin = .data$lwr, ymax = .data$upr), alpha = 0.2, colour = NA) +
    ggplot2::geom_line(linewidth = 1) +
    ggplot2::geom_point(size = 2) +
    ggplot2::scale_colour_manual(values = cols, aesthetics = c("colour", "fill")) +
    ggplot2::labs(x = "Year", y = "Mean length (cm)", colour = NULL, fill = NULL)
  if (!is.null(threshold)) p <- p + ggplot2::geom_hline(yintercept = threshold, linetype = 2, colour = "grey40")
  p
}

#' Relative condition by year
#'
#' @param cond Output of `condition_by_year()`.
plot_condition_year <- function(cond) {
  ggplot2::ggplot(cond, ggplot2::aes(.data$year, .data$rel)) +
    ggplot2::geom_hline(yintercept = 1, colour = "grey50") +
    ggplot2::geom_linerange(ggplot2::aes(ymin = .data$lwr, ymax = .data$upr, alpha = .data$thin), colour = "#0072B2", linewidth = 1) +
    ggplot2::geom_point(ggplot2::aes(alpha = .data$thin, shape = .data$thin), colour = "#0072B2", size = 3) +
    ggplot2::scale_alpha_manual(values = c(`FALSE` = 1, `TRUE` = 0.4), guide = "none") +
    ggplot2::scale_shape_manual(values = c(`FALSE` = 16, `TRUE` = 1), labels = c(`FALSE` = "20 or more weighed fish", `TRUE` = "Fewer than 20"), name = NULL) +
    ggplot2::scale_x_continuous(limits = range(cond$year) + c(-0.5, 0.5)) +
    ggplot2::labs(x = "Year", y = "Weight relative to average at length")
}
