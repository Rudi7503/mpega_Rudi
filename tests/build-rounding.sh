#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
make -sB -j4 build/audround >build/testalt.log
for v in prev alt; do
 dir=build/round/$v
 mkdir -p "$dir"
 git archive 567f1e5 Makefile src | tar -x -C "$dir"
 if [ "$v" = prev ]; then
 sed -i 's/"mpega.library"/"audbase.library"/' "$dir/src/mpega_lib.c"
 else
 git archive 9d6d252 src | tar -x -C "$dir"
 fi
 make -sB -C "$dir" -j4 mpega.library > "$dir/build.log"
 sha256sum "$dir/mpega.library"
done
