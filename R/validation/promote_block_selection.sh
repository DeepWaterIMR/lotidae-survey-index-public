#!/usr/bin/env bash
# Make a block-size sensitivity selection the main selection of one species (decision 2026-12-08:
# distance-matched 100 km blocks replace the correlation-range blocks).
#   R/validation/promote_block_selection.sh <species> [sensitivity dir, default selection-cv100km]
# The main selection and its logs are moved to selection-cvrange (kept for <sp>-5b-block-comparison);
# the sensitivity selection is copied (not moved, the comparison reads it too) to selection/, and
# reset_stage.R rewinds it to the fixed-effect stage, whose candidates changed on 2026-12-07.
# Then run R/validation/run_species.sh <species> to rerun fixed, family and grid and render.
set -euo pipefail
cd "$(dirname "$0")/../.."
sp="$1"; src="${2:-selection-cv100km}"
out="data/output/$sp"; logs="logs/validate"
[ -f "$out/$src/stage-family.rds" ] || { echo "No finished selection in $out/$src" >&2; exit 1; }
[ -e "$out/selection-cvrange" ] && { echo "$out/selection-cvrange exists already" >&2; exit 1; }
mv "$out/selection" "$out/selection-cvrange"
[ -d "$logs/$sp" ] && mv "$logs/$sp" "$logs/$sp-selection-cvrange"
# Hard links: the fits take no extra space (the home quota is 200 GB). Files under 10 MB
# (decisions, stage results, folds, shortlists) are rewritten in place by saveRDS, so they get
# their own copies, which keeps the sensitivity selection unchanged.
cp -al "$out/$src" "$out/selection"
find "$out/selection" -type f -size -10M -exec sh -c 'cp -p "$1" "$1.tmp" && mv "$1.tmp" "$1"' _ {} \;
[ -d "$logs/$sp-$src" ] && cp -a "$logs/$sp-$src" "$logs/$sp"
Rscript R/validation/reset_stage.R "$sp" fixed
mkdir -p "$logs/$sp"; echo "$(date '+%F %T') promoted $src to selection; reset to the fixed stage" >> "$logs/$sp/status.log"
echo "Promoted $out/$src to $out/selection (old selection in $out/selection-cvrange)."
