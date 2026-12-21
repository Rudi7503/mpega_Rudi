#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
make -sB -j4 build/audimdct build/audbank build/audround >build/testalt.log
for v in prev alt; do
 dir=build/round/$v
 mkdir -p "$dir"
 git archive 567f1e5 Makefile src | tar -x -C "$dir"
 if [ "$v" = prev ]; then
 sed -i 's/"mpega.library"/"audbase.library"/' "$dir/src/mpega_lib.c"
 else
 cp src/{mp3_imdct_ammx.s,mp3_synth.c,mp3_dct32_ammx.s} "$dir/src/"
 fi
 make -sB -C "$dir" -j4 mpega.library > "$dir/build.log"
 sha256sum "$dir/mpega.library"
done
