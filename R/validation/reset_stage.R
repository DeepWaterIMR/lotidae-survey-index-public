# Rewind the model selection of one species to the start of a stage, so that run_species.sh
# reruns that stage and every later one while the earlier stages stay cached.
#   Rscript R/validation/reset_stage.R <species> <stage>
# The decisions are restored from the previous stage's result. The results, candidate caches and
# candidate logs of the stage and the later stages are moved to an archive folder, not deleted:
# the family candidates keep their names between runs, so their caches would otherwise be reused.
a <- commandArgs(trailingOnly = TRUE)
if (length(a) != 2) stop("Usage: Rscript R/validation/reset_stage.R <species> <stage>")
sp <- a[1]
stage <- a[2]
order <- c("fields", "geometry", "fixed", "family", "grid")
k <- match(stage, order)
if (is.na(k) || k == 1) stop("Stage must be one of ", paste(order[-1], collapse = ", "))
sel_dir <- here::here("data", "output", sp, Sys.getenv("SELECTION_DIR", "selection"))
log_dir <- here::here("logs", "validate", sp)
prev <- readRDS(file.path(sel_dir, paste0("stage-", order[k - 1], ".rds")))
d <- prev$specs[[prev$carried]]
if (order[k - 1] == "fields" && !is.na(prev$smoothed %||% NA)) {
  d$smoothed <- prev$specs[[prev$smoothed]][c("year", "spatial", "spatiotemporal")]
}
stamp <- format(Sys.time(), "%Y%m%d-%H%M%S")
move <- function(files, to) {
  files <- files[file.exists(files)]
  if (!length(files)) return(0L)
  dir.create(to, recursive = TRUE, showWarnings = FALSE)
  sum(file.rename(files, file.path(to, basename(files))))
}
n <- 0L
for (st in order[k:length(order)]) {
  n <- n + move(c(list.files(sel_dir, paste0("^v-", st, "-"), full.names = TRUE),
                  list.files(sel_dir, paste0("^stage-", st, "(-shortlist)?\\.(rds|txt)$"), full.names = TRUE)),
                file.path(sel_dir, paste0("archive-", stamp)))
  n <- n + move(list.files(log_dir, paste0("^", st, "-"), full.names = TRUE),
                file.path(log_dir, paste0("archive-", stamp)))
}
saveRDS(d, file.path(sel_dir, "decisions.rds"))
cat("Decisions restored from stage '", order[k - 1], "' (carried '", prev$carried, "'); ", n,
    " files archived (archive-", stamp, ").\n", sep = "")
