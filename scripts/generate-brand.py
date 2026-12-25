"""Export the Reasonmint mark for the web and Android launchers.

The mark is one step up: a line that moves from a starting point to the next
idea. Run from the repository root with: python scripts/generate-brand.py
"""

from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
WEB = ROOT / "apps" / "solveit" / "web"
RES = ROOT / "apps" / "solveit" / "android" / "app" / "src" / "main" / "res"
BLUE = "#1D5BD8"
WHITE = "#FFFFFF"
INK = "#10192B"
PAPER = "#F7F9FC"
# Same unit-square geometry as BrandMarkPainter in lib/ui/app_theme.dart.
STEP = [(.24, .67), (.47, .67), (.47, .36), (.68, .36)]
DOT, STROKE, DOT_RADIUS = (.73, .36), .105, .105
FONT_PATH = next(
    path for path in (
        Path("C:/Windows/Fonts/segoeuib.ttf"),
        Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"),
    ) if path.exists()
)


def draw_step(draw, left, top, size, color=WHITE):
    points = [(left + x * size, top + y * size) for x, y in STEP]
    width = STROKE * size
    draw.line(points, fill=color, width=round(width))
    for x, y in points:
        r = width / 2
        draw.ellipse((x - r, y - r, x + r, y + r), fill=color)
    x, y, r = left + DOT[0] * size, top + DOT[1] * size, DOT_RADIUS * size
    draw.ellipse((x - r, y - r, x + r, y + r), fill=color)


def square_icon(pixels, inset=0.0):
    canvas = Image.new("RGB", (2048, 2048), BLUE)
    draw_step(ImageDraw.Draw(canvas), 2048 * inset, 2048 * inset, 2048 * (1 - 2 * inset))
    return canvas.resize((pixels, pixels), Image.Resampling.LANCZOS)


def adaptive_foreground():
    canvas = Image.new("RGBA", (1728, 1728), (255, 255, 255, 0))
    draw_step(ImageDraw.Draw(canvas), 1728 * .2, 1728 * .2, 1728 * .6)
    return canvas.resize((432, 432), Image.Resampling.LANCZOS)


def svg_step(size=512):
    path = " L ".join(f"{x * size:.1f} {y * size:.1f}" for x, y in STEP)
    return (
        f'<path d="M {path}" fill="none" stroke="{WHITE}" stroke-width="{STROKE * size:.1f}" '
        f'stroke-linecap="round" stroke-linejoin="round"/>'
        f'<circle cx="{DOT[0] * size:.1f}" cy="{DOT[1] * size:.1f}" r="{DOT_RADIUS * size:.1f}" fill="{WHITE}"/>'
    )


def main():
    (WEB / "favicon.svg").write_text(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" role="img" aria-label="Reasonmint">'
        f'<rect width="512" height="512" rx="116" fill="{BLUE}"/>{svg_step()}</svg>\n',
        encoding="utf-8")
    (WEB / "wordmark.svg").write_text(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 700 140" role="img" aria-label="Reasonmint">'
        f'<g transform="translate(10 10) scale(.234375)"><rect width="512" height="512" rx="116" fill="{BLUE}"/>{svg_step()}</g>'
        f'<text x="156" y="101" fill="{INK}" font-family="Segoe UI, Roboto, Arial, sans-serif" font-size="88" font-weight="700" letter-spacing="-3">Reasonmint</text></svg>\n',
        encoding="utf-8")

    preview = Image.new("RGB", (1400, 360), PAPER)
    draw = ImageDraw.Draw(preview)
    draw.rounded_rectangle((90, 80, 290, 280), 46, fill=BLUE)
    draw_step(draw, 90, 80, 200)
    draw.text((335, 180), "Reasonmint", font=ImageFont.truetype(str(FONT_PATH), 160), fill=INK, anchor="lm")
    preview.save(ROOT / "docs" / "logo-preview.png")

    square_icon(512).save(WEB / "icons" / "Icon-512.png")
    square_icon(192).save(WEB / "icons" / "Icon-192.png")
    square_icon(512, .1).save(WEB / "icons" / "Icon-maskable-512.png")
    square_icon(192, .1).save(WEB / "icons" / "Icon-maskable-192.png")
    square_icon(32).save(WEB / "favicon.png")
    adaptive_foreground().save(RES / "drawable-nodpi" / "ic_launcher_foreground.png")
    for density, pixels in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96),
                            ("xxhdpi", 144), ("xxxhdpi", 192)):
        square_icon(pixels).save(RES / f"mipmap-{density}" / "ic_launcher.png")


if __name__ == "__main__":
    main()
