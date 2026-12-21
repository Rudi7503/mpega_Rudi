#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/q16
python3 tests/joint.py
make -sB -j4 build/audimdct build/audrelease build/audreverse build/audbank build/audhuff >build/q16/cross.log
for v in prev alt; do
 dir=build/q16/$v
 mkdir -p "$dir"
 git archive 64a20dd Makefile src | tar -x -C "$dir"
 if [ "$v" = prev ]; then
 sed -i 's/"mpega.library"/"audbase.library"/' "$dir/src/mpega_lib.c"
 else
 cp src/mp3_dct32_ammx.s "$dir/src/"
 fi
 make -sB -C "$dir" -j4 mpega.library > "$dir/build.log"
 sha256sum "$dir/mpega.library"
done

# Check that the expanded listing assembles to the tested code.
mkdir -p build/q16/listing
cp measurements/q16/filterbank-expanded.s build/q16/listing/mp3_dct32_ammx.s
make -sB build/q16/listing/mp3_dct32_ammx.o
cmp build/q16/listing/mp3_dct32_ammx.o build/q16/alt/src/mp3_dct32_ammx.o

# Optional separate stage profiles for both builds, outside the release.
if [[ ${1:-} == --profiles ]]; then
 for v in prev alt; do
  dir=build/q16/$v
  mkdir -p "$dir/build/fast" "$dir/tests"
  cp -r "$dir/src" "$dir/build/fast/"
  sed -i -e 's/"audbase.library"/"audfast.library"/' -e 's/"mpega.library"/"audfast.library"/' "$dir/build/fast/src/mpega_lib.c"
  cp tests/{profile.py,profile.c,compare.c,snapshot.s} "$dir/tests/"
  (cd "$dir" && python3 tests/profile.py >profile.log 2>&1)
  sha256sum "$dir/build/audparts.library"
 done
fi
