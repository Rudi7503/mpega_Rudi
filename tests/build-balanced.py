"""Build matched test identities, with a single PCM destination while timing."""
from pathlib import Path
import subprocess as sp
import sys

root = Path("build/dct-test")
if sys.argv[1:] not in ([], ["u3"]):
    raise SystemExit("usage: python3 tests/build-balanced.py [u3]")
candidate = Path("build/u3") if sys.argv[1:] else root/"dctmirror"
destination = candidate if sys.argv[1:] else root
# Replace only the NUL-terminated library name. No offsets or instructions move.
for side, binary in (("a", sp.check_output(["git","show","5358ec4:mpega.library"])),
                     ("b", (candidate/"mpega.library").read_bytes())):
    old = b"mpega.library\0"
    new = ("dct0"+side+".library\0").encode()
    assert len(old) == len(new) and binary.count(old) == 1
    (destination/new[:-1].decode()).write_bytes(binary.replace(old, new))

code = Path("tests/compare.c").read_text()
code = code.replace("RAM:audbase.library", "RAM:dct0a.library").replace("RAM:mpega.library", "RAM:dct0b.library")
# The correctness loop retains independent buffers and guards.
code = code.replace("LONG decode(int id,", "LONG decode_into(int buf, int id,")
code = code.replace("data[id]", "data[buf]")
for side in ("0", "1"):
    code = code.replace("decode("+side+",", "decode_into("+side+","+side+",")
code = code.replace("decode(id,s)", "decode_into(1,id,s)")
assert "decode(" not in code and code.count("decode_into(") == 4
code = code.replace("libs[0] != libs[1] &&", """libs[0] != libs[1] &&
        !strcmp((char *)libs[0]->lib_Node.ln_Name, "dct0a.library") &&
        !strcmp((char *)libs[1]->lib_Node.ln_Name, "dct0b.library") &&""")
assert "lib_Node" in code
(root/"matched.c").write_text(code)
rules = Path("Makefile").read_text().replace("tests/compare.c", str(root/"matched.c"))
(root/"matched.mk").write_text(rules.replace("build/audrelease:", "build/dctnormal:").replace(
    "build/audreverse:", "build/dctreverse:"))
sp.run(["make", "-sB", "-f", str(root/"matched.mk"), "build/dctnormal", "build/dctreverse"],check=True)
