import sys
"""Round 4: Harmonic's colours with Garmin's depth (lit gradients, shadows, glow), 454x454. Every reading is made up.
Colours, type and glyphs come from harmonic/frontend/ui (tokens.css, icons.tsx, favicon.svg).
Usage: python3 draw4.py"""
import base64, math, os, re, subprocess
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE + "/round-4"
CIQ = os.path.expanduser("~/Library/Application Support/Garmin/ConnectIQ")
HUI = os.path.expanduser("~/Code/harmonichq/harmonic/frontend")
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
N, R = 454, 227
INK, META, RULE, SURF, RAIL = "#F2EDE2", "#A49C90", "#3F3833", "#221E1B", "#2B2622"
SAGE, GREEN, HIGH, LOW, BLUE, ONBLUE, MEAL, WARN, OLD = "#9BD98F", "#7EC476", "#EFCF4C", "#EE6457", "#7AA8E6", "#0D1522", "#86BDBD", "#D7A75C", "#8D8579"
zone = lambda v: LOW if v < 70 else HIGH if v > 180 else SAGE
src = open(HERE + "/draw2.py").read(); exec(src[src.index("def live()"):src.index("DATA =")])   # the same made-up readings
DATA = {"live": live(), "old": low(), "low": low(), "day": day()}
VAL = {"live": (142, 45, "3 min ago"), "day": (142, 45, "3 min ago"), "old": (64, -45, "18 min ago"), "low": (64, -45, "3 min ago")}
uid = 0
NUM = 'style="font-family:Yantramanav"'   # the watch's own number font; its text is Roboto, all regular weight

def T(x, y, t, px, fill=INK, w=500, a="middle", extra=""):
    return f'<text x="{x}" y="{y}" font-size="{px}" font-weight="400" fill="{fill}" text-anchor="{a}" dominant-baseline="central" {extra}>{t}</text>'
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
GAP = 40   # minutes since the last reading, in the old-reading pictures
def graph(st, x0, x1, y0, y1, width=6, foot=18, shade=.62, lo=45, hi=215, rule=(0, N), halo="#000", now=None):
    "Harmonic's trace: a line coloured by zone between two dashed target lines, nothing filled."
    global uid; uid += 1; k = f"g{uid}"; v = DATA[st]; Y = lambda g: y1-(g-lo)/(hi-lo)*(y1-y0)
    e = x1-(x1-x0)*(GAP/180 if now == "bare" else 18/180 if now else .14) if st == "old" else x1; p = [(x0+(e-x0)*i/(len(v)-1), Y(g)) for i, g in enumerate(v)]
    s = lambda g, c: f'<stop offset="{(Y(g)-Y(hi))/(Y(lo)-Y(hi)):.3f}" stop-color="{c}"/>'
    c = OLD if st == "old" else zone(v[-1])
    return (f'<defs><linearGradient id="{k}" gradientUnits="userSpaceOnUse" x1="0" x2="0" y1="{Y(hi)}" y2="{Y(lo)}">{s(181,HIGH)}{s(179,SAGE)}{s(71,SAGE)}{s(69,LOW)}</linearGradient><linearGradient id="{k}f" gradientUnits="userSpaceOnUse" x1="0" x2="0" y1="{min(q[1] for q in p)}" y2="{y1+foot}"><stop stop-color="#7F9BBF" stop-opacity="{shade}"/><stop offset="1" stop-color="#2D3944" stop-opacity="0"/></linearGradient></defs><path d="{smooth(p)}L{e} {y1+foot}L{x0} {y1+foot}Z" fill="url(#{k}f)"/>'
        + "".join(f'<path d="M{rule[0]} {Y(g)}H{rule[1]}" stroke="{GREEN}" stroke-opacity=".7" stroke-width="2.500" stroke-dasharray="1 8" stroke-linecap="round"/>' for g in (180, 70))
        + f'<path d="{smooth(p)}" fill="none" stroke="url(#{k})" stroke-width="{width+2}" stroke-linecap="round" stroke-linejoin="round" filter="url(#bloom)" opacity=".75"/><path d="{smooth(p)}" fill="none" stroke="url(#{k})" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round"/>' + (f'<path d="M{e+9} {p[-1][1]}H{x1-20}" stroke="{OLD}" stroke-width="4" stroke-dasharray="1 9" stroke-linecap="round"/>' if now == "dots" else "") + f'<circle cx="{x1 if now else e}" cy="{p[-1][1]}" r="17" fill="{c}" opacity=".30"/><circle cx="{x1 if now else e}" cy="{p[-1][1]}" r="9.5" fill="#fff" stroke="{c}" stroke-width="5"/>'), Y
def hours(y, st):
    "Harmonic's segmented control: the graph's hours, the one shown on a raised key."
    sel = 24 if st == "day" else 3; X = R-105; out = ""
    for h, w in ((1, 36), (3, 40), (6, 36), (12, 46), (24, 52)):
        if h == sel: out += f'<rect x="{X}" y="{y-18}" width="{w}" height="36" rx="10" fill="#3A404A" stroke="url(#hair)" stroke-width="1.500"/>'
        out += T(X+w/2, y+1, f"{h}h" if h == sel else h, 22, INK if h == sel else META, 600 if h == sel else 500); X += w
    return out
def pages(i): return "".join(f'<circle cx="17" cy="{R-12+24*k}" r="{6 if k == i else 5}" fill="{INK if k == i else "#6B645B"}"/>' for k in (0, 1))
def reading(cx, y, px, st):
    v, deg, _ = VAL[st]; c = OLD if st == "old" else LOW if v < 70 else INK; px *= 1.12; wide = px*0.5070*len(str(v)); a = px*.40; g = px*.16; x = cx-(wide+g+a)/2
    return T(x, y, v, px, c, 650, "start", NUM) + arrow(x+wide+g+a/2, y, a, deg, OLD if st == "old" else zone(v))
def age(x, y, st, px=25, a="middle"): return T(x, y, VAL[st][2], px, WARN if st == "old" else META, 500, a)
def centred(y, px, name, c, text, approx, ic=None):
    "An icon and its words, centred as one."
    s = px*1.02; x = R-(s+8+approx)/2; return icon(x+s/2, y-1, s, name, ic or c) + T(x+s+8, y+1, text, px, c, 500, "start")
IOB = '2.4 U on board'
def facts(y, st):
    last = "5.0 U bolus sent" if st == "run" else "Last bolus 3.2 U, 40 min ago"
    top = centred(y, 25, "unlink", WARN, "Pump not connected", 237) if st == "off" else centred(y, 27, "drop", INK, IOB, 184, MEAL)
    return top + T(R, y+33, last, 22, META)
LIT = {BLUE: ("#A9CBFA", "#4F86D6"), LOW: ("#FF8F82", "#D8402F"), SURF: ("#4A4F58", "#1D1F23"), RAIL: ("#4B515B", "#22252A"), "#14120F": ("#23262A", "#131416")}
def btn(x, y, w, h, r, fill, line=None):
    global uid; uid += 1; a, b = LIT[fill]; rc = f'x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}"'
    return f'<defs><linearGradient id="b{uid}" x2="0" y2="1"><stop stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient></defs><rect {rc} fill="url(#b{uid})" filter="url(#lift)"/><rect x="{x+1}" y="{y+1}" width="{w-2}" height="{h-2}" rx="{r-1}" fill="none" stroke="url(#hair)" stroke-width="2"/>'
def header(st):
    global uid; uid += 1; c, o = ("#E0483A", .62) if st == "low" else ("#5C6470", .40) if st == "old" else ("#4F86D6", .50)
    return f'<defs><radialGradient id="h{uid}" gradientUnits="userSpaceOnUse" cx="227" cy="-70" r="265"><stop offset=".2" stop-color="{c}" stop-opacity="{o}"/><stop offset="1" stop-color="{c}" stop-opacity="0"/></radialGradient></defs><rect width="454" height="454" fill="url(#h{uid})"/>'

def one(st, now=None):
    g, Y = graph(st, 34, 414, 168, 326, now=now)
    return header(st) + reading(R, 72, 92, st) + age(R, 127, st) + g + T(34, Y(180)-16, "180", 21, META, a="start") + T(38, Y(70)+17, "70", 21, META, a="start") + centred(366, 27, "drop", INK, IOB, 184, MEAL) + hours(410, st) + pages(0)
def one2(st):
    lab = lambda name, t, c, w: icon(R-(40+w)/2+14, 255, 34, name, c, 2.4) + T(R-(40+w)/2+42, 257, t, 34, c, 650, "start")
    b = {"ok": btn(44, 208, 366, 96, 48, BLUE) + lab("drop", "Bolus", "#0A1526", 92), "run": btn(44, 208, 366, 96, 48, LOW) + lab("cross", "Cancel bolus", "#1F0A08", 212),
         "off": btn(44, 208, 366, 96, 48, "#14120F", RULE) + lab("unlink", "Bolus", "#7A736A", 92)}[st]
    return header("live") + reading(R, 57, 74, "live") + age(R, 102, "live", 23) + facts(138, st) + b + btn(78, 320, 298, 90, 45, SURF, RULE) + icon(141, 364, 36, "carbs", MEAL, 1.9) + T(168, 366, "Log carbs", 32, INK, 650, "start") + pages(1)
def two(st):
    x1 = 340; g, Y = graph(st, 0, x1, 106, 352, 6); v = VAL[st][0]; X = x1*.86 if st == "old" else x1; y = Y(v)
    bx, by, bw, bh = X-46 if st == "old" else X-98 if st == "low" else X-164, y-139, 196, 116
    bub = btn(bx, by, bw, bh, 18, RAIL, RULE) + f'<path d="M{X-13} {by+bh-1}L{X} {by+bh+13}L{X+13} {by+bh-1}" fill="#22252A"/>'
    return header(st) + g + T(408, Y(180)-17, "180", 21, META) + T(394, Y(70)+18, "70", 21, META) + bub + reading(bx+bw/2, by+44, 66, st) + age(bx+bw/2, by+90, st, 23) + hours(42, st) + centred(408, 27, "drop", INK, IOB, 184, MEAL) + pages(0)
def two2(st):
    D = 178; y = 200; a, b = 125, 329
    L = {"ok": btn(a-D/2, y, D, D, 89, BLUE) + icon(a, y+66, 56, "drop", ONBLUE) + T(a, y+122, "Bolus", 29, ONBLUE, 650),
         "run": btn(a-D/2, y, D, D, 89, LOW) + icon(a, y+50, 48, "cross", "#1F0A08", 2.6) + T(a, y+98, "Cancel", 28, "#1F0A08", 650) + T(a, y+130, "bolus", 28, "#1F0A08", 650),
         "off": btn(a-D/2, y, D, D, 89, "#14120F", RULE) + icon(a, y+66, 52, "unlink", "#7A736A", 2) + T(a, y+122, "Bolus", 29, "#7A736A", 650)}[st]
    return header("live") + reading(R, 60, 78, "live") + age(R, 106, "live", 23) + facts(141, st) + L + btn(b-D/2, y, D, D, 89, SURF, RULE) + icon(b, y+66, 54, "carbs", MEAL, 1.7) + T(b, y+122, "Log carbs", 28, INK, 650) + pages(1)

BG = base64.b64encode(open(f"{CIQ}/Devices/venu445mm/dglance_default.png", "rb").read()).decode()
def glance(k, st="live"):
    "Chart first, inside Garmin's 318x150 content box. 1: number below it. 2: number beside it."
    v, deg, t = VAL[st]; c = OLD if st == "old" else zone(v); n = OLD if st == "old" else LOW if v < 70 else INK; tc = WARN if st == "old" else META
    o = f'<image href="data:image/png;base64,{BG}" width="454" height="170"/>' + btn(34, 60, 50, 50, 13, BLUE) + T(59, 86, "H", 28, ONBLUE, 630)
    if k == 1: return o + graph(st, 118, 414, 20, 106, 6.5, foot=10, shade=.75, rule=(114, 431), halo="#33383d")[0] + T(114, 139, v, 52, n, 400, "start", NUM) + arrow(114+27*len(str(v))+24, 137, 25, deg, c) + T(431, 139, t, 25, tc, 500, "end")
    return o + graph(st, 226, 414, 20, 146, 6.5, foot=12, shade=.75, rule=(222, 433), halo="#2b2f33")[0] + T(164, 50, v, 58, n, 400, "middle", NUM) + arrow(164, 91, 28, deg, c) + T(164, 132, t.replace(" ago", ""), 25, tc)

ttf = lambda n: base64.b64encode(open(f"{CIQ}/Fonts/{n}.ttf", "rb").read()).decode()
FACE = "".join(f"@font-face{{font-family:{f};src:url(data:font/ttf;base64,{ttf(n)})}}" for f, n in (("Roboto", "Roboto-Regular"), ("Yantramanav", "Yantramanav-Regular"), ("Caption", "Roboto-Medium")))
def shoot(name, w, h, body):
    if len(sys.argv) > 1 and name not in sys.argv[1:]: return
    p = f"{OUT}/{name}"; open(p+".html", "w").write(f'<!doctype html><meta charset="utf-8"><style>{FACE}body{{margin:0;background:#ecedf0}}text{{font-family:Roboto}}</style><svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}"><defs><linearGradient id="hair" x2="0" y2="1"><stop stop-color="#fff" stop-opacity=".85"/><stop offset=".5" stop-color="#fff" stop-opacity=".12"/></linearGradient><filter id="lift" x="-20%" y="-20%" width="140%" height="150%"><feDropShadow dy="5" stdDeviation="7" flood-opacity=".85"/></filter><filter id="bloom" filterUnits="userSpaceOnUse" x="-50" y="-50" width="600" height="600"><feGaussianBlur stdDeviation="7"/></filter></defs><clipPath id="disc"><circle cx="227" cy="227" r="227"/></clipPath><clipPath id="gl"><rect width="454" height="170" rx="20"/></clipPath>{body}</svg>')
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

pair = "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{f("live")}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, (f, n) in enumerate(((one, "A. Number above the chart"), (two, "B. Number on the chart"))))
shoot("q2-main", 1356, 730, pair)
pair = "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{f("ok")}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, (f, n) in enumerate(((one2, "A. Stacked buttons"), (two2, "B. Round buttons"))))
shoot("q3-buttons", 1356, 730, pair)

# Entry screens, from the locked garmin-carbs keypad (same keys, same places)
def pad(done, live=True):
    out = '<defs><linearGradient id="kg" x2="0" y2="1"><stop stop-color="#454A53"/><stop offset="1" stop-color="#25282D"/></linearGradient><linearGradient id="kd" x2="0" y2="1"><stop stop-color="#2A2D33"/><stop offset="1" stop-color="#17191C"/></linearGradient><linearGradient id="kb" x2="0" y2="1"><stop stop-color="#A9CBFA"/><stop offset="1" stop-color="#4F86D6"/></linearGradient></defs>'
    for i, t in enumerate("123456789+0<"):
        c, q = i % 3, i // 3; x = (0, 171, 285)[c]; w = (169, 112, 169)[c]; y = 102+q*73; cx = (115, 227, 339)[c]
        out += f'<rect x="{x}" y="{y}" width="{w}" height="71" rx="5" fill="url(#{"kd" if t in "+<" else "kg"})"/><path d="M{x+4} {y+1}H{x+w-4}" stroke="#fff" stroke-opacity=".22" stroke-width="1.500"/>'
        out += f'<g transform="translate({cx} {y+35})"><path d="M-21 0L-9 -13H19V13H-9Z" fill="{INK}"/><path d="M0 -5L10 5M10 -5L0 5" stroke="#17191C" stroke-width="3" stroke-linecap="round"/></g>' if t == "<" else T(cx, y+38, t, 46, INK, 400, "middle", NUM)
    return out + '<rect x="0" y="394" width="454" height="60" fill="url(#kb)"/><path d="M90 395H364" stroke="#fff" stroke-opacity=".8" stroke-width="2"/>' + T(R, 421, done, 31, "#0A1526")
def b_one(): return header("live") + T(R, 24, "Bolus", 22, META) + T(188, 68, "45 g", 46, INK, 400, "end", NUM) + arrow(R, 64, 24, 0, META) + T(266, 68, "4.5 U", 46, BLUE, 400, "start", NUM) + pad("Deliver")
def b_two(): return header("live") + T(R, 24, "Bolus", 22, META) + T(R, 68, "45 g", 58, INK, 400, "middle", NUM) + pad("Next")
def b_amt():
    side = lambda x, t: btn(x-44, 150, 88, 88, 44, SURF) + f'<path d="M{x-14} 194H{x+14}' + (f'M{x} 180V208' if t == "+" else "") + f'" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>'
    return header("live") + T(R, 50, "Bolus", 30, META) + T(R, 196, "4.5", 112, INK, 400, "middle", NUM) + T(R, 262, "units", 26, META) + T(R, 98, "45 g", 30, INK) + side(72, "-") + side(382, "+") + btn(77, 310, 300, 92, 46, BLUE) + T(R, 358, "Deliver", 36, "#0A1526")
disc = lambda x, b, z=1.0: f'<g transform="translate({x} 120) scale({z})"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{b}</g></g>'
shoot("q4-bolus", 1532, 620, T(257, 46, "A. One screen", 32, CAPC) + T(1035, 46, "B. Two screens", 32, CAPC) + T(257, 90, "Type carbs, then Deliver", 24, "#5b5e66") + T(1035, 90, "Type carbs, then adjust the units and Deliver", 24, "#5b5e66") + disc(30, b_one()) + disc(568, b_two()) + disc(1048, b_amt()) + '<path d="M526 60V570" stroke="#c9cbd1" stroke-width="2"/>')
def log(teal, top="live"):
    k = pad("Log")
    if teal: k = k.replace("#A9CBFA", "#B5E0DF").replace("#4F86D6", "#5E9F9F").replace("#0A1526", "#071C1C").replace('id="kb"', 'id="kt"').replace("url(#kb)", "url(#kt)")
    h = header(top) if teal else header("live")
    return h + T(R, 24, "Log carbs", 22, MEAL if teal else META) + T(R, 68, "20 g", 58, INK, 400, "middle", NUM) + k
shoot("q5-log", 1356, 730, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{log(i)}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, n in enumerate(("A. Blue, same as Bolus", "B. Teal, its own colour"))))
def sent(button):
    dy = 0 if button else 52
    tick = btn(R-46, 56+dy, 92, 92, 46, BLUE) + f'<path d="M{R-19} {103+dy}L{R-5} {117+dy}L{R+21} {89+dy}" fill="none" stroke="#0A1526" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"/>'
    return header("live") + tick + T(R, 204+dy, "4.5 U", 78, INK, 400, "middle", NUM) + T(R, 262+dy, "Sent to pump", 32, META) + (btn(64, 312, 326, 90, 45, LOW) + icon(128, 356, 34, "cross", "#1F0A08", 2.4) + T(156, 359, "Cancel bolus", 34, "#1F0A08", 400, "start") if button else "")
shoot("q6-sent", 1356, 730, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{sent(b)}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, (b, n) in enumerate(((True, "A. With Cancel bolus"), (False, "B. Just the message")))))

shoot("q5b-top", 1356, 730, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{log(1, t)}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, (t, n) in enumerate((("old", "A. Grey top, the one you picked"), ("live", "B. Blue top, like the other screens")))))
def logged():
    tick = btn(R-46, 108, 92, 92, 46, BLUE).replace("#A9CBFA", "#B5E0DF").replace("#4F86D6", "#5E9F9F") + f'<path d="M{R-19} 155L{R-5} 169L{R+21} 141" fill="none" stroke="#071C1C" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"/>'
    return header("live") + tick + T(R, 256, "20 g", 78, INK, 400, "middle", NUM) + T(R, 314, "Logged", 32, META)
shoot("q7-logged", 696, 696, f'<g transform="translate(30 30) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{logged()}</g></g>')
def failed():
    x = btn(R-46, 52, 92, 92, 46, LOW) + icon(R, 98, 56, "cross", "#1F0A08", 2.6)
    return header("live") + x + T(R, 200, "4.5 U", 78, INK, 400, "middle", NUM) + T(R, 258, "Not sent", 32, LOW) + btn(77, 310, 300, 90, 45, BLUE) + T(R, 357, "Try again", 34, "#0A1526")
shoot("q8-failed", 696, 696, f'<g transform="translate(30 30) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{failed()}</g></g>')
shoot("q9-offline", 696, 696, f'<g transform="translate(30 30) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{one2("off")}</g></g>')
shoot("q10-running", 696, 696, f'<g transform="translate(30 30) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{one2("run")}</g></g>')
def canceled(amount):
    dy = 0 if amount else 22
    x = btn(R-46, 96+dy, 92, 92, 46, LOW) + icon(R, 142+dy, 56, "cross", "#1F0A08", 2.6)
    return header("live") + x + T(R, 240+dy, "Bolus canceled", 42, INK) + (T(R, 298, "1.2 U of 4.5 U delivered", 28, META) if amount else "")
shoot("q11-canceled", 1356, 730, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{canceled(b)}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, (b, n) in enumerate(((False, "A. Just the message"), (True, "B. With what you got")))))
shoot("q12-low", 696, 696, f'<g transform="translate(30 30) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{one("low")}</g></g>')
def boluses(on_line, at=(9, 28)):
    "Bolus marks on the 3-hour chart: readings 9 and 28 of 36, the second 40 minutes ago."
    v = DATA["live"]; out = ""
    for i in at:
        x = 34+380*i/36; y = 326-(v[i]-45)/170*158 if on_line else 329
        out += f'<circle cx="{x}" cy="{y}" r="9" fill="{BLUE}" stroke="#000" stroke-width="4"/>'
    return out
shoot("q14-boluses", 1356, 730, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{one("live")}{boluses(b)}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, (b, n) in enumerate(((False, "A. Dots under the chart"), (True, "B. Dots on the line")))))
shoot("q13-old", 696, 696, f'<g transform="translate(30 30) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{one("old")}{boluses(False)}</g></g>')
shoot("q15-now", 696, 696, f'<g transform="translate(30 30) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{one("old", "gap")}{boluses(False)}</g></g>')

def gap(mode):
    "40 minutes without a reading. Solid dot: the last reading. Ring: now."
    y, last, now = 308.3, 414-380*GAP/180, 414
    body = re.sub(r'<circle cx="414[.0]*" cy="308[^"]*" r="(17|9.5)"[^>]*/>', "", one("old", "bare")).replace("18 min ago", f"{GAP} min ago")
    o = "".join(f'<circle cx="{last+(now-last)*k/(GAP//7+1)}" cy="{y}" r="3" fill="{META}"/>' for k in range(1, GAP//7+1)) + f'<circle cx="{now}" cy="{y}" r="9" fill="#000" stroke="{META}" stroke-width="4"/>'
    o += f'<circle cx="{last}" cy="{y}" r="9" fill="{LOW}" stroke="#000" stroke-width="3"/>'
    if mode: o += f'<path d="M{last} {y-14}V{y-40}" stroke="{WARN}" stroke-width="2.500" stroke-linecap="round"/>' + T(last, y-56, "2:14", 25, WARN)
    return body + boluses(False, (9, 22)) + o
shoot("q16-gap", 1356, 730, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{gap(i)}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, n in enumerate(("A. Dotted to now", "B. Dotted, with the time"))))
DATA["high"] = [112 + 4*math.sin(i/3) + 93/(1+math.exp(-(i-22)/4.2)) for i in range(37)]; DATA["high"][-1] = 206; VAL["high"] = (206, 45, "3 min ago")
def high(lit):
    b = one("high") + boluses(False)
    if lit: b = b.replace("#4F86D6", "#B98A1E", 2).replace(f'fill="{INK}" text-anchor="start" dominant-baseline="central" {NUM}>206', f'fill="{HIGH}" text-anchor="start" dominant-baseline="central" {NUM}>206')
    return b
shoot("q17-high", 1356, 730, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{high(i)}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, n in enumerate(("A. Blue top, white number", "B. Yellow top and number"))))
def one2g(g):
    "The second screen with its top following the reading."
    old_h, old_r, old_a = header, reading, age
    globals().update(header=lambda s: old_h(g), reading=lambda x, y, px, s: old_r(x, y, px, g), age=lambda x, y, s, px=25, a="middle": old_a(x, y, g, px, a))
    try: return one2("ok")
    finally: globals().update(header=old_h, reading=old_r, age=old_a)
shoot("q18-actions-low", 696, 696, f'<g transform="translate(30 30) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{one2g("low")}</g></g>')
def gdots(): return "".join(f'<circle cx="{118+296*i/36}" cy="108" r="6.5" fill="{BLUE}" stroke="#33383d" stroke-width="3"/>' for i in (9, 28))
shoot("q19-glance-dots", 1406, 336, "".join(f'<g transform="translate({30+i*688} 76) scale(1.45)"><g clip-path="url(#gl)">{glance(1)}{gdots() if i else ""}</g></g>' + T(30+i*688+329, 42, n, 30, CAPC) for i, n in enumerate(("A. No bolus dots", "B. Bolus dots"))))
def glance_old():
    "The glance with the approved old-reading trail, 40 minutes without a reading."
    x0, x1 = 118, 414; y = 106-(64-45)/170*86; last = x1-(x1-x0)*GAP/180; global graph; g0 = graph
    graph = lambda *a, **k: (lambda r: (re.sub(r'<circle cx="414[.0]*"[^>]*/>', "", r[0]), r[1]))(g0(*a, **k, now="bare"))
    try: body = glance(1, "old").replace("18 min ago", f"{GAP} min ago")
    finally: graph = g0
    return body + "".join(f'<circle cx="{last+(x1-last)*k/(GAP//10+1)}" cy="{y}" r="2.700" fill="{META}"/>' for k in range(1, GAP//10+1)) + f'<circle cx="{x1}" cy="{y}" r="8" fill="#26292d" stroke="{META}" stroke-width="3.500"/><circle cx="{last}" cy="{y}" r="8" fill="{LOW}" stroke="#2e3237" stroke-width="3"/>'
shoot("q20-glance-old", 718, 306, f'<g transform="translate(30 30) scale(1.45)"><g clip-path="url(#gl)">{glance_old()}</g></g>')
def none():
    Y = lambda g: 326-(g-45)/170*158
    rails = "".join(f'<path d="M0 {Y(g)}H454" stroke="{GREEN}" stroke-opacity=".7" stroke-width="2.500" stroke-dasharray="1 8" stroke-linecap="round"/>' for g in (180, 70))
    return (header("old") + f'<path d="M172 74H212M242 74H282" stroke="{OLD}" stroke-width="9" stroke-linecap="round"/>' + T(R, 127, "No reading", 25, WARN) + rails
        + T(34, Y(180)-16, "180", 21, META, a="start") + T(38, Y(70)+17, "70", 21, META, a="start") + boluses(False) + centred(366, 27, "drop", INK, IOB, 184, MEAL) + hours(410, "live") + pages(0))
shoot("q21-none", 696, 696, f'<g transform="translate(30 30) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{none()}</g></g>')
LIT[WARN] = ("#F2CB86", "#C08A35")
def unknown():
    return header("live") + btn(R-46, 52, 92, 92, 46, WARN) + T(R, 101, "?", 62, "#1F1404") + T(R, 200, "4.5 U", 78, INK, 400, "middle", NUM) + T(R, 258, "No answer from pump", 32, WARN) + btn(77, 310, 300, 90, 45, BLUE) + T(R, 357, "Check again", 34, "#0A1526")
shoot("q22-unknown", 696, 696, f'<g transform="translate(30 30) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{unknown()}</g></g>')
def unlogged():
    b = btn(77, 310, 300, 90, 45, BLUE).replace("#A9CBFA", "#B5E0DF").replace("#4F86D6", "#5E9F9F")
    return header("live") + btn(R-46, 52, 92, 92, 46, LOW) + icon(R, 98, 56, "cross", "#1F0A08", 2.6) + T(R, 200, "20 g", 78, INK, 400, "middle", NUM) + T(R, 262, "Not logged", 32, LOW) + b + T(R, 357, "Try again", 34, "#071C1C")
shoot("q23-unlogged", 696, 696, f'<g transform="translate(30 30) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{unlogged()}</g></g>')
# The approved set, one sheet
DAYDOTS = "".join(f'<circle cx="{34+380*i/72}" cy="329" r="9" fill="{BLUE}" stroke="#000" stroke-width="4"/>' for i in (8, 27, 55) if 34+380*i/72 > 86)  # a dot never covers the 70
SET = [("Glucose: in range", one("live")+boluses(False)), ("Glucose: 24 hours", one("day")+DAYDOTS), ("Glucose: low", one("low")+boluses(False)), ("Glucose: high", high(1)),
       ("Glucose: old reading", gap(0)), ("Glucose: no reading", none()), ("Actions", one2("ok")), ("Actions: low", one2g("low")),
       ("Actions: bolus running", one2("run")), ("Actions: pump not connected", one2("off")), ("Bolus: carbs", b_two()), ("Bolus: units", b_amt()),
       ("Bolus: sent", sent(False)), ("Bolus: not sent", failed()), ("Bolus: no answer", unknown()), ("Bolus: canceled", canceled(True)),
       ("Log carbs", log(1)), ("Log carbs: logged", logged()), ("Log carbs: not logged", unlogged())]
def approved(name, items):
    s = "".join(f'<g transform="translate({G+i%4*(N+G)} {G+i//4*(N+CAP)})"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{b}</g>{T(R, N+26, c, 26, CAPC)}</g>' for i, (c, b) in enumerate(items))
    shoot(name, 4*N+5*G, -(-len(items)//4)*(N+CAP)+G, s)
approved("approved-1", SET[:10]); approved("approved-2", SET[10:])
shoot("approved-glance", 3*N+4*G, 260, "".join(f'<g transform="translate({G+i*(N+G)} {G})"><g clip-path="url(#gl)">{b}</g>{T(R, 198, c, 26, CAPC)}</g>' for i, (c, b) in enumerate((("Glance: in range", glance(1)), ("Glance: low", glance(1, "low")), ("Glance: old reading", glance_old())))))
def sending():
    c = 2*math.pi*52
    return header("live") + f'<circle cx="{R}" cy="154" r="52" fill="none" stroke="#2A2F37" stroke-width="9"/><circle cx="{R}" cy="154" r="52" fill="none" stroke="{BLUE}" stroke-width="9" stroke-linecap="round" stroke-dasharray="{c*.3} {c}" transform="rotate(-90 {R} 154)"/>' + icon(R, 154, 44, "drop", BLUE) + T(R, 256, "4.5 U", 78, INK, 400, "middle", NUM) + T(R, 314, "Sending", 32, META)
shoot("q24-sending", 696, 696, f'<g transform="translate(30 30) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{sending()}</g></g>')
def one2u(check):
    b = one2("ok").replace(T(R, 171, "Last bolus 3.2 U, 40 min ago", 22, META), T(R, 171, "4.5 U bolus, no answer from pump", 22, WARN))
    if check:
        old = icon(R-(40+92)/2+14, 255, 34, "drop", "#0A1526", 2.4) + T(R-(40+92)/2+42, 257, "Bolus", 34, "#0A1526", 650, "start")
        assert old in b; b = b.replace(old, T(R, 257, "Check again", 34, "#0A1526"))
    return b
shoot("q25-after", 1356, 730, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{one2u(c)}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, (c, n) in enumerate(((True, "A. Check again replaces Bolus"), (False, "B. Bolus stays")))))
def uncanceled():
    return header("live") + btn(R-46, 62, 92, 92, 46, WARN) + T(R, 111, "!", 62, "#1F1404") + T(R, 205, "Bolus may still be running", 35, INK) + T(R, 256, "No answer from pump", 28, WARN) + btn(64, 310, 326, 90, 45, LOW) + T(R, 357, "Try again", 34, "#1F0A08")
shoot("q26-uncanceled", 696, 696, f'<g transform="translate(30 30) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{uncanceled()}</g></g>')
def bigger(s):
    "The keypad with shorter keys and a taller bottom button."
    for q in range(4):
        y, n = 102+q*73, 102+q*64
        s = s.replace(f'y="{y}" width="169" height="71"', f'y="{n}" width="169" height="62"').replace(f'y="{y}" width="112" height="71"', f'y="{n}" width="112" height="62"')
        s = re.sub(rf'(d="M\d+ ){y+1}H', rf'\g<1>{n+1}H', s)
        s = s.replace(f'y="{y+38}"', f'y="{n+33}"').replace(f' {y+35})"', f' {n+31})"')
    return s.replace('y="394" width="454" height="60"', 'y="358" width="454" height="96"').replace("M90 395H364", "M50 359H404").replace('y="421"', 'y="399"').replace('font-size="31"', 'font-size="36"')
shoot("q27-next", 1356, 730, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{b}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, (b, n) in enumerate(((b_two(), "A. What you picked"), (bigger(b_two()), "B. Bigger Next button")))))
def hours_big(y):
    X = R-116; out = ""
    for h, w in ((1, 38), (3, 46), (6, 38), (12, 52), (24, 58)):
        if h == 3: out += f'<rect x="{X}" y="{y-19}" width="{w}" height="38" rx="10" fill="#3A404A" stroke="url(#hair)" stroke-width="1.500"/>'
        out += T(X+w/2, y+1, "3h" if h == 3 else h, 26, INK if h == 3 else META, 600 if h == 3 else 500); X += w
    return out
def big_text():
    b = one("live") + boluses(False); Y = lambda g: 326-(g-45)/170*158
    for a, z in ((T(34, Y(180)-16, "180", 21, META, a="start"), T(32, Y(180)-18, "180", 26, META, a="start")), (T(38, Y(70)+17, "70", 21, META, a="start"), T(38, Y(70)+20, "70", 26, META, a="start")), (hours(410, "live"), hours_big(407))):
        assert a in b; b = b.replace(a, z)
    return b
shoot("q28-text", 1356, 730, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{b}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, (b, n) in enumerate(((one("live")+boluses(False), "A. What you picked"), (big_text(), "B. Bigger small text")))))
def middle(s):
    "The keypad with a bottom button between the first size and the bigger one."
    for q in range(4):
        y, n = 102+q*73, 102+q*68.5
        s = s.replace(f'y="{y}" width="169" height="71"', f'y="{n}" width="169" height="66.5"').replace(f'y="{y}" width="112" height="71"', f'y="{n}" width="112" height="66.5"')
        s = re.sub(rf'(d="M\d+ ){y+1}H', rf'\g<1>{n+1}H', s)
        s = s.replace(f'y="{y+38}"', f'y="{n+35.5}"').replace(f' {y+35})"', f' {n+33})"')
    return s.replace('y="394" width="454" height="60"', 'y="376" width="454" height="78"').replace("M90 395H364", "M70 377H384").replace('y="421"', 'y="410"').replace('font-size="31"', 'font-size="34"')
shoot("q29-next-mid", 696, 696, f'<g transform="translate(30 30) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{middle(b_two())}</g></g>')

def top_delete(s):
    "Backspace up beside the number, as Garmin's calculator has it; 0 takes the freed key."
    n = 102+3*68.5
    g = re.search(r'<g transform="translate\(339 [\d.]+\)"><path d="M-21 0.*?</g>', s).group(0)
    s = s.replace(g, "").replace(f'<rect x="171" y="{n}" width="112"', f'<rect x="171" y="{n}" width="283"')
    s = re.sub(rf'<rect x="285" y="{n}"[^>]*/><path [^>]*/>', "", s).replace(f'M175 {n+1}H279', f'M175 {n+1}H450')
    return s + g.replace(re.search(r'translate\([^)]*\)', g).group(0), "translate(338 68)")
shoot("q30-delete", 1356, 730, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{b}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, (b, n) in enumerate(((middle(b_two()), "A. Backspace in the keypad"), (top_delete(middle(b_two())), "B. Backspace by the number")))))

def garmin_text():
    "Glucose with no text under Garmin's smallest size, 31 px."
    b = one("live") + boluses(False); Y = lambda g: 326-(g-45)/170*158
    X = R-112; row = ""
    for h, w in ((1, 34), (3, 56), (6, 34), (12, 49), (24, 51)):
        if h == 3: row += f'<rect x="{X+2}" y="384" width="{w-4}" height="42" rx="11" fill="#3A404A" stroke="url(#hair)" stroke-width="1.500"/>'
        row += T(X+w/2, 406, "3h" if h == 3 else h, 31, INK if h == 3 else META, 500); X += w
    for a, z in ((T(34, Y(180)-16, "180", 21, META, a="start"), T(32, Y(180)-20, "180", 31, META, a="start")), (T(38, Y(70)+17, "70", 21, META, a="start"), T(38, Y(70)+22, "70", 31, META, a="start")),
                 (hours(410, "live"), row), (age(R, 127, "live"), age(R, 129, "live", 31)), (centred(366, 27, "drop", INK, IOB, 184, MEAL), centred(362, 31, "drop", INK, IOB, 211, MEAL))):
        assert a in b; b = b.replace(a, z)
    return b
shoot("q31-text", 1356, 730, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{b}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, (b, n) in enumerate(((one("live")+boluses(False), "A. What you picked"), (garmin_text(), "B. Garmin's smallest size")))))
def actions_text(st="ok"):
    "Actions with no text under 31 px."
    b = one2(st); z = age(R, 103, "live", 31)
    f = {"ok": centred(139, 31, "drop", INK, IOB, 211, MEAL) + T(R, 175, "Last bolus 3.2 U, 40 min ago", 31, META),
         "run": centred(139, 31, "drop", INK, IOB, 211, MEAL) + T(R, 175, "5.0 U bolus sent", 31, META)}[st]
    for a, c in ((age(R, 102, "live", 23), z), (facts(138, st), f)):
        assert a in b; b = b.replace(a, c)
    return b
shoot("q32-actions-text", 1356, 730, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{b}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, (b, n) in enumerate(((one2("ok"), "Before"), (actions_text(), "After")))))
def actions_two():
    "Actions at 31 px with the reading's age left to Glucose."
    b = one2("ok").replace(age(R, 102, "live", 23), "").replace(reading(R, 57, 74, "live"), reading(R, 66, 78, "live"))
    f = facts(138, "ok"); assert f in b
    return b.replace(f, centred(126, 31, "drop", INK, IOB, 211, MEAL) + T(R, 168, "Last bolus 3.2 U, 40 min ago", 31, META))
shoot("q33-actions-lines", 1356, 730, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{b}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, (b, n) in enumerate(((actions_text(), "A. All three lines"), (actions_two(), "B. Without the 3 min ago line")))))

# Every approved screen with no text under 31 px
def swap(b, *pairs):
    for a, z in pairs:
        assert a in b, a[:120]; b = b.replace(a, z)
    return b
IOB31 = lambda y: centred(y, 31, "drop", INK, IOB, 211, MEAL)
def hours31(sel):
    X = R-114; row = ""
    for h, w in ((1, 34), (3, 56 if sel == 3 else 36), (6, 34), (12, 49), (24, 51 if sel == 3 else 72)):
        if h == sel: row += f'<rect x="{X+2}" y="384" width="{w-4}" height="42" rx="11" fill="#3A404A" stroke="url(#hair)" stroke-width="1.500"/>'
        row += T(X+w/2, 406, f"{h}h" if h == sel else h, 31, INK if h == sel else META, 500); X += w
    return row
def glucose31(b, when, c=META, day=False):
    Y = lambda g: 326-(g-45)/170*158
    return swap(b, (T(34, Y(180)-16, "180", 21, META, a="start"), T(32, Y(180)-20, "180", 31, META, a="start")), (T(38, Y(70)+17, "70", 21, META, a="start"), T(38, Y(70)+22, "70", 31, META, a="start")),
                (hours(410, "day" if day else "live"), hours31(24 if day else 3)), (T(R, 127, when, 25, c, 500, "middle"), T(R, 129, when, 31, c)), (centred(366, 27, "drop", INK, IOB, 184, MEAL), IOB31(362)))
def actions31(st="ok", g="live", after=False):
    b = one2u(True) if after else one2(st)
    lines = (centred(126, 31, "unlink", WARN, "Pump not connected", 272) if st == "off" else IOB31(126)) + (T(R, 168, "4.5 U bolus, no answer", 31, WARN) if after else T(R, 168, "5.0 U bolus sent" if st == "run" else "Bolus 3.2 U, 40m ago", 31, META))
    old = facts(138, st)
    if after: old = old.replace(T(R, 171, "Last bolus 3.2 U, 40 min ago", 22, META), T(R, 171, "4.5 U bolus, no answer from pump", 22, WARN))
    b = swap(b, (age(R, 102, "live", 23), ""), (old, lines), (reading(R, 57, 74, "live"), reading(R, 66, 78, g)))
    if g != "live":
        def top(m):
            h = header({"high": "live"}.get(g, g)); return h.replace("#4F86D6", "#B98A1E") if g == "high" else h
        live = header("live"); ids = re.findall(r'id="([a-z]+)(\d+)"', live); rx = re.escape(live)
        for p, n in ids: rx = rx.replace(p+n, p+r"\d+")
        b, n = re.subn(rx, top, b, count=1); assert n == 1
    if g == "high": b = b.replace(f'fill="{INK}" text-anchor="start" dominant-baseline="central" {NUM}>206', f'fill="{HIGH}" text-anchor="start" dominant-baseline="central" {NUM}>206')
    return b
def pad31(b, title, amount, c): return swap(b, (T(R, 24, title, 22, c), T(R, 28, title, 31, c)), (T(R, 68, amount, 58, INK, 400, "middle", NUM), T(R, 73, amount, 54, INK, 400, "middle", NUM)))
g31 = lambda b, when, c=META: swap(b, (T(431, 139, when, 25, c, 500, "end"), T(431, 138, when, 31, c, 500, "end")))
FINAL = [("Glucose: in range", glucose31(one("live")+boluses(False), "3 min ago")), ("Glucose: 24 hours", glucose31(one("day")+DAYDOTS, "3 min ago", day=True)), ("Glucose: low", glucose31(one("low")+boluses(False), "3 min ago")), ("Glucose: high", glucose31(high(1), "3 min ago")),
         ("Glucose: old reading", glucose31(gap(0), "40 min ago", WARN)), ("Glucose: no reading", glucose31(none(), "No reading", WARN)), ("Actions", actions31()), ("Actions: low", actions31(g="low")),
         ("Actions: high", actions31(g="high")), ("Actions: old reading", actions31(g="old")), ("Actions: bolus running", actions31("run")), ("Actions: no answer yet", actions31(after=True)), ("Actions: pump not connected", actions31("off"))]
FINAL2 = [("Bolus: carbs", pad31(middle(b_two()), "Bolus", "45 g", META)), ("Bolus: units", swap(b_amt(), (T(R, 262, "units", 26, META), T(R, 264, "units", 31, META)), (T(R, 50, "Bolus", 30, META), T(R, 50, "Bolus", 31, META)), (T(R, 98, "45 g", 30, INK), T(R, 98, "45 g", 31, INK)))),
          ("Bolus: sending", sending()), ("Bolus: sent", sent(False)), ("Bolus: not sent", failed()), ("Bolus: no answer", unknown()), ("Bolus: canceled", swap(canceled(True), (T(R, 298, "1.2 U of 4.5 U delivered", 28, META), T(R, 298, "1.2 U of 4.5 U delivered", 31, META)))),
          ("Bolus: cancel, no answer", swap(uncanceled(), (T(R, 256, "No answer from pump", 28, WARN), T(R, 258, "No answer from pump", 31, WARN)))), ("Log carbs", pad31(middle(log(1)), "Log carbs", "20 g", MEAL)), ("Log carbs: logged", logged()), ("Log carbs: not logged", unlogged())]
approved("final-1", FINAL); approved("final-2", FINAL2)
shoot("final-glance", 3*N+4*G, 260, "".join(f'<g transform="translate({G+i*(N+G)} {G})"><g clip-path="url(#gl)">{b}</g>{T(R, 198, c, 26, CAPC)}</g>' for i, (c, b) in enumerate((("Glance: in range", g31(glance(1), "3 min ago")), ("Glance: low", g31(glance(1, "low"), "3 min ago")), ("Glance: old reading", g31(glance_old(), "40 min ago", WARN))))))
def actions_none():
    "Actions with no Dexcom reading at all."
    b = actions31(g="old"); r = reading(R, 66, 78, "old"); assert r in b
    return b.replace(r, T(R, 68, "No reading", 44, WARN))
shoot("q35-actions-none", 696, 696, f'<g transform="translate(30 30) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{actions_none()}</g></g>')

from PIL import ImageFont
def wide(t, px, f="Roboto-Regular"): return ImageFont.truetype(f"{CIQ}/Fonts/{f}.ttf", 1000).getlength(t)*px/1000
def room(y, h=24, edge=12):
    "Width of the round screen at a line of text centred on y."
    d = max(abs(y-h/2-R), abs(y+h/2-R)); return 2*(R*R-d*d)**.5-2*edge
if "measure" in sys.argv:
    for t, y, px in (("Last bolus 3.2 U, 40 min ago", 168, 31), ("Last bolus 12.6 U, 48 min ago", 168, 31), ("Last bolus 12.6 U, 4 h 48 min ago", 168, 31), ("Last bolus 12.6 U, 4h 48m ago", 168, 31), ("Last bolus 12.6 U, 4 h ago", 168, 31), ("12.6 U, 4 h 48 min ago", 168, 31), ("12.6 U bolus, no answer", 168, 31), ("10.2 U of 12.6 U delivered", 298, 31)):
        print(round(wide(t, px)), "of", round(room(y)), t)
    for t in ("4.5", "12.6", "12.65"): print(round(wide(t, 125, "Yantramanav-Regular")), "of", 222-16, t)
    for t in ("120 g", "45+120 g"): print(round(wide(t, 60, "Yantramanav-Regular")), "of", round(room(73, 44)), t)
def longest(line):
    b = actions31(g="high").replace(">206<", ">288<")
    return swap(b, (IOB31(126), centred(126, 31, "drop", INK, "12.4 U on board", wide("12.4 U on board", 31), MEAL)), (T(R, 168, "Bolus 3.2 U, 40m ago", 31, META), T(R, 168, line, 31, META)))
shoot("q36-longest", 1356, 730, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{longest(b)}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, (b, n) in enumerate((("Last bolus 12.6 U, 4 h ago", "A. Round to the hour"), ("Bolus 12.6 U, 4h 48m ago", "B. Shorter words")))))
shoot("q36-units", 696, 696, f'<g transform="translate(30 30) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{swap(b_amt(), (">4.5<", ">12.6<"), (">45 g<", ">120 g<"))}</g></g>')
DASH = lambda y: f'<path d="M172 {y}H212M242 {y}H282" stroke="{OLD}" stroke-width="9" stroke-linecap="round"/>'
def glucose_none():
    "Over 30 minutes without a reading: the chart and its trail stay, the number goes."
    b = glucose31(gap(0), "40 min ago", WARN)
    return swap(b, (reading(R, 72, 92, "old"), DASH(74)), (T(R, 129, "40 min ago", 31, WARN), T(R, 129, "No reading", 31, WARN)))
def actions_none():
    b = actions31(g="old")
    return swap(b, (reading(R, 66, 78, "old"), DASH(46) + T(R, 84, "No reading", 31, WARN)))
shoot("q37-none", 1356, 730, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{b}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, (b, n) in enumerate(((glucose_none(), "Main screen"), (actions_none(), "Second screen")))))

def glance_none():
    b = g31(glance_old(), "40 min ago", WARN); n = T(114, 139, 64, 52, OLD, 400, "start", NUM); a = arrow(114+27*2+24, 137, 25, VAL["old"][1], OLD)
    return swap(b, (n, f'<path d="M116 139H144M162 139H190" stroke="{OLD}" stroke-width="7" stroke-linecap="round"/>'), (a, ""), ("40 min ago", "No reading"))
GLN = glance_none(); NONE1, NONE2 = glucose_none(), actions_none()
shoot("q38-glance-none", 718, 306, f'<g transform="translate(30 30) scale(1.45)"><g clip-path="url(#gl)">{GLN}</g></g>')
GAP = 25; OLD1 = glucose31(gap(0), "25 min ago", WARN); GLO = g31(glance_old(), "25 min ago", WARN); GAP = 40
FINAL = [(c, OLD1 if c == "Glucose: old reading" else NONE1 if c == "Glucose: no reading" else b) for c, b in FINAL]
FINAL.insert(10, ("Actions: no reading", NONE2)); approved("final-1", FINAL)
shoot("final-glance", 4*N+5*G, 260, "".join(f'<g transform="translate({G+i*(N+G)} {G})"><g clip-path="url(#gl)">{b}</g>{T(R, 198, c, 26, CAPC)}</g>' for i, (c, b) in enumerate((("Glance: in range", g31(glance(1), "3 min ago")), ("Glance: low", g31(glance(1, "low"), "3 min ago")), ("Glance: old reading", GLO), ("Glance: no reading", GLN)))))
def tied(x, y, px, both, mid=False):
    "No reading as one amber piece: dashes and words on one line, or the words alone."
    d, g, w = px*.52, px*.2, wide("No reading", px); lead = 2*d+g+px*.42 if both else 0
    if mid: x -= (lead+w)/2
    o = f'<path d="M{x+3} {y}H{x+d-3}M{x+d+g+3} {y}H{x+2*d+g-3}" stroke="{WARN}" stroke-width="{px*.13}" stroke-linecap="round"/>' if both else ""
    return o + T(x+lead, y+1, "No reading", px, WARN, a="start")
def act_tied(both): return swap(actions_none(), (DASH(46) + T(R, 84, "No reading", 31, WARN), tied(R, 68, 40 if both else 46, both, True)))
def gl_tied(both):
    return swap(GLN, (f'<path d="M116 139H144M162 139H190" stroke="{OLD}" stroke-width="7" stroke-linecap="round"/>', tied(114, 138, 36, both)), (T(431, 138, "No reading", 31, WARN, 500, "end"), ""))
shoot("q39-tied", 1356, 1000, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{act_tied(b)}</g></g><g transform="translate({30+i*660} 732) scale(1.4)"><g clip-path="url(#gl)">{gl_tied(b)}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, (b, n) in enumerate(((True, "A. One line, one colour"), (False, "B. Just the words")))))

def waiting(word, amount="4.5 U", c=BLUE, ic="drop"):
    return swap(sending(), (">Sending<", f">{word}<"), (">4.5 U<", f">{amount}<"), (icon(R, 154, 44, "drop", BLUE), icon(R, 154, 44, ic, c)), (f'stroke="{BLUE}" stroke-width="9"', f'stroke="{c}" stroke-width="9"'))
FINAL = [(c, act_tied(False) if c == "Actions: no reading" else b.replace(DASH(74), DASH(74).replace(OLD, WARN)) if c == "Glucose: no reading" else b) for c, b in FINAL]
ALL = FINAL + FINAL2[:8]; ALL.insert(ALL.index(next(x for x in ALL if x[0] == "Bolus: no answer"))+1, ("Bolus: checking", waiting("Checking")))
ALL.insert(ALL.index(next(x for x in ALL if x[0] == "Bolus: canceled")), ("Bolus: canceling", waiting("Canceling", c=LOW)))
ALL += [FINAL2[8], ("Log carbs: logging", waiting("Logging", "20 g", MEAL, "carbs"))] + FINAL2[9:]
hg = g31(glance(1, "high"), "3 min ago").replace(f'fill="{INK}" text-anchor="start" dominant-baseline="central" {NUM}>206', f'fill="{HIGH}" text-anchor="start" dominant-baseline="central" {NUM}>206')
GL = [("Glance: in range", g31(glance(1), "3 min ago")), ("Glance: low", g31(glance(1, "low"), "3 min ago")), ("Glance: high", hg), ("Glance: old reading", GLO), ("Glance: no reading", gl_tied(False))]
z = .62; cw, ch = 300, 330
def cell(i, c, b, h=454, clip="disc"): return f'<g transform="scale({z})"><g clip-path="url(#{clip})"><rect width="454" height="{h}" fill="#000"/>{b}</g></g>' + T(141, h*z+22, c, 18, CAPC)
rows = -(-len(ALL)//6)
shoot("final", 6*cw+20, rows*ch+170, "".join(f'<g transform="translate({20+i%6*cw} {20+i//6*ch})">{cell(i, c, b)}</g>' for i, (c, b) in enumerate(ALL)) + "".join(f'<g transform="translate({20+i*cw} {20+rows*ch})">{cell(i, c, b, 170, "gl")}</g>' for i, (c, b) in enumerate(GL)))
def glucose_words(): return swap(glucose_none(), (DASH(74), ""), (T(R, 129, "No reading", 31, WARN), T(R, 80, "No reading", 50, WARN)))
shoot("q42-main-words", 1356, 730, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{b}</g></g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, (b, n) in enumerate(((glucose_none(), "Locked now"), (glucose_words(), "Just the words")))))
def glucose_amber(): return swap(glucose_none(), (DASH(74), DASH(74).replace(OLD, WARN)))
shoot("q43-amber-dashes", 696, 696, f'<g transform="translate(30 30) scale(1.4)"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{glucose_amber()}</g></g>')
