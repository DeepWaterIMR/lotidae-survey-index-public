# model_deck_inputs.R — figures of the modelling decks drawn from the report caches
# (data/output/<species>/report/, written by R/report/run_report.sh on Eucleia; copy them to the
# laptop without the large fit-*.rds files). Source after deck_inputs.R.
#
# The maps are redrawn here rather than taken from the report HTML because the report saves
# them as JPEG with a white ocean; drawn here they have transparent backgrounds and a layout
# for the slide. The report stamp check stops the render if the caches belong to another
# specification or other model data.

suppressPackageStartupMessages(library(sdmTMBexperiments))
source(file.path(deck_root, "R", "report_helpers.R"))
source(file.path(deck_root, "R", "report", "report_lib.R"))
source(file.path(deck_root, "R", "report", "report_plots.R"))

rep_ctx <- report_context(cfg, out_dir, dt_crs)
report_check_stamp(rep_ctx, cfg)

#' Read one report cache; stop with a clear message when it is missing.
rep_cache <- function(name) {
  x <- read_report_cache(rep_ctx, name)
  if (is.null(x)) stop("Report cache '", name, "' missing in ", rep_ctx$rep_dir, ". Copy it from Eucleia.")
  x
}

rep_grid <- rep_cache("prediction-grid")
rep_grid_one <- rep_grid[rep_grid$year == min(rep_grid$year), ]
rep_cells <- unique(rep_grid[c("X", "Y")])

#' Report post-processing of a product (predictions restricted to the current grid cells).
rep_post <- function(product) {
  p <- rep_cache(paste0("post-", rep_ctx$products[[product]]$file))
  p$pred <- dplyr::semi_join(p$pred, rep_cells, by = c("X", "Y"))
  p
}

#' Transparent backgrounds for maps drawn on ggOceanMaps::basemap(), whose ocean is the panel.
map_transparent <- function(base_size = 16) {
  ggplot2::theme(
    plot.background = ggplot2::element_rect(fill = "transparent", colour = NA),
    panel.background = ggplot2::element_rect(fill = "transparent", colour = NA),
    legend.background = ggplot2::element_rect(fill = "transparent", colour = NA),
    legend.key = ggplot2::element_rect(fill = "transparent", colour = NA),
    strip.background = ggplot2::element_rect(fill = "transparent", colour = NA),
    strip.text = ggplot2::element_text(size = base_size * 0.8),
    legend.title = ggplot2::element_text(size = base_size),
    legend.text = ggplot2::element_text(size = base_size * 0.8)
  )
}

no_axes <- ggplot2::theme(axis.text = ggplot2::element_blank(), axis.title = ggplot2::element_blank(),
                          axis.ticks = ggplot2::element_blank())

#' Save a ggplot to assets/generated with a transparent background; returns the path.
save_fig <- function(p, name, width, height, dpi = 110) {
  out <- file.path("assets/generated", paste0(index_species, "-", name, ".png"))
  ggplot2::ggsave(out, p, width = width, height = height, dpi = dpi, bg = "transparent", device = ragg::agg_png)
  out
}

# Maps ---------------------------------------------------------------------------------

#' Triangulation mesh of the fitted total biomass model. The mesh is saved from the fit on
#' Eucleia (report/mesh-total-iid.rds: `saveRDS(readRDS("fit-total-iid.rds")$spde, ...)`), because
#' the fit file is too large to copy; its vertex count is checked against the fit.
plot_deck_mesh <- function(base_size = 16) {
  mesh <- rep_cache("mesh-total-iid")
  n_fit <- rep_post(names(rep_ctx$products)[1])$vertices
  if (mesh$mesh$n != n_fit) stop("Saved mesh has ", mesh$mesh$n, " vertices, the fitted model ", n_fit, ".")
  plot_mesh(mesh, crs = dt_crs, data = rep_ctx$dt, base_size = base_size) + no_axes + map_transparent(base_size)
}

#' Prediction grid coloured by depth, with the prediction region.
plot_deck_grid <- function(base_size = 16) {
  region <- sf::read_sf(file.path(deck_root, cfg$PREDICTION_REGION_FILE)) |> sf::st_transform(dt_crs)
  plot_grid_depth(rep_grid_one, crs = dt_crs, cell_km = cfg$GRID_KM, region = region)$plot +
    no_axes + map_transparent(base_size) +
    ggplot2::theme(legend.position = "right", legend.direction = "vertical",
                   legend.key.height = ggplot2::unit(2.2, "lines"), legend.key.width = ggplot2::unit(1, "lines"))
}

component_labels <- c(omega_s1 = "Encounter", omega_s2 = "Positive catch",
                      epsilon_st1 = "Encounter", epsilon_st2 = "Positive catch")

#' Spatial fields (omega) of one model, one panel per component.
plot_deck_omega <- function(product, base_size = 16) {
  plot_random_field(rep_post(product)$pred, crs = dt_crs, field = "omega", base_size = base_size) +
    ggplot2::facet_wrap(~name, labeller = ggplot2::as_labeller(component_labels)) +
    ggplot2::labs(fill = "Spatial field") + map_transparent(base_size)
}

#' Spatiotemporal fields (epsilon) of one model component by year, in many columns.
plot_deck_epsilon <- function(product, component = 1, ncol = 11, base_size = 14) {
  pred <- rep_post(product)$pred
  col <- paste0("epsilon_st", component)
  pred <- pred[c("X", "Y", "year", col)]
  plot_random_field(pred, crs = dt_crs, field = "epsilon", base_size = base_size) +
    ggplot2::facet_wrap(~time, ncol = ncol) +
    ggplot2::labs(fill = paste(component_labels[[col]], "field")) +
    map_transparent(base_size) +
    ggplot2::theme(panel.spacing = ggplot2::unit(0.15, "lines"), legend.key.width = ggplot2::unit(3, "lines"))
}

#' Predicted density (kg/nmi²) averaged over the years, or for one year, for one model.
deck_density <- function(product) {
  dplyr::mutate(rep_post(product)$pred[c("X", "Y", "year", "est")], density = exp(est))
}
plot_deck_density <- function(product, year = NULL, base_size = 16, title = NULL) {
  d <- deck_density(product)
  if (!is.null(year)) d <- d[d$year == year, ]
  plot_prediction_map(d, crs = dt_crs, column = "density", type = "mean", transform = "sqrt", base_size = base_size) +
    ggplot2::labs(fill = "kg/nmi²", title = title) + no_axes + map_transparent(base_size) +
    ggplot2::theme(legend.position = "bottom", legend.key.width = ggplot2::unit(2.5, "lines"))
}

# Concept figure: from hauls to an index value -----------------------------------------------

#' Five panels for one year: hauls, spatial field, the year's spatiotemporal field, predicted
#' density, and the index with that year marked. The fields are those of the first (encounter)
#' component; the density combines both components.
plot_index_principle <- function(year, product = names(rep_ctx$products)[1], base_size = 16) {
  post <- rep_post(product)
  pred <- post$pred
  hauls <- rep_ctx$dt[rep_ctx$dt$year == year, ]
  hauls$density <- hauls$value / hauls$swept_area
  pts <- sf::st_as_sf(hauls, coords = c("lon", "lat"), crs = 4326) |> sf::st_transform(dt_crs)
  cells_sf <- sf::st_as_sf(dplyr::mutate(rep_cells, X = X * 1000, Y = Y * 1000), coords = c("X", "Y"), crs = dt_crs)
  frame <- function(p, title) {
    p + ggplot2::labs(title = title) + no_axes + map_transparent(base_size) +
      ggplot2::theme(legend.position = "bottom", plot.title = ggplot2::element_text(size = base_size * 1.1, face = "bold"),
                     legend.key.width = ggplot2::unit(1.6, "lines"), legend.title = ggplot2::element_blank())
  }
  p_hauls <- ggOceanMaps::basemap(cells_sf, crs = dt_crs, base_size = base_size) +
    ggplot2::geom_sf(data = cells_sf, alpha = 0) +
    ggplot2::geom_sf(data = pts[pts$density == 0, ], shape = 4, size = 0.8, colour = "grey45") +
    ggplot2::geom_sf(data = pts[pts$density > 0, ], ggplot2::aes(size = density), shape = 21, fill = "#D55E00", colour = "black", alpha = 0.7) +
    ggplot2::scale_size_area(max_size = 6, guide = "none")
  p_omega <- plot_random_field(dplyr::select(pred, X, Y, omega_s1), crs = dt_crs, field = "omega", base_size = base_size)
  p_eps <- plot_random_field(dplyr::filter(pred, year == !!year) |> dplyr::select(X, Y, year, epsilon_st1),
                             crs = dt_crs, field = "epsilon", base_size = base_size)
  p_dens <- plot_prediction_map(dplyr::filter(deck_density(product), year == !!year), crs = dt_crs, column = "density",
                                type = "mean", transform = "sqrt", base_size = base_size)
  idx <- post$index
  # The post-processing index is in kg (plug-in, no bias correction); shown in tonnes.
  p_idx <- ggplot2::ggplot(idx, ggplot2::aes(year, est / 1000)) +
    ggplot2::geom_ribbon(ggplot2::aes(ymin = lwr / 1000, ymax = upr / 1000), fill = "grey80") +
    ggplot2::geom_line() +
    ggplot2::labs(x = NULL, y = "Index (t)", title = paste0("Index ", min(idx$year), "–", max(idx$year))) +
    deck_theme(base_size) + ggplot2::theme(plot.title = ggplot2::element_text(size = base_size * 1.1, face = "bold"))
  cowplot::plot_grid(
    frame(p_hauls, paste("Hauls", year)),
    frame(p_omega, "Spatial field"),
    frame(p_eps, paste("Field", year)) + ggplot2::theme(strip.text = ggplot2::element_blank()),
    frame(p_dens, paste("Density", year)),
    p_idx,
    nrow = 1, rel_widths = c(1, 1, 1, 1, 1.25), align = "h", axis = "tb"
  )
}

# Sensitivity refits -----------------------------------------------------------------------

#' Sensitivity refits against the index fitted to all data, each divided by its mean.
plot_deck_sensitivity <- function(ncol = 3, base_size = 16) {
  variants <- c("coastal-sq2", "major-series", "offset", "gear-width-door", "fishable-threshold", "survey-dispersion",
                "distance-smooth", "min-distance-0.5")
  sens <- purrr::compact(stats::setNames(lapply(variants, function(v) read_report_cache(rep_ctx, paste0("sens-", v))), variants))
  if (!length(sens)) stop("No sensitivity caches in ", rep_ctx$rep_dir, ".")
  plot_sensitivity_refits(sens, ncol = ncol, base_size = base_size) + deck_theme(base_size) +
    ggplot2::theme(legend.position = "bottom", strip.background = ggplot2::element_rect(fill = "transparent", colour = NA))
}

#' Predicted density averaged over the years for every model, side by side.
plot_deck_mean_maps <- function(base_size = 16) {
  purrr::map(names(rep_ctx$products), ~ plot_deck_density(.x, base_size = base_size, title = .x)) |>
    cowplot::plot_grid(plotlist = _, nrow = 1)
}

#' Final-model total biomass indices with IID fields and a year factor (the SPiCT structure) and
#' with smoothed fields, each divided by its mean, with 95 % confidence bands.
plot_deck_iid_smoothed <- function(base_size = 18) {
  prods <- rep_ctx$products
  labs <- names(prods)[grepl("^Total biomass", names(prods))]
  idx <- purrr::map_dfr(labs, function(l) {
    x <- rep_cache(paste0("post-", prods[[l]]$file))$index
    m <- mean(x$est)
    tibble::tibble(model = l, year = x$year, est = x$est / m, lwr = x$lwr / m, upr = x$upr / m)
  })
  ggplot2::ggplot(idx, ggplot2::aes(year, est, colour = model, fill = model)) +
    ggplot2::geom_ribbon(ggplot2::aes(ymin = lwr, ymax = upr), alpha = 0.2, colour = NA) +
    ggplot2::geom_line(linewidth = 1.1) +
    ggplot2::scale_colour_manual(values = c("#0072B2", "#E69F00"), aesthetics = c("colour", "fill")) +
    ggplot2::labs(x = "Year", y = "Index / series mean", colour = NULL, fill = NULL) +
    deck_theme(base_size) +
    ggplot2::theme(legend.position = "bottom")
}
