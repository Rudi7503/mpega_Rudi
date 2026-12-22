"""Run one fixed-location experiment. Same amiagent configuration as run.py."""
import argparse
import os
from pathlib import Path
from amiga import Amiga
from fixed import check

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("experiment", choices=("fixed","control","u3"))
    parser.add_argument("out", type=Path)
    opt = parser.parse_args()
    if opt.out.name != opt.experiment:
        parser.error("Use a fresh directory ending in the experiment name")
    agent = Amiga(os.environ["AMIGA_HOST"],7846,os.environ["AMIGA_TOKEN"],timeout=160)
    def command(cmd):
        rc,data = agent.exec_command(cmd,timeout=160)
        if rc:
            raise RuntimeError((cmd,rc,data[:160]))
        return data.strip()
    if command("ApolloControl CORE") != "12900":
        raise RuntimeError("Expected A6000 Core 12900")
    build = Path("build")
    base = build / ("fixed-u3" if opt.experiment=="u3" else "fixed")
    control = opt.experiment=="control"
    name = {"fixed":"fixed","control":"equal","u3":"tripl"}[opt.experiment]
    tool = "equaltest" if control else "fixedtest"
    paths = {name+".library":base/("equal.library" if control else "mpega.library"),
             tool:base/tool}
    for ext in ("mp2","mp3"):
        song = "audsong."+ext
        paths[song] = build/song
    occupied = set(paths).intersection(e.name.lower() for e in agent.list_dir("RAM:"))
    if occupied or not all(p.is_file() for p in paths.values()):
        raise RuntimeError(("Check RAM collisions and local inputs",occupied))
    trials = [(0,"mp2"),(0,"mp3"),(1,"mp3"),(1,"mp2")]
    if control:
        trials = [(0,"mp2"),(1,"mp3")]
    if opt.experiment=="u3":
        trials = [(0,"mp2"),(1,"mp2")]
    opt.out.mkdir(parents=True,exist_ok=False)
    made = []
    try:
        command("avail flush >NIL:")
        for filename,source in paths.items():
            dest = "RAM:"+filename
            made.append(dest)
            raw = source.read_bytes()
            agent.write_file(dest,raw)
            if raw != agent.read_file(dest):
                raise IOError(dest)
        for slot,codec in trials:
            text = command(f"RAM:{tool} RAM:audsong.{codec} {slot} 5")
            log = opt.out/f"{codec}-{slot}-5.txt"
            log.write_bytes((text+"\n").encode())
            check(log,codec,slot,5)
    finally:
        failures = []
        for cmd in ["avail flush >NIL:"]+["Delete "+f+" QUIET" for f in reversed(made)]:
            try:
                command(cmd)
            except Exception as exc:
                failures.append(str(exc))
        if failures:
            raise RuntimeError(failures)

if __name__=="__main__":
    main()
