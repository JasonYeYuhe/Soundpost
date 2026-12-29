#!/usr/bin/env python3
"""Store screenshots: one line above the app's own screen (M28 S3).

    python3 scripts/compose_screenshots.py [locale …]

Reads the bare captures `screenshots.sh` wrote to `asc_policy.screenshot_raw_dir()` and the
lines in `metadata/<locale>/screenshot_captions.txt`, and writes the pictures `asc.py
screenshots` uploads to `asc_policy.screenshot_dir()`. The capture itself is only scaled: a
screenshot shows what the app really shows (M19 §4A).

Needs Pillow, which this Mac's `python3` has and CI does not, so it is imported only to draw.
The fonts are Noto Sans, whose licence (OFL) allows this use; the fonts of macOS are not
offered for it.
"""
import os
import re
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import asc_policy

FONT_DIR = os.path.expanduser("~/Library/Caches/Soundpost-build/fonts")
FONTS = {
    "en-US": os.path.expanduser("~/Library/Fonts/NotoSans-SemiBold.ttf"),
    "ja": os.path.join(FONT_DIR, "NotoSansJP[wght].ttf"),
    "zh-Hans": os.path.join(FONT_DIR, "NotoSansSC[wght].ttf"),
}
LARGEST, SMALLEST = 88, 68
BEZEL = 14
RADIUS = 150


def layout(canvas, capture):
    """Where the caption and the screen go, as (x, y, width, height)."""
    width, height = canvas
    screen_width = width * 4 // 5
    screen_height = round(screen_width * capture[1] / capture[0])
    x, y = (width - screen_width) // 2, height - screen_height - 70
    return {"screen": (x, y, screen_width, screen_height), "caption": (80, 90, width - 160, y - 90 - 60)}


def fit(caption, measure, width):
    """(font size, lines): one line if it fits, else two, broken after a comma or at a space.

    `measure(text, size)` gives a line's width.
    """
    halves = [(caption[:m.end()].strip(), caption[m.end():].strip())
              for m in re.finditer(r"[、，,]\s*|\s+", caption) if caption[m.end():].strip()]
    # After a comma first; never on an article; then wherever the two lines come out most alike.
    halves.sort(key=lambda h: (h[0][-1] not in "、，,", h[0].split()[-1] in ("a", "an", "the"),
                               abs(measure(h[0], 1) - measure(h[1], 1))))
    for size in range(LARGEST, SMALLEST - 1, -4):
        for lines in [(caption,)] + halves:
            if all(measure(line, size) <= width for line in lines):
                return size, list(lines)
    raise asc_policy.Refusal(f"This caption does not fit above a screenshot: {caption}")


def compose(capture, caption, font_path, out):
    from PIL import Image, ImageDraw, ImageFont

    def font(size):
        f = ImageFont.truetype(font_path, size)
        if "[wght]" in font_path:
            f.set_variation_by_axes([600])
        return f

    canvas = asc_policy.SCREENSHOT_SIZE
    box = layout(canvas, asc_policy.SCREENSHOT_CAPTURE_SIZE)
    # The warm charcoal of the shared video and the site.
    top, bottom = (74, 46, 34), (20, 16, 14)
    column = Image.new("RGB", (1, canvas[1]))
    for y in range(canvas[1]):
        t = y / (canvas[1] - 1)
        column.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)))
    picture = column.resize(canvas)
    draw = ImageDraw.Draw(picture)

    x, y, w, h = box["screen"]
    draw.rounded_rectangle((x - BEZEL, y - BEZEL, x + w + BEZEL, y + h + BEZEL), RADIUS + BEZEL, fill=(0, 0, 0),
                           outline=(96, 80, 70), width=3)
    screen = Image.open(capture).convert("RGB").resize((w, h), Image.LANCZOS)
    # Drawn at four times the size and reduced, so the corners are smooth.
    mask = Image.new("L", (w * 4, h * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w * 4 - 1, h * 4 - 1), RADIUS * 4, fill=255)
    picture.paste(screen, (x, y), mask.resize((w, h), Image.LANCZOS))

    cx, cy, cw, ch = box["caption"]
    size, lines = fit(caption, lambda text, size: font(size).getlength(text), cw)
    step = round(size * 1.32)
    first = cy + (ch - step * len(lines)) / 2 + step / 2
    for i, line in enumerate(lines):
        draw.text((canvas[0] / 2, first + i * step), line, font=font(size), fill=(250, 241, 231), anchor="mm")
    picture.save(out)


def main(locales):
    raw, store = asc_policy.screenshot_raw_dir(), asc_policy.screenshot_dir()
    for locale in locales:
        if not os.path.exists(FONTS[locale]):
            raise asc_policy.Refusal(f"{FONTS[locale]} is missing (Noto Sans, from github.com/google/fonts).")
        names = asc_policy.screenshot_files(os.listdir(os.path.join(raw, locale)))
        with open(os.path.join(HERE, "..", "metadata", locale, "screenshot_captions.txt"), encoding="utf-8") as f:
            captions = asc_policy.screenshot_captions(f.read())
        folder = os.path.join(store, locale)
        shutil.rmtree(folder, ignore_errors=True)
        os.makedirs(folder)
        open(os.path.join(store, ".no-sweep"), "a").close()   # the daily cleanup leaves it alone
        for name, caption in zip(names, captions.values()):
            compose(os.path.join(raw, locale, name), caption, FONTS[locale], os.path.join(folder, name))
        print(f"  {locale}: {len(names)} pictures in {folder}")


if __name__ == "__main__":
    try:
        main(sys.argv[1:] or sorted(FONTS))
    except asc_policy.Refusal as refusal:
        sys.exit(str(refusal))
