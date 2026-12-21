#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
root=build/u3
mkdir -p "$root"
git archive 5358ec4 Makefile src tests/filterbank.c | tar -x -C "$root"
patch -s -d "$root" -p1 <measurements/bands/u3.patch
flags=(-O2 -fsanitize=undefined,bounds -fno-sanitize-recover=all)
gcc "${flags[@]}" -ffunction-sections -Wl,--gc-sections -I"$root/src" tests/u3.c -o "$root/check"
"$root/check"
for v in prev u3; do
    dir=build/dct-test/prev
    if [[ $v == u3 ]]; then dir="$root"; fi
    gcc "${flags[@]}" -I"$dir/src" tests/subbands.c "$dir/src/mp3_reader.c" "$dir/src/mp2_decode.c" -o "$root/sub"
    "$root/sub" build/aud*.mp2 >"$root/$v.pcm"
done
cmp "$root/prev.pcm" "$root/u3.pcm"
wc -c "$root/u3.pcm"
make -sB -C "$root" -j4 mpega.library >"$root/build.log"
sha256sum "$root/mpega.library"
