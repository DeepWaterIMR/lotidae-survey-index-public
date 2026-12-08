# landings_by_area.R — Norwegian landings of a species by ICES area from the IMR sales-note
# (landings) API, for the stock-structure slide of the benchmark presentations.
#
# Usage (project root, IMR intranet, UTF-8 locale):
#   LANG=en_US.UTF-8 Rscript docs/benchmark/presentations/R/landings_by_area.R ling [first_year] [last_year]
#
# Writes data/output/<species>/landings-by-area.rds: year x FDIR main area x ICES area with
# round weight in tonnes. Only these annual aggregates are kept; the sales notes themselves
# identify vessels and buyers and are never saved. Years already in the file are skipped, so
# an interrupted run resumes. Delete the file to download everything again.
#
# FDIR main areas (hovedomraader f.o.m. 2018, Fiskeridirektoratet WFS, data/source/FDIR_areas/)
# are assigned to the ICES division they overlap most (data/source/ICES_Areas_BES/). Every
# 2018 main area lies at least 94 % in one ICES subarea. Sales notes before 2018 use the older
# main-area system; their codes are mapped with the same table (see the note in the deck).

args <- commandArgs(trailingOnly = TRUE)
arg <- function(i, default) if (length(args) >= i) args[[i]] else default
index_species <- arg(1, "ling")
source(here::here("R", "0_setup.R"))
# downloadLandings() reads the lazy-loaded FDIRcodes, which needs the package attached.
suppressPackageStartupMessages(library(RstoxUtils))

first_year <- as.integer(arg(2, 2005))
last_year <- as.integer(arg(3, cfg$LAST_YEAR %||% (as.integer(format(Sys.Date(), "%Y")) - 1L)))
fdir_name <- c(ling = "Lange", tusk = "Brosme")[[index_species]]
out_file <- here::here(cfg$OUTPUT_DIR, "landings-by-area.rds")

# Main area -> ICES division by largest overlap ------------------------------------------
main_area_ices <- function() {
  sf::sf_use_s2(FALSE)
  on.exit(sf::sf_use_s2(TRUE))
  main <- sf::st_read(here::here("data/source/FDIR_areas/hovedomraader_fom_2018.gpkg"), quiet = TRUE) |>
    sf::st_make_valid()
  ices <- sf::st_read(here::here(cfg$ICES_AREAS_FILE), quiet = TRUE) |>
    sf::st_make_valid() |>
    dplyr::mutate(ices_division = paste(SubArea, Division, sep = "."), ices_subarea = SubArea)
  suppressWarnings(sf::st_intersection(main["havomr"], ices[c("ices_division", "ices_subarea")])) |>
    dplyr::mutate(area = as.numeric(sf::st_area(sf::st_transform(geom, 3035)))) |>
    sf::st_drop_geometry() |>
    dplyr::group_by(main_area = as.integer(havomr), ices_division, ices_subarea) |>
    dplyr::summarise(area = sum(area), .groups = "drop") |>
    dplyr::group_by(main_area) |>   # one ICES area per main area: the one it overlaps most
    dplyr::slice_max(area, n = 1, with_ties = FALSE) |>
    dplyr::ungroup() |>
    dplyr::select(-area)
}

# Download one year at a time and keep only the aggregate --------------------------------
year_landings <- function(year) {
  message("Downloading ", fdir_name, " ", year)
  # returned_data = "summary" alone returns a list of columns for one year; take $summary.
  sn <- downloadLandings(fdir_name, years = year)$summary
  dplyr::summarise(sn, tonnes = sum(weight, na.rm = TRUE) / 1000,
                   .by = c(year, main_area))
}

# Annual totals by main area; the ICES columns are joined afresh on every run, so a changed
# lookup reaches the saved years without downloading them again. (Until 2026-12-04 the lookup
# had one row per main area and ICES division, which counted main areas spanning two divisions
# twice; distinct() below repairs files written then.)
lookup <- main_area_ices()
stopifnot(!anyDuplicated(lookup$main_area))
old <- if (file.exists(out_file)) {
  dplyr::distinct(readRDS(out_file), year, main_area, tonnes, species, downloaded)
} else NULL
todo <- setdiff(first_year:last_year, old$year)
save_landings <- function(x) {
  dplyr::left_join(x, lookup, by = "main_area") |>
    dplyr::arrange(year, main_area) |>
    saveRDS(out_file)
}

for (y in todo) {
  res <- tryCatch(year_landings(y), error = function(e) {
    message("Year ", y, " failed: ", conditionMessage(e))
    NULL
  })
  if (is.null(res)) next
  res <- dplyr::mutate(res, species = index_species, downloaded = Sys.Date())
  old <- dplyr::bind_rows(old, res)
  save_landings(old) # after every year, so an interrupted run keeps what it has
}
if (!is.null(old)) save_landings(old)
message("Done: ", out_file)
