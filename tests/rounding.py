"""Compare both planar A/B streams saved by audround against FFmpeg."""
from pathlib import Path
import sys
import numpy as np


root = Path("build")
folder = root / (sys.argv[1] if len(sys.argv) > 1 else "round")
for line in (root / "vectors.txt").read_text().splitlines():
    name, frames, channels = line.split()
    raw = np.fromfile(folder / (name + ".pair"), ">i2")
    pair = raw.reshape(int(frames), int(channels), 2, 1152)
    pcm = pair.transpose(2, 0, 3, 1).reshape(2, -1).astype(float)
    ref = np.fromfile(root / (name + ".ref"), ">i2").astype(float)
    if ref.size != pcm.shape[1]:
        raise ValueError(f"{name}: reference length mismatch")
    delta = pcm - ref
    rms = np.sqrt(np.mean(delta**2, axis=1))
    peak = np.max(abs(delta), axis=1)
    print(f"{name} RMS {rms[0]:.2f} -> {rms[1]:.2f} max {peak[0]:.0f} -> {peak[1]:.0f}")
    if folder.name == "window" and np.any(pcm[1] % 16):
        raise ValueError(f"{name}: invalid planar PCM step")
    if name == "audpulse.mp3":
        print("L[1071]", *delta[:, 2*1071], "correlation", np.corrcoef(pcm[1], ref)[0, 1])
    if name.startswith("audzero"):
        if np.any(pcm):
            raise ValueError(f"{name}: expected silence")
    elif not (rms[1] < rms[0] and peak[1] < peak[0]):
        raise ValueError(f"{name}: rounding regression")
