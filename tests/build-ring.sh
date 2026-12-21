#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/ring
python3 tests/joint.py
make -sB -j4 build/audimdct build/audrelease build/audreverse build/audbank build/audhuff >build/ring/cross.log
for v in prev alt; do
 dir=build/ring/$v
 mkdir -p "$dir"
 git archive 76a53ba Makefile src | tar -x -C "$dir"
 if [ "$v" = prev ]; then
 sed -i 's/"mpega.library"/"audbase.library"/' "$dir/src/mpega_lib.c"
 else
 cp src/mp3_dct32_ammx.s "$dir/src/"
 fi
 make -sB -C "$dir" -j4 mpega.library > "$dir/build.log"
 sha256sum "$dir/mpega.library"
done

# Check that the expanded listing assembles to the tested code.
mkdir -p build/ring/listing
cp measurements/ring/filterbank-expanded.s build/ring/listing/mp3_dct32_ammx.s
make -sB build/ring/listing/mp3_dct32_ammx.o
cmp build/ring/listing/mp3_dct32_ammx.o build/ring/alt/src/mp3_dct32_ammx.o
