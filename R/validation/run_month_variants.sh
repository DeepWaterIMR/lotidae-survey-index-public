#!/usr/bin/env bash
# Month-effect variants of the final model (R/validation/month_variants.R): full-data fits and
# cross-validation of every variant for the fishable and total products, then the summary table.
# Run on the server in a screen session; one log per job in logs/month-variants/<species>/.
#
#   R/validation/run_month_variants.sh <species> [parallel_cv_jobs] [workers_per_cv]
#   screen -dmS month-variants env RENDER_LD_LIBRARY_PATH="$LD_LIBRARY_PATH" R/validation/run_month_variants.sh tusk
set -u
sp=${1:?species}
par=${2:-3}
workers=${3:-10}
cd "$(dirname "$0")/../.."
export PATH=/opt/rh/gcc-toolset-14/root/usr/bin:$PATH
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 OMP_NUM_THREADS=1
# screen drops LD_LIBRARY_PATH (GDAL for sf): start it with RENDER_LD_LIBRARY_PATH="$LD_LIBRARY_PATH".
[ -n "${RENDER_LD_LIBRARY_PATH:-}" ] && export LD_LIBRARY_PATH="$RENDER_LD_LIBRARY_PATH"
log=logs/month-variants/$sp
mkdir -p "$log"
variants="final no-month month-coastal yday-coastal"

job() {  # product variant phase
  Rscript R/validation/run_month_variant.R "$sp" "$1" "$2" "$3" "$workers" > "$log/$1-$2-$3.log" 2>&1
  local rc=$?
  echo "$(date '+%F %T') $1 $2 $3 exit $rc" >> "$log/status.log"
}
export -f job
export sp workers log

echo "$(date '+%F %T') start" >> "$log/status.log"
# Full-data fits, all at once (one core each), beside the cross-validations: fishable first.
for p in fishable total; do for v in $variants; do echo "$p $v fit"; done; done |
  xargs -P 8 -L 1 bash -c 'job "$0" "$1" "$2"' &
fits=$!
for p in fishable total; do for v in $variants; do echo "$p $v cv"; done; done |
  xargs -P "$par" -L 1 bash -c 'job "$0" "$1" "$2"'
wait $fits
Rscript R/validation/run_month_variant.R "$sp" assemble > "$log/assemble.log" 2>&1
rc=$?
echo "$(date '+%F %T') done (assemble exit $rc)" >> "$log/status.log"
