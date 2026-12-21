"""MPEG-1 Layer II at 192 kb/s, 44.1 kHz. Exercise all four joint bounds."""
from pathlib import Path


def frame(ext, phase):
    # Table B.2b. Band 0 uses two independent grouped triplets.
    # The first two shared bands use grouped and ungrouped samples.
    bound = 4 * (ext + 1)
    bits = ""
    for sb in range(30):
        width = 4 if sb < 11 else 3 if sb < 23 else 2
        code = {0: 1, bound: 1, bound + 1: 3}.get(sb, 0)
        bits += format(code, f"0{width}b") * (2 if sb < bound else 1)
    bits += "10" * 6  # one scale for each channel in each active band
    for scale in [8, 11, 6, 14, 15, 9]:
        bits += format(scale, "06b")
    for t in range(12):
        for k in range(3):
            bits += format((phase + 5*t + 7*k) % 27, "05b")
        for k in range(3):
            bits += format((phase + t + k) % 7, "03b")
    size = 144000 * 192 // 44100
    payload = bits.ljust((size - 4) * 8, "0")
    return bytes([255, 253, 160, 64 + 16*ext]) + int(payload, 2).to_bytes(size-4, "big")


Path("build/audjoint.mp2").write_bytes(b"".join(frame(i % 4, i) for i in range(32)))
