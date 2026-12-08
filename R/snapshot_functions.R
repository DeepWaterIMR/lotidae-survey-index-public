# Public data snapshot: the compiled survey data and polygons read by the data document
# (<sp>-3-data.qmd) and the model steps, written to data/snapshot/ (tracked, licensed NLOD)
# and restored into data/output/ and data/source/, where the documents expect them. Tables are
# gzipped CSV files with a column specification; doubles have up to 17 significant digits.
# Restored tables have the original classes, NAs and values, but a double can differ in its
# last bit (relative 1e-16), because R's decimal parsing is not correctly rounded on every
# platform (it differs between Apple Silicon and x86-64 Linux).

snapshot_species <- c("ling", "tusk")

#' Column specification of a data frame
#'
#' @param df Data frame.
#' @return Tibble with `table_class`, `column`, `class` and `tzone` (POSIXct only).
column_spec <- function(df) {
  tibble::tibble(
    table_class = paste(class(df), collapse = "/"),
    column = names(df),
    class = vapply(df, function(x) class(x)[1], character(1)),
    tzone = vapply(df, function(x) attr(x, "tzone") %||% NA_character_, character(1))
  )
}

#' Write a data frame as gzipped CSV and its column specification
#'
#' @param df Data frame.
#' @param path Path of the `.csv.gz` file; the specification goes to `<path>-columns.csv`.
write_snapshot_table <- function(df, path) {
  spec <- column_spec(df)
  df <- dplyr::mutate(df,
                      dplyr::across(dplyr::where(~ inherits(.x, "POSIXct")),
                                    ~ format(.x, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")),
                      dplyr::across(dplyr::where(is.double) & !dplyr::where(~ inherits(.x, "Date")),
                                    exact_character))
  readr::write_csv(df, path, na = "NA")
  readr::write_csv(spec, sub("\\.csv\\.gz$", "-columns.csv", path), na = "NA")
}

#' Shortest decimal text (15-17 significant digits) that reads back as the same double here
#'
#' @param x Numeric vector.
#' @return Character vector (NA stays NA).
exact_character <- function(x) {
  ok <- is.finite(x)
  out <- rep(NA_character_, length(x))
  out[ok] <- trimws(formatC(x[ok], digits = 15, format = "g"))
  for (d in 16:17) {
    redo <- which(ok)[as.numeric(out[ok]) != x[ok]]
    out[redo] <- trimws(formatC(x[redo], digits = d, format = "g"))
  }
  out[!ok & !is.na(x)] <- as.character(x[!ok & !is.na(x)])  # Inf, -Inf
  out
}

#' Read a snapshot table back with its original column classes
#'
#' @param path Path of the `.csv.gz` file.
#' @return Data frame with the original table class.
read_snapshot_table <- function(path) {
  spec <- readr::read_csv(sub("\\.csv\\.gz$", "-columns.csv", path), col_types = "cccc",
                          na = "NA", progress = FALSE)
  # Doubles are read as text and converted by base R, whose conversion is correctly rounded.
  readers <- c(character = "c", integer = "i", numeric = "c", logical = "l", Date = "D",
               POSIXct = "c")
  if (!all(spec$class %in% names(readers)))
    stop("Unsupported column class in ", path, ": ",
         paste(setdiff(spec$class, names(readers)), collapse = ", "))
  df <- readr::read_csv(path, col_types = paste(readers[spec$class], collapse = ""),
                        na = "NA", trim_ws = FALSE, progress = FALSE)
  df <- as.data.frame(df)
  for (i in which(spec$class == "numeric")) df[[i]] <- as.numeric(df[[i]])
  for (i in which(spec$class == "POSIXct")) {
    df[[i]] <- as.POSIXct(df[[i]], format = "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
    attr(df[[i]], "tzone") <- spec$tzone[i]
  }
  class(df) <- strsplit(spec$table_class[1], "/", fixed = TRUE)[[1]]
  df
}

#' Remove database-wide records from the compile metadata
#'
#' The metadata of the survey-selection step hold tables read from the whole database (positive
#' hauls of all nations within the map limits, tow distances of all valid hauls). Steps 3-6 do
#' not need them; the snapshot keeps only counts from them. The length-weight plot keeps its
#' data but drops the environment it was built in.
#'
#' @param meta List from `compile-metadata.rds`.
#' @return The sanitised list.
sanitise_metadata <- function(meta) {
  meta$positive_observations <- dplyr::select(meta$positive_observations, startyear, inside)
  meta$distance_check <- NULL
  meta$lw_plot@plot_env <- new.env(parent = globalenv())
  meta$snapshot_note <- paste("Public snapshot: positive_observations reduced to startyear and",
                              "inside; distance_check removed (database-wide records).")
  meta
}

#' Write the public data snapshot from data/output/ and data/source/
#'
#' @param root Project root.
#' @param species Species slugs.
write_snapshot <- function(root = here::here(), species = snapshot_species) {
  snap <- file.path(root, "data", "snapshot")
  for (sp in species) {
    out <- file.path(root, "data", "output", sp)
    dir.create(file.path(snap, sp), recursive = TRUE, showWarnings = FALSE)
    for (tab in c("compiled-data", "length-data", "landings-by-area")) {
      write_snapshot_table(readRDS(file.path(out, paste0(tab, ".rds"))),
                           file.path(snap, sp, paste0(tab, ".csv.gz")))
    }
    saveRDS(sanitise_metadata(readRDS(file.path(out, "compile-metadata.rds"))),
            file.path(snap, sp, "compile-metadata.rds"))
    file.copy(file.path(root, "data", "source", paste0(sp, "-prediction-region.gpkg")),
              file.path(snap, sp, "prediction-region.gpkg"), overwrite = TRUE)
  }
  dir.create(file.path(snap, "source", "ICES_Areas_BES"), recursive = TRUE, showWarnings = FALSE)
  file.copy(file.path(root, "data", "source", "regions.gpkg"),
            file.path(snap, "source", "regions.gpkg"), overwrite = TRUE)
  file.copy(file.path(root, "data", "source", "ICES_Areas_BES", "ICES_Areas_BES.gpkg"),
            file.path(snap, "source", "ICES_Areas_BES", "ICES_Areas_BES.gpkg"), overwrite = TRUE)
  invisible(snap)
}

#' Restore the snapshot into data/output/ and data/source/
#'
#' @param root Project root.
#' @param species Species slugs.
#' @param overwrite Replace existing files.
load_snapshot <- function(root = here::here(), species = snapshot_species, overwrite = FALSE) {
  snap <- file.path(root, "data", "snapshot")
  src <- file.path(root, "data", "source")
  copy <- function(from, to) {
    dir.create(dirname(to), recursive = TRUE, showWarnings = FALSE)
    if (overwrite || !file.exists(to)) file.copy(from, to, overwrite = TRUE)
  }
  for (sp in species) {
    out <- file.path(root, "data", "output", sp)
    dir.create(out, recursive = TRUE, showWarnings = FALSE)
    for (tab in c("compiled-data", "length-data", "landings-by-area")) {
      target <- file.path(out, paste0(tab, ".rds"))
      if (overwrite || !file.exists(target))
        saveRDS(read_snapshot_table(file.path(snap, sp, paste0(tab, ".csv.gz"))), target)
    }
    copy(file.path(snap, sp, "compile-metadata.rds"), file.path(out, "compile-metadata.rds"))
    copy(file.path(snap, sp, "prediction-region.gpkg"),
         file.path(src, paste0(sp, "-prediction-region.gpkg")))
  }
  copy(file.path(snap, "source", "regions.gpkg"), file.path(src, "regions.gpkg"))
  copy(file.path(snap, "source", "ICES_Areas_BES", "ICES_Areas_BES.gpkg"),
       file.path(src, "ICES_Areas_BES", "ICES_Areas_BES.gpkg"))
  invisible(TRUE)
}
