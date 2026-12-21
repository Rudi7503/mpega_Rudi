"""Verify short 2+2+1 benchmark runs, both library load orders."""
from pathlib import Path
from statistics import median
from paired import report


def series(folder, codec, tool):
    runs = {"A": [], "B": []}
    wins = 0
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
    print(codec, tool)
    costs = []
    for label, data in runs.items():
        ticks = sorted(r[0] for r in data)
        _, cycles, p1, p2, p3, *rest = sorted(data, key=lambda row: row[1])[7]
        costs.append(cycles)
        total = p1+p2+p3
        print(label, f"{ticks[0]}/{ticks[7]}/{ticks[-1]}", cycles,
              f"{1149*1152*50/44100/ticks[7]:.3f}x", f"IPC {total/cycles:.3f}",
              [round(100*p/total, 2) for p in (p1,p2,p3)], rest)
    print(f"CCC change {100*(costs[1]/costs[0]-1):+.2f}%  wins {wins}/5")


if __name__ == "__main__":
    root = Path("measurements/dual")
    report(root)
    for codec in ("mp2", "mp3"):
        for tool in ("audrelease", "audreverse"):
            series(root, codec, tool)
