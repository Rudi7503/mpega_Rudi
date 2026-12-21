"""Count active bitstream triplets on the host. Do not time this build."""
from pathlib import Path
import subprocess as sp

root = Path("build/count-bands")
root.mkdir(parents=True, exist_ok=True)
source = sp.check_output(["git", "show", "5358ec4:src/mp2_decode.c"], text=True)
needle = "if (band->triplets) {"
assert source.count(needle) == 1
# subbands.c decodes forced mono a second time. Count only native channels.
instrument = """
                if (!force_mono) {
                    counts[band->shared != 0][band->triplets != 0]++;
                    widths[band->triplets != 0][nbits]++;
                }
                """
header = """
#include <stdio.h>
static unsigned counts[2][2], widths[2][33];
static void __attribute__((destructor)) dump_counts(void) {
    for (int i=0; i<2; ++i)
        for (int j=0; j<2; ++j) fprintf(stderr, "%u ", counts[i][j]);
    for (int i=0; i<2; ++i)
        for (int j=0; j<=32; ++j)
            if (widths[i][j]) fprintf(stderr, "%c%d=%u ", i?'g':'u', j, widths[i][j]);
}
"""
(root/"count.c").write_text(header + source.replace(needle, instrument + needle))
exe = root/"bands"
sp.run(["gcc", "-O2", "-fsanitize=undefined,bounds", "-fno-sanitize-recover=all",
        "-Isrc", "tests/subbands.c", "src/mp3_reader.c", str(root/"count.c"),
        "-o", str(exe)], check=True)
print("file independent-u independent-g shared-u shared-g u/g bits=count")
for variant in ["song", "joint", "lsf", "mono", "pulse", "test", "zero"]:
    path = Path("build") / ("aud"+variant+".mp2")
    result = sp.run([str(exe), str(path)], stdout=sp.DEVNULL, stderr=sp.PIPE, check=True)
    words = result.stderr.decode().split()
    assert sum(map(int, words[:4])) == sum(int(w.split("=")[1]) for w in words[4:])
    print(path.name, *words)
