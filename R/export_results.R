# Export the report results to plain CSV files in data/results/<species>/.
#
# Reads the report caches in data/output/<species>/report/ (written by
# R/report/report_compute.R) and writes small, tracked tables: the indices,
# regional indices, fit summaries, parameters, effects, retrospective,
# leave-one-survey-out, sensitivity and survey-comparison results, plus the
# predicted density grid of each product. Fitted model objects are not exported
# (50-200 MB each); rerun the report steps to recreate them.
#
# Usage: Rscript R/export_results.R [ling] [tusk]   (default: both species)

suppressPackageStartupMessages({
  library(dplyr)
  library(purrr)
  library(readr)
})

root <- here::here()
args <- commandArgs(trailingOnly = TRUE)
species <- if (length(args)) args else c("ling", "tusk")

#' Read a report cache, or NULL when it does not exist
read_cache <- function(dir, name) {
  f <- file.path(dir, paste0(name, ".rds"))
  if (file.exists(f)) readRDS(f) else NULL
}

#' Keep the index columns in a fixed order and add the CV of the estimate
tidy_index <- function(x) {
  x |>
    as_tibble() |>
    select(year, est, lwr, upr, log_est, se) |>
    mutate(cv = sqrt(exp(se^2) - 1))
}

#' Write a table as CSV, numbers to 8 significant digits
write_table <- function(x, dir, name) {
  if (is.null(x) || !nrow(x)) return(invisible(NULL))
  x <- mutate(x, across(where(is.double), \(v) signif(v, 8)))
  f <- file.path(dir, name)
  write_csv(x, f, na = "")
  invisible(f)
}

export_species <- function(sp) {
  in_dir <- file.path(root, "data", "output", sp, "report")
  out_dir <- file.path(root, "data", "results", sp)
  stopifnot("No report caches; run R/report/report_compute.R first" = dir.exists(in_dir))
  dir.create(file.path(out_dir, "density"), recursive = TRUE, showWarnings = FALSE)

  post_files <- list.files(in_dir, "^post-.*\\.rds$")
  post <- map(set_names(sub("^post-(.*)\\.rds$", "\\1", post_files)), \(f) read_cache(in_dir, paste0("post-", f)))
  labels <- map_chr(post, "label")

  # Indices: bias-corrected where the index-bc step has run.
  index <- imap(post, function(p, f) {
    bc <- read_cache(in_dir, paste0("index-bc-", f))
    tidy_index(bc %||% p$index) |>
      mutate(product = p$label, bias_corrected = !is.null(bc), .before = 1)
  }) |> list_rbind()
  write_table(index, out_dir, "index.csv")

  write_table(
    imap(post, \(p, f) as_tibble(p$region) |> mutate(product = p$label, .before = 1)) |> list_rbind(),
    out_dir, "index-regional.csv"
  )

  write_table(
    map(post, \(p) tibble(
      product = p$label, formula = p$formula, hauls = p$hauls, positive = p$positive,
      vertices = p$vertices, converged = p$converged, pdHess = p$pdHess,
      max_gradient = p$max_gradient, sanity_ok = p$all_ok, nll = p$nll, aic = p$aic
    )) |> list_rbind(),
    out_dir, "fit-summary.csv"
  )

  write_table(
    map(post, \(p) bind_rows(
      as_tibble(p$fixed) |> mutate(type = "fixed"),
      as_tibble(p$ran_pars) |> select(-any_of("model")) |> mutate(type = "random")
    ) |> mutate(product = p$label, .before = 1)) |> list_rbind(),
    out_dir, "parameters.csv"
  )

  write_table(
    map(post, \(p) as_tibble(p$effects) |> mutate(product = p$label, .before = 1)) |> list_rbind(),
    out_dir, "effects.csv"
  )

  # Predicted log density on the prediction grid: one cell table shared by the
  # products, and cell x year values per product (4 significant digits keep the
  # files small; the relative error of the density is below 0.1 %).
  cells <- post[[1]]$pred |>
    as_tibble() |>
    distinct(X, Y, depth, division) |>
    arrange(Y, X) |>
    mutate(cell = row_number(), .before = 1)
  write_csv(cells, file.path(out_dir, "density", "grid-cells.csv.gz"), na = "")
  iwalk(post, function(p, f) {
    p$pred |>
      as_tibble() |>
      inner_join(cells, by = c("X", "Y", "depth", "division")) |>
      transmute(cell, year, log_density = signif(est, 4)) |>
      arrange(year, cell) |>
      write_csv(file.path(out_dir, "density", paste0(f, ".csv.gz")), na = "")
  })

  retro <- map(set_names(names(post)), \(f) read_cache(in_dir, paste0("retro-", f))) |> compact()
  write_table(
    imap(retro, \(r, f) imap(unclass(r), \(peel, nm) tidy_index(peel$index) |>
      mutate(product = labels[[f]], peel = as.integer(sub("^peel ([0-9]+):.*", "\\1", nm)), .before = 1)) |>
      list_rbind()) |> list_rbind(),
    out_dir, "retro.csv"
  )

  loso <- read_cache(in_dir, "loso")
  if (!is.null(loso)) {
    write_table(
      as_tibble(loso$index) |> select(survey = id, year, est, lwr, upr, log_est, se, ratio),
      out_dir, "loso-index.csv"
    )
    write_table(
      as_tibble(loso$influence) |>
        mutate(id_years = map_chr(id_years, \(y) paste(y, collapse = " "))) |>
        rename(survey = id),
      out_dir, "loso-influence.csv"
    )
  }

  sens <- list.files(in_dir, "^sens-.*\\.rds$") |>
    map(\(f) readRDS(file.path(in_dir, f)))
  write_table(
    map(sens, \(s) tidy_index(s$index) |>
      mutate(variant = s$variant, label = s$label, product = s$product, .before = 1)) |>
      list_rbind(),
    out_dir, "sensitivity-index.csv"
  )
  write_table(
    map(sens, \(s) tibble(
      variant = s$variant, label = s$label, product = s$product, removed_hauls = s$removed,
      sanity_ok = s$all_ok, delta_aic = s$delta_aic %||% NA_real_
    )) |> list_rbind(),
    out_dir, "sensitivity-summary.csv"
  )

  surveys <- read_cache(in_dir, "surveys")
  if (!is.null(surveys)) {
    write_table(as_tibble(surveys$index), out_dir, "survey-comparison-index.csv")
    write_table(
      as_tibble(surveys$settings) |> mutate(across(where(is.list), \(v) map_chr(v, toString))),
      out_dir, "survey-comparison-settings.csv"
    )
  }

  influence <- read_cache(in_dir, "influence")
  if (!is.null(influence)) {
    write_table(as_tibble(influence$cruise_screen), out_dir, "cruise-screen.csv")
    write_table(
      as_tibble(influence$cruise$influence) |>
        mutate(across(where(is.list), \(v) map_chr(v, \(y) paste(y, collapse = " ")))),
      out_dir, "cruise-influence.csv"
    )
  }

  # The specification stamp identifies the model and data behind the results
  # (no dates or commit hashes, so an unchanged export gives identical files).
  jsonlite::write_json(
    list(species = sp, specification = read_cache(in_dir, "spec-stamp")),
    file.path(out_dir, "spec.json"), auto_unbox = TRUE, pretty = TRUE, digits = NA
  )

  message(sp, ": ", length(list.files(out_dir, recursive = TRUE)), " files in ", out_dir)
}

walk(species, export_species)
