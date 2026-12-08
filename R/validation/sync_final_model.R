# Write the model selection's decisions into config.yaml (FINAL_MODEL, MESH_CUTOFF_KM, the
# smoothed-index structure and GRID_KM of one species), so that the report can follow the
# selection without a manual step.
#   Rscript R/validation/sync_final_model.R <species>
# Reads data/output/<species>/selection/{decisions.rds, stage-grid.rds}. Only the value of each
# setting line is replaced; comments and layout of config.yaml are kept. Every change is
# printed, and the script ends with "SYNC DONE". Decisions the report cannot apply (barrier
# mesh, separate positive-component terms, no year factor) are reported and left out.
args <- commandArgs(trailingOnly = TRUE)
index_species <- args[[1]]
suppressMessages(source(here::here("R", "0_setup.R")))

sel_dir <- file.path(here::here(cfg$OUTPUT_DIR), "selection")
d <- readRDS(file.path(sel_dir, "decisions.rds"))
yaml_vec <- function(x) {
  x <- unlist(x)
  if (length(x) == 1L) paste0('"', x, '"') else paste0("[", paste0('"', x, '"', collapse = ", "), "]")
}
family_name <- function(x) sub("_poisson$", "_poisson_link", x)
problems <- c(
  if (isTRUE(d$barrier)) "barrier mesh selected; the report has no barrier mesh",
  if (!is.null(d$positive_terms)) "separate positive-component terms selected; the report uses one formula",
  if (!isTRUE(d$year)) "model without a year factor selected; the SPiCT index needs it"
)

new <- list(
  MESH_CUTOFF_KM = format(as.numeric(d$mesh_km)),
  TERMS = paste0("[", paste0('"', unlist(d$terms), '"', collapse = ", "), "]"),
  FAMILY = paste0('"', family_name(d$family), '"'),
  SPATIAL = yaml_vec(d$spatial),
  SPATIOTEMPORAL = yaml_vec(d$spatiotemporal),
  ANISOTROPY = tolower(as.character(isTRUE(d$anisotropy)))
)

# Grid: the coarsest grid whose index stays within 1 % of the 5 km index (terminal year, mean of
# the last five years, MARD), the rule of the validate document; the current GRID_KM is kept
# while it passes.
grid_km <- NULL
gf <- file.path(sel_dir, "stage-grid.rds")
if (file.exists(gf)) {
  gi <- readRDS(gf)$index
  ref <- gi[gi$grid_km == min(gi$grid_km), c("year", "est")]
  names(ref)[2] <- "ref"
  last <- max(gi$year)
  tab <- merge(gi, ref, by = "year") |>
    dplyr::mutate(r = est / ref - 1) |>
    dplyr::group_by(grid_km) |>
    dplyr::summarise(terminal = r[year == last], rho = mean(r[year > last - 5]),
                     mard = mean(abs(r)), .groups = "drop") |>
    dplyr::mutate(stable = abs(terminal) <= 0.01 & abs(rho) <= 0.01 & mard <= 0.01)
  print(as.data.frame(tab))
  grid_km <- if (isTRUE(tab$stable[tab$grid_km == cfg$GRID_KM])) cfg$GRID_KM else max(tab$grid_km[tab$stable])
}

lock <- here::here("config.yaml.lock")
# A lock older than 10 minutes was left by a killed run: the edit itself takes seconds.
while (!dir.create(lock, showWarnings = FALSE)) {
  age <- difftime(Sys.time(), file.mtime(lock), units = "mins")
  if (!is.na(age) && age > 10) unlink(lock, recursive = TRUE) else Sys.sleep(2)
}
on.exit(unlink(lock, recursive = TRUE), add = TRUE)
path <- here::here("config.yaml")
lines <- readLines(path, encoding = "UTF-8")
start <- grep(paste0("^  ", index_species, ":\\s*$"), lines)
nxt <- grep("^  [a-z]+:\\s*$|^[A-Z_]+:", lines)
end <- min(c(nxt[nxt > start], length(lines) + 1)) - 1
fm <- grep("^    FINAL_MODEL:", lines)
fm <- fm[fm > start & fm <= end]
changes <- character()
set_value <- function(i, value) {
  m <- regmatches(lines[i], regexec("^(\\s*[A-Z_]+:\\s*)([^#]*?)(\\s*#.*)?$", lines[i]))[[1]]
  if (trimws(m[3]) != value) {
    changes <<- c(changes, paste0(trimws(m[2]), " ", trimws(m[3]), " -> ", value))
    lines[i] <<- paste0(m[2], value, if (nzchar(m[4])) m[4] else "")
  }
}
for (k in names(new)) {
  i <- grep(paste0("^      ", k, ":"), lines)
  i <- i[i > fm & i <= end]
  if (length(i) != 1L) stop("FINAL_MODEL$", k, " not found for ", index_species)
  set_value(i, new[[k]])
}
# How swept area enters: "offset" if a catch + offset candidate was selected in the family
# stage, otherwise "density" (read by report_effort()).
eff <- paste0('"', if (isTRUE(d$offset)) "offset" else "density", '"')
i <- grep("^      EFFORT:", lines); i <- i[i > fm & i <= end]
if (length(i) == 1L) set_value(i, eff) else {
  lines <- append(lines, paste0("      EFFORT: ", eff, "                # family stage: density or catch + offset"), after = fm)
  changes <- c(changes, paste0("FINAL_MODEL EFFORT -> ", eff))
  end <- end + 1
}
i <- grep("^    MESH_CUTOFF_KM:", lines); i <- i[i > start & i < fm]
if (length(i) == 1L) set_value(i, new$MESH_CUTOFF_KM)

# Smoothed index: species-level SMOOTHED_* override the shared values when they differ.
if (!is.null(d$smoothed)) {
  for (k in c("SPATIAL", "SPATIOTEMPORAL")) {
    key <- paste0("SMOOTHED_", k)
    val <- yaml_vec(d$smoothed[[tolower(k)]])
    shared <- yaml_vec(yaml::read_yaml(path)[[key]])
    i <- grep(paste0("^    ", key, ":"), lines); i <- i[i > start & i <= end]
    if (length(i) == 1L) set_value(i, val) else if (val != shared) {
      lines <- append(lines, paste0("    ", key, ": ", val, "  # selected in the fields stage"), after = fm - 1)
      changes <- c(changes, paste0(key, " (species) -> ", val))
      fm <- fm + 1; end <- end + 1
    }
  }
}
if (!is.null(grid_km) && grid_km != cfg$GRID_KM) {
  i <- grep("^    GRID_KM:", lines); i <- i[i > start & i <= end]
  if (length(i) == 1L) set_value(i, format(grid_km)) else {
    lines <- append(lines, paste0("    GRID_KM: ", grid_km, "  # selected in the grid stage"), after = fm - 1)
    changes <- c(changes, paste0("GRID_KM (species) -> ", grid_km))
  }
}
writeLines(lines, path, useBytes = TRUE)
cat("Species:", index_species, "\n")
cat("Decisions:", new$MESH_CUTOFF_KM, "km;", new$TERMS, new$FAMILY, new$SPATIAL, new$SPATIOTEMPORAL,
    "anisotropy", new$ANISOTROPY, "effort", eff, "\n")
cat(if (length(changes)) paste("CHANGED:", changes, collapse = "\n") else "config.yaml already matches the selection", "\n")
if (length(problems)) cat(paste("NOT APPLIED:", problems, collapse = "\n"), "\n")
cat("SYNC DONE\n")
