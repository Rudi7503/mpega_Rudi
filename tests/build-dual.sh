#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/dual
python3 tests/joint.py
make -sB -j4 build/audimdct build/audrelease build/audreverse build/audbank build/audhuff >build/dual/cross.log
for v in prev alt; do
 dir=build/dual/$v
 mkdir -p "$dir"
 git archive ed86bf8 Makefile src | tar -x -C "$dir"
 if [ "$v" = prev ]; then
 sed -i 's/"mpega.library"/"audbase.library"/' "$dir/src/mpega_lib.c"
 else
 cp src/mp3_imdct_ammx.s src/mp2_decode.c "$dir/src/"
 fi
 make -sB -C "$dir" -j4 mpega.library > "$dir/build.log"
 sha256sum "$dir/mpega.library"
done
