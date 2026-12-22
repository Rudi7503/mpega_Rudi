"""A/A twin of fixedtest. Identical sizes, both selections now run A."""
from pathlib import Path
import hashlib

root = Path("build/fixed")
a = (root/"a.bin").read_bytes()
b = (root/"b.bin").read_bytes().ljust(len(a), b"\0")
assert len(a)==len(b)==3616 and a!=b
for src, dst in [("mpega.library","equal.library"),("fixedtest","equaltest")]:
    original = (root/src).read_bytes()
    twin = original.replace(b"fixed.library\0",b"equal.library\0")
    assert original != twin and len(original)==len(twin)
    if src == "mpega.library":
        assert original.count(b)==1
        twin = twin.replace(b,a)
        assert twin.count(a)==original.count(a)+1 and b not in twin
    (root/dst).write_bytes(twin)
    for name,data in ((src,original),(dst,twin)):
        print(name,hashlib.sha256(data).hexdigest())
