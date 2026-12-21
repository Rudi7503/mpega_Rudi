#!/usr/bin/env bash
# Build isolated RAM libraries with identical correctness fixes and toolchain.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/base build/fast
gcc -O2 -Wall -fsanitize=undefined,bounds -fno-sanitize-recover=all \
    -ffunction-sections -Wl,--gc-sections -DMPEGA_LIBRARY_BUILD -Isrc \
    tests/prefix.c src/mp3_huff_t*.c -o build/prefix
build/prefix
git archive 7f23c9f Makefile src | tar -x -C build/base
cp src/mp2_tables.h src/mp3_huffman_dequant.c src/mp3_huff_t21_33.c build/base/src/
# Keep the C caller matched to the legacy count1 assembly ABI.
git show e3c9b16:src/mp3_huffman.c > build/base/src/mp3_huffman.c
# The reference keeps its 6-bit lookup and matching assembly.
sed -i 's/(32 - HUFF_BITS)/26/g' build/base/src/mp3_huffman.c
cp Makefile build/fast/
mkdir -p build/fast/src/libraries
cp src/*.{c,h,s} build/fast/src/
cp src/libraries/mpega.h build/fast/src/libraries/
for variant in base fast; do
    sed -i "s/\"mpega.library\"/\"aud$variant.library\"/" "build/$variant/src/mpega_lib.c"
    make -sB -C "build/$variant" -j4 mpega.library >"build/$variant/build.txt"
    cp "build/$variant/mpega.library" "build/aud$variant.library"
done
make -s build/audcompare build/audtail build/audhuff build/audbank build/audrelease
sha256sum build/aud{base.library,fast.library,compare,tail}
