#!/usr/bin/env bash
# Block-size sensitivity of the model selection: rerun the selection stages (mesh -> family) with
# CV blocks of <block_km> in data/output/<species>/selection-cv<block_km>km, reusing the full-data
# fits of the main selection where a stage's candidates are identical, and compare the decisions
# with the main selection. Run after the main selection has finished.
#   RENDER_LD_LIBRARY_PATH="$LD_LIBRARY_PATH" screen -dmS blocks R/validation/run_block_sensitivity.sh <species> <block_km> [cv_workers] [cv_parallel]
# Logs: logs/validate/<species>-selection-cv<km>km/status.log; comparison:
# logs/validate/block-comparison-<species>-<km>km.txt (and .rds).
set -u
cd "$(dirname "$0")/../.."
sp="$1"; km="$2"; W="${3:-10}"; P="${4:-3}"
export SELECTION_DIR="selection-cv${km}km" CV_BLOCK_KM="$km"
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
[ -n "${RENDER_LD_LIBRARY_PATH:-}" ] && export LD_LIBRARY_PATH="$RENDER_LD_LIBRARY_PATH"
export RENDER_LD_LIBRARY_PATH="${LD_LIBRARY_PATH:-}"
L="logs/validate/$sp-$SELECTION_DIR"; mkdir -p "$L"
[ -f "data/output/$sp/selection/stage-family.rds" ] || { echo "main selection of $sp not finished" | tee -a "$L/status.log"; exit 1; }
# Seed each stage just before it runs: the candidates of a stage depend on the decisions so far.
export SEED_FROM_MAIN=1
R/validation/run_species.sh "$sp" "$W" "$P"
out="logs/validate/block-comparison-$sp-${km}km"
Rscript -e "source(here::here('R/validation/stage_lib.R')); x <- compare_selections('$sp', c('selection', '$SELECTION_DIR')); saveRDS(x, '$out.rds'); options(width = 200); print(as.data.frame(x), row.names = FALSE)" > "$out.txt" 2>&1
echo "$(date '+%F %T') comparison written to $out.txt" | tee -a "$L/status.log"
