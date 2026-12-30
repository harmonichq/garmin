"""Draws Harmonic's line marks (trend arrow, tick, cross, clock, minus, plus, chevron, microphone) into small fonts,
and the app's icon, at the exact sizes this watch shows them.

The watch rounds pen widths and shape corners to whole pixels, so a small mark drawn from
lines and circles shows its ends wider than its lines. A font keeps the smooth edges and
still takes any colour. Fonts go to resources/fonts/ and field/resources/fonts/, the icon to
resources/drawables/icon.png. Usage: python3 tools/marks.py
"""
import math, os
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
UP = 16                             # drawn this many times larger, then scaled down
DEGREES = (90, 45, 0, -45, -90)     # Status.arrow(), in the order Draw.arrow() looks for them


def arrow(size, deg):
    """The path M-17 0H15 M3 -13L17 0L3 13 with a 6-wide round line, in Harmonic's 40-unit grid."""
    k, a = size / 40, math.radians(deg)
    turn = lambda x, y: (k * (x * math.cos(a) + y * math.sin(a)), k * (y * math.cos(a) - x * math.sin(a)))
    return 6 * k, [[turn(-17, 0), turn(15, 0)], [turn(3, -13), turn(17, 0), turn(3, 13)]], None


def grid(size, stroke, *paths, ring=None):
    """Paths in Harmonic's 24-unit icon grid, centred; ring is a circle's radius."""
    k = size / 24
    return stroke * k, [[((x - 12) * k, (y - 12) * k) for x, y in p] for p in paths], ring and ring * k


def mic(k, width):
    """The microphone, k times the design's (mockups/watch_meal.py): its body, the arc under it, and its stand."""
    bend = lambda x, y, r, a, b: [(x + r * math.cos(math.radians(d)), y + r * math.sin(math.radians(d))) for d in range(a, b + 1, 6)]
    body = bend(0, -8, 4, 180, 360) + bend(0, -2, 4, 0, 180) + [(-4, -8)]
    arc = [(8.5, -2)] + bend(0, -1.5, 8.5, 0, 180) + [(-8.5, -2)]
    return width, [[(k * x, k * y) for x, y in p] for p in (body, arc, [(0, 7), (0, 12)], [(-4.5, 12), (4.5, 12)])], None


CROSS = ([(6, 6), (18, 18)], [(18, 6), (6, 18)])
CLOCK = ([(12, 7), (12, 12), (15, 14)],)
# In the order of Draw's TICK to MIC, after the five arrows.
MARKS = [(8, [[(-20, 0), (-6, 14), (20, -14)]], None),             # a result's tick
         grid(56, 2.5, *CROSS), grid(28, 2.4, *CROSS),
         grid(28, 2.2, *CLOCK, ring=9), grid(30, 2.2, *CLOCK, ring=9),
         # Half a pixel over, so a line of 5 fills whole pixels.
         (5, [[(-13.5, 0.5), (14.5, 0.5)]], None),
         (5, [[(-13.5, 0.5), (14.5, 0.5)], [(0.5, -13.5), (0.5, 14.5)]], None),
         (3.5, [[(-6.5, 0), (-2, 5), (6.5, -4.5)]], None),         # Correction's tick
         (3, [[(-5, -5), (5, 5)], [(5, -5), (-5, 5)]], None),      # on the delete key
         (3.5, [[(-7, -3.5), (0, 3.5), (7, -3.5)]], None),         # opens the list of candies
         mic(1.1, 2.9), mic(1.9, 4)]                               # on the home screen, and while listening


def glyph(mark, cell):
    width, paths, ring = mark
    im = Image.new("L", (cell * UP, cell * UP))
    d = ImageDraw.Draw(im)
    at = lambda p: (cell * UP / 2 + p[0] * UP, cell * UP / 2 + p[1] * UP)
    r = width * UP / 2
    for path in paths:
        pts = [at(p) for p in path]
        for (x1, y1), (x2, y2) in zip(pts, pts[1:]):
            n = math.hypot(x2 - x1, y2 - y1)
            ox, oy = -(y2 - y1) / n * r, (x2 - x1) / n * r
            d.polygon([(x1 + ox, y1 + oy), (x2 + ox, y2 + oy), (x2 - ox, y2 - oy), (x1 - ox, y1 - oy)], fill=255)
        for x, y in pts:
            d.ellipse((x - r, y - r, x + r, y + r), fill=255)
    if ring:
        c = cell * UP / 2
        d.ellipse((c - ring * UP - r, c - ring * UP - r, c + ring * UP + r, c + ring * UP + r), outline=255, width=round(2 * r))
    return im.resize((cell, cell), Image.BOX)


def font(path, marks, cell):
    """Every glyph fills one square cell, so a mark is placed by its centre. Codes start at A."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    cols = min(len(marks), 5)
    rows = -(-len(marks) // cols)
    sheet = Image.new("L", (cols * cell, rows * cell))
    out = [f'info face="{os.path.basename(path)}" size={cell} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=0,0 outline=0',
           f'common lineHeight={cell} base={cell} scaleW={sheet.width} scaleH={sheet.height} pages=1 packed=0 alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0',
           f'page id=0 file="{os.path.basename(path)}.png"', f"chars count={len(marks)}"]
    for i, mark in enumerate(marks):
        x, y = i % cols * cell, i // cols * cell
        sheet.paste(glyph(mark, cell), (x, y))
        out.append(f"char id={65 + i} x={x} y={y} width={cell} height={cell} xoffset=0 yoffset=0 xadvance={cell} page=0 chnl=15")
    sheet.save(path + ".png")
    open(path + ".fnt", "w").write("\n".join(out) + "\n")


def icon(path, size):
    """The phone app's mark: its dark H (harmonic_launcher_foreground.xml) on light blue, in
    the 72 of the drawing's 108 units that Android shows."""
    h = ((41.09, 69.55), (41.09, 38.45), (46.90, 38.45), (46.90, 51.22), (61.10, 51.22), (61.10, 38.45),
         (66.91, 38.45), (66.91, 69.55), (61.10, 69.55), (61.10, 56.09), (46.90, 56.09), (46.90, 69.55))
    n = size * UP
    circle, letter = Image.new("L", (n, n)), Image.new("L", (n, n))
    ImageDraw.Draw(circle).ellipse((0, 0, n - 1, n - 1), fill=255)
    ImageDraw.Draw(letter).polygon([((x - 18) / 72 * n, (y - 18) / 72 * n) for x, y in h], fill=255)
    im = Image.new("RGB", (size, size), "#7AA8E6")
    im.paste("#0D1522", (0, 0), letter.resize((size, size), Image.BOX))
    im.putalpha(circle.resize((size, size), Image.BOX))
    im.save(path)


font(f"{ROOT}/resources/fonts/marks", [arrow(29, d) for d in DEGREES] + MARKS, 52)
font(f"{ROOT}/resources/fonts/glance", [arrow(20.8, d) for d in DEGREES], 26)
# The data field's five number sizes (Cell.SIZES), each with an arrow 0.4 of it.
font(f"{ROOT}/field/resources/fonts/arrows", [arrow(p * 0.4, d) for p in (132, 117, 87, 77, 59) for d in DEGREES], 58)
icon(f"{ROOT}/resources/drawables/icon.png", 65)
