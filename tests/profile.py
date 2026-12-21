"""Instrument a disposable candidate build, keeping profiling out of the release."""
from pathlib import Path
import shutil
import subprocess

root = Path("build/profile")
source = root / "src"
shutil.copytree("build/fast/src", source, dirs_exist_ok=True)
shutil.copy("Makefile", root)
shutil.copy("tests/snapshot.s", source)
make = root / "Makefile"
make.write_text(make.read_text().replace("ASMS = ", "ASMS = src/snapshot.s "))
header = """
extern void snapshot(unsigned long *);
extern unsigned long totals[7][8];
static void record(int stage, unsigned long *before)
{
    unsigned long after[8];
    snapshot(after);
    for (int k = 0; k < 8; ++k)
        totals[stage][k] += after[k] - before[k];
}
"""


def instrument(file, ranges):
    path = source / file
    body = path.read_text()
    for stage, start, stop in ranges:
        if body.count(start) != 1:
            raise ValueError(start)
        pos = body.index(start)
        end = body.index(stop, pos + len(start))
        body = (body[:pos] + f"unsigned long begin{stage}[8]; snapshot(begin{stage});\n"
                + body[pos:end] + f"record({stage}, begin{stage});\n" + body[end:])
    if file == "mpega_lib.c":
        body = body.replace("audfast.library", "audprof.library")
        body = body.replace("ist->pub.handle        = ist;", "ist->pub.handle = totals;")
        body += "\nunsigned long totals[7][8];\n"
    path.write_text(header + body)


instrument("mpega_lib.c", [
    (0, "MP3SideInfo *side_info =", "for (int gr = 0;"),
    (1, "nz_end_ch[ch] = huffman_decode_granule", "nz_end_ch[ch] = dequantize_samples_q18("),
    (2, "nz_end_ch[ch] = dequantize_samples_q18(", "\n        }"),
    (3, "mp3_ms_stereo_mac(ist->", "\n        }"),
])
instrument("mp3_synth.c", [
    (4, "int16_t time_samples_q11[18][32] __attribute__", "mp3_filterbank_18_ammx(time_samples_q11"),
    (5, "mp3_filterbank_18_ammx(time_samples_q11", "\n}"),
    (5, "mp3_filterbank_18_ammx(samples_q12", "\n}"),
])
instrument("mp2_decode.c", [(6, "MP2BitReader br;", "/* Preserve Q16")])
subprocess.run(["make", "-sB", "-j4", "-C", root, "mpega.library"], check=True)
shutil.copy(root / "mpega.library", "build/audprof.library")
subprocess.run(["make", "-s", "build/audstages"], check=True)
