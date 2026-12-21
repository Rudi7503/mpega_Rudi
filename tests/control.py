"""Summarize one three-pass A/A pair in each load order, without pooling."""
from pathlib import Path
import re

for codec in ("mp2", "mp3"):
    for tool in ("aanormal", "aareverse"):
        path = Path("measurements/control")/f"{tool}-audsong.{codec}-0.log.txt"
        rows = path.read_text().splitlines()
        assert len(rows) == 20 and rows[1] == "frames=1149 diff=0 PASS"
        stats = []
        dest = set()
        for i in range(6):
            order = f"0 {'AB'[i//3]} {i%3}"
            address, tick, perf = rows[2+i*3:5+i*3]
            assert address.startswith("addr "+order+" ") and tick.startswith("ticks "+order+" ")
            assert re.fullmatch("perf" + r"( \d+)"*8, perf)
            addr = dict(pair.split("=") for pair in address.split()[4:])
            assert set(addr) == {"lib","stream","ring","pcm"}
            dest.add(addr["pcm"])
            stats.append(list(map(int,perf.split()[1:])))
        assert len(dest) == 1
        print(codec,tool)
        a,b = [sorted(group)[1] for group in (stats[:3],stats[3:])]
        for name,(ccc,p1,p2,p3,*other) in zip("AB",(a,b)):
            inst = p1+p2+p3
            print(name,ccc,[p1,p2,p3],f"IPC {inst/ccc:.3f}",
                  [round(p*100/inst,2) for p in (p1,p2,p3)],other)
        print(f"B vs A {100*(b[0]/a[0]-1):+.3f}%")
