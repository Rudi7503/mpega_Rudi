#!/usr/bin/env bash
# Keep the release and all experiments separate.
set -euo pipefail
cd "$(dirname "$0")/.."
root=build/pcmstep
mkdir -p "$root"
python3 tests/joint.py
make -sB -j4 build/audrelease build/audreverse build/audhuff >"$root/cross.log"
for v in prev pcmstep postpcm carry twostep; do
    dir="$root/$v"
    mkdir -p "$dir"
    git archive 5358ec4 Makefile src tests/filterbank.c | tar -x -C "$dir"
    if [[ $v == prev ]]; then
        sed -i 's/"mpega.library"/"audbase.library"/' "$dir/src/mpega_lib.c"
    else
        patch -s -p1 -d "$dir" <"measurements/pcmstep/$v.patch"
    fi
    make -sB -C "$dir" -j4 mpega.library build/audbank >"$dir/build.log"
    sha256sum "$dir/mpega.library"
done
mkdir -p "$root/listing"
cp measurements/pcmstep/filterbank-expanded.s "$root/listing/mp3_dct32_ammx.s"
make -sB "$root/listing/mp3_dct32_ammx.o"
cmp "$root/listing/mp3_dct32_ammx.o" "$root/pcmstep/src/mp3_dct32_ammx.o"
