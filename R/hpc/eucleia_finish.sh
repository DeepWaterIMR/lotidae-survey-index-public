#!/usr/bin/env bash
# Finish the Sigma2 selection on Eucleia without the laptop: render the ling validate document,
# wait for the tusk stages on Olivia (polling through the user's open Sigma2 connection), copy the
# tusk results back, run the tusk grid stage here (compute nodes cannot download bathymetry) and
# render the tusk validate document. Log: logs/2026-11-20_sigma2-finish/orchestrate.log
cd "$(dirname "$0")/../.."
export LD_LIBRARY_PATH="$(cat logs/.ld_library_path)" LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
L=logs/2026-11-20_sigma2-finish; mkdir -p "$L"
source R/hpc/slurm/site.sh; R=$RUN_DIR   # project folder on Sigma2 (git-ignored site settings)
log() { echo "$(date '+%F %T') $*" >> "$L/orchestrate.log"; }
s2() { S2_TIMEOUT=120 ~/.hpc-wise/bin/s2 "$@"; }

while screen -ls | grep -q "\.finish"; do sleep 60; done
# Ling grid stage and the tusk mesh decision (with the two indices that ran out of memory on Olivia).
[ -f data/output/ling/selection/stage-grid.rds ] || Rscript R/validation/assemble_stage.R ling grid final > "$L/ling-grid.log" 2>&1
log "ling grid: $(tail -n 1 "$L/ling-grid.log")"
Rscript R/hpc/mesh_index.R tusk "10 km" "15 km" > "$L/tusk-mesh-index.log" 2>&1
log "tusk mesh index: $(tail -n 1 "$L/tusk-mesh-index.log")"
MESH_ASSUMED_KM=20 Rscript R/validation/assemble_stage.R tusk mesh final > "$L/tusk-mesh.log" 2>&1
log "tusk mesh: $(grep 'Stage mesh' "$L/tusk-mesh.log")"
log "ling: rendering validate"
./render.sh docs/benchmark/sdmtmb/validation/ling-validate.qmd > "$L/ling-validate-render.log" 2>&1
log "ling validate: $(tail -n 1 "$L/ling-validate-render.log")"

while true; do
  st=$(s2 bash -c "cd $R; test -f data/output/tusk/selection/stage-family.rds && echo FAMILY; squeue --me -h -o %j | grep -c '^tusk\|sel-driv' ; grep -cE 'BUDGET|could not|assemble .* FAILED' logs/validate/tusk/status.log" 2>&1)
  rc=$?
  if [ $rc -ne 0 ]; then log "Sigma2 connection lost (rc $rc): $st; retrying in 30 min"; sleep 1800; continue; fi
  if echo "$st" | head -1 | grep -q FAMILY && [ "$(echo "$st" | sed -n 2p)" = 0 ]; then log "tusk stages done on Olivia"; break; fi
  sleep 900
done
t0=$(date +%s)
rsync -rt -e ~/.hpc-wise/bin/s2-rsh "sigma2:$R/data/output/tusk/selection/" data/output/tusk/selection/
log "tusk results copied in $(( $(date +%s) - t0 )) s"
Rscript R/hpc/rename_caches.R tusk > "$L/tusk-rename.log" 2>&1
log "tusk caches: $(grep renamed "$L/tusk-rename.log")"
s2 bash -c "cat $R/logs/validate/tusk/status.log" > "$L/tusk-status-olivia.log" 2>&1
Rscript R/validation/assemble_stage.R tusk grid final > "$L/tusk-grid.log" 2>&1
log "tusk grid: $(tail -n 1 "$L/tusk-grid.log")"
./render.sh docs/benchmark/sdmtmb/validation/tusk-validate.qmd > "$L/tusk-validate-render.log" 2>&1
log "tusk validate: $(tail -n 1 "$L/tusk-validate-render.log")"
log "ORCHESTRATE DONE"
