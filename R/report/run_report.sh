#!/bin/bash
# Run every report computation for one species on the server, in dependency order, with one
# log per step in logs/report/<species>/. Steps whose cache exists are skipped, so a rerun
# resumes. Run in a screen session, passing LD_LIBRARY_PATH (screen drops it, and sf then
# cannot load GDAL):
#   screen -dmS report-<sp> bash -c "LD_LIBRARY_PATH='$LD_LIBRARY_PATH' R/report/run_report.sh <sp>"
# The selection, the report and the documents use the same R library (sdmTMBexperiments >= 0.1.12,
# which R/0_setup.R checks).
set -u
sp=$1
cd "$(dirname "$0")/../.."
L=logs/report/$sp; mkdir -p "$L"
C=data/output/$sp/report
# Logs of steps without a cache are from a failed earlier run; the wait loops below would read
# their "Execution halted" as a new failure, so they are removed first.
for f in "$L"/*.log; do [ -e "$f" ] || continue; [ -f "$C/$(basename "$f" .log).rds" ] || rm -f "$f"; done
run() {  # run <log name> <cache file> <args...>
  local name=$1 cache=$2; shift 2
  if [ -n "$cache" ] && [ -f "$C/$cache" ]; then echo "$(date +%T) $name: cached"; return 0; fi
  echo "$(date +%T) $name: start"
  Rscript R/report/report_compute.R "$sp" "$@" > "$L/$name.log" 2>&1
  local rc=$?
  echo "$(date +%T) $name: exit $rc"
  return $rc
}
run grid prediction-grid.rds grid || exit 1
# The three products in parallel; each post step follows its own fit.
for p in total-iid fishable-iid total-ar1; do
  ( run fit-$p fit-$p.rds fit $p && run post-$p post-$p.rds post $p && run index-bc-$p index-bc-$p.rds index-bc $p ) &
done
# The sensitivity analyses need the total biomass (IID) fit and its index.
while [ ! -f "$C/post-total-iid.rds" ]; do
  sleep 60
  if [ -f "$L/fit-total-iid.log" ] && grep -q "Execution halted" "$L/fit-total-iid.log"; then echo "total-iid fit failed"; wait; exit 1; fi
  if [ -f "$L/post-total-iid.log" ] && grep -q "Execution halted" "$L/post-total-iid.log"; then echo "total-iid post failed"; wait; exit 1; fi
done
run retro-total-iid retro-total-iid.rds retro total-iid 6 &
run surveys surveys.rds surveys 3 &
run loso loso.rds loso 7 &
for v in coastal-sq2 major-series offset gear-width-door survey-dispersion distance-smooth min-distance-0.5; do run sens-$v sens-$v.rds sens $v & done
run influence influence.rds influence 10 &
while [ ! -f "$C/post-fishable-iid.rds" ]; do
  sleep 60
  if [ -f "$L/post-fishable-iid.log" ] && grep -q "Execution halted" "$L/post-fishable-iid.log"; then break; fi
  if [ -f "$L/fit-fishable-iid.log" ] && grep -q "Execution halted" "$L/fit-fishable-iid.log"; then break; fi
done
[ -f "$C/fit-fishable-iid.rds" ] && run retro-fishable-iid retro-fishable-iid.rds retro fishable-iid 6 &
[ -f "$C/post-fishable-iid.rds" ] && run sens-fishable-threshold sens-fishable-threshold.rds sens fishable-threshold &
wait
# A failed step leaves no cache; report it instead of "ALL DONE", so that run_models.sh stops.
missing=""
for f in prediction-grid fit-total-iid fit-fishable-iid fit-total-ar1 post-total-iid post-fishable-iid \
         post-total-ar1 index-bc-total-iid index-bc-fishable-iid index-bc-total-ar1 retro-total-iid \
         retro-fishable-iid surveys loso sens-coastal-sq2 sens-major-series sens-offset \
         sens-fishable-threshold sens-gear-width-door sens-survey-dispersion sens-distance-smooth \
         sens-min-distance-0.5 influence; do
  [ -f "$C/$f.rds" ] || missing="$missing $f"
done
if [ -n "$missing" ]; then echo "$(date +%T) FAILED $sp, missing:$missing (logs in $L)"; exit 1; fi
Rscript R/export_results.R "$sp" || echo "$(date +%T) export of data/results/$sp failed"
echo "$(date +%T) ALL DONE $sp"
