"""Verify audrelease logs and print medians for the measured A/B builds."""
from pathlib import Path
import re
import statistics
import sys


def report(folder):
    logs = sorted(folder.glob("aud*.[mM][pP][23]-[01].txt"))
    if len(logs) != 22 or "diff=0 PASS" not in (folder / "reference.txt").read_text():
        raise ValueError(f"Incomplete test set in {folder}")
    for path in logs:
        rows = path.read_text().splitlines()
        match = re.fullmatch(r"frames=(\d+) diff=0 PASS", rows[1])
        if not match or "FAIL" in rows:
            raise ValueError(path)
        if len(rows) == 2:
            continue
        if len(rows) != 62:
            raise ValueError(path)
        results = {"A": [], "B": []}
        for i in range(30):
            pair, index = divmod(i, 6)
            label = "AB"[(pair % 2) ^ (index // 3)]
            timing = rows[2+i*2].split()
            counters = rows[3+i*2].split()
            if (timing[:-1] != ["ticks", str(pair), label, str(index % 3)]
                    or counters[0] != "perf" or len(counters) != 9):
                raise ValueError(f"{path} run {i}")
            results[label].append((int(timing[-1]), *map(int, counters[1:])))
        for label, runs in results.items():
            ticks = sorted(run[0] for run in runs)
            _, cycles, p1, p2, p3, *rest = sorted(runs, key=lambda x: x[1])[7]
            total = p1+p2+p3
            speed = int(match[1])*1152*50/44100/statistics.median(ticks)
            print(path.name, label, f"{ticks[0]}/{ticks[7]}/{ticks[-1]}",
                  f"{speed:.3f}x", cycles, f"IPC={total/cycles:.3f}",
                  [round(100*p/total, 2) for p in (p1,p2,p3)], rest)


if __name__ == "__main__":
    for directory in sys.argv[1:]:
        report(Path(directory))
