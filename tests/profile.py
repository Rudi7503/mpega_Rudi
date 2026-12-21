"""Instrument a disposable candidate build, keeping profiling out of the release."""
from pathlib import Path
import re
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

# A second, disposable library profiles only the 18-step assembly kernel.
# d4 is saved at entry and unused between the ring update and .fa_next_t.
# Each region has its own counter pair. Row 6 is an empty pair for calibration.
asm = source / "mp3_dct32_ammx.s"
code = asm.read_text(encoding="latin1")
markers = ["; Butterfly. Keep", "; --- 3b.", "; --- 4. AMMX",
           "; Die aeusseren Taps", "; Q16: Taps", "; --- 5. Shift", ".fa_next_t:"]
start = [code.index(mark) for mark in markers]
if start != sorted(start) or any(code.count(mark) != 1 for mark in markers):
    raise ValueError("check filterbank boundaries")
if re.search(r"\bd4\b", code[start[0]:start[-1]]):
    raise ValueError("d4 in use")


def sample(stage, op):
    result = []
    for k, counter in enumerate(("CCC", "IEP1", "IEP2", "IEP3", "BPC", "BPW", "DCH", "DCM")):
        result.append("dc.w $4e7a,$400c" if k == 3 else f"movec.l {counter},d4")
        result.append(f"{op}.l d4,_totals+{32*stage+4*k}")
    return "".join("            " + line + "\n" for line in result)


# Insert only between complete blocks, never between a compare and a branch.
# Output reaches .fa_next_t via two paths, so end its bracket after the label.
for i in reversed(range(7)):
    pos = code.index(markers[i])
    pos = code.index("\n", pos) + 1 if i == 6 else code.rindex("\n", 0, pos) + 1
    probes = sample(i-1, "add") if i else sample(6, "sub") + sample(6, "add")
    if i < 6:
        probes += sample(i, "sub")
    code = code[:pos] + probes + code[pos:]
asm.write_text("            xref _totals\n" + code, encoding="latin1")
lib = source / "mpega_lib.c"
text = Path("build/fast/src/mpega_lib.c").read_text()
assert text.count("ist->pub.handle        = ist;") == 1
text = text.replace("audfast.library", "audparts.library")
text = text.replace("ist->pub.handle        = ist;", "ist->pub.handle = totals;")
lib.write_text("unsigned long totals[7][8];\n" + text)
for file in ("mp3_synth.c", "mp2_decode.c"):
    shutil.copy(Path("build/fast/src") / file, source / file)
subprocess.run(["make", "-sB", "-j4", "-C", root, "mpega.library"], check=True)
shutil.copy(root / "mpega.library", "build/audparts.library")
