"""A/A diagnostic for the 5358ec4 ABI. Run after build-balanced.py."""
from pathlib import Path
import subprocess as sp

root = Path("build/dct-test")
original = sp.check_output(["git","show","5358ec4:mpega.library"])
assert original.count(b"mpega.library\0") == 1
for side in ("a","b"):
    name = f"same{side}.library"
    (root/name).write_bytes(original.replace(b"mpega.library\0", name.encode()+b"\0"))

def source(name):
    return sp.check_output(["git","show","5358ec4:src/"+name],text=True)

layout = source("mpega_lib.c").split("#define IN_BUF_SIZE",1)[1]
layout = "#define IN_BUF_SIZE" + layout.split("} InternalStream;",1)[0] + "} InternalStream;\n"
(root/"mp3_def.h").write_text(source("mp3_def.h"))
code = (root/"matched.c").read_text().replace("dct0a.library","samea.library").replace("dct0b.library","sameb.library")
code = code.replace("static struct Library *libs", '#include "mp3_def.h"\n'+layout+"\nstatic struct Library *libs")
# Record addresses after snapshot, before closing the live stream.
code = code.replace("close_stream(id,s);", """printf("addr %d %c %d lib=%08lx stream=%08lx ring=%08lx pcm=%08lx\\n",
                       pair, 'A'+id,pass, (unsigned long)libs[id],(unsigned long)s,
                       (unsigned long)s->handle + offsetof(InternalStream,synth.V_delay),
                       (unsigned long)(data[1][0]+1));
                close_stream(id,s);""")
assert code.count("addr %d") == 1
(root/"control.c").write_text(code)
rules = (root/"matched.mk").read_text().replace("matched.c","control.c").replace("dctnormal","aanormal").replace("dctreverse","aareverse")
(root/"control.mk").write_text(rules)
sp.run(["make","-sB","-f",str(root/"control.mk"),"build/aanormal","build/aareverse"],check=True)
