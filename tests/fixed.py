"""Check every address, pass and counter in the fixed-placement comparison."""
from pathlib import Path
from statistics import median
import sys


def check(path, codec, slot, pairs):
    rows = iter(path.read_text().splitlines())
    if next(rows) != f"input RAM:audsong.{codec} slot {slot} pairs {pairs}":
        raise ValueError(path)
    first = next(rows).split()
    if first[:3] != ["warm", "-1", "A"] or len(first) != 7:
        raise ValueError(path)
    address = first[3:]
    if any(int(v,16) == 0 for v in address) or int(address[0],16) & 63:
        raise ValueError("Invalid kernel alignment or null address")
    results = {"A": [], "B": []}
    changes = []
    for pair in range(pairs):
        cost = {}
        for turn in range(2):
            name = "AB"[turn ^ (pair & 1) ^ slot]
            if next(rows).split() != ["warm",str(pair),name,*address]:
                raise ValueError(f"{path}: address or order changed")
            for iteration in range(3):
                row = next(rows).split()
                if len(row) != 13 or row[:4] != ["run",str(pair),name,str(iteration)]:
                    raise ValueError(f"{path}: incomplete counter set or wrong order")
                values = tuple(map(int,row[4:]))
                if min(values) < 0 or min(values[:3]) <= 0:
                    raise ValueError(f"{path}: invalid ticks, cycles or IEP1")
                results[name].append(values)
            cost[name] = median(r[1] for r in results[name][-3:])
        changes.append(100*(cost["B"]/cost["A"]-1))
    if list(rows) != ["frames=1149 diff=0 PASS"]:
        raise ValueError(f"{path}: missing PCM or EOF check")
    print(codec, "slot", slot, "kernel stream ring pcm", *address)
    cycles = {}
    for name,runs in results.items():
        ticks = sorted(r[0] for r in runs)
        _,ccc,p1,p2,p3,*other = sorted(runs,key=lambda r:r[1])[len(runs)//2]
        cycles[name] = ccc
        total = p1+p2+p3
        print(name, f"ticks {ticks[0]}/{median(ticks)}/{ticks[-1]}", "CCC",ccc,
              "IEP",p1,p2,p3, f"IPC {total/ccc:.4f}",
              "pipes", *(f"{v*100/total:.2f}" for v in (p1,p2,p3)),
              "BPC BPW DCH DCM", *other)
    print("B vs A", f"{100*(cycles['B']/cycles['A']-1):+.3f}%",
          f"wins {sum(v < 0 for v in changes)}/{pairs}",
          "paired %", *(f"{v:+.3f}" for v in changes))


if __name__ == "__main__":
    root = Path(sys.argv[1]) if len(sys.argv)>1 else Path("measurements/fixed")
    codecs = ("mp2",) if root.name == "u3" else ("mp2","mp3")
    for codec in codecs:
        slots = (int(codec == "mp3"),) if root.name == "control" else (0,1)
        for slot in slots:
            check(root/f"{codec}-{slot}-5.txt",codec,slot,5)
