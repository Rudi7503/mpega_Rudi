#!/usr/bin/env bash
# Run after build.sh and vectors.py. Dump the Q12 samples before synthesis.
set -e
cd "$(dirname "$0")/.."
gcc -O2 -Wall -fsanitize=undefined,bounds -fno-sanitize-recover=all \
    -ffunction-sections -Wl,--gc-sections -DMPEGA_LIBRARY_BUILD -Isrc tests/quant.c -o build/quant
build/quant
for variant in base fast; do
    src=build/$variant/src
    flags=()
    if [[ $variant == base ]]; then flags+=(-DBASELINE); fi
    gcc -O2 -fsanitize=undefined,bounds -fno-sanitize-recover=all -DMPEGA_LIBRARY_BUILD "${flags[@]}" -I"$src" tests/subbands.c "$src/mp2_decode.c" "$src/mp3_reader.c" -o "build/$variant/subbands"
    "build/$variant/subbands" build/aud*.mp2 >"build/$variant/subbands.bin"
done
cmp build/base/subbands.bin build/fast/subbands.bin
wc -c build/fast/subbands.bin
