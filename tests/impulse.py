"""Compare host Q18 spectra through double-precision synthesis to FFmpeg.
Only for the generated stereo pulse vector (no mixed or intensity blocks).
Run at repository root after bash tests/impulse.sh.
"""
from pathlib import Path
import re
import numpy as np


def imdct(n):
    return np.cos(np.pi / (4*n) * np.outer(2*np.arange(2*n)+n+1, 2*np.arange(n)+1))


def window(n):
    return np.sin(np.pi / (2*n) * (np.arange(2*n)+0.5))


def synth(path):
    records = np.fromfile(path, np.int32).reshape(-1, 2, 579)
    block = records[:, :, 0]
    ms = records[:, 0, 1] != 0
    x = records[:, :, 3:].reshape(-1, 2, 32, 18) / 262144
    x[ms] = np.einsum("ij,tjkl->tikl", np.array([[1, 1], [1, -1]])/np.sqrt(2), x[ms])

    # Window, overlap and frequency inversion.
    short, long = window(6), window(18)
    windows = np.array([long, np.r_[long[:18], np.ones(6), short[6:], np.zeros(6)],
                        np.zeros(36), np.r_[np.zeros(6), short[:6], np.ones(6), long[18:]]])
    y = (x @ imdct(18).T) * windows[block][:, :, None, :]
    mask = block == 2
    for w in range(3):
        y[mask, :, 6+w*6:18+w*6] += (x[mask, :, w::3] @ imdct(6).T) * short
    z = y[..., :18].copy()
    z[1:] += y[:-1, ..., 18:]
    z[:, :, 1::2, 1::2] *= -1

    # Direct 32-to-64 matrix and 16 delayed taps. The project's window
    # table stores the alternating sign separately for each pair of taps.
    source = Path("src/mp3_synth.c").read_text(encoding="utf8")
    table = source.split("D_table[512] = {")[1].split("}")[0]
    d = np.array(re.findall(r"-?\d+\.\d+", table), float).reshape(16, 32)
    matrix = np.cos(np.pi/64 * np.outer(2*np.arange(32)+1, 16+np.arange(64)))
    v = z.transpose(1, 0, 3, 2).reshape(2, -1, 32) @ matrix
    out = np.zeros_like(v[:, :, :32])
    for i in range(16):
        j = i % 2 * 32
        out[:, i:] += v[:, :v.shape[1]-i, j:j+32] * d[i] * (-1 if i & 2 else 1)
    print(f"short input lines {records[:, :, 2][mask].sum()} / {mask.sum()*576}")
    return out.reshape(2, -1) * 32768


ref = np.fromfile("build/audpulse.mp3.ref", ">i2").astype(float).reshape(-1, 2).T
for variant in ("before", "after"):
    diff = synth(f"build/impulse/{variant}.bin") - ref
    rms = np.sqrt(np.mean(diff**2))
    peak = np.max(abs(diff))
    print(f"{variant} RMS={rms:.4f} max={peak:.3f} L[81230]={diff[0,81230]:.3f}")
    if variant == "after" and not (rms < 1 and peak < 32):
        raise SystemExit("Pulse regression in Q18 + float64 synthesis")
