"""Verify short 2+2+1 benchmark runs, both library load orders."""
import sys
from pathlib import Path
from statistics import median
from paired import report


def verify_pairs(folder):
    expected = {
        "imdct.txt": "IMDCT36 48 cases 55296 values diff=0 PASS",
        "reference.txt": "filterbank cases=128 words=204800 diff=0 PASS",
        "huffman.txt": "162880 Huffman symbols diff=0 PASS",
    }
    for name, result in expected.items():
        path = folder / name
        if path.read_text().strip() != result:
            raise ValueError(path)
        print(result)
    captures = [p for p in folder.glob("aud*.mp?-0.txt")
                if not p.name.startswith(("audsong", "audjoint"))]
    if len(captures) != 10:
        raise ValueError("Missing PCM vectors")
    size = 0
    for p in captures:
        header, result = p.read_text().splitlines()
        frames = int(result.split()[0].split("=")[1])
        channels = int(header.split("channels=")[1])
        count = frames * channels * 2304
        path = folder / ("pcm-" + p.name[:-6] + ".txt")
        lines = path.read_text().splitlines()
        if lines[:2] != [header, result] or lines[-1] != f"bytes={count} window16 diff=0 PASS":
            raise ValueError(path)
        size += count
    print(f"24 PCM comparisons and 10 window16 captures ({size} bytes) PASS")


def series(folder, codec, tool):
    runs = {"A": [], "B": []}
    wins = 0
    changes = []
    for part, pairs in enumerate((2, 2, 1)):
        path = folder / f"{tool}-audsong.{codec}-{part}.log.txt"
        rows = path.read_text().splitlines()
        if (len(rows) != 2 + pairs*12 or rows[1] != "frames=1149 diff=0 PASS"
                or rows[0] != f"RAM:audsong.{codec} layer={codec[-1]} rate=44100 channels=2"):
            raise ValueError(path)
        for i in range(6*pairs):
            pair, index = divmod(i, 6)
            label = "AB"[(index//3) ^ (pair % 2)]
            ticks, perf = (r.split() for r in rows[2+i*2:4+i*2])
            if (ticks[:-1] != ["ticks", str(pair), label, str(index%3)]
                    or perf[0] != "perf" or len(perf) != 9):
                raise ValueError(path)
            runs[label].append((int(ticks[-1]), *map(int, perf[1:])))
            if index == 5:
                a, b = [median(r[1] for r in runs[v][-3:]) for v in "AB"]
                wins += b < a
                changes.append(100*(b/a-1))
    print(codec, tool)
    costs = []
    for label, data in runs.items():
        ticks = sorted(r[0] for r in data)
        _, cycles, p1, p2, p3, *rest = sorted(data, key=lambda row: row[1])[7]
        costs.append(cycles)
        total = p1+p2+p3
        print(label, f"{ticks[0]}/{ticks[7]}/{ticks[-1]}", cycles,
              f"{1149*1152*50/44100/ticks[7]:.3f}x", [p1, p2, p3], f"IPC {total/cycles:.3f}",
              [round(100*p/total, 2) for p in (p1,p2,p3)], rest)
    print(f"CCC change {100*(costs[1]/costs[0]-1):+.2f}%  wins {wins}/5")
    if folder.name in {"ring", "q16", "pcmstep", "dctmirror", "matched", "bands"}:
        print("paired CCC changes (%)", " ".join(f"{v:+.3f}" for v in changes))


if __name__ == "__main__":
    root = Path(sys.argv[1] if len(sys.argv) > 1 else "measurements/dual")
    if root.name != "matched":
        report(root)
    if root.name == "pairs":
        verify_pairs(root)
    if root.name in {"ring", "q16", "pcmstep", "dctmirror", "bands"}:
        bank = "alignment.txt" if root.name == "ring" else "reference.txt"
        for name, result in (
                (bank, "filterbank cases=512 words=819200 diff=0 PASS"),
                ("huffman.txt", "162880 Huffman symbols diff=0 PASS")):
            if (root / name).read_text().strip() != result:
                raise ValueError(root / name)
            print(result)
        print("24 PCM comparisons PASS")
    codecs = ("mp3",) if root.name == "pairs" else ("mp2", "mp3")
    tools = ("dctnormal", "dctreverse") if root.name in {"matched", "bands"} else ("audrelease", "audreverse")
    for codec in codecs:
        for tool in tools:
            series(root, codec, tool)
