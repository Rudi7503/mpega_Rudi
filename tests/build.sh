#!/usr/bin/env bash
# Build isolated RAM libraries with identical correctness fixes and toolchain.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/base build/fast
python3 tests/window.py
gcc -O2 -Wall -fsanitize=undefined,bounds -fno-sanitize-recover=all \
    -ffunction-sections -Wl,--gc-sections -DMPEGA_LIBRARY_BUILD -Isrc \
    tests/prefix.c src/mp3_huff_t*.c -o build/prefix
build/prefix
gcc -O2 -Wall -fsanitize=undefined,bounds -fno-sanitize-recover=all -Isrc \
    tests/switched.c src/mp3_huffman.c src/mp3_huff_t*.c -o build/switched
build/switched
gcc -O2 -Wall -fsanitize=undefined,bounds -fno-sanitize-recover=all -Isrc \
    tests/short.c src/mp3_huffman_dequant.c src/mp3_pow43*.c -lm -o build/short
build/short
git archive 7f23c9f Makefile src | tar -x -C build/base
cp src/mp2_tables.h src/mp3_huff_t21_33.c build/base/src/
# Coefficient signs and add/subtract schedule must always match.
cp src/mp3_window.h src/mp3_imdct_ammx.s src/mp3_dct32_ammx.s build/base/src/
# Retain the old MP2 Q16 entry point. Replace only the packed tables.
python3 - <<'PY'
from pathlib import Path
p = Path('build/base/src/mp3_synth.c')
old, new = p.read_bytes(), Path('src/mp3_synth.c').read_bytes()
marker = b'    /* Packed 4-wide Q15 tables for 100%-AMMX DCT32'
a, b = old.index(marker), new.index(marker)
old = old.replace(b'D_q14, pcm_ch_out, 1, dct32_ammx_q15', b'window_ammx, pcm_ch_out, 1, dct32_ammx_q15')
p.write_bytes(b'#include <stdint.h>\n#include "mp3_window.h"\n' + old[:a] + new[b:new.index(b'#endif', b)] + old[old.index(b'#endif', a):])
PY
# Full 576-line short-block loop, before the sparse optimization.
git show 8967afd:src/mp3_huffman_dequant.c > build/base/src/mp3_huffman_dequant.c
# Independent reference: cover all reordered lines for short blocks.
sed -i '/dequantize_samples_q18(ist->is_samples/a\            if (gi.block_type == 2) nz_end_ch[ch] = 576;' build/base/src/mpega_lib.c
# Keep the C caller matched to the legacy count1 assembly ABI.
git show e3c9b16:src/mp3_huffman.c > build/base/src/mp3_huffman.c
# Apply the same two-codebook correction to the historical comparison build.
sed -i 's/region2_start = sfBandIndex_l\[sri\]\[r2_idx\];/region2_start = gi->window_switching_flag ? 576 : sfBandIndex_l[sri][r2_idx];/' build/base/src/mp3_huffman.c
grep -q 'region2_start = gi->window_switching_flag' build/base/src/mp3_huffman.c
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
make -s build/audcompare build/audtail build/audhuff build/audbank build/audimdct build/audrelease build/audround
sha256sum build/aud{base.library,fast.library,compare,tail}
