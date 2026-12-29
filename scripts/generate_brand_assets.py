#!/usr/bin/env python3
"""Regenerate every Mosix logo and app icon from the M mark in logo.svg.

Writes the brand set in assets/brand/logo (SVG and PNG at 1x, 2x and 4x), the
iOS and macOS app icon sets, the Windows .ico, the Linux packaging icons and
the Android TV wordmark; then the app's other icons: the colored iOS sets, the
holiday icon in a Santa hat and the mark of the opening. The wordmark is set in
Google Sans Flex, the app's own font, so the SVG files carry outlines and need
no installed font. scripts/brand_images.json lists every icon file, and
scripts/upstream/check_brand.py fails when one of them is not in it.

Requires Pillow, fontTools and CairoSVG:

    pip install pillow fonttools cairosvg
    python3 scripts/generate_brand_assets.py
"""

import hashlib
import io
import json
import math
import re
from pathlib import Path

import cairosvg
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


# ------------------------------------------------------- icon variants ---

RES = ROOT / "android/app/src/main/res"
IOS = ROOT / "ios/Runner/Assets.xcassets"

# The M in overlapping parts, for an opening whose legs play: a V that stands
# still and two legs whose tops stay hidden in it. lib/widgets/motion/
# brand_mark.dart draws the same three.
M_VALLEY = "M170,190 512,515 854,190 854,354 512,665 170,354Z"
M_LEGS = {
    "left": "M170,272 300,393 300,890 170,760Z",
    "right": "M854,272 724,393 724,890 854,760Z",
}

SANTA_HAT = """<g transform="translate({x} {y}) rotate({turn}) scale({scale})">
<path d="M-50,0C-50,-58 -22,-104 22,-104C64,-104 92,-70 98,-24L70,-10L50,0zM-44,-20H44a20,20 0 0,1 0,40H-44a20,20 0 0,1 0,-40zM64,-8a22,22 0 1,0 44,0a22,22 0 1,0 -44,0z" fill="none" stroke="#000000" stroke-width="16" stroke-linejoin="round"/>
<path d="M-50,0C-50,-58 -22,-104 22,-104C64,-104 92,-70 98,-24L70,-10L50,0z" fill="#E2493F"/>
<path d="M24,-60C50,-58 66,-42 71,-18L52,-8C50,-32 42,-48 24,-60z" fill="#B8322B"/>
<path d="M-44,-20H44a20,20 0 0,1 0,40H-44a20,20 0 0,1 0,-40zM64,-8a22,22 0 1,0 44,0a22,22 0 1,0 -44,0z" fill="#FFFFFF"/>
</g>"""
HAT = {"x": 157, "y": 180, "turn": -12, "scale": 0.84}
SNOW = [(92, 112, 9, .9), (70, 236, 6, .55), (60, 336, 8, .8), (450, 300, 9, .9),
        (446, 190, 6, .55), (300, 64, 6, .5), (404, 84, 7, .7)]
BANK_BEHIND = ("M-128,478C-90,478 -40,463 0,446C80,412 150,406 236,424C330,444 410,404 "
               "512,410C560,412.8 600,420 640,424V640H-128z")
BANK = ("M-128,462C-90,462 -40,454.7 0,440C60,418 124,420 176,434C206,442 218,414 "
        "256,412C294,410 308,440 344,430C380,420 462,432 512,448C552,460.8 600,468 640,468V640H-128z")
HOLIDAY_M = {"x": 116, "y": 158, "scale": 0.41}  # its feet stand in the snow


def variant_colors():
    """Each icon's background and mark, from lib/models/app_icon_variant.dart."""
    source = (ROOT / "lib/models/app_icon_variant.dart").read_text()
    return {name: (f"#{back}", f"#{mark}") for name, back, mark in re.findall(
        r"\n  \w+\('(\w+)', 0xFF([0-9A-F]{6}), 0xFF([0-9A-F]{6})\)", source)}


def flat_icon(size, background, mark):
    def paint(c, f):
        c.paste(rgb(background) + (255,), (0, 0) + c.size)
        m = size * f * 0.62
        draw_mark(c, ((size * f - m) / 2, (size * f - m) / 2, m, m), mark)
    return supersample((size, size), paint, factor=2)


def holiday_svg(radius=0, inset=0):
    """The M in a Santa hat, standing in the snow, on a 512 tile."""
    k = (512 - 2 * inset) / 512
    m = HOLIDAY_M
    flakes = "".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#fff" opacity="{a}"/>'
                     for x, y, r, a in SNOW)
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">'
        + f'<clipPath id="tile"><rect width="512" height="512" rx="{radius * 512}"/></clipPath>'
        + f'<g transform="translate({inset} {inset}) scale({k})"><g clip-path="url(#tile)">'
        + f'<rect width="512" height="512" fill="#000000"/>{flakes}'
        + f'<path d="{BANK_BEHIND}" fill="{MIST}" opacity=".38"/>'
        + f'<g transform="translate({m["x"] - 170 * m["scale"]:.2f} {m["y"] - 190 * m["scale"]:.2f}) '
          f'scale({m["scale"]})"><path d="{M_PATH}" fill="{variant_colors()["holiday"][1]}"/></g>'
        + SANTA_HAT.format(**HAT) + f'<path d="{BANK}" fill="#fff"/></g></g></svg>\n')


def holiday_png(size, radius=0.0, inset=0):
    data = cairosvg.svg2png(holiday_svg(radius, inset).encode(),
                            output_width=size * 2, output_height=size * 2)
    return Image.open(io.BytesIO(data)).convert("RGBA").resize((size, size), Image.LANCZOS)


VECTOR = """<?xml version="1.0" encoding="utf-8"?>
<!-- {about} Written by scripts/generate_brand_assets.py. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="{dp}dp"
    android:height="{dp}dp"
    android:viewportWidth="{view}"
    android:viewportHeight="{view}">
{body}</vector>
"""


def vector_path(data, color, alpha=None, name=None, indent=8, stroke=False):
    pad = " " * indent
    lines = [f'{pad}<path']
    if name:
        lines.append(f'{pad}    android:name="{name}"')
    lines.append(f'{pad}    android:pathData="{data}"')
    if stroke:
        lines += [f'{pad}    android:strokeColor="{color}"', f'{pad}    android:strokeWidth="16"',
                  f'{pad}    android:strokeLineJoin="round" />']
    elif alpha is not None:
        lines += [f'{pad}    android:fillColor="{color}"', f'{pad}    android:fillAlpha="{alpha}" />']
    else:
        lines.append(f'{pad}    android:fillColor="{color}" />')
    return "\n".join(lines) + "\n"


def write_android_holiday():
    circle = lambda x, y, r: f"M{x - r},{y}a{r},{r} 0 1,0 {2 * r},0a{r},{r} 0 1,0 {-2 * r},0z"
    group = '    <group\n        android:translateX="128"\n        android:translateY="128">\n'
    body = vector_path("M0,0h768v768h-768z", "#000000", indent=4) + group
    body += "".join(vector_path(circle(x, y, r), "#FFFFFF", a) for x, y, r, a in SNOW)
    body += vector_path(BANK_BEHIND, "#" + MIST[1:].upper(), 0.38) + "    </group>\n"
    (RES / "drawable/app_icon_holiday_background.xml").write_text(VECTOR.format(
        about="The holiday icon's sky: black, snowflakes and the bank behind. The launcher "
              "shows the middle 512 units.", dp=108, view=768, body=body))
    m, hat = HOLIDAY_M, HAT
    parts = re.findall(r'<path d="([^"]+)" fill="([^"]+)"(?: stroke="([^"]+)")?', SANTA_HAT)
    body = group + (
        f'        <group\n            android:scaleX="{m["scale"]}"\n            android:scaleY="{m["scale"]}"\n'
        f'            android:translateX="{m["x"] - 170 * m["scale"]:.2f}"\n'
        f'            android:translateY="{m["y"] - 190 * m["scale"]:.2f}">\n'
        + vector_path(M_PATH, variant_colors()["brand"][1], indent=12) + "        </group>\n"
        f'        <group\n            android:rotation="{hat["turn"]}"\n            android:scaleX="{hat["scale"]}"\n'
        f'            android:scaleY="{hat["scale"]}"\n            android:translateX="{hat["x"]}"\n'
        f'            android:translateY="{hat["y"]}">\n'
        "            <!-- A gap in the background color parts the hat from the mark. -->\n"
        + "".join(vector_path(d, stroke or fill, indent=12, stroke=bool(stroke))
                  for d, fill, stroke in parts)
        + "        </group>\n" + vector_path(BANK, "#FFFFFF") + "    </group>\n")
    (RES / "drawable/app_icon_holiday_foreground.xml").write_text(VECTOR.format(
        about="The holiday icon's M in a Santa hat, its feet in the snow. The launcher shows "
              "the middle 512 units.", dp=108, view=768, body=body))


def write_opening_mark():
    """The M of Android's splash screen, 96 dp high in the middle of 288."""
    s = 96 / (M_BOX[3] - M_BOX[1])
    body = (
        f'    <group\n        android:scaleX="{s:.6f}"\n        android:scaleY="{s:.6f}"\n'
        f'        android:translateX="{144 - 512 * s:.4f}"\n        android:translateY="{144 - 540 * s:.4f}">\n'
        + vector_path(M_VALLEY, "?attr/openingMark"))
    for name, data in M_LEGS.items():
        body += f'        <group android:name="{name}">\n' + vector_path(
            data, "?attr/openingMark", indent=12) + "        </group>\n"
    (RES / "drawable/opening_mark.xml").write_text(VECTOR.format(
        about="The M mark in the middle of a splash screen icon. Its legs are groups of "
              "their own, for opening_mark_playing to move.", dp=288, view=288,
        body=body + "    </group>\n"))
    # The beat of lib/widgets/opening/opening_beat.dart, which goes on with it.
    beat = (ROOT / "lib/widgets/opening/opening_beat.dart").read_text()
    reach = float(re.search(r"legReach = ([\d.]+);", beat)[1])
    length = float(re.search(r"length = ([\d.]+);", beat)[1])
    out = ('<?xml version="1.0" encoding="utf-8"?>\n'
           "<!-- The mark while the app loads: its legs play. The same beat as\n"
           "     lib/widgets/opening/opening_beat.dart, which goes on with it. Written by\n"
           "     scripts/generate_brand_assets.py. -->\n"
           '<animated-vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
           '    xmlns:aapt="http://schemas.android.com/aapt"\n'
           '    android:drawable="@drawable/opening_mark">\n')
    for name in M_LEGS:
        keys = re.search(rf"static const {name} = \[(.*?)\];", beat, re.S)[1]
        out += (f'    <target android:name="{name}">\n        <aapt:attr name="android:animation">\n'
                f'            <objectAnimator\n                android:duration="{round(length * 1000)}"\n'
                '                android:interpolator="@android:interpolator/linear"\n'
                '                android:repeatCount="infinite">\n'
                '                <propertyValuesHolder android:propertyName="translateY">\n')
        for at, value in re.findall(r"\(([\d.]+), (-?[\d.]+)\)", keys):
            out += (f'                    <keyframe\n                        android:fraction="{float(at) / length:.5g}"\n'
                    '                        android:interpolator="@android:interpolator/accelerate_decelerate"\n'
                    f'                        android:value="{float(value) * reach:g}"\n'
                    '                        android:valueType="floatType" />\n')
        out += ("                </propertyValuesHolder>\n            </objectAnimator>\n"
                "        </aapt:attr>\n    </target>\n")
    (RES / "drawable/opening_mark_playing.xml").write_text(out + "</animated-vector>\n")


def write_icon_variants():
    colors = variant_colors()
    for name, (background, mark) in colors.items():
        folder = IOS / f"AppIcon{name.capitalize()}.appiconset"
        if name == "brand" or not folder.is_dir():
            continue
        icon = holiday_png(1024) if name == "holiday" else flat_icon(1024, background, mark)
        icon.convert("RGB").save(folder / f"AppIcon{name.capitalize()}.png", optimize=True)
    for scale, suffix in ((1, ""), (2, "@2x"), (3, "@3x")):
        side = 120 * scale
        def paint(c, f):
            h = 96 * scale * f
            draw_mark(c, ((side * f - h) / 2, (side * f - h) / 2, h, h), colors["brand"][1])
        supersample((side, side), paint).save(
            IOS / f"LaunchImage.imageset/LaunchImage{suffix}.png", optimize=True)
    holiday_png(256).convert("RGB").save(ROOT / "assets/images/app_icon_holiday.png", optimize=True)
    holiday_png(512, 0.225, 50).save(
        ROOT / "macos/Runner/Assets.xcassets/HolidayIcon.imageset/HolidayIcon.png", optimize=True)
    holiday_png(256, 0.2).save(ROOT / "windows/runner/resources/holiday_icon.ico", sizes=[(256, 256)])
    write_android_holiday()
    write_opening_mark()


def write_manifest():
    """Lists every icon file, so one that upstream adds or changes stands out."""
    import sys
    sys.path.insert(0, str(ROOT / "scripts/upstream"))
    from check_brand import icon_files
    (ROOT / "scripts/brand_images.json").write_text(json.dumps(
        {str(path.relative_to(ROOT)): hashlib.sha256(path.read_bytes()).hexdigest()
         for path in icon_files(ROOT)}, indent=2) + "\n")


if __name__ == "__main__":
    write_brand()
    write_platform_icons()
    write_icon_variants()
    write_manifest()
    print("Brand assets written.")
