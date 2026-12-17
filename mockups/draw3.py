"""Round 3: the watch app in Harmonic's own look, 454x454. Every reading is made up.
Colours, type and glyphs come from harmonic/frontend/ui (tokens.css, icons.tsx, favicon.svg).
Usage: python3 draw3.py"""
import base64, math, os, re, subprocess
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE + "/round-3"
CIQ = os.path.expanduser("~/Library/Application Support/Garmin/ConnectIQ")
HUI = os.path.expanduser("~/Code/harmonichq/harmonic/frontend")
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
N, R = 454, 227
INK, META, RULE, SURF, RAIL = "#F2EDE2", "#A49C90", "#3F3833", "#221E1B", "#2B2622"
SAGE, GREEN, HIGH, LOW, BLUE, ONBLUE, MEAL, WARN, OLD = "#A7C699", "#7EC476", "#EFCF4C", "#EE6457", "#7AA8E6", "#0D1522", "#86BDBD", "#D7A75C", "#8D8579"
zone = lambda v: LOW if v < 70 else HIGH if v > 180 else SAGE
src = open(HERE + "/draw2.py").read(); exec(src[src.index("def live()"):src.index("DATA =")])   # the same made-up readings
DATA = {"live": live(), "old": low(), "low": low(), "day": day()}
VAL = {"live": (142, 45, "3 min ago"), "day": (142, 45, "3 min ago"), "old": (64, -45, "18 min ago"), "low": (64, -45, "3 min ago")}
uid = 0

def T(x, y, t, px, fill=INK, w=500, a="middle", extra=""):
    return f'<text x="{x}" y="{y}" font-size="{px}" font-weight="{w}" fill="{fill}" text-anchor="{a}" dominant-baseline="central" {extra}>{t}</text>'
def icon(x, y, s, name, c, stroke=1.8):
    P = {"drop": '<path d="M12 2.69l5.66 5.66a8 8 0 1 1-11.31 0z" fill="currentColor"/>', "cross": '<path d="M6 6L18 18M18 6L6 18"/>',
         "unlink": '<path d="M9 8H7a4 4 0 0 0 0 8h2M15 8h2a4 4 0 0 1 0 8h-2M8.500 20L15.500 4"/>',
         "carbs": '<path d="M10 7v10.900"/><path d="M14 6.100V17"/><path d="M16 7V3a1 1 0 0 1 1.707-.707 2.500 2.500 0 0 0 2.152.717 1 1 0 0 1 1.131 1.131 2.500 2.500 0 0 0 .717 2.152A1 1 0 0 1 21 8h-4"/><path d="M16.536 7.465a5 5 0 0 0-7.072 0l-2 2a5 5 0 0 0 0 7.070 5 5 0 0 0 7.072 0l2-2a5 5 0 0 0 0-7.070"/><path d="M8 17v4a1 1 0 0 1-1.707.707 2.500 2.500 0 0 0-2.152-.717 1 1 0 0 1-1.131-1.131 2.500 2.500 0 0 0-.717-2.152A1 1 0 0 1 3 16h4"/>'}[name]
    return f'<g transform="translate({x-s/2} {y-s/2}) scale({s/24})" color="{c}" fill="none" stroke="{c}" stroke-width="{stroke}" stroke-linecap="round" stroke-linejoin="round">{P}</g>'
def arrow(x, y, s, deg, c): return f'<g transform="translate({x} {y}) rotate({-deg}) scale({s/40})"><path d="M-17 0H15M3 -13L17 0L3 13" fill="none" stroke="{c}" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/></g>'
def smooth(p):
    d = f"M{p[0][0]:.1f} {p[0][1]:.1f}"
    for i in range(len(p)-1):
        a, b, c, e = p[max(i-1, 0)], p[i], p[i+1], p[min(i+2, len(p)-1)]
        d += f"C{b[0]+(c[0]-a[0])/6:.1f} {b[1]+(c[1]-a[1])/6:.1f} {c[0]-(e[0]-b[0])/6:.1f} {c[1]-(e[1]-b[1])/6:.1f} {c[0]:.1f} {c[1]:.1f}"
    return d
def graph(st, x0, x1, y0, y1, width=4.5, lo=45, hi=215, rule=(0, N), halo="#000"):
    "Harmonic's trace: a line coloured by zone between two dashed target lines, nothing filled."
    global uid; uid += 1; k = f"g{uid}"; v = DATA[st]; Y = lambda g: y1-(g-lo)/(hi-lo)*(y1-y0)
    e = x1-(x1-x0)*.14 if st == "old" else x1; p = [(x0+(e-x0)*i/(len(v)-1), Y(g)) for i, g in enumerate(v)]
    s = lambda g, c: f'<stop offset="{(Y(g)-Y(hi))/(Y(lo)-Y(hi)):.3f}" stop-color="{c}"/>'
    c = OLD if st == "old" else zone(v[-1])
    return (f'<defs><linearGradient id="{k}" gradientUnits="userSpaceOnUse" x1="0" x2="0" y1="{Y(hi)}" y2="{Y(lo)}">{s(181,HIGH)}{s(179,SAGE)}{s(71,SAGE)}{s(69,LOW)}</linearGradient></defs>'
        + "".join(f'<path d="M{rule[0]} {Y(g)}H{rule[1]}" stroke="{GREEN}" stroke-opacity=".6" stroke-width="2" stroke-dasharray="7 7"/>' for g in (180, 70))
        + f'<path d="{smooth(p)}" fill="none" stroke="url(#{k})" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round"/><circle cx="{e}" cy="{p[-1][1]}" r="9" fill="{c}" stroke="{halo}" stroke-width="4"/>'), Y
def hours(y, st):
    "Harmonic's segmented control: the graph's hours, the one shown on a raised key."
    sel = 24 if st == "day" else 3; X = R-105; out = ""
    for h, w in ((1, 36), (3, 40), (6, 36), (12, 46), (24, 52)):
        if h == sel: out += f'<rect x="{X}" y="{y-18}" width="{w}" height="36" rx="10" fill="{RAIL}" stroke="{RULE}" stroke-width="1.500"/>'
        out += T(X+w/2, y+1, f"{h}h" if h == sel else h, 22, INK if h == sel else META, 600 if h == sel else 500); X += w
    return out
def pages(i): return "".join(f'<circle cx="17" cy="{R-12+24*k}" r="{6 if k == i else 5}" fill="{INK if k == i else "#6B645B"}"/>' for k in (0, 1))
def reading(cx, y, px, st):
    v, deg, _ = VAL[st]; c = OLD if st == "old" else LOW if v < 70 else INK; wide = px*.615*len(str(v)); a = px*.46; g = px*.2; x = cx-(wide+g+a)/2
    return T(x, y, v, px, c, 650, "start", f'textLength="{wide}" letter-spacing="-1"') + arrow(x+wide+g+a/2, y, a, deg, OLD if st == "old" else zone(v))
def age(x, y, st, px=25, a="middle"): return T(x, y, VAL[st][2], px, WARN if st == "old" else META, 500, a)
def centred(y, px, name, c, text, approx, ic=None):
    "An icon and its words, centred as one."
    s = px*1.02; x = R-(s+8+approx)/2; return icon(x+s/2, y-1, s, name, ic or c) + T(x+s+8, y+1, text, px, c, 500, "start")
IOB = '<tspan font-weight="650">2.4 U</tspan> on board'
def facts(y, st):
    last = "5.0 U bolus sent" if st == "run" else "Last bolus 3.2 U, 40 min ago"
    top = centred(y, 25, "unlink", WARN, "Pump not connected", 237) if st == "off" else centred(y, 27, "drop", INK, IOB, 184, MEAL)
    return top + T(R, y+33, last, 22, META)
def btn(x, y, w, h, r, fill, line=None): return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{fill}"' + (f' stroke="{line}" stroke-width="2"' if line else "") + "/>"

def one(st):
    g, Y = graph(st, 34, 414, 168, 330)
    return reading(R, 72, 92, st) + age(R, 127, st) + g + T(34, Y(180)-16, "180", 21, META, a="start") + T(38, Y(70)+17, "70", 21, META, a="start") + centred(366, 27, "drop", INK, IOB, 184, MEAL) + hours(410, st) + pages(0)
def one2(st):
    lab = lambda name, t, c, w: icon(R-(40+w)/2+14, 255, 34, name, c, 2.4) + T(R-(40+w)/2+42, 257, t, 34, c, 650, "start")
    b = {"ok": btn(44, 208, 366, 96, 48, BLUE) + lab("drop", "Bolus", ONBLUE, 92), "run": btn(44, 208, 366, 96, 48, LOW) + lab("cross", "Cancel bolus", "#1F0A08", 212),
         "off": btn(44, 208, 366, 96, 48, "#14120F", RULE) + lab("unlink", "Bolus", "#7A736A", 92)}[st]
    return reading(R, 57, 74, "live") + age(R, 102, "live", 23) + facts(138, st) + b + btn(78, 320, 298, 90, 45, SURF, RULE) + icon(141, 364, 36, "carbs", MEAL, 1.9) + T(168, 366, "Log carbs", 32, INK, 650, "start") + pages(1)
def two(st):
    x1 = 340; g, Y = graph(st, 0, x1, 106, 352, 6); v = VAL[st][0]; X = x1*.86 if st == "old" else x1; y = Y(v)
    bx, by, bw, bh = X-46 if st == "old" else X-98 if st == "low" else X-164, y-139, 196, 116
    bub = btn(bx, by, bw, bh, 18, RAIL, RULE) + f'<path d="M{X-13} {by+bh-1}L{X} {by+bh+13}L{X+13} {by+bh-1}" fill="{RAIL}" stroke="{RULE}" stroke-width="2"/>'
    return g + T(408, Y(180)-17, "180", 21, META) + T(394, Y(70)+18, "70", 21, META) + bub + reading(bx+bw/2, by+44, 66, st) + age(bx+bw/2, by+90, st, 23) + hours(42, st) + centred(408, 27, "drop", INK, IOB, 184, MEAL) + pages(0)
def two2(st):
    D = 178; y = 200; a, b = 125, 329
    L = {"ok": btn(a-D/2, y, D, D, 89, BLUE) + icon(a, y+66, 56, "drop", ONBLUE) + T(a, y+122, "Bolus", 29, ONBLUE, 650),
         "run": btn(a-D/2, y, D, D, 89, LOW) + icon(a, y+50, 48, "cross", "#1F0A08", 2.6) + T(a, y+98, "Cancel", 28, "#1F0A08", 650) + T(a, y+130, "bolus", 28, "#1F0A08", 650),
         "off": btn(a-D/2, y, D, D, 89, "#14120F", RULE) + icon(a, y+66, 52, "unlink", "#7A736A", 2) + T(a, y+122, "Bolus", 29, "#7A736A", 650)}[st]
    return reading(R, 60, 78, "live") + age(R, 106, "live", 23) + facts(141, st) + L + btn(b-D/2, y, D, D, 89, SURF, RULE) + icon(b, y+66, 54, "carbs", MEAL, 1.7) + T(b, y+122, "Log carbs", 28, INK, 650) + pages(1)

BG = base64.b64encode(open(f"{CIQ}/Devices/venu445mm/dglance_default.png", "rb").read()).decode()
def glance(k, st="live"):
    "Chart first, inside Garmin's 318x150 content box. 1: number below it. 2: number beside it."
    v, deg, t = VAL[st]; c = OLD if st == "old" else zone(v); n = OLD if st == "old" else LOW if v < 70 else INK; tc = WARN if st == "old" else META
    o = f'<image href="data:image/png;base64,{BG}" width="454" height="170"/><rect x="35" y="61" width="48" height="48" rx="12" fill="{BLUE}"/>' + T(59, 86, "H", 28, ONBLUE, 630)
    if k == 1: return o + graph(st, 118, 418, 20, 108, 5.5, rule=(114, 431), halo="#33383d")[0] + T(114, 138, v, 44, n, 650, "start") + arrow(114+27*len(str(v))+24, 137, 25, deg, c) + T(431, 139, t, 25, tc, 500, "end")
    return o + graph(st, 226, 420, 20, 150, 5.5, rule=(222, 433), halo="#2b2f33")[0] + T(164, 48, v, 50, n, 650) + arrow(164, 91, 28, deg, c) + T(164, 132, t.replace(" ago", ""), 25, tc)

FACE = open(HUI + "/fonts/inter.css").read()
def shoot(name, w, h, body):
    p = f"{OUT}/{name}"; open(p+".html", "w").write(f'<!doctype html><meta charset="utf-8"><style>{FACE}body{{margin:0;background:#ecedf0}}text{{font-family:Inter;font-variant-numeric:tabular-nums}}</style><svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}"><clipPath id="disc"><circle cx="227" cy="227" r="227"/></clipPath><clipPath id="gl"><rect width="454" height="170" rx="20"/></clipPath>{body}</svg>')
    subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", f"--window-size={w},{h}", "--virtual-time-budget=3000", f"--screenshot={p}.png", f"file://{p}.html"], check=True, capture_output=True, timeout=60); os.remove(p+".html")
G, CAP, CAPC = 30, 56, "#2a2c31"
def sheet(name, a, b):
    s = ""
    for i, (body, cap) in enumerate(((a("live"), "Screen 1"), (a("day"), "Graph at 24 hours"), (a("low"), "Low"), (b("ok"), "Screen 2"), (b("run"), "Bolus running"), (b("off"), "Pump not connected"))):
        s += f'<g transform="translate({G+i%3*(N+G)} {G+i//3*(N+CAP)})"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{body}</g>{T(R, N+26, cap, 26, CAPC)}</g>'
    shoot(name, 3*N+4*G, 2*(N+CAP)+G, s)
sheet("idea-1", one, one2); sheet("idea-2", two, two2)
z = 1.45; cw, ch = 454*z, 170*z; s = T(30+cw/2, 42, "A. Number under the chart", 30, CAPC, 650) + T(60+cw*1.5, 42, "B. Number to the left", 30, CAPC, 650)
for i, (st, cap) in enumerate((("live", "In range"), ("low", "Low"), ("old", "Old reading"))):
    for k in (1, 2):
        x, y = 30+(k-1)*(cw+30), 76+i*(ch+60); s += f'<g transform="translate({x} {y}) scale({z})"><g clip-path="url(#gl)">{glance(k, st)}</g></g>' + T(x+cw/2, y+ch+26, cap, 24, CAPC)
shoot("glance", int(2*cw+90), int(3*(ch+60)+90), s)
