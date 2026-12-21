"""Read the two warm profiles. Do not mix outer and inner denominators."""
from pathlib import Path
import sys

folder = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("measurements/parts")
stages = ("Sideinfo", "Huffman", "Dequant+AA", "MS", "IMDCT", "Synthese", "MP2-Auspacken")
parts = ("DCT32", "Ring", "Q14", "Skalierung", "Q16", "PCM")


def read(path):
    header, *rows = path.read_text().splitlines()
    data = [list(map(int, row.split())) for row in rows]
    if len(data) != 8 or any(len(row) != 9 or row[0] != i for i, row in enumerate(data)):
        raise ValueError(path)
    return header, [row[1:] for row in data]


def report(labels, rows, denom):
    for name, row in zip(labels, rows):
        if not row[0]:
            continue
        total = sum(row[1:4])
        pipes = "/".join(f"{p*100/total:.2f}" for p in row[1:4])
        print(f"{name:15} {row[0]:10} {100*row[0]/denom:6.2f}%  {total/row[0]:.3f}  {pipes}")


for path in sorted(folder.glob("profile-*.txt")):
    hdr, outer = read(path)
    other, inner = read(folder / path.name.replace("profile-", "parts-"))
    if hdr != other or not inner[6][0]:
        raise ValueError(path)
    print(hdr, "CCC / Anteil / IPC / Anton, Bruno, Cesar (%)")
    report(stages, outer, outer[7][0])
    corrected = [[a-b for a, b in zip(row, inner[6])] for row in inner[:6]]
    if any(row[0] <= 0 for row in corrected):
        raise ValueError("Nonpositive corrected cycle count")
    print("Filterbank nach Abzug der Leermessung", inner[6][0])
    report(parts, corrected, sum(row[0] for row in corrected))
