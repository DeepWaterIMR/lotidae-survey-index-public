#!/usr/bin/env bash
# Block-size sensitivity for both species in turn (see run_block_sensitivity.sh), unattended:
#   RENDER_LD_LIBRARY_PATH="$LD_LIBRARY_PATH" screen -dmS blocks R/validation/run_block_sensitivity_all.sh <block_km> [cv_workers] [cv_parallel]
# Summary log: logs/validate/block-sensitivity-<km>km.log
cd "$(dirname "$0")/../.."
km="${1:-100}"; W="${2:-10}"; P="${3:-3}"
LOG="logs/validate/block-sensitivity-${km}km.log"; mkdir -p logs/validate
echo "$(date '+%F %T') start (commit $(git rev-parse --short HEAD))" >> "$LOG"
for sp in ling tusk; do
  R/validation/run_block_sensitivity.sh "$sp" "$km" "$W" "$P"
  echo "$(date '+%F %T') $sp exit $?: $(tail -n 1 "logs/validate/$sp-selection-cv${km}km/status.log")" >> "$LOG"
done
echo "$(date '+%F %T') ALL DONE" >> "$LOG"
