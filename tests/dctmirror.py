"""Verify the linear input to each PMULH in the two expanded DCT32 listings."""
from pathlib import Path
import re

def inputs(path):
    code = Path(path).read_text(encoding="utf-8").split(".fa18_loop:", 1)[1].split("; --- 3b.", 1)[0]
    # One coefficient vector per lane, in the ring of 16-bit integers.
    x = [tuple(int(i == j) for j in range(32)) for i in range(32)]
    def combine(a, b, sign):
        return tuple((u + sign*v) & 65535 for u, v in zip(a, b))
    even = [combine(x[i], x[31-i], 1) for i in range(16)]
    oracle = [combine(even[i], even[15-i], sign) for sign in (1, -1) for i in range(8)]
    oracle += [combine(x[i], x[31-i], -1) for i in range(16)]
    regs, out, tail = {}, [], []
    for line in code.splitlines():
        line = line.partition(";")[0].strip()
        if not line:
            continue
        op, args = line.split(None, 1)
        a = args.split(",")
        if op == "load":
            offset = int(a[0].split("(")[0]) // 2
            regs[a[1]] = x[offset:offset+4]
        elif op == "vperm":
            assert a[1] == a[2]
            mask = re.findall("..", a[0][2:])
            regs[a[3]] = [regs[a[1]][["01","23","45","67"].index(m)] for m in mask]
        elif op == "pmulh":
            assert a[:2] == ["(a0)+", "e4"]
            out.extend(regs["e4"])
            regs.pop(a[2], None)
            tail.append((op, args))
        elif op in ("paddw", "psubw"):
            if out:
                tail.append((op, args))
            else:
                regs[a[2]] = [combine(u, v, 1 if op == "paddw" else -1)
                              for u, v in zip(regs[a[1]], regs[a[0]])]
        else:
            assert op in {"subi.l","and.l","lea","move.l","addi.l","movea.l"}, line
    assert out == [v for i,v in enumerate(oracle) for _ in range(8 if i < 16 else 16)]
    return tail

assert inputs("measurements/q16/filterbank-expanded.s") == inputs("measurements/dctmirror/filterbank-expanded.s")
print("DCT32: 384 product inputs x 32 coefficients modulo 65536, same accumulation order PASS")
