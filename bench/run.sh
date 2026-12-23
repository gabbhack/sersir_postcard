#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
core=${SERSIR:-../sersir}
for backend in c n; do
  echo "backend=$backend"
  "${NIMONY:-nimony}" --silentMake "$backend" -d:release -d:nimTypeNames --mm:"$core/bench/counted.nim" \
    --nimcache:"$tmp/cache" --path:src --path:"$core/src" --path:"$core/bench" -r bench/records.nim
done
