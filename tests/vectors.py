"""Generate reproducible MPEG test inputs and independent FFmpeg PCM."""
from pathlib import Path
import subprocess

out = Path("build")
out.mkdir(exist_ok=True)
sweep = "0.28*sin(2*PI*440*t)+0.15*sin(2*PI*131*t*t)|0.22*sin(2*PI*701*t)+0.1*sin(2*PI*53*t*t)"
signals = {
    "audtest": (sweep, 44100, 30, "192k"),
    "audmono": ("sin(2*PI*997*t)", 32000, 2, "96k"),
    "audzero": ("0|0", 48000, 2, "128k"),
    "audpulse": (r"eq(mod(n\,5000)\,0)|eq(mod(n\,4700)\,0)", 44100, 2, "128k"),
    "audlsf": (sweep, 22050, 2, "64k"),
    "audvbr": (sweep, 48000, 2, None),
}


def frames(data, rate, codec):
    rates = [0,32,40,48,56,64,80,96,112,128,160,192,224,256,320]
    if codec == "mp2":
        rates = ([0,32,48,56,64,80,96,112,128,160,192,224,256,320,384]
                 if rate >= 32000 else [0,8,16,24,32,40,48,56,64,80,96,112,128,144,160])
    pos = count = 0
    while pos < len(data):
        if data[pos] != 255 or data[pos+1] & 224 != 224:
            raise ValueError(f"lost sync at {pos}")
        bitrate = rates[data[pos+2] >> 4]
        if not bitrate:
            raise ValueError("unexpected free format")
        pos += 144000 * bitrate // rate + ((data[pos+2] >> 1) & 1)
        count += 1
    if pos != len(data):
        raise ValueError("truncated stream")
    return count


with (out / "vectors.txt").open("w") as manifest:
    for name, (signal, rate, duration, bitrate) in signals.items():
        for codec in ("mp2", "mp3"):
            if (codec == "mp3" and rate < 32000) or (codec == "mp2" and not bitrate):
                continue
            path = out / f"{name}.{codec}"
            options = ["-b:a", bitrate] if bitrate else ["-q:a", "3"]
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i",
                            f"aevalsrc={signal}:s={rate}:d={duration}", *options,
                            "-write_xing", "0", "-id3v2_version", "0", path], check=True)
            count = frames(path.read_bytes(), rate, codec)
            channels = signal.count("|") + 1
            pcm = path.with_suffix(path.suffix + ".ref")
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", path, "-f", "s16be", pcm], check=True)
            if pcm.stat().st_size != count * 1152 * channels * 2:
                raise ValueError(f"unexpected PCM length for {path}")
            print(path.name, count, channels, file=manifest)
