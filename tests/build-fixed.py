"""Disposable fixed-location DCT32 test, built from pinned decoder sources."""
from pathlib import Path
import subprocess as sp
import re
import shutil

root = Path("build/fixed")
root.mkdir(parents=True,exist_ok=True)
def run(*args):
    sp.run(args,check=True)
archive = sp.check_output(["git","archive","5358ec4","src","Makefile","tests/compare.c","tests/snapshot.s"])
sp.run(["tar","-x","-C",str(root)],input=archive,check=True)
src = root/"src"
make = root/"Makefile"
rules = make.read_text()
asm = re.search("^AS = (.+)$",rules,re.M)[1]
images = []
for k, path, size in (("a","prev",3616), ("b","dctmirror",3600)):
    folder = Path("build/dct-test")/path/"src"
    file = folder/"mp3_dct32_ammx.s"
    assert not re.search(r"^\s*(xref|jsr|bsr)\b",file.read_text(),re.I|re.M)
    raw = root/f"{k}.bin"
    run(asm,"-quiet","-Fbin","-m68080","-opt-speed","-o",str(raw),str(file))
    data = raw.read_bytes()
    assert len(data)==size and data in file.with_suffix(".o").read_bytes()
    # Test exactly the kernel contained in the corresponding linked program.
    release = (sp.check_output(["git","show","5358ec4:mpega.library"]) if k=="a"
               else (folder.parent/"mpega.library").read_bytes())
    if data not in release:
        raise ValueError(f"{path}: kernel differs from linked code")
    images.append(f"static const unsigned char bank_{k}[3616] = {{"+",".join(map(str,data))+"};\n")
(src/"fixed-images.h").write_text("".join(images))
shutil.copy("tests/fixed-slot.h",src)
shutil.copy("tests/fixed.c",root/"tests")
lib = src/"mpega_lib.c"
s = lib.read_text()
layout = "#define IN_BUF_SIZE"+s.split("#define IN_BUF_SIZE",1)[1].split("} InternalStream;",1)[0]+"} InternalStream;\n"
(src/"fixed-layout.h").write_text('#include "mp3_def.h"\n'+layout)
s=s.replace('"mpega.library"','"fixed.library"').replace("LIB_Reserved(void);","LIB_Reserved(REG(d0, ULONG selection));")
s=s.replace("LONG LIB_Reserved(void) { return 0; }",'#include "fixed-slot.h"')
s=s.replace("InternalStream *ist = (InternalStream *)AllocVec(sizeof(InternalStream), MEMF_ANY | MEMF_CLEAR);",
            """if (in_use || !fixed_entry) return NULL;
    in_use = 1;
    InternalStream *ist = &fixed_stream;
    memset(ist,0,sizeof(*ist));""")
assert s.count("FreeVec(ist);")==4 and "AllocVec(" not in s
lib.write_text(s.replace("FreeVec(ist);","in_use = 0;"))
syn = src/"mp3_synth.c"
s=syn.read_text()
assert s.count("    mp3_filterbank_18_ammx(")==2
s=s.replace("extern void mp3_filterbank_18_ammx(", "void *fixed_entry = 0;\nextern void mp3_filterbank_18_ammx(")
syn.write_text(s.replace("    mp3_filterbank_18_ammx(", "    ((__typeof__(&mp3_filterbank_18_ammx))fixed_entry)("))
make.write_text(rules+"""
fixedtest: tests/fixed.c build/snapshot.o
	$(CC) $(CFLAGS) -Wall $< build/snapshot.o -o $@
""")
(root/"build").mkdir(exist_ok=True)
run("make","-sB","-j4","-C",str(root),"mpega.library","fixedtest")
