"""Isolate the 9-bit triplet lookup, sharing all code and buffers."""
from pathlib import Path
import shutil
import subprocess as sp

root = Path("build/fixed-u3")
shutil.copytree("build/fixed",root,dirs_exist_ok=True,ignore=shutil.ignore_patterns("*.o","*.library","fixedtest","equaltest"))
src = root/"src"
shutil.copy("build/u3/src/mp2_decode.c",src)
p = src/"mp2_decode.c"
s = p.read_text()
assert s.count("band->bits = q == 3 ? 9 : mp2_bits[q];") == 1
# Only the precomputed band metadata changes. No condition in the hot bit loop.
s = s.replace("band->bits = q == 3 ? 9 : mp2_bits[q];",
              "band->bits = q == 3 && group_table[3] ? 9 : mp2_bits[q];")
p.write_text(s+"""
void select_q3(int enable)
{
    group_table[3] = enable ? independent3 : NULL;
}
""")
p = src/"fixed-slot.h"
s = p.read_text().replace("selection & 1 ? bank_b : bank_a;", "bank_a;")
p.write_text(s.replace("    CacheClearU();", """    extern void select_q3(int);
    select_q3(selection & 1);
    CacheClearU();"""))
for p in (src/"mpega_lib.c",root/"tests/fixed.c"):
    p.write_text(p.read_text().replace("fixed.library","tripl.library"))
sp.run(["make","-sB","-j4","-C",str(root),"mpega.library","fixedtest"],check=True)
