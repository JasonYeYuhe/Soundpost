#!/usr/bin/env python3
"""Is this screenshot the app, or an empty frame?

M19 §4A. The capture script's first version checked only the pixel dimensions, which
a completely black frame satisfies exactly as well as a rendered gallery does — so a
run that photographed the app before it had drawn produced five correctly-sized black
rectangles and reported success. A check that measures the artefact's shape cannot
fail for what is missing from inside it.

This reads the image itself: it downsamples to a small grid and requires the result to
vary. A blank frame has near-zero variance whatever colour it is; a screen with a
navigation bar, cards and text has a great deal. Stdlib only — zlib and struct — so
the release path gains no dependency.
"""
import functools, struct, sys, zlib


@functools.lru_cache(maxsize=1)   # both checks read the same frame
def read_png(path):
    """(width, height, [(r,g,b), ...]) for a truecolour or truecolour-alpha PNG."""
    with open(path, "rb") as f:
        data = f.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{path} is not a PNG")
    pos, idat, width = 8, b"", None
    while pos < len(data):
        length, kind = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + length]
        if kind == b"IHDR":
            width, height, depth, colour = struct.unpack(">IIBB", body[:10])
            interlace = body[12]
            if depth != 8 or colour not in (2, 6):
                raise ValueError(f"{path}: depth {depth} colour {colour} unsupported")
            # Adam7 stores seven sub-images rather than full scanlines. The loop below
            # would read them as rows and either raise or, worse, produce plausible
            # noise that passes a variance test — a check reporting "not blank" about
            # garbage. `simctl io screenshot` never emits one; if that ever changes,
            # this says so instead of guessing.
            if interlace != 0:
                raise ValueError(f"{path}: interlaced PNGs are not decoded here")
            channels = 3 if colour == 2 else 4
        elif kind == b"IDAT":
            idat += body
        elif kind == b"IEND":
            break
        pos += 12 + length
    raw = zlib.decompress(idat)

    stride = width * channels
    pixels, previous = [], bytearray(stride)
    at = 0
    for _ in range(height):
        filter_type = raw[at]; at += 1
        line = bytearray(raw[at:at + stride]); at += stride
        # The five PNG line filters, which are not optional: a screenshot uses Paeth
        # and Up throughout, and skipping them yields noise that passes any variance
        # test — the check would then report "not blank" about garbage.
        for i in range(stride):
            a = line[i - channels] if i >= channels else 0
            b = previous[i]
            c = previous[i - channels] if i >= channels else 0
            if filter_type == 1: line[i] = (line[i] + a) & 0xFF
            elif filter_type == 2: line[i] = (line[i] + b) & 0xFF
            elif filter_type == 3: line[i] = (line[i] + (a + b) // 2) & 0xFF
            elif filter_type == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[i] = (line[i] + pr) & 0xFF
        pixels.append(bytes(line))
        previous = line
    return width, height, channels, pixels


def island(path):
    """Is the Dynamic Island painted into this frame? The simulator leaves it out of most
    captures and puts it into the odd one: black where the status bar's middle should be."""
    width, height, channels, rows = read_png(path)
    row = rows[round(height * 0.036)]
    level = lambda at: sum(row[round(width * at) * channels:][:3])
    return level(0.5) < 15 < level(0.31)


def variance(path, grid=32):
    """(variance, mean) of the brightness at grid × grid evenly spaced points.

    **32, not 8** (M23 S6). An 8 × 8 grid is 64 single pixels, and on a light screen
    they can all land between the strokes: the zh-Hans search result — four cards of
    waveforms and text — read 23.3 and was rejected as blank twenty times running,
    and the en-US gallery passed at 32.1, by luck. At 32 × 32 every screen the capture
    takes reads 390–1,600 and a blank frame still reads 0.
    """
    width, height, channels, rows = read_png(path)
    samples = []
    for gy in range(grid):
        for gx in range(grid):
            x = min(width - 1, (gx * 2 + 1) * width // (2 * grid))
            y = min(height - 1, (gy * 2 + 1) * height // (2 * grid))
            row = rows[y]
            r, g, b = row[x * channels], row[x * channels + 1], row[x * channels + 2]
            samples.append((r + g + b) / 3.0)
    mean = sum(samples) / len(samples)
    return sum((s - mean) ** 2 for s in samples) / len(samples), mean


if __name__ == "__main__":
    failures = 0
    for path in sys.argv[1:]:
        var, mean = variance(path)
        # 25 sits between a blank frame's 0.0 and the screens this script actually
        # captures, which read ~390 to ~1,600 on the 32 × 32 grid (M23 S6), and ~200 for the
        # nearly empty sealed capsule (M28 S3, on an iPhone 17 Pro). On the old
        # 8 × 8 grid a light screen could fall under it — the onboarding page read 14.6,
        # the zh-Hans search result 23.3 — because 64 points can all miss the strokes;
        # on 32 × 32 those read ~960 and ~1,260. Anyone reusing this on a sparser
        # screen still has to re-measure rather than inherit the number.
        if var < 25:
            print(f"  ✗ {path}: variance {var:.1f}, mean {mean:.0f} — this is an empty frame,"
                  f" not the app", file=sys.stderr)
            failures += 1
        elif island(path):
            print(f"  ✗ {path}: the Dynamic Island is in this frame and not in the others", file=sys.stderr)
            failures += 1
    sys.exit(1 if failures else 0)
