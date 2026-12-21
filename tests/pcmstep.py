"""Report the short AB/BA screening pairs against 5358ec4."""
from pathlib import Path

root = Path("measurements/pcmstep")


def screen(name, tool="audrelease"):
    folder = root / name
    if (folder / "reference.txt").read_text().strip() != "filterbank cases=512 words=819200 diff=0 PASS":
        raise ValueError(folder)
    for codec in ("mp2", "mp3"):
        path = folder / f"{tool}-audsong.{codec}-0.log.txt"
        rows = path.read_text().splitlines()
        if len(rows) != 26 or rows[1] != "frames=1149 diff=0 PASS" or rows[0] != (
                f"RAM:audsong.{codec} layer={codec[-1]} rate=44100 channels=2"):
            raise ValueError(path)
        print(name, codec)
        for pair, order in enumerate(("AB", "BA")):
            costs = {}
            for block, label in enumerate(order):
                group = []
                for i in range(3):
                    index = 2 + 12*pair + 6*block + 2*i
                    tick, perf = (row.split() for row in rows[index:index+2])
                    if (tick[:-1] != ["ticks", str(pair), label, str(i)]
                            or len(perf) != 9 or perf[0] != "perf"):
                        raise ValueError(path)
                    group.append(tuple(map(int, perf[1:])))
                row = sorted(group)[1]
                costs[label] = row[0]
                total = sum(row[1:4])
                print(label, *row, f"IPC {total/row[0]:.3f}",
                      "/".join(f"{100*p/total:.2f}" for p in row[1:4]))
            print(f"{order} CCC change {100*(costs['B']/costs['A']-1):+.3f}%")


def check_rows():
    # Both steps read disjoint sets of 32-word blocks. The future odd taps
    # are available now, before the next DCT replaces row p-64.
    even = (10, 12, 14, 0, 2, 4)
    for p in range(0, 1024, 64):
        def start(t, tap):
            return (p - 64*t + 64*tap + 32*(tap & 1)) % 1024
        blocks = [{start(t, tap) for tap in range(16)} for t in (0, 1)]
        assert len(blocks[0] | blocks[1]) == 32
        assert start(0, 1) == (p + 64 + 32) % 1024
        for tap in even:
            assert start(1, tap+1) == start(0, tap) + 32
            assert start(0, tap) != start(1, 0)


if __name__ == "__main__":
    check_rows()
    for candidate in ("postpcm", "carry", "twostep"):
        screen(candidate)
