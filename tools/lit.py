"""Bakes the watch's lit shapes into picture resources: the top glow, the buttons, the
keypad's keys and its Next/Log bar, and each control's held look.

The watch fills shapes with a gradient only through bitmap textures, which cost hundreds
of milliseconds a shape on the watch the first time they are drawn. Baked here, each
shape is one bitmap the watch copies. The colours and the drawing follow what the app
drew at run time before (sizes from mockups/draw4.py, colours from Harmonic's
frontend/ui/tokens.css), so the screens look the same.

Writes resources/drawables/lit/*.png and resources/drawables/lit.xml, whose ids the app
draws with (Rez.Drawables.<id>). Run it after changing a colour or a shape:

    python3 tools/lit.py
"""
import os
from PIL import Image, ImageChops, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "resources", "drawables")
S = 4  # supersampling, for smooth edges

# A lit gradient, top to bottom.
LIT = {
    "Blue": (0xA9CBFA, 0x4F86D6),
    "Red": (0xFF8F82, 0xD8402F),
    "Amber": (0xF2CB86, 0xC08A35),
    "Teal": (0xB5E0DF, 0x5E9F9F),
    "Surf": (0x4A4F58, 0x1D1F23),
    "Tint": (0x2E4A72, 0x15233A),   # Suggested and Pre-bolus waiting
    "Warn": (0x6A2F2A, 0x32140F),   # Carbs needed
    "Dark": (0x23262A, 0x131416),
    "Key": (0x454A53, 0x25282D),
    "KeyDark": (0x2A2D33, 0x17191C),
}

# The top glow for each reading level: colour and strength.
GLOWS = {"Blue": (0x4F86D6, 0.50), "Red": (0xE0483A, 0.62), "Yellow": (0xB98A1E, 0.50), "Grey": (0x5C6470, 0.40)}
GLOW_H = 196  # the glow's circles end at y 195

# Raised buttons: (width, height, radius, colours). Each is baked with its shadow, 10 px
# wider on each side and drawn 10 px left and 5 px up of the button.
BUTTONS = [
    (159, 56, 28, ["Blue", "Red", "Dark", "Surf"]),   # Home: Bolus (Finish, Cancel, Check) and Log carbs
    (330, 46, 23, ["Tint", "Warn"]),          # Home: what is asked of him, over the two buttons
    (50, 50, 25, ["Surf"]),                   # Home: the microphone
    (84, 84, 42, ["Surf"]),                   # Dose: minus and plus
    (206, 96, 26, ["Dark"]),                  # Dose: the amount, tapped to type it
    (300, 80, 40, ["Blue", "Teal", "Red", "Dark"]),   # Dose: Deliver, Log carbs; results: Try again and the like
    (92, 92, 46, ["Teal", "Blue", "Red", "Amber"]),   # Results: the lit circle
]

# A held control is its own picture darkened to this, drawn 2 px lower (pressed look A,
# design page, 2026-12-17). Each control here gets a "<id>Held" picture.
HELD = 0.72
HELD_IDS = ["B159x56Blue", "B159x56Red", "B159x56Surf", "B330x46Tint", "B330x46Warn", "B50x50Surf", "B84x84Surf", "B206x96Dark",
            "B300x80Blue", "B300x80Teal", "B300x80Red", "Key169", "KeyDark169", "Key112", "BarTeal", "BarBlue"]

# The keypad's bar while it takes no tap, darkened to this.
OFF = 0.45
OFF_IDS = ["BarTeal", "BarBlue"]

# Flat slabs: (id, width, height, radius, colours, edge strength, edge inset, edge width).
SLABS = [
    ("Key169", 169, 66.5, 5, "Key", 0.22, 4, 1.5),
    ("KeyDark169", 169, 66.5, 5, "KeyDark", 0.22, 4, 1.5),
    ("Key112", 112, 66.5, 5, "Key", 0.22, 4, 1.5),
    ("BarTeal", 454, 78, 0, "Teal", 0.8, 70, 2.0),
    ("BarBlue", 454, 78, 0, "Blue", 0.8, 70, 2.0),
]


def rgb(c): return ((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF)


def mix(a, b, t):
    """The app's Draw.mix: per channel, truncated."""
    return tuple(int(x + (y - x) * t) for x, y in zip(rgb(a), rgb(b)))


def to_int(c): return (c[0] << 16) | (c[1] << 8) | c[2]


def mask(size, box, r):
    """A rounded rectangle's coverage at 1x, from a supersampled drawing."""
    w, h = size
    m = Image.new("L", (w * S, h * S), 0)
    x, y, bw, bh = box
    if bw > 0 and bh > 0:
        ImageDraw.Draw(m).rounded_rectangle((x * S, y * S, (x + bw) * S - 1, (y + bh) * S - 1), r * S, fill=255)
    return m.resize((w, h), Image.LANCZOS)


def rows(size, top, h, colour):
    """A layer whose row i below `top` has colour(i / (h - 1)), as the app's gradient."""
    w, hh = size
    img = Image.new("RGB", size)
    px = img.load()
    for yy in range(hh):
        i = min(max(yy - top, 0), h - 1)
        c = colour(i / (h - 1.0))
        for xx in range(w):
            px[xx, yy] = c
    return img


def over(base, colour_img, cover, alpha=1.0):
    """Paints colour_img onto base where cover is, at alpha."""
    layer = colour_img.convert("RGBA")
    layer.putalpha(cover.point(lambda v: int(v * alpha)))
    base.alpha_composite(layer)


def glow(colour, strength):
    img = Image.new("RGB", (454, GLOW_H), (0, 0, 0))
    d = ImageDraw.Draw(img)
    r = 265
    while r > 70:
        c = mix(0, colour, strength * (265 - r) / 212.0)
        d.ellipse((227 - r, -70 - r, 227 + r, -70 + r), fill=c)
        r -= 2
    return img


def button(w, h, r, lit):
    size = (w + 20, h + 20)
    x, y = 10, 5
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    black = Image.new("RGB", size, (0, 0, 0))
    for e, a in [(10, 0.10), (7, 0.14), (4, 0.20), (2, 0.28)]:
        over(img, black, mask(size, (x - e, y + 5 - e, w + 2 * e, h + 2 * e), r + e), a)
    l0, l1 = LIT[lit]
    over(img, rows(size, y, h, lambda t: mix(l0, l1, t)), mask(size, (x, y, w, h), r))

    def hair(t):
        a = 0.85 - (0.73 * t / 0.5) if t < 0.5 else 0.12
        return mix(to_int(mix(l0, l1, t)), 0xFFFFFF, a)
    # The app's 2 px edge, on a path 1 px inside the button.
    ring = ImageChops.subtract(mask(size, (x, y, w, h), r), mask(size, (x + 2, y + 2, w - 4, h - 4), r - 2))
    over(img, rows(size, y + 1, h, hair), ring)
    return img


def slab(w, h, r, lit, edge, inset, pen):
    gh = int(-(-h // 1))
    size = (w, gh)
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    l0, l1 = LIT[lit]
    cover = mask(size, (0, 0, w, h), r) if r > 0 else Image.new("L", size, 255)
    over(img, rows(size, 0, gh, lambda t: mix(l0, l1, t)), cover)
    line = Image.new("L", (w * S, gh * S), 0)
    ImageDraw.Draw(line).rectangle((inset * S, int((1 - pen / 2) * S), (w - inset) * S - 1, int((1 + pen / 2) * S) - 1), fill=255)
    over(img, Image.new("RGB", size, mix(l0, 0xFFFFFF, edge)), line.resize(size, Image.LANCZOS))
    return img


def darker(img, k):
    """Every colour darkened to k, the coverage kept."""
    r, g, b, a = img.convert("RGBA").split()
    dark = Image.merge("RGB", (r, g, b)).point(lambda v: int(v * k))
    out = dark.convert("RGBA")
    out.putalpha(a)
    return out


def main():
    os.makedirs(os.path.join(OUT, "lit"), exist_ok=True)
    made = []
    for name, (c, o) in GLOWS.items():
        made.append(("Glow" + name, glow(c, o)))
    for w, h, r, lits in BUTTONS:
        for lit in lits:
            made.append((f"B{w}x{h}{lit}", button(w, h, r, lit)))
    for name, w, h, r, lit, edge, inset, pen in SLABS:
        made.append((name, slab(w, h, r, lit, edge, inset, pen)))
    shapes = dict(made)
    for name in HELD_IDS:
        made.append((name + "Held", darker(shapes[name], HELD)))
    for name in OFF_IDS:
        made.append((name + "Off", darker(shapes[name], OFF)))
    xml = ["<drawables>", "    <!-- Written by tools/lit.py. Do not edit by hand. -->"]
    for name, img in made:
        f = f"lit/{name}.png"
        img.save(os.path.join(OUT, f))
        # Packed as the watch's own format: the fastest to load, PNG the slowest
        # (docs/performance.md, rule 4).
        xml.append(f'    <bitmap id="{name}" filename="{f}" packingFormat="default"/>')
    xml.append("</drawables>")
    open(os.path.join(OUT, "lit.xml"), "w").write("\n".join(xml) + "\n")
    print(len(made), "shapes")


if __name__ == "__main__":
    main()
