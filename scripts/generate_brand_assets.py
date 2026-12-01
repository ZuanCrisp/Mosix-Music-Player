#!/usr/bin/env python3
"""Regenerate every Mosix logo and app icon from the M mark in logo.svg.

Writes the brand set in assets/brand/logo (SVG and PNG at 1x, 2x and 4x), the
iOS and macOS app icon sets, the Windows .ico, the Linux packaging icons and
the Android TV wordmark. The wordmark is set in Google Sans Flex, the app's
own font, so the SVG files carry outlines and need no installed font.

Requires Pillow and fontTools:

    pip install pillow fonttools
    python3 scripts/generate_brand_assets.py
"""

import io
import json
import math
from pathlib import Path

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
BRAND = ROOT / "assets" / "brand" / "logo"
FONT_PATH = ROOT / "assets" / "fonts" / "GoogleSansFlex.ttf"
WORD = "Mosix"
WEIGHT = 600

# The M mark of logo.svg in its 1024 box.
M_POINTS = [
    (170, 190), (512, 515), (854, 190), (854, 760), (724, 890), (724, 472),
    (512, 665), (300, 472), (300, 890), (170, 760),
]
M_PATH = "M170 190 512 515 854 190v570L724 890V472L512 665 300 472V890L170 760Z"
M_BOX = (170, 190, 854, 890)  # left, top, right, bottom
STEEL = [
    (0.00, "#f7f8fa"), (0.16, "#969ba1"), (0.34, "#f4f6f8"), (0.51, "#656b72"),
    (0.68, "#e0e3e7"), (0.84, "#81878e"), (1.00, "#f6f7f9"),
]
BLACK = "#030304"
INK = "#111214"
MIST = "#c9cdd2"
WHITE = "#ffffff"


def rgb(color):
    color = color.lstrip("#")
    return tuple(int(color[i:i + 2], 16) for i in (0, 2, 4))


# ---------------------------------------------------------------- font ---

def _static_font():
    font = TTFont(FONT_PATH)
    if "fvar" in font:
        axes = {a.axisTag: a for a in font["fvar"].axes}
        location = {}
        if "wght" in axes:
            location["wght"] = max(axes["wght"].minValue,
                                   min(WEIGHT, axes["wght"].maxValue))
        for tag, axis in axes.items():
            location.setdefault(tag, axis.defaultValue)
        font = instancer.instantiateVariableFont(font, location)
    return font


STATIC_FONT = _static_font()
_buffer = io.BytesIO()
STATIC_FONT.save(_buffer)
FONT_BYTES = _buffer.getvalue()


def word_outline():
    """SVG path of WORD at 1 unit per em, baseline at 0, and its metrics."""
    font = STATIC_FONT
    cmap = font.getBestCmap()
    glyphs = font.getGlyphSet()
    upem = font["head"].unitsPerEm
    hmtx = font["hmtx"]
    pen = SVGPathPen(glyphs)
    x = 0
    for char in WORD:
        name = cmap[ord(char)]
        tpen = TransformPen(pen, (1, 0, 0, -1, x, 0))
        glyphs[name].draw(tpen)
        x += hmtx[name][0]
    cap = font["OS/2"].sCapHeight or int(upem * 0.7)
    return pen.getCommands(), x / upem, cap / upem, upem


WORD_PATH, WORD_ADVANCE, CAP_HEIGHT, UPEM = word_outline()


# -------------------------------------------------------------- raster ---

def gradient(size, stops):
    """A diagonal gradient image (top left to bottom right)."""
    w, h = size
    small = Image.new("RGB", (256, 256))
    px = small.load()
    for y in range(256):
        for x in range(256):
            t = (x + y) / 510
            for (a, ca), (b, cb) in zip(stops, stops[1:]):
                if a <= t <= b:
                    f = 0 if b == a else (t - a) / (b - a)
                    c1, c2 = rgb(ca), rgb(cb)
                    px[x, y] = tuple(round(c1[i] + (c2[i] - c1[i]) * f) for i in range(3))
                    break
    return small.resize((w, h), Image.BICUBIC)


def draw_mark(canvas, box, fill):
    """Draws the M scaled into box (x, y, w, h) on an RGBA canvas."""
    x, y, w, h = box
    l, t, r, b = M_BOX
    s = min(w / (r - l), h / (b - t))
    ox = x + (w - (r - l) * s) / 2 - l * s
    oy = y + (h - (b - t) * s) / 2 - t * s
    pts = [(ox + px * s, oy + py * s) for px, py in M_POINTS]
    mask = Image.new("L", canvas.size, 0)
    ImageDraw.Draw(mask).polygon(pts, fill=255)
    if fill == "steel":
        layer = gradient(canvas.size, STEEL).convert("RGBA")
    else:
        layer = Image.new("RGBA", canvas.size, rgb(fill) + (255,))
    canvas.paste(layer, (0, 0), mask)
    if fill == "steel":
        # Lit left face and a shaded right face, as in logo.svg.
        lit = [(ox + px * s, oy + py * s) for px, py in
               [(170, 190), (282, 297), (512, 515), (512, 590), (300, 472), (300, 890), (170, 760)]]
        shade = [(ox + px * s, oy + py * s) for px, py in
                 [(854, 190), (742, 297), (512, 515), (512, 590), (724, 472), (724, 890), (854, 760)]]
        over = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        d = ImageDraw.Draw(over)
        d.polygon(lit, fill=(255, 255, 255, 31))
        d.polygon(shade, fill=(17, 21, 26, 43))
        clipped = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        clipped.paste(over, (0, 0), mask)
        canvas.alpha_composite(clipped)


def draw_word(canvas, x, baseline, cap_px, color):
    size = cap_px / CAP_HEIGHT
    font = ImageFont.truetype(io.BytesIO(FONT_BYTES), round(size))
    ImageDraw.Draw(canvas).text((x, baseline), WORD, font=font,
                                fill=rgb(color) + (255,), anchor="ls")


def supersample(size, painter, factor=4):
    w, h = size
    big = Image.new("RGBA", (w * factor, h * factor), (0, 0, 0, 0))
    painter(big, factor)
    return big.resize((w, h), Image.LANCZOS)


# -------------------------------------------------------------- layout ---

MARK_W = 152  # the 1x mark is 152 x 200 (aspect of the M box with room)
MARK_H = 200


def mark_png(fill, scale):
    w, h = MARK_W * scale, MARK_H * scale
    def paint(c, f):
        draw_mark(c, (0, 0, w * f, h * f), fill)
    return supersample((w, h), paint)


def word_size(cap):
    return WORD_ADVANCE * cap / CAP_HEIGHT


def wordmark_png(color, scale):
    cap = 108 * scale
    pad = 12 * scale
    w = math.ceil(word_size(cap) + 2 * pad)
    h = 157 * scale
    base = round(h / 2 + cap / 2)
    def paint(c, f):
        draw_word(c, pad * f, base * f, cap * f, color)
    return supersample((w, h), paint)


def lockup_h_png(mark, text, scale):
    h = 200 * scale
    mark_h = 150 * scale
    mark_w = mark_h * (M_BOX[2] - M_BOX[0]) / (M_BOX[3] - M_BOX[1])
    gap = 36 * scale
    cap = 92 * scale
    w = math.ceil(25 * scale + mark_w + gap + word_size(cap) + 25 * scale)
    base = round(h / 2 + cap / 2)
    def paint(c, f):
        draw_mark(c, (25 * scale * f, (h - mark_h) / 2 * f, mark_w * f, mark_h * f), mark)
        draw_word(c, (25 * scale + mark_w + gap) * f, base * f, cap * f, text)
    return supersample((w, h), paint)


def lockup_s_png(mark, text, scale):
    cap = 70 * scale
    w = math.ceil(max(word_size(cap) + 40 * scale, 399 * scale))
    h = 353 * scale
    mark_h = 200 * scale
    base = round(mark_h + 30 * scale + cap + 20 * scale)
    tx = (w - word_size(cap)) / 2
    def paint(c, f):
        draw_mark(c, (0, 14 * scale * f, w * f, mark_h * f), mark)
        draw_word(c, tx * f, base * f, cap * f, text)
    return supersample((w, h), paint)


def badge_png(size, radius=0.0, inset=0.0):
    """The app icon: the steel M on a black tile."""
    def paint(c, f):
        s = size * f
        pad = inset * s
        tile = Image.new("RGBA", c.size, (0, 0, 0, 0))
        ImageDraw.Draw(tile).rounded_rectangle(
            (pad, pad, s - pad - 1, s - pad - 1), radius=radius * (s - 2 * pad),
            fill=rgb(BLACK) + (255,))
        c.alpha_composite(tile)
        area = s - 2 * pad
        m = area * 0.70
        draw_mark(c, (pad + (area - m) / 2, pad + (area - m) / 2, m, m), "steel")
    return supersample((size, size), paint, factor=2 if size >= 512 else 4)


# ----------------------------------------------------------------- svg ---

STEEL_DEFS = (
    '<defs><linearGradient id="steel" x1="0" y1="0" x2="1" y2="1">'
    + "".join(f'<stop offset="{round(o * 100)}%" stop-color="{c}"/>' for o, c in STEEL)
    + "</linearGradient></defs>"
)


def svg_mark(x, y, h, fill):
    s = h / (M_BOX[3] - M_BOX[1])
    tx = x - M_BOX[0] * s
    ty = y - M_BOX[1] * s
    paint = "url(#steel)" if fill == "steel" else fill
    return (f'<path transform="translate({tx:.3f} {ty:.3f}) scale({s:.5f})" '
            f'd="{M_PATH}" fill="{paint}"/>')


def svg_word(x, baseline, cap, color):
    s = cap / CAP_HEIGHT / UPEM
    return (f'<path transform="translate({x:.3f} {baseline:.3f}) scale({s:.6f})" '
            f'd="{WORD_PATH}" fill="{color}"/>')


def svg_doc(w, h, body, steel):
    defs = STEEL_DEFS if steel else ""
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w:.0f}" height="{h:.0f}" '
            f'viewBox="0 0 {w:.0f} {h:.0f}">{defs}{body}</svg>\n')


def mark_w_for(h):
    return h * (M_BOX[2] - M_BOX[0]) / (M_BOX[3] - M_BOX[1])


def write_brand():
    marks = {"black": BLACK, "white": WHITE, "mist": MIST, "teal": "steel"}
    lockups = {
        "black": (BLACK, BLACK), "white": (WHITE, WHITE),
        "dark": ("steel", INK), "light": ("steel", WHITE),
    }
    words = {"dark": INK, "light": WHITE}
    png, svg = BRAND / "png", BRAND / "svg"
    for name, fill in marks.items():
        for scale in (1, 2, 4):
            mark_png(fill, scale).save(png / f"mosix-mark-{name}@{scale}x.png", optimize=True)
        mh = MARK_H * 0.9
        body = svg_mark((MARK_W - mark_w_for(mh)) / 2, (MARK_H - mh) / 2, mh, fill)
        (svg / f"mosix-mark-{name}.svg").write_text(svg_doc(MARK_W, MARK_H, body, fill == "steel"))
    for name, color in words.items():
        for scale in (1, 2, 4):
            wordmark_png(color, scale).save(png / f"mosix-wordmark-{name}@{scale}x.png", optimize=True)
        cap, pad, h = 108, 12, 157
        w = word_size(cap) + 2 * pad
        (svg / f"mosix-wordmark-{name}.svg").write_text(
            svg_doc(w, h, svg_word(pad, h / 2 + cap / 2, cap, color), False))
    for name, (mark, text) in lockups.items():
        for scale in (1, 2, 4):
            lockup_h_png(mark, text, scale).save(
                png / f"mosix-lockup-horizontal-{name}@{scale}x.png", optimize=True)
            lockup_s_png(mark, text, scale).save(
                png / f"mosix-lockup-stacked-{name}@{scale}x.png", optimize=True)
        mh, gap, cap = 150, 36, 92
        mw = mark_w_for(mh)
        w = 25 + mw + gap + word_size(cap) + 25
        body = svg_mark(25, 25, mh, mark) + svg_word(25 + mw + gap, 100 + cap / 2, cap, text)
        (svg / f"mosix-lockup-horizontal-{name}.svg").write_text(svg_doc(w, 200, body, mark == "steel"))
        cap = 70
        w = max(word_size(cap) + 40, 399)
        mh = 200 * 0.97
        body = (svg_mark((w - mark_w_for(mh)) / 2, 14, mh, mark)
                + svg_word((w - word_size(cap)) / 2, 200 + 30 + cap + 20, cap, text))
        (svg / f"mosix-lockup-stacked-{name}.svg").write_text(svg_doc(w, 353, body, mark == "steel"))
    for scale, size in ((1, 512), (2, 1024), (4, 2048)):
        badge_png(size).save(png / f"mosix-badge@{scale}x.png", optimize=True)
    m = 1024 * 0.70
    body = (f'<rect width="1024" height="1024" fill="{BLACK}"/>'
            + svg_mark((1024 - mark_w_for(m)) / 2, (1024 - m) / 2, m, "steel"))
    (svg / "mosix-badge.svg").write_text(svg_doc(1024, 1024, body, True))


def write_platform_icons():
    # iOS: square and opaque; the system rounds the corners.
    ios = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    master = badge_png(1024).convert("RGB")
    for item in json.loads((ios / "Contents.json").read_text())["images"]:
        name = item.get("filename")
        if not name:
            continue
        px = round(float(item["size"].split("x")[0]) * int(item["scale"].rstrip("x")))
        master.resize((px, px), Image.LANCZOS).save(ios / name, optimize=True)
    # macOS: Apple's grid places a rounded tile inside the 1024 canvas.
    mac = ROOT / "macos/Runner/Assets.xcassets/AppIcon.appiconset"
    mac_master = badge_png(1024, radius=0.225, inset=100 / 1024)
    for px in (16, 32, 64, 128, 256, 512, 1024):
        mac_master.resize((px, px), Image.LANCZOS).save(mac / f"app_icon_{px}.png", optimize=True)
    # Windows and Linux: a rounded tile that fills the square.
    tile = badge_png(1024, radius=0.2)
    tile.save(ROOT / "windows/runner/resources/app_icon.ico",
              sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)])
    for px in (128, 256):
        tile.resize((px, px), Image.LANCZOS).save(
            ROOT / f"linux/packaging/icons/mosix-{px}.png", optimize=True)
    # Android TV banner wordmark.
    lockup_h_png("steel", WHITE, 1).save(
        ROOT / "android/app/src/main/res/drawable-nodpi/tv_wordmark.png", optimize=True)


if __name__ == "__main__":
    write_brand()
    write_platform_icons()
    print("Brand assets written.")
