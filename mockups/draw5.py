"""Round 5: the activity data field (issue #6), in the watch app's locked look. Every reading is made up.
Three directions, each at every cell shape the Venu 4 45mm offers (from the SDK's simulator.json),
in range, low, high, old reading and no reading.
Usage: python3 draw5.py"""
import json, math, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
D4 = open(HERE + "/draw4.py").read()
exec(D4[:D4.index("def one(st")])                                    # tokens, text, arrow, icon, trace, buttons
exec(D4[D4.index("ttf = lambda"):D4.index("G, CAP, CAPC")])       # fonts and the headless-Chrome shot
from PIL import ImageFont
OUT = HERE + "/field"; os.makedirs(OUT, exist_ok=True); CAPC = "#2a2c31"
def wide(t, px, f="Roboto-Regular"): return ImageFont.truetype(f"{CIQ}/Fonts/{f}.ttf", 1000).getlength(str(t))*px/1000

DATA["high"] = [112 + 4*math.sin(i/3) + 93/(1+math.exp(-(i-22)/4.2)) for i in range(37)]; DATA["high"][-1] = 206
VAL.update(high=(206, 45, "3 min ago"), old=(64, -45, "18 min ago"), none=(None, 0, "No reading"))
DATA["none"] = DATA["old"]
STATES = (("live", "In range"), ("low", "Low"), ("high", "High"), ("old", "Old reading"), ("none", "No reading"))
IOB = "0.85 U on board"
# Garmin's number sizes on this watch, in px (numberThaiHot, numberHot, numberMedium, simExt5, numberMild, simExt2, 4, 3, 1)
SIZES = (161, 132, 117, 102, 87, 77, 68, 59, 50)

# The field's cells: (caption, layout name in simulator.json, field index)
SIM = json.load(open(f"{CIQ}/Devices/venu445mm/simulator.json"))
LAYOUTS = {d["name"]: [f["location"] for f in d["fields"]] for L in SIM["layouts"] if "datafields" in L for d in L["datafields"]["datafields"]}
CELLS = (("1 field", "1 Field", 0), ("2 fields", "2 Fields", 0), ("3 fields, middle", "3 Fields A", 1), ("3 fields, top", "3 Fields B", 0),
         ("4 fields, corner", "4 Fields B", 0), ("4 fields, side", "4 Fields A", 1), ("4 fields, row", "4 Fields C", 1),
         ("6 fields, side", "6 Fields", 1), ("8 fields, side", "8 Fields", 1), ("8 fields, top", "8 Fields", 0))

def chord(y):
    d = abs(y-R); return 0 if d >= R else math.sqrt(R*R-d*d)
def box(c, H, m=10, lo=None, hi=None):
    "The widest rectangle H tall inside the cell (between lo and hi) and the round screen; ties go to the cell's middle."
    x, y, w, h = c["x"], c["y"], min(c["width"], N-c["x"]), c["height"]; best = None
    for t in range(int(max(y+m, lo or 0)), int(min(y+h-m, hi or N)-H)+1, 2):
        far = t if abs(t-R) > abs(t+H-R) else t+H; half = chord(far)-m
        l, r = max(x+m, R-half), min(x+w-m, R+half)
        if r-l <= 0: continue
        k = (r-l, -abs(t+H/2-(y+h/2)))
        if best is None or k > best[0]: best = (k, (l, t, r-l, H))
    return best and best[1]

def light(st):
    return {"live": ("#4F86D6", .50), "low": ("#E0483A", .62), "high": ("#B98A1E", .50)}.get(st, ("#5C6470", .40))
def glow(c, st):
    "The top light, inside the cell."
    global uid; uid += 1; col, o = light(st); x, y, w, h = c["x"], c["y"], c["width"], c["height"]
    return f'<defs><radialGradient id="t{uid}" gradientUnits="userSpaceOnUse" cx="{x+w/2}" cy="{y-.32*max(h, 140)}" r="{.62*max(h, 140)+w*.25}"><stop offset=".2" stop-color="{col}" stop-opacity="{o}"/><stop offset="1" stop-color="{col}" stop-opacity="0"/></radialGradient></defs><rect x="{x}" y="{y}" width="{w}" height="{h}" fill="url(#t{uid})"/>'

def numw(v, p): return wide(v, p, "Yantramanav-Regular")
def number(x, y, p, st, ink=None):
    "Reading and trend arrow, left edge at x, centred on y. Old: grey. None: the words."
    v, deg, _ = VAL[st]
    if st == "none": return T(x, y, "No reading", p, ink or WARN, a="start")
    c = ink or (OLD if st == "old" else LOW if v < 70 else HIGH if v > 180 else INK); a = p*.40; g = p*.16
    return T(x, y+p*.04, v, p, c, 400, "start", NUM) + arrow(x+numw(v, p)+g+a/2, y, a, deg, ink or (OLD if st == "old" else zone(v)))
def number_w(st, p): return wide("No reading", p) if st == "none" else numw(VAL[st][0], p)+p*.56
def none_px(p): return max(31, min(52, round(p*.42)))   # "No reading" where the number goes

def lines(st, mode, p, ink=None):
    "The stack for a mode: number, then the age, then insulin on board. Returns (width, height, draw(x, y))."
    q = none_px(p) if st == "none" else p
    rows = [(number_w(st, q), q*.74 if st != "none" else q*.8, lambda x, y, w: number(x+(w-number_w(st, q))/2, y, q, st, ink))]
    if st == "old" and "age" not in mode:   # no room for the age line: its short form rides beside the number, so an old reading always says so
        s = max(31, round(p*.34)); t = VAL[st][2].replace(" min ago", "m"); nw = number_w(st, q)+p*.10+wide(t, s)
        rows = [(nw, q*.74, lambda x, y, w: number(x+(w-nw)/2, y, q, st, ink) + T(x+(w+nw)/2, y+2, t, s, ink or WARN, a="end"))]
    if "age" in mode and st != "none":
        t = VAL[st][2]; rows.append((wide(t, 31), 31, lambda x, y, w: T(x+w/2, y, t, 31, ink or (WARN if st == "old" else META))))
    if "iob" in mode:
        rows.append((wide(IOB, 31)+40, 31, lambda x, y, w: centred_at(x+w/2, y, IOB, ink)))
    gap = lambda i: p*.22 if i == 1 else 14
    H = sum(r[1] for r in rows) + sum(gap(i) for i in range(1, len(rows))); W = max(r[0] for r in rows)
    def draw(x, y, w):
        o, cy = "", y
        for i, (rw, rh, f) in enumerate(rows):
            if i: cy += gap(i)
            o += f(x, cy+rh/2, w); cy += rh
        return o
    return W, H, draw
def centred_at(cx, y, t, ink=None):
    s = 31; w = s+8+wide(t, s); x = cx-w/2
    return icon(x+s/2, y-1, s, "drop", ink or MEAL) + T(x+s+8, y+1, t, s, ink or INK, a="start")

MODES = (("age", "iob"), ("age",), ())
WORST = ("high", "old")   # a cell is sized for its widest reading, so the number never changes size with the state
def measure(mode, p): return max(lines(k, mode, p)[0] for k in WORST), max(lines(k, mode, p)[1] for k in WORST)
def fit(c, st, ink=None, modes=MODES):
    "The richest stack whose number stays near the largest that fits alone; cut lines before shrinking."
    found = {}; modes = [m for m in modes if "iob" not in m or c["height"] > 300]   # insulin on board only on the full screen
    for mode in modes:
        for p in SIZES:
            W, H = measure(mode, p); b = box(c, H)
            if b and b[2] >= W: found[mode] = (p, b); break
    alone = found.get((), (50,))[0]
    for mode in modes:
        if mode in found and found[mode][0] >= max(59, alone*.72 if c["height"] < 300 else alone*.55):
            p, b = found[mode]; W, H, draw = lines(st, mode, p, ink)
            return p, (b[0], b[1]+(b[3]-H)/2, b[2]), draw
    return None, None, None

def place(p, b, draw): return draw(b[0], b[1], b[2]) if p else ""

def trace(st, x0, x1, y0, y1, w):
    "The chart: the locked trace, with the old reading's dotted trail to a ring at now."
    k = "old" if st in ("old", "none") else st; ww = max(3.5, min(6, (x1-x0)/60))
    if k != "old": return graph(k, x0, x1, y0, y1, ww, foot=8, rule=(x0-6, x1+6))[0]
    g, Y = graph("old", x0, x1, y0, y1, ww, foot=8, rule=(x0-6, x1+6), now="bare")
    g = re.sub(r'<circle cx="' + re.escape(str(x1)) + r'[.0]*"[^>]*/>', "", g)
    last = x1-(x1-x0)*GAP/180; yy = Y(DATA["old"][-1]); n = max(2, int((x1-last)/14))
    return (g + "".join(f'<circle cx="{last+(x1-last)*i/(n+1)}" cy="{yy}" r="2.6" fill="{META}"/>' for i in range(1, n+1))
            + f'<circle cx="{x1}" cy="{yy}" r="7" fill="#000" stroke="{META}" stroke-width="3.5"/><circle cx="{last}" cy="{yy}" r="7.5" fill="{LOW}" stroke="#000" stroke-width="3"/>')

# A. The number: reading and arrow as large as the cell holds; the age, then insulin on board, when there is room.
def field_a(c, st):
    if c["width"] == N and c["height"] == 225: return field_a_half(c, st)
    return glow(c, st) + place(*fit(c, st))

# A, at half screen (Connor, round 2): the number and arrow on top, the chart under it using most of the half.
def field_a_half(c, st):
    y, h = c["y"], c["height"]
    for ch in (112, 100, 90):
        for p in SIZES:
            W, H = measure((), p); b = box(c, H, hi=y+h-14-ch-14)
            if not b or b[2] < W or p < 68: continue
            g = box(c, ch, lo=b[1]+H+14, m=14)
            if not g or g[2] < 300: continue
            return glow(c, st) + lines(st, (), p)[2](b[0], b[1], b[2]) + trace(st, g[0], g[0]+g[2], g[1]+8, g[1]+ch-6, g[2])
    return glow(c, st) + place(*fit(c, st))

# B. The number with its chart: the chart sits under the number in tall cells and beside it in wide ones.
def field_b(c, st):
    x, y, w, h = c["x"], c["y"], min(c["width"], N-c["x"]), c["height"]
    if h >= 200:   # stacked: number and age, the chart in the widest band under them, insulin on board under that on the full screen
        tail = 45 if h > 300 else 0; ch = 84 if h > 300 else 74
        if tail: tail = y+h-(R+math.sqrt(R*R-((wide(IOB, 31)+39)/2+16)**2)-31-10)   # the insulin line sits where the screen is still wide enough for it
        for p in SIZES:
            W, H = measure(("age",), p); b = box(c, H, hi=y+h-10-ch-14-tail)
            if not b or b[2] < W: continue
            g = box(c, ch, lo=b[1]+H+14, hi=y+h-10-tail, m=16)
            if not g or g[2] < 170: continue
            o = lines(st, ("age",), p)[2](b[0], b[1], b[2]) + trace(st, g[0], g[0]+g[2], g[1]+8, g[1]+ch-8, g[2])
            if tail: o += centred_at(R, y+h-tail+16, IOB)
            return glow(c, st) + o
    for p in SIZES:   # side by side: number on the left, chart on the right
        W, H = measure((), p); b = box(c, max(H, 46))
        if not b: continue
        bx, by, bw, bh = b; cw = bw-W-18
        if cw >= 96:
            return glow(c, st) + lines(st, (), p)[2](bx, by+(bh-H)/2, W) + trace(st, bx+W+18, bx+bw-8, by+6, by+bh-4, cw)
        if p <= 68: break
    return field_a(c, st)

# C. The lit tile: the whole cell lit in the top light's colour, the reading dark on it.
TILE = {"live": ("#A9CBFA", "#4F86D6", "#0A1526"), "low": ("#FF8F82", "#D8402F", "#1F0A08"), "high": ("#F7DF86", "#C9A230", "#221A03"),
        "old": ("#A7ADB6", "#5F6670", "#14171B"), "none": ("#34373D", "#1B1D21", None)}
def field_c(c, st):
    global uid; uid += 1; a, z, ink = TILE[st]; x, y, w, h = c["x"], c["y"], min(c["width"], N-c["x"]), c["height"]; m = 5
    tile = (f'<defs><linearGradient id="c{uid}" x2="0" y2="1"><stop stop-color="{a}"/><stop offset="1" stop-color="{z}"/></linearGradient><clipPath id="r{uid}"><circle cx="{R}" cy="{R}" r="{R-m}"/></clipPath></defs>'
            f'<g clip-path="url(#r{uid})"><rect x="{x+m}" y="{y+m}" width="{w-2*m}" height="{h-2*m}" rx="22" fill="url(#c{uid})"/>'
            f'<rect x="{x+m+1}" y="{y+m+1}" width="{w-2*m-2}" height="{h-2*m-2}" rx="21" fill="none" stroke="url(#hair)" stroke-width="2"/></g>')
    c2 = dict(c, x=x+m, y=y+m, width=w-2*m, height=h-2*m)
    return tile + place(*fit(c2, st, ink))

DIRS = (("a", "A. The number", field_a), ("b", "B. Number and chart", field_b), ("c", "C. Lit tile", field_c))

def watch(layout, i, body):
    "The round screen with the layout's other cells empty and the field in its cell."
    global uid; uid += 1; c = LAYOUTS[layout][i]
    seps = "".join(f'<rect x="{f["x"]}" y="{f["y"]}" width="{f["width"]}" height="{f["height"]}" fill="none" stroke="#2C2C2C" stroke-width="3"/>' for f in LAYOUTS[layout] if f is not c and len(LAYOUTS[layout]) > 1)
    return (f'<defs><clipPath id="k{uid}"><rect x="{c["x"]}" y="{c["y"]}" width="{c["width"]}" height="{c["height"]}"/></clipPath></defs><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{seps}'
            f'<g clip-path="url(#k{uid})">{body(c)}</g></g><circle cx="227" cy="227" r="226" fill="none" stroke="#3a3c42" stroke-width="2"/>')

S, COLW, ROWH, LEFT, TOP = .56, 280, 300, 230, 70
def sheet(key, title, f):
    s = T(LEFT+5*COLW/2, 34, title, 34, CAPC, 650)
    for j, (st, cap) in enumerate(STATES): s += T(LEFT+j*COLW+N*S/2, TOP+6, cap, 24, CAPC)
    for i, (cap, lay, k) in enumerate(CELLS):
        y = TOP+30+i*ROWH; s += T(LEFT-24, y+N*S/2, cap, 24, CAPC, a="end")
        for j, (st, _) in enumerate(STATES):
            s += f'<g transform="translate({LEFT+j*COLW} {y}) scale({S})">{watch(lay, k, lambda c: f(c, st))}</g>'
    shoot(f"field-{key}", int(LEFT+5*COLW), int(TOP+30+len(CELLS)*ROWH), s)
for key, title, f in DIRS: sheet(key, title, f)

# The three side by side, in range, at four sizes, larger
PICK = (CELLS[0], CELLS[1], CELLS[4], CELLS[8]); Z = .72; CW = N*Z+30
s = "".join(T(220+i*CW+N*Z/2, 40, t, 30, CAPC, 650) for i, (_, t, _) in enumerate(DIRS))
for r, (cap, lay, k) in enumerate(PICK):
    y = 70+r*(N*Z+30); s += T(200, y+N*Z/2, cap, 24, CAPC, a="end")
    for i, (_, _, f) in enumerate(DIRS): s += f'<g transform="translate({220+i*CW} {y}) scale({Z})">{watch(lay, k, lambda c: f(c, "live"))}</g>'
shoot("compare", int(220+3*CW), int(70+4*(N*Z+30)), s)

# Round 2: A at half screen, larger
shoot("field-a-half", int(60+5*(N*.8+30)), int(110+N*.8), "".join(T(30+j*(N*.8+30)+N*.4, 40, cap, 28, CAPC) + f'<g transform="translate({30+j*(N*.8+30)} 70) scale(.8)">{watch("2 Fields", 0, lambda c: field_a(c, st))}</g>' for j, (st, cap) in enumerate(STATES)))

# Round 3, Connor's pick: B on the full screen, A's half screen with its chart, A everywhere smaller
def field_pick(c, st): return field_b(c, st) if c["height"] == N else field_a(c, st)
sheet("chosen", "Full screen B, half screen with chart, smaller A", field_pick)
