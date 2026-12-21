#!/usr/bin/env bash
# Build the two experimental windows in isolation. Leave the release untouched.
set -euo pipefail
cd "$(dirname "$0")/.."
root=build/compact-test
mkdir -p "$root"
make -sB -j4 build/audrelease build/audreverse >"$root/tools.log"
for v in prev compact small; do
    dir="$root/$v"
    mkdir -p "$dir"
    git archive 5358ec4 Makefile src tests/filterbank.c | tar -x -C "$dir"
    if [[ $v == prev ]]; then
        sed -i 's/"mpega.library"/"audbase.library"/' "$dir/src/mpega_lib.c"
    else
        cp "measurements/$v/filterbank-expanded.s" "$dir/src/mp3_dct32_ammx.s"
    fi
    make -sB -C "$dir" -j4 mpega.library build/audbank >"$dir/build.log"
    sha256sum "$dir/mpega.library"
done
