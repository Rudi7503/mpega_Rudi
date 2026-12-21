#!/usr/bin/env bash
# Run after tests/vectors.py. Never overwrite target PCM or FFmpeg files.
set -euo pipefail
cd "$(dirname "$0")/.."
out=build/impulse
mkdir -p "$out"
git show 8967afd:src/mp3_huffman_dequant.c > "$out/full.c"
git show 8967afd:src/mp3_huffman.c > "$out/old.c"
git show 8967afd:src/mp3_def.h > "$out/mp3_def.h"
probe() {
    local headers=src
    if [[ $1 != sparse ]]; then headers=$out; fi
    gcc -I"$headers" -O2 -Wall -fsanitize=undefined,bounds -fno-sanitize-recover=all -Isrc \
        tests/spectrum.c src/mp3_reader.c "$2" src/mp3_huff_t*.c \
        "$3" src/mp3_pow43*.c -lm -o "$out/$1"
}
probe old "$out/old.c" "$out/full.c"
probe fixed src/mp3_huffman.c "$out/full.c"
probe sparse src/mp3_huffman.c src/mp3_huffman_dequant.c
"$out/old" < build/audpulse.mp3 > "$out/before.bin"
for name in audpulse audmono audzero audtest audvbr audsong; do
    file="build/$name.mp3"
    if [[ $name == audsong && ! -f $file ]]; then continue; fi
    "$out/fixed" < "$file" > "$out/full.bin"
    "$out/sparse" < "$file" > "$out/sparse.bin"
    cmp "$out/full.bin" "$out/sparse.bin"
    echo "$name Q18 diff=0 PASS"
    if [[ $name == audpulse ]]; then cp "$out/sparse.bin" "$out/after.bin"; fi
done
