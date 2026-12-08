# docs/render.R — render all model documents and refresh outputs end-to-end.
#
# This is a FULL rebuild and is SLOW. The same discipline as index-render applies:
#   1. Code-review changed chunks before running.
#   2. Prefer running individual documents in a screen session with a log in logs/
#      (see the index-render skill) rather than this whole script interactively.
#   3. After the first successful build, flip the compute toggles in each qmd to FALSE so
#      re-renders load cached objects from data/output/ instead of refitting.
#
# Usage (from the project root):
#   Rscript docs/render.R            # render everything
#   Rscript docs/render.R data       # render only the data documents
#   Rscript docs/render.R fit        # fit | validate | report | summary

args  <- commandArgs(trailingOnly = TRUE)
stage <- if (length(args)) args[[1]] else "all"

if (!requireNamespace("quarto", quietly = TRUE))
  stop("The 'quarto' package is required: install.packages('quarto')")
if (!requireNamespace("yaml", quietly = TRUE))
  stop("The 'yaml' package is required: install.packages('yaml')")

cfg  <- yaml::read_yaml("config.yaml", eval.expr = FALSE)
species <- if (length(args) > 1) args[-1] else names(cfg$SPECIES_SETTINGS)
region_slug <- if (!is.null(cfg$REGION_SLUG)) cfg$REGION_SLUG else "all"
docs_dir <- if (!is.null(cfg$DOCS_DIR)) cfg$DOCS_DIR else "docs"

dir.create("logs", showWarnings = FALSE)

render <- function(path) {
  if (!file.exists(path)) { message("skip (missing): ", path); return(invisible()) }
  message("Rendering: ", path)
  quarto::quarto_render(path)
}

# Usage: Rscript docs/render.R <stage> [ling|tusk ...]
# Order of the documents (each reads what the earlier ones wrote):
#   data      <sp>-2-survey-selection (compiles the data; laptop with the Biotic database),
#             <sp>-3-data, then 0-stock-background (reads both species' length data)
#   fit       <sp>-4-fit (base fit and prediction grid used by the selection)
#   validate  <sp>-5-validate and <sp>-5b-block-comparison (read the selection caches of R/validation or R/hpc/slurm)
#   report    <sp>-6-report (reads the caches of R/report/run_report.sh)
#   summary   <sp>-1-summary (reads the report caches, so it comes last)
# The selection and the report computations are not run here: run them on the server first.
run_stage <- function(st) stage %in% c("all", st)
for (slug in species) {
  if (run_stage("data")) {
    for (part in c("2-survey-selection", "3-data"))
      render(file.path(docs_dir, "data", paste0(slug, "-", part, ".qmd")))
  }
}
if (run_stage("data")) render(file.path(docs_dir, "background", "0-stock-background.qmd"))
for (slug in species) {
  if (run_stage("fit"))      render(file.path(docs_dir, "sdmtmb", "fit", paste0(slug, "-4-fit.qmd")))
  if (run_stage("validate")) render(file.path(docs_dir, "sdmtmb", "validation", paste0(slug, "-5-validate.qmd")))
  if (run_stage("validate") && all(dir.exists(file.path("data", "output", slug, c("selection-cvrange", "selection-cv100km"))))) {
    render(file.path(docs_dir, "sdmtmb", "validation", paste0(slug, "-5b-block-comparison.qmd")))
  }
  if (run_stage("report"))   render(file.path(docs_dir, "sdmtmb", slug, paste0(slug, "-6-report.qmd")))
  if (run_stage("summary"))  render(file.path(docs_dir, "data", paste0(slug, "-1-summary.qmd")))
}

message("Done: ", stage)
