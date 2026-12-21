#!/usr/bin/env bash
# Compare the mirrored DCT butterfly with the unmodified Q16 baseline.
set -euo pipefail
cd "$(dirname "$0")/.."
root=build/dct-test
mkdir -p "$root"
make -sB -j4 build/audrelease build/audreverse build/audhuff >"$root/tools.log"
for v in prev dctmirror swap; do
    dir="$root/$v"
    mkdir -p "$dir"
    git archive 5358ec4 Makefile src tests/filterbank.c | tar -x -C "$dir"
    if [[ $v != dctmirror ]]; then
        sed -i 's/"mpega.library"/"audbase.library"/' "$dir/src/mpega_lib.c"
    fi
    if [[ $v != prev ]]; then
        patch -s -d "$dir" -p1 <measurements/dctmirror/dct.patch
    fi
    make -sB -C "$dir" -j4 mpega.library build/audbank >"$dir/build.log"
    sha256sum "$dir/mpega.library"
done
mkdir -p "$root/listing"
cp measurements/dctmirror/filterbank-expanded.s "$root/listing/mp3_dct32_ammx.s"
make -sB "$root/listing/mp3_dct32_ammx.o"
cmp "$root/listing/mp3_dct32_ammx.o" "$root/dctmirror/src/mp3_dct32_ammx.o"
