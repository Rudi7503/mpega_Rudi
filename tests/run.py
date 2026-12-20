"""Run from the decoder root with amiga.py on PYTHONPATH and AMIGA_HOST/TOKEN set."""
import os
from pathlib import Path
from amiga import Amiga

build = Path("build")
agent = Amiga(os.environ["AMIGA_HOST"], 7846, os.environ["AMIGA_TOKEN"], timeout=240)
created = set()


def shell(command):
    rc, output = agent.exec_command(command, timeout=240)
    print(output, flush=True)
    if rc:
        raise RuntimeError(f"{command} returned {rc}")
    return output


def upload(name):
    created.add(name)
    agent.write_file("RAM:" + name, (build / name).read_bytes())


def remove(name):
    shell("delete RAM:" + name + " quiet")
    created.remove(name)


def compare(name, frames, mono, pairs, dump=False):
    target = ""
    if dump:
        created.add("audout.pcm")
        target = " RAM:audout.pcm"
    output = shell(f"RAM:audcompare RAM:{name} {frames} {mono} {pairs}{target}")
    if f"frames={frames} diff=0 PASS" not in output:
        raise RuntimeError(f"PCM mismatch for {name}")
    log = f"perf-{name[-3:]}-0.txt" if pairs else f"{name}-{mono}.txt"
    (build / log).write_text(output)
    if dump:
        (build / (name + ".pcm")).write_bytes(agent.read_file("RAM:audout.pcm"))
        remove("audout.pcm")


if shell("ApolloControl CORE").strip() != "12900":
    raise RuntimeError("Review core compatibility before running these tests")
shell("ApolloControl CPU")
vectors = [line.split() for line in (build / "vectors.txt").read_text().splitlines()]
programs = ["audbase.library", "audfast.library", "audcompare", "audtail", "audhuff", "audbank"]
occupied = {entry.name.lower() for entry in agent.list_dir("RAM:")}
targets = set(programs + ["audout.pcm"] + [row[0] for row in vectors])
if occupied & targets:
    raise RuntimeError(f"RAM targets already present: {occupied & targets}")
try:
    shell("avail flush >NIL:")
    for name in programs:
        upload(name)
    if "diff=0 PASS" not in shell("RAM:audtail"):
        raise RuntimeError("Tail test failed")
    if "diff=0 PASS" not in shell("RAM:audhuff"):
        raise RuntimeError("Huffman test failed")
    if "diff=0 PASS" not in shell("RAM:audbank"):
        raise RuntimeError("Filterbank test failed")
    for name, frames, channels in vectors:
        upload(name)
        for mono in range(int(channels)):
            compare(name, frames, mono, 0, dump=not mono)
        if not name.startswith("audtest."):
            remove(name)
    for name, frames, channels in vectors:
        if name.startswith("audtest."):
            compare(name, frames, 0, 5)
finally:
    for name in sorted(created):
        remove(name)
    shell("avail flush >NIL:")
