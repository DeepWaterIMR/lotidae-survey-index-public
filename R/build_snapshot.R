# Write the public data snapshot (data/snapshot/) from the compiled data in data/output/ and
# the polygons in data/source/. Run on the laptop after the survey-selection documents, then
# run tools/public-mirror/check_snapshot.R and commit data/snapshot/.
#   Rscript R/build_snapshot.R
source(here::here("R", "snapshot_functions.R"))
write_snapshot()
message("Snapshot written to data/snapshot/")
