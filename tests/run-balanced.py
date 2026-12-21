"""Repeat a matched RAM test on Core 12900. Run from the decoder root.

Use the same amiagent environment as tests/run.py. The command writes only to
a fresh local directory. Run build-dct.sh first and build-u3.sh for u3, then
build-balanced.py with the matching option. Do not run two sessions together.
"""
import argparse
import os
from pathlib import Path
from amiga import Amiga

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("variant", choices=("dctmirror", "u3"))
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    expected = "bands" if args.variant == "u3" else "matched"
    if args.output.name != expected:
        parser.error(f"Choose an unused directory ending in /{expected} for tests/dual.py")
    base = Path("build")
    folder = base / ("u3" if args.variant == "u3" else "dct-test")
    candidate = folder if args.variant == "u3" else folder / "dctmirror"
    agent = Amiga(os.environ["AMIGA_HOST"], 7846, os.environ["AMIGA_TOKEN"], timeout=120)

    def shell(cmd):
        rc, data = agent.exec_command(cmd, timeout=120)
        if rc:
            raise RuntimeError((cmd, rc, data[:200]))
        return data.strip()

    def record(filename, cmd, expected):
        data = shell(cmd)
        if expected not in data or "FAIL" in data:
            raise RuntimeError((cmd, data[:200]))
        (args.output / filename).write_bytes((data+"\n").encode())
        print(filename, flush=True)

    vectors = [line.split() for line in (base/"vectors.txt").read_text().splitlines()]
    vectors += [("audjoint.mp2",32,2), ("audsong.mp2",1149,2), ("audsong.mp3",1149,2)]
    tools = ("dctnormal", "dctreverse")
    paths = {name:base/name for name in (*tools,"audhuff")}
    paths["audbank"] = candidate/"build/audbank"
    for name, _, _ in vectors:
        paths[name] = base/name
    for name in ("dct0a.library", "dct0b.library"):
        paths[name] = folder/name
    if not all(p.is_file() for p in paths.values()):
        raise FileNotFoundError([str(p) for p in paths.values() if not p.is_file()])
    if shell("ApolloControl CORE") != "12900":
        raise RuntimeError("Verify the target core")
    for name in paths:
        if not name.isascii() or not all(c.isalnum() or c in "._" for c in name):
            raise ValueError(name)
    occupied = {e.name.lower() for e in agent.list_dir("RAM:")}
    if occupied.intersection(paths):
        raise FileExistsError(occupied.intersection(paths))
    args.output.mkdir(parents=True, exist_ok=False)
    created = []
    try:
        shell("avail flush >NIL:")
        for name, path in paths.items():
            created.append(name)
            content = path.read_bytes()
            agent.write_file("RAM:"+name, content)
            if agent.read_file("RAM:"+name) != content:
                raise IOError(name)
        record("reference.txt", "RAM:audbank", "filterbank cases=512 words=819200 diff=0 PASS")
        record("huffman.txt", "RAM:audhuff", "162880 Huffman symbols diff=0 PASS")
        for name, frames, channels in vectors:
            for mono in range(int(channels)):
                record(f"{name}-{mono}.txt", f"RAM:dctnormal RAM:{name} {frames} {mono} 0",
                       f"frames={frames} diff=0 PASS")
        for i, pairs in enumerate((2,2,1)):
            for tool in tools:
                for ext in ("mp2","mp3"):
                    shell("avail flush >NIL:")
                    name = "audsong."+ext
                    record(f"{tool}-{name}-{i}.log.txt", f"RAM:{tool} RAM:{name} 1149 0 {pairs}",
                           "frames=1149 diff=0 PASS")
    finally:
        errors = []
        for cmd in ["avail flush >NIL:"] + ["Delete RAM:"+n+" QUIET" for n in reversed(created)]:
            try:
                shell(cmd)
            except Exception as exc:
                errors.append(str(exc))
        remaining = set(created).intersection(e.name.lower() for e in agent.list_dir("RAM:"))
        if remaining or errors:
            raise RuntimeError((remaining, errors))

if __name__ == "__main__":
    main()
