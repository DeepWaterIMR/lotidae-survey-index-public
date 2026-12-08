# Leave-one-out refits of the fishable biomass (IID) index for the units that carry the most
# fishable catch in the last years (reviewer question, WKBMSYSPiCT5 2026: what drives the rise
# of the tusk fishable index in the last two years?).
#
#   Rscript R/report/run_fishable_drivers.R <species> <cruise|haul> [n_years] [n_hauls] [n_workers]
#
# cruise: every cruise of the last `n_years` years (default 2) with at least 2 % of its year's
#   summed fishable density; haul: the `n_hauls` hauls (default 5) with the largest share of
#   each of those years. Each unit is left out in turn and the fishable model refitted with the
#   same specification and mesh (report_leave_out()). Writes
#   data/output/<species>/report/fishable-drivers-<cruise|haul>.rds with the selection table
#   (`screen`) and the leave-out object (`leave_out`). Run on the server in a screen session.
a <- commandArgs(trailingOnly = TRUE)
index_species <- a[1]
unit <- match.arg(a[2], c("cruise", "haul"))
n_years <- if (length(a) >= 3) as.integer(a[3]) else 2L
n_hauls <- if (length(a) >= 4) as.integer(a[4]) else 5L
n_workers <- if (length(a) >= 5) as.integer(a[5]) else 10L

source(here::here("R", "0_setup.R"))
suppressPackageStartupMessages(library(sdmTMBexperiments))
source(here::here("R", "report_helpers.R"))
source(here::here("R", "compile_functions.R"))
source(here::here("R", "report", "report_lib.R"))
message("sdmTMBexperiments ", packageVersion("sdmTMBexperiments"), "; fishable drivers by ", unit, "; ", Sys.time())

ctx <- report_context(cfg, out_dir, dt_crs)
report_check_stamp(ctx, cfg)
grid <- report_grid(ctx, cfg, dt_crs)
label <- names(ctx$products)[vapply(ctx$products, `[[`, "", "file") == "fishable-iid"]
if (length(label) != 1) stop("No fishable-iid product in the report context.")

fit <- readRDS(report_fit_file(ctx, "fishable-iid"))
d <- fit$data
if (!"cruise_id" %in% names(d)) stop("The fishable fit data have no cruise_id column.")
d$unit_effort <- if (identical(ctx$effort, "offset")) d$swept_area else 1
years <- utils::tail(sort(unique(d$year)), n_years)

id_col <- if (unit == "cruise") "cruise_id" else "haul_id"
screen <- sdmTMBexperiments::density_share(d, value_col = "value", effort_col = "unit_effort",
                                           group_col = if (unit == "cruise") "cruise_id" else NULL) |>
  dplyr::filter(.data$year %in% years)
ids <- if (unit == "cruise") {
  screen |> dplyr::filter(.data$share >= 0.02) |> dplyr::pull(.data$cruise_id)
} else {
  screen |> dplyr::filter(.data$share_rank <= n_hauls) |> dplyr::pull(.data$haul_id)
}
ids <- unique(as.character(ids))
message("Leaving out ", length(ids), " ", unit, "s of ", paste(years, collapse = ", "), ": ", paste(ids, collapse = "; "))

lo <- report_leave_out(ctx, label, grid, id_col = id_col, ids = ids, n_workers = n_workers)
out <- list(unit = unit, years = years, product = label, screen = screen, ids = ids, leave_out = lo)
saveRDS(out, report_cache(ctx, paste0("fishable-drivers-", unit)))
message("DONE fishable drivers by ", unit, " ", Sys.time())
