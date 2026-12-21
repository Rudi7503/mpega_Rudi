#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/bands
python3 tests/joint.py
git show ed86bf8:src/mp2_decode.c >build/bands/base.c
for v in build/bands/base.c src/mp2_decode.c; do
 name=$(basename "$v")
 gcc -O2 -fsanitize=undefined,bounds -fno-sanitize-recover=all -Isrc tests/subbands.c src/mp3_reader.c "$v" -o build/bands/sub
 build/bands/sub build/aud*.mp2 >"build/bands/$name.pcm"
done
cmp build/bands/{base.c,mp2_decode.c}.pcm
wc -c build/bands/base.c.pcm
gcc -O2 -ffunction-sections -Wl,--gc-sections -fsanitize=undefined,bounds -fno-sanitize-recover=all -Isrc tests/quant.c -o build/bands/quant
build/bands/quant
