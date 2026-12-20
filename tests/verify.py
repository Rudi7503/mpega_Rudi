"""Check A6000 test logs, compare frame-planar PCM with FFmpeg and report timings."""
from pathlib import Path
import hashlib
import statistics
import numpy as np

build = Path("build")
for line in (build / "vectors.txt").read_text().splitlines():
    name, frames, channels = line.split()
    count = int(frames)
    for mono in range(int(channels)):
        log = (build / f"{name}-{mono}.txt").read_text()
        if f"frames={count} diff=0 PASS" not in log or "FAIL" in log:
            raise ValueError(log)
    raw = (build / (name + ".pcm")).read_bytes()
    actual = np.frombuffer(raw, ">i2").reshape(count, int(channels), 1152)
    actual = actual.transpose(0, 2, 1).flatten().astype(float)
    expected = np.fromfile(build / (name + ".ref"), ">i2").astype(float)
    error = actual - expected
    correlation = np.corrcoef(actual, expected)[0,1] if expected.any() else None
    if not expected.any() and actual.any():
        raise ValueError("Nonzero output for silence")
    print(name, "A/B PASS", frames, "frames", "corr", round(correlation, 6) if correlation is not None else "-",
          "RMS", round(np.mean(error**2)**0.5, 2), "max", int(abs(error).max()),
          "PCM SHA256", hashlib.sha256(raw).hexdigest())
    if not name.startswith("audtest."):
        continue
    rows = (build / f"perf-{name[-3:]}-0.txt").read_text().splitlines()
    for variant in "AB":
        samples = []
        for i, row in enumerate(rows):
            if row.startswith("ticks ") and row.split()[2] == variant:
                perf = rows[i+1].split()
                if len(perf) != 9 or perf[0] != "perf":
                    raise ValueError(row)
                samples.append([int(row.split()[4]), *map(int, perf[1:])])
        if len(samples) != 15:
            raise ValueError("expected five triples")
        ticks = [s[0] for s in samples]
        median = statistics.median(ticks)
        cycles = sorted(samples, key=lambda s: s[1])[7]
        pipes = np.array(cycles[2:5])
        print(variant, "ticks min/med/max", min(ticks), median, max(ticks),
              "realtime", round(count*1152*50/44100/median, 3),
              "median CCC run", cycles[1:], "IPC", round(sum(pipes)/cycles[1], 3),
              "pipes %", (pipes*100/sum(pipes)).round(2),
              "cycles/sample/channel", round(cycles[1]/(count*1152*int(channels)), 2))
