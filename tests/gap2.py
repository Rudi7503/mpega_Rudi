"""Check Q16 addresses, sample ages and coefficient signs for distance two."""
import argparse
from pathlib import Path
import pcmstep

outer = {0, 1, 2, 3, 4, 5, 10, 11, 12, 13, 14, 15}
shared = {0, 1, 2, 3, 10, 11, 12, 13}


def check(initial):
    # A tag changes every time a ring row is replaced, even on wraparound.
    age = list(range(-16, 0))
    windows = []
    for t in range(18):
        pos = (initial - (t+1)*64) % 1024
        age[pos//64] = t
        current = {}
        for i in outer:
            first = (pos + i*64 + (i & 1)*32) % 1024
            current[i] = (age[first//64], tuple(range(first, first+32)))
        windows.append(current)
    for t in range(16):
        reused = {i for i in outer if windows[t][i] == windows[t+2].get((i+2) % 16)}
        assert reused == shared
        for i in shared:
            assert (i & 2) != ((i+2) & 2)
            assert ((i+2-6) % 16) - ((i-6) % 16) == 2
    slots = {}
    for t in range(18):
        d7 = 17-t
        if d7 < 2:
            assert not slots
        elif d7 & 2:
            saved = slots.pop(d7 & 1)
            assert set(saved) == outer - {0, 1, 10, 11}
            assert all(windows[t][i] == data for i, data in saved.items())
        else:
            assert d7 & 1 not in slots
            slots[d7 & 1] = {i+2: windows[t][i] for i in shared}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compact", action="store_true", help="check the two compact loop variants")
    args = parser.parse_args()
    for start in range(0, 1024, 64):
        check(start)
    print("16 ring positions x 16 window pairs, 8 reusable Q16 taps each PASS")
    pcmstep.root = Path("measurements")
    variants = ("compact", "small") if args.compact else ("gap2", "gapstream")
    for candidate in variants:
        for tool in ("audrelease", "audreverse"):
            print(tool)
            pcmstep.screen(candidate, tool)
