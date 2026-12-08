# Restore the public data snapshot (data/snapshot/) into data/output/<species>/ and data/source/,
# so that the data document (<sp>-3-data.qmd) and the model steps run without the IMR Biotic
# database. Existing files are kept unless --overwrite is given.
#   Rscript R/load_snapshot.R [--overwrite]
source(here::here("R", "snapshot_functions.R"))
load_snapshot(overwrite = "--overwrite" %in% commandArgs(trailingOnly = TRUE))
message("Snapshot restored into data/output/ and data/source/")
