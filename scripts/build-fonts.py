"""Bundle Roboto and Roboto Mono from the Flutter SDK, plus the few symbols
the lessons use that those fonts lack. Bundling keeps the app working offline
and means it never asks a font server for anything.

Usage: python scripts/build-fonts.py PATH_TO_FLUTTER   (needs fonttools)
"""
import math
from pathlib import Path
import shutil
import sys

from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

OUT = Path(__file__).resolve().parent.parent / "apps/solveit/assets/fonts"

# Joiners, direction marks and separators that take no space.
INVISIBLE = (0x200C, 0x200D, 0x200E, 0x200F, 0x2028, 0x2029, 0x2060)


def stroke(pen, points, width):
    """Draw each segment as its own clockwise rectangle with square ends."""
    for (x1, y1), (x2, y2) in zip(points, points[1:]):
        length = math.hypot(x2 - x1, y2 - y1)
        ux, uy = (x2 - x1) / length * width / 2, (y2 - y1) / length * width / 2
        corners = [(x1 - ux - uy, y1 - uy + ux), (x2 + ux - uy, y2 + uy + ux),
                   (x2 + ux + uy, y2 + uy - ux), (x1 - ux + uy, y1 - uy - ux)]
        pen.moveTo(tuple(map(round, corners[0])))
        for corner in corners[1:]:
            pen.lineTo(tuple(map(round, corner)))
        pen.closePath()


def add_symbols(font, width):
    cmap, glyphs = font.getBestCmap(), font.getGlyphSet()
    advance = glyphs[cmap[ord("0")]].width
    mono = glyphs[cmap[ord("i")]].width == advance
    wide = advance if mono else round(advance * 1.5)
    left, right, mid, head = 0.1 * wide, 0.9 * wide, 620, 0.24 * wide
    arrow = [(left, mid), (right, mid)]
    right_head = [(right - head, mid + head), (right, mid), (right - head, mid - head)]
    left_head = [(left + head, mid + head), (left, mid), (left + head, mid - head)]
    size = right - left
    low, high = mid - size / 2, mid + size / 2
    drawings = {
        0x2190: [arrow, left_head],
        0x2192: [arrow, right_head],
        0x2194: [arrow, right_head, left_head],
        0x2197: [[(left, low), (right, high)], [(right - head * 1.5, high), (right, high), (right, high - head * 1.5)]],
        0x2198: [[(left, high), (right, low)], [(right - head * 1.5, low), (right, low), (right, low + head * 1.5)]],
        0x2713: [[(left, mid), (left + size * .35, mid - size * .35), (right, mid + size * .4)]],
    }
    added = {}
    for code, lines in drawings.items():
        pen = TTGlyphPen(None)
        for line in lines:
            stroke(pen, line, width)
        added[code] = (pen.glyph(), wide)
    pen = TTGlyphPen(glyphs)
    two = glyphs[cmap[ord("2")]]
    scale = 1 if mono else .62
    two.draw(TransformPen(pen, (.62, 0, 0, .62, advance * .19 if mono else 0, -250)))
    added[0x2082] = (pen.glyph(), round(advance * scale))

    order = font.getGlyphOrder()
    for code, (glyph, glyph_width) in added.items():
        name = f"uni{code:04X}"
        order.append(name)
        font["glyf"].glyphs[name] = glyph
        glyph.recalcBounds(font["glyf"])
        font["hmtx"][name] = (glyph_width, getattr(glyph, "xMin", 0))
        for table in font["cmap"].tables:
            if table.isUnicode():
                table.cmap[code] = name
    font.setGlyphOrder(order)
    font["glyf"].glyphOrder = order
    for table in font["cmap"].tables:
        if table.isUnicode():
            table.cmap[0x2205] = cmap[ord("Ø")]  # Empty set.
            table.cmap.setdefault(0x202F, cmap[ord(" ")])  # Narrow space in times.
            for code in INVISIBLE:
                table.cmap.setdefault(code, cmap[0x200B])
    font["maxp"].numGlyphs = len(order)
    for table in ("hdmx", "VDMX", "LTSH", "DSIG"):  # Per-glyph caches, now stale.
        if table in font:
            del font[table]


def main():
    cache = Path(sys.argv[1]) / "bin/cache"
    roboto = cache / "artifacts/material_fonts"
    mono = cache / "dart-sdk/bin/resources/devtools/assets/fonts/Roboto_Mono/RobotoMono-Regular.ttf"
    OUT.mkdir(parents=True, exist_ok=True)
    for source, name, width in [
        (roboto / "roboto-regular.ttf", "roboto-regular.ttf", 150),
        (roboto / "roboto-medium.ttf", "roboto-medium.ttf", 190),
        (roboto / "roboto-bold.ttf", "roboto-bold.ttf", 240),
        (mono, "roboto-mono-regular.ttf", 140),
    ]:
        font = TTFont(source)
        add_symbols(font, width)
        font.save(OUT / name)
    shutil.copyfile(roboto / "roboto_license.txt", OUT / "LICENSE.txt")


if __name__ == "__main__":
    main()
