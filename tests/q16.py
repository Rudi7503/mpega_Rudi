"""Report calibrated Q16 costs in the six alternating A/B stage profiles."""
from pathlib import Path
from statistics import median

folder = Path("measurements/q16/parts")
order = "ABBAAB"


def read(codec, index, label):
    path = folder / f"audsong.{codec}-{index}-{label}.txt"
    header, *data = path.read_text().splitlines()
    rows = [list(map(int, row.split())) for row in data]
    if (header != f"RAM:audsong.{codec} 1149 frames" or len(rows) != 8
            or any(len(row) != 9 or row[0] != i for i, row in enumerate(rows))):
        raise ValueError(path)
    # Stage 4 is the entire outer window. Stage 6 measures the empty bracket.
    values = [v - base for v, base in zip(rows[4][1:], rows[6][1:])]
    if rows[6][1] <= 0 or values[0] <= 0 or sum(values[1:4]) <= 0:
        raise ValueError(path)
    return values


def compare(codec):
    samples = [read(codec, i, v) for i, v in enumerate(order)]
    print(codec, "Q16 corrected CCC IEP1 IEP2 IEP3 BPC BPW DCH DCM")
    for label, row in zip(order, samples):
        print(label, *row)
    costs = []
    for label in "AB":
        group = [r for v, r in zip(order, samples) if label == v]
        row = sorted(group, key=lambda r: r[0])[1]
        cycles = row[0]
        costs.append(cycles)
        count = sum(row[1:4])
        pipes = "/".join(f"{100*n/count:.2f}" for n in row[1:4])
        print(label, "median", cycles, f"IPC {count/cycles:.3f}", pipes)
    pairs = [dict(zip(order[i:i+2], samples[i:i+2])) for i in range(0, 6, 2)]
    changes = [100*(p["B"][0]/p["A"][0]-1) for p in pairs]
    print(f"CCC change {100*(costs[1]/costs[0]-1):+.2f}%",
          f"median pair change {median(changes):+.2f}%")


if __name__ == "__main__":
    for codec in ("mp2", "mp3"):
        compare(codec)
