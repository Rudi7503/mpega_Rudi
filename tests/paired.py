"""Verify audrelease logs and print medians for the measured A/B builds."""
from pathlib import Path
import re
import statistics
import sys


def report(folder):
    frames = {"audsong.mp2": 1149, "audsong.mp3": 1149,
              "audtest.mp2": 1149, "audtest.mp3": 1150,
              "audpulse.mp2": 77, "audpulse.mp3": 78,
              "audmono.mp2": 56, "audmono.mp3": 57,
              "audzero.mp2": 84, "audzero.mp3": 85,
              "audlsf.mp2": 39, "audvbr.mp3": 85}
    if folder.name in {"dual", "pairs", "ring", "q16", "pcmstep", "dctmirror", "bands"}:
        frames["audjoint.mp2"] = 32
    expected = {folder / f"{name}-{mono}.txt" for name in frames
                for mono in range(1 if name.startswith("audmono") else 2)}
    logs = sorted(folder.glob("aud*.[mM][pP][23]-[01].txt"))
    if set(logs) != expected or "diff=0 PASS" not in (folder / "reference.txt").read_text():
        raise ValueError(f"Incomplete test set in {folder}")
    timed = {"audsong.mp2", "audsong.mp3"}
    if folder.name in {"rounding", "window16", "dual", "pairs", "ring", "q16", "pcmstep", "dctmirror", "bands"}:
        timed = set()
    elif folder.name == "impulse-hw":
        timed = {"audsong.mp3", "audtest.mp3", "audpulse.mp3"}
    elif folder.name != "speed":
        timed.add("audtest.mp2")
        if folder.name != "mp2-centered":
            timed.add("audtest.mp3")
    for path in logs:
        rows = path.read_text().splitlines()
        name, mono = path.stem.rsplit("-", 1)
        match = re.fullmatch(r"frames=(\d+) diff=0 PASS", rows[1])
        channels = 1 if name.startswith("audmono") or mono == "1" else 2
        if (not match or int(match[1]) != frames[name] or "FAIL" in rows
                or not rows[0].startswith(f"RAM:{name} layer={name[-1]} ")
                or not rows[0].endswith(f"channels={channels}")):
            raise ValueError(path)
        if name not in timed or mono == "1":
            if len(rows) != 2:
                raise ValueError(path)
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
