#!/usr/bin/env bash
# Isolate the reordered short-block bound from previous assembler changes.
set -euo pipefail
cd "$(dirname "$0")/.."
for v in full sparse; do
 dir=build/impulse/$v-lib
 mkdir -p "$dir"
 git archive e0a3d39 Makefile src | tar -x -C "$dir"
 if [ "$v" = full ]; then
 sed -i '/dequantize_samples_q18(ist->is_samples/a\            if (gi->block_type == 2) nz_end_ch[ch] = 576;' "$dir/src/mpega_lib.c"
 git show 8967afd:src/mp3_huffman_dequant.c > "$dir/src/mp3_huffman_dequant.c"
 sed -i 's/"mpega.library"/"audbase.library"/' "$dir/src/mpega_lib.c"
 else
 cp src/{mp3_def.h,mp3_huffman_dequant.c,mpega_lib.c,mp3_testbench.c} "$dir/src/"
 fi
 make -sB -C "$dir" -j4 mpega.library > "$dir/build.log"
 sha256sum "$dir/mpega.library"
done
