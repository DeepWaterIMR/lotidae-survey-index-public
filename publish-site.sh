#!/usr/bin/env bash
# Copy the rendered HTML documents of docs/benchmark/ into the public/benchmark/ folder of the
# lotidae-benchmark Pages repository (GitLab), keeping the folder structure so that links
# between the documents work. Only .html files are copied; commit and push in that repository.
# Usage: ./publish-site.sh [path to the lotidae-benchmark clone]
set -euo pipefail
cd "$(dirname "$0")"
site="${1:-../lotidae-benchmark}"
[ -d "$site/public" ] || { echo "No public/ folder in $site" >&2; exit 1; }
rsync -a --prune-empty-dirs --include='*/' --include='*.html' --exclude='*' \
  docs/benchmark/ "$site/public/benchmark/"
echo "Copied to $site/public/benchmark/:"
(cd "$site/public" && find benchmark -name '*.html' | sort)
