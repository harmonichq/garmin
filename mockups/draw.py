"""Draws the three watch-app directions at 454x454 (Venu 4 45mm). Every reading is made up.
Usage: python3 draw.py <out dir>"""
import math, os, sys
from PIL import Image, ImageDraw, ImageFont
S, N, R = 3, 454, 227
F = os.path.expanduser("~/Library/Application Support/Garmin/ConnectIQ/Fonts/")
def font(px, w="Regular"): return ImageFont.truetype(F + f"Roboto-{w}.ttf", round(px * S))
WHITE, GREY, KEY, DIM = (255,)*3, (168,172,180), (44,46,50), (27,28,31)
BLUE, RED = (28,94,170), (176,48,40)
IN, HIGH, LOW = (134,173,120), (226,190,76), (236,111,85)   # Harmonic material.css
BAND, OFF = (28,42,26), (110,114,122)
def ink(v): return LOW if v < 70 else HIGH if v > 180 else IN

class Pic:
    def __init__(s, w=N, h=N, bg=(0,0,0)):
        s.w, s.h = w, h; s.im = Image.new("RGB", (w*S, h*S), bg); s.d = ImageDraw.Draw(s.im); s.texts = []
    def text(s, x, y, t, px, fill=WHITE, w="Regular", a="mm"):
        f = font(px, w); s.d.text((x*S, y*S), t, font=f, fill=fill, anchor=a)
        b = s.d.textbbox((x*S, y*S), t, font=f, anchor=a); b = [k/S for k in b]; s.texts.append((t, b)); return b
    def box(s, x0, y0, x1, y1, fill, r=0): s.d.rounded_rectangle([x0*S, y0*S, x1*S, y1*S], r*S, fill=fill)
    def line(s, pts, fill, w): s.d.line([(x*S, y*S) for x, y in pts], fill=fill, width=round(w*S), joint="curve")
    def dot(s, x, y, r, fill): s.d.ellipse([(x-r)*S, (y-r)*S, (x+r)*S, (y+r)*S], fill=fill)
    def arc(s, r, a0, a1, fill, w): s.d.arc([(R-r)*S, (R-r)*S, (R+r)*S, (R+r)*S], a0, a1, fill=fill, width=round(w*S))
    def arrow(s, x, y, size, deg, fill):
        c, n = math.cos(math.radians(deg)), -math.sin(math.radians(deg))
        def p(u, v): return (x + u*c - v*n, y + u*n + v*c)
        w = size*.15
        s.line([p(-size/2, 0), p(size/2 - w*.6, 0)], fill, w)
        s.line([p(size*.08, -size*.36), p(size/2, 0), p(size*.08, size*.36)], fill, w)
    def done(s, name):
        if s.w == N and s.h == N:
            for t, b in s.texts:
                for x in (b[0], b[2]):
                    for y in (b[1], b[3]):
                        assert math.hypot(x-R, y-R) < R-3, (name, t, "runs off the glass")
            m = Image.new("L", s.im.size, 0); ImageDraw.Draw(m).ellipse([0,0,N*S-1,N*S-1], fill=255)
            o = Image.new("RGB", s.im.size); o.paste(s.im, (0,0), m); s.im = o
        return s.im.resize((s.w, s.h), Image.LANCZOS)

def series(kind):
    "Made-up 5-minute readings over 3 hours, newest last."
    if kind == "live": v = [118 + 78*math.exp(-((i-13)/7)**2) - 14*math.exp(-((i-28)/4)**2) + (0.9*max(0, i-28))**1.55 + 2*math.sin(i*1.7) for i in range(37)]
    else: v = [156 - 2.45*i + 5*math.sin(i/3) for i in range(37)]
    v[-1] = 142 if kind == "live" else 64
    return v
LIVE, LOWS = series("live"), series("low")
DAY = [124 + 62*math.exp(-((i-40)/11)**2) + 88*math.exp(-((i-118)/13)**2) - 62*math.exp(-((i-160)/10)**2) + 54*math.exp(-((i-228)/12)**2) + 5*math.sin(i/7) + 3*math.sin(i*1.3) for i in range(289)]; DAY[-1] = 142
DATA = {"live": LIVE, "old": LOWS, "day": DAY}; SPAN = {"live": "3 h", "old": "3 h", "day": "24 h"}

def graph(p, vals, x0, x1, y0, y1, bleed, gap=0, labels=None, r=3.8):
    lo, hi = 40, 260
    Y = lambda v: y1 - (max(lo, min(hi, v)) - lo)/(hi - lo)*(y1 - y0)
    p.box(bleed[0], Y(180), bleed[1], Y(70), BAND)
    if labels is not None:
        p.text(labels, Y(180) + 14, "180", 22, GREY, a="lm"); p.text(labels, Y(70) - 14, "70", 22, GREY, a="lm")
    if len(vals) > 100: r *= .62
    n = len(vals); end = x1 - gap
    for i, v in enumerate(vals):
        x = x0 + (end - x0)*i/(n-1); p.dot(x, Y(v), r if i < n-1 else 7.5, ink(v) if i < n-1 else WHITE if not gap else OFF)

def pages(p, which):
    for i in (0, 1): p.dot(15, R - 11 + 22*i, 5.5 if i == which else 4, WHITE if i == which else (96,98,104))

def reading(p, cx, y, px, st):
    v, deg, fill = (142, 45, WHITE) if st != "old" else (64, -45, OFF)
    if st == "low": fill = LOW
    w = p.d.textlength(str(v), font=font(px, "Medium"))/S; a = px*.56; g = px*.16
    x = cx - (w + g + a)/2
    p.text(x, y, str(v), px, fill, "Medium", "lm"); p.arrow(x + w + g + a/2, y, a, deg, fill)
def span(p, x, y, st):
    "The graph's hours, as the key that steps them."
    p.box(x-38, y-20, x+38, y+20, KEY, 20); p.text(x, y, SPAN[st], 26, WHITE)
def age(st): return ("3 min ago", GREY) if st != "old" else ("18 min ago", HIGH)

def plug(p, x, y, fill):
    "A broken link: two halves apart, crossed."
    for s in (-1, 1): p.d.arc([(x+s*11-9)*S, (y-9)*S, (x+s*11+9)*S, (y+9)*S], 0, 360, fill=fill, width=3*S)
    p.line([(x-9, y+15), (x+9, y-15)], (0,0,0), 8); p.line([(x-9, y+15), (x+9, y-15)], fill, 3)
def drop(p, x, y, s, fill):
    p.d.polygon([(x*S, (y-s)*S), ((x+s*.62)*S, (y+s*.2)*S), ((x-s*.62)*S, (y+s*.2)*S)], fill=fill); p.dot(x, y+s*.32, s*.64, fill)
def fork(p, x, y, s, fill):
    for k in (-.5, -.25, 0): p.line([(x+k*s, y-s), (x+k*s, y-s*.3)], fill, 3)
    p.line([(x-.5*s, y-s*.3), (x, y-s*.3)], fill, 3); p.line([(x-.25*s, y-s*.3), (x-.25*s, y+s)], fill, 5)
    p.line([(x+.45*s, y-s), (x+.45*s, y+s)], fill, 5); p.d.polygon([((x+.45*s)*S, (y-s)*S), ((x+.2*s)*S, (y-.5*s)*S), ((x+.2*s)*S, (y+.1*s)*S), ((x+.45*s)*S, (y+.1*s)*S)], fill=fill)
def cross(p, x, y, s, fill):
    for k in (-1, 1): p.line([(x-s*.7, y-s*.7*k), (x+s*.7, y+s*.7*k)], fill, 6)
def act(st):
    "Bolus button: label, fill, ink, icon."
    return {"ok": ("Bolus", BLUE, WHITE, drop), "run": ("Cancel bolus", RED, WHITE, cross), "off": ("Bolus", DIM, OFF, drop)}[st]
def facts(p, y, st, px=30, gap=38):
    if st == "off": plug(p, R, y, HIGH); p.text(R, y+gap, "Pump not connected", px-2, HIGH)
    else:
        p.text(R, y, "2.4 U on board", px); p.text(R, y+gap, "3.2 U, 40 min ago" if st == "ok" else "5.0 U, now", px-2, GREY)

# A — the graph is the screen; the buttons are two halves of the glass
def a1(st):
    p = Pic(); v = DATA[st]
    graph(p, v, 78, 410, 138, 352, (0, N), 60 if st == "old" else 0, 34)
    reading(p, R, 64, 88, st); t, c = age(st); p.text(R, 120, t, 28, c)
    p.text(R, 360, "2.4 U on board", 30); span(p, R, 406, st); pages(p, 0); return p.done("A1")
def a2(st):
    p = Pic(); l, f, i, ic = act(st)
    p.box(0, 218, R-2, N, f); p.box(R+2, 218, N, N, KEY)
    reading(p, R, 66, 84, "live"); facts(p, 134, st)
    ic(p, 130, 272, 24, i); fork(p, 324, 272, 24, WHITE)
    if st == "run": p.text(138, 322, "Cancel", 34, i, "Medium"); p.text(138, 358, "bolus", 34, i, "Medium")
    else: p.text(138, 326, l, 36, i, "Medium")
    p.text(316, 326, "Log carbs", 34, WHITE, "Medium"); pages(p, 1); return p.done("A2")
# B — the number is the screen; the graph sits under it; the buttons are two stacked bars
def b1(st):
    p = Pic(); v = DATA[st]
    t, c = age(st); p.text(R, 46, t, 28, c); reading(p, R, 130, 128, st); p.text(R, 214, "2.4 U on board", 32)
    graph(p, v, 74, 378, 240, 400, (0, N), 50 if st == "old" else 0, None, 3); span(p, R, 418, st); pages(p, 0); return p.done("B1")
def b2(st):
    p = Pic(); l, f, i, ic = act(st)
    reading(p, R, 68, 92, "live"); facts(p, 136, st)
    p.box(44, 208, 410, 296, f, 44); p.box(72, 308, 382, 396, KEY, 44)
    w = p.d.textlength(l, font=font(38, "Medium"))/S; ic(p, R - w/2 - 12, 252, 20, i); p.text(R + 22, 252, l, 38, i, "Medium")
    fork(p, 128, 352, 20, WHITE); p.text(R + 22, 352, "Log carbs", 38, WHITE, "Medium"); pages(p, 1); return p.done("B2")
# C — a range dial round the rim; the buttons are two round keys
def dial(p, v, old=False):
    A = lambda g: 200 + (max(40, min(300, g)) - 40)/260*140
    for a, b, c in ((40, 70, LOW), (70, 180, IN), (180, 300, HIGH)): p.arc(221, A(a) + (1 if a > 40 else 0), A(b) - (1 if b < 300 else 0), c if not old else tuple(k//2 for k in c), 14)
    t = math.radians(A(v)); x, y = R + 214*math.cos(t), R + 214*math.sin(t)
    p.dot(x, y, 15, (0,0,0)); p.dot(x, y, 11, WHITE if not old else GREY)
def c1(st):
    p = Pic(); v = DATA[st]; dial(p, v[-1], st == "old")
    reading(p, R, 92, 100, st); t, c = age(st); p.text(R, 156, t, 28, c)
    graph(p, v, 48, 400, 186, 330, (30, 424), 56 if st == "old" else 0, None, 3)
    p.text(R, 358, "2.4 U on board", 30); span(p, R, 404, st); pages(p, 0); return p.done("C1")
def c2(st):
    p = Pic(); l, f, i, ic = act(st); dial(p, 142)
    reading(p, R, 78, 84, "live"); facts(p, 136, st)
    for x, fill, icon, k in ((138, f, ic, i), (316, KEY, fork, WHITE)): p.dot(x, 266, 60, fill); icon(p, x, 266, 28, k)
    p.text(142, 350, "Cancel" if st == "run" else l, 32, i, "Medium"); p.text(312, 350, "Log carbs", 32, WHITE, "Medium"); pages(p, 1); return p.done("C2")

def glance(kind):
    "Garmin gives a glance an icon at x 27-92 and content at x 113-431."
    p = Pic(454, 170); p.box(0, 4, 454, 166, (30,32,36), 40); p.dot(59, 85, 32, BLUE); drop(p, 59, 85, 16, WHITE)
    if kind == "A":
        graph(p, LIVE, 296, 418, 34, 136, (286, 430), 0, None, 2.2); reading(p, 194, 64, 66, "live"); p.text(194, 122, "3 min ago", 28, GREY)
    if kind == "B":
        reading(p, 208, 64, 86, "live"); p.text(113, 128, "3 min ago", 28, GREY, a="lm"); p.text(424, 128, "2.4 U on board", 26, WHITE, a="rm")
    if kind == "C":
        reading(p, 190, 62, 70, "live"); p.text(424, 64, "3 min ago", 28, GREY, a="rm")
        X = lambda g: 115 + (g-40)/260*309
        for a, b, c in ((40,70,LOW),(70,180,IN),(180,300,HIGH)): p.box(X(a)+(1.5 if a>40 else 0), 116, X(b)-(1.5 if b<300 else 0), 130, c, 2)
        p.dot(X(142), 123, 16, (30,32,36)); p.dot(X(142), 123, 12, WHITE)
    return p.done("glance")

out = sys.argv[1]; G = 30; CAP = 58
LAB = ImageFont.truetype(F + "Roboto-Regular.ttf", 28)
heads = ["Screen 1", "Graph tapped to 24 hours", "Old reading", "Screen 2", "Bolus running", "Pump not connected"]
m = Image.new("L", (N*S, N*S), 0); ImageDraw.Draw(m).ellipse([0,0,N*S-1,N*S-1], fill=255); m = m.resize((N,N), Image.LANCZOS)
gm = Image.new("L", (N*S, 170*S), 0); ImageDraw.Draw(gm).rounded_rectangle([0,4*S,N*S-1,166*S], 40*S, fill=255); gm = gm.resize((N,170), Image.LANCZOS)
for k, one, two in (("A", a1, a2), ("B", b1, b2), ("C", c1, c2)):
    shots = [one("live"), one("day"), one("old"), two("ok"), two("run"), two("off")]
    sh = Image.new("RGB", (3*N + 4*G, 2*(N + CAP) + 170 + 3*G), (236,237,240)); d = ImageDraw.Draw(sh)
    for i, im in enumerate(shots):
        x, y = G + i%3*(N+G), G + i//3*(N+CAP); sh.paste(im, (x, y), m); d.text((x+R, y+N+28), heads[i], font=LAB, fill=(40,42,48), anchor="mm")
    y = 2*G + 2*(N+CAP) - 10; sh.paste(glance(k), (G, y), gm); d.text((G+N+G, y+85), "Glance list", font=LAB, fill=(40,42,48), anchor="lm")
    sh.save(f"{out}/direction-{k.lower()}.png")
