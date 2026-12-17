"""Round 2: three watch-app ideas in Garmin's Venu 4 style, 454x454. Every reading is made up.
Usage: python3 draw2.py   (writes round-2/*.html and *.png with headless Chrome)"""
import base64, math, os, subprocess
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE + "/round-2"
CIQ = os.path.expanduser("~/Library/Application Support/Garmin/ConnectIQ")
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
b64 = lambda p: base64.b64encode(open(p, "rb").read()).decode()
N, R = 454, 227
INRANGE, AMBER, REDC, BLUE, GREY = "#BBA9FF", "#FFC84A", "#FF6B6B", "#4DB5FF", "#A9AFB8"
def zone(v): return REDC if v < 70 else AMBER if v > 180 else INRANGE

def live(): 
    v = [118 + 84*math.exp(-((i-13)/7)**2) - 16*math.exp(-((i-28)/4)**2) + (0.9*max(0, i-28))**1.55 for i in range(37)]; v[-1] = 142; return v
def low(): v = [156 - 2.5*i + 5*math.sin(i/3) for i in range(37)]; v[-1] = 64; return v
def day(): v = [122 + 62*math.exp(-((i-40)/11)**2) + 92*math.exp(-((i-118)/13)**2) - 62*math.exp(-((i-160)/10)**2) + 58*math.exp(-((i-228)/12)**2) + 4*math.sin(i/7) for i in range(0, 289, 4)]; v[-1] = 142; return v
DATA = {"live": live(), "old": low(), "low": low(), "day": day()}

def T(x, y, t, px, fill="#fff", w=500, a="middle", f="Roboto", extra=""):
    return f'<text x="{x}" y="{y}" font-family="{f}" font-size="{px}" font-weight="{w}" fill="{fill}" text-anchor="{a}" dominant-baseline="central" {extra}>{t}</text>'
def arrow(x, y, s, deg, c):
    return f'<g transform="translate({x} {y}) rotate({-deg}) scale({s/40})"><path d="M-17 0H15M3 -13L17 0L3 13" fill="none" stroke="{c}" stroke-width="8.5" stroke-linecap="round" stroke-linejoin="round"/></g>'
def smooth(p):
    d = f"M{p[0][0]:.1f} {p[0][1]:.1f}"
    for i in range(len(p)-1):
        a, b, c, e = p[max(i-1,0)], p[i], p[i+1], p[min(i+2,len(p)-1)]
        d += f"C{b[0]+(c[0]-a[0])/6:.1f} {b[1]+(c[1]-a[1])/6:.1f} {c[0]-(e[0]-b[0])/6:.1f} {c[1]-(e[1]-b[1])/6:.1f} {c[0]:.1f} {c[1]:.1f}"
    return d
uid = 0
def graph(st, x0, x1, y0, y1, width=6, band=True, labels=None, lo=40, hi=260, foot=None, dot=True):
    "Smooth line coloured by where it is, filled beneath, as Garmin's own graphs are."
    global uid; uid += 1; k = f"g{uid}"; v = DATA[st]; old = st == "old"
    Y = lambda g: y1 - (g-lo)/(hi-lo)*(y1-y0); e = x1 - (x1-x0)*.16 if old else x1
    p = [(x0+(e-x0)*i/(len(v)-1), Y(g)) for i, g in enumerate(v)]; d = smooth(p); foot = foot or y1 + 8
    o = lambda g: (Y(g)-Y(hi))/(Y(lo)-Y(hi)); s = lambda g, c: f'<stop offset="{o(g):.3f}" stop-color="{c}"/>'
    out = f'<defs><linearGradient id="{k}" gradientUnits="userSpaceOnUse" x1="0" x2="0" y1="{Y(hi)}" y2="{Y(lo)}">{s(188,AMBER)}{s(176,INRANGE)}{s(76,INRANGE)}{s(66,REDC)}</linearGradient><linearGradient id="{k}a" gradientUnits="userSpaceOnUse" x1="0" x2="0" y1="{Y(hi)}" y2="{Y(lo)}">{s(188,AMBER)}{s(176,INRANGE)}</linearGradient><linearGradient id="{k}f" gradientUnits="userSpaceOnUse" x1="0" x2="0" y1="{Y(220)}" y2="{foot}"><stop offset="0" stop-color="#fff" stop-opacity=".5"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient><mask id="{k}m"><rect width="454" height="454" fill="url(#{k}f)"/></mask></defs>'
    if band: out += f'<rect x="0" y="{Y(180)}" width="454" height="{Y(70)-Y(180)}" fill="#fff" opacity=".07"/>' + "".join(f'<path d="M0 {Y(g)}H454" stroke="{c}" stroke-opacity=".55" stroke-width="2" stroke-dasharray="1 9" stroke-linecap="round"/>' for g, c in ((180, AMBER), (70, REDC)))
    out += f'<path d="{d}L{e} {foot}L{x0} {foot}Z" fill="url(#{k}a)" mask="url(#{k}m)"/><path d="{d}" fill="none" stroke="url(#{k})" stroke-width="{width if len(v) < 60 else width*.75}" stroke-linecap="round" stroke-linejoin="round"/>'
    if labels: out += T(labels, Y(180)-17, "180", 24, GREY) + T(labels, Y(70)+17, "70", 24, GREY)
    if dot:
        c = "#8b9099" if old else zone(v[-1]); out += f'<circle cx="{e}" cy="{p[-1][1]}" r="17" fill="{c}" opacity=".28"/><circle cx="{e}" cy="{p[-1][1]}" r="9.5" fill="#fff" stroke="{c}" stroke-width="5"/>'
    return out
def hours(x, y, st):
    "1 3 6 12 24: the graph's hours, the one shown in a key. A tap on the graph steps it."
    sel = 24 if st == "day" else 3; out = ""; X = x - 103
    for h, w in ((1, 36), (3, 36), (6, 36), (12, 48), (24, 50)):
        on = h == sel
        if on: out += f'<rect x="{X-5}" y="{y-18}" width="{w+10}" height="36" rx="18" fill="#fff"/>'
        out += T(X+w/2, y+1, f"{h}h" if on else h, 24, "#0b0d10" if on else "#8b9099", 700 if on else 500); X += w
    return out
def pages(i): return "".join(f'<circle cx="17" cy="{R-12+24*k}" r="{6.5 if k == i else 5}" fill="{"#fff" if k == i else "#6b7078"}"/>' for k in (0, 1))

DROP = "M0 -24C7 -13 16 -4 16 8A16 16 0 0 1 -16 8C-16 -4 -7 -13 0 -24Z"
def drop(x, y, s, fill="url(#ice)"): return f'<g transform="translate({x} {y}) scale({s})"><path d="{DROP}" fill="{fill}"/><path d="M-8 9A8.5 8.5 0 0 0 -2 16.5" fill="none" stroke="#fff" stroke-opacity=".85" stroke-width="3.2" stroke-linecap="round"/></g>'
def apple(x, y, s, body="url(#apple)"): return f'<g transform="translate({x} {y}) scale({s})"><path d="M0 -9C-5 -14 -20 -13 -20 3C-20 15 -11 23 -5 22C-2 21.500 2 21.500 5 22C11 23 20 15 20 3C20 -13 5 -14 0 -9Z" fill="{body}"/><path d="M0 -10C0 -15 2 -18 4 -21" stroke="#B98452" stroke-width="3.600" fill="none" stroke-linecap="round"/><path d="M4 -15C7 -23 15 -24 19 -22C18 -15 11 -12 4 -15Z" fill="#6BEE88"/><path d="M-13 -1C-12 -4 -10 -6 -8 -6.500" stroke="#fff" stroke-opacity=".8" stroke-width="3.200" fill="none" stroke-linecap="round"/></g>'
def cross(x, y, s): return f'<path transform="translate({x} {y}) scale({s})" d="M-13 -13L13 13M13 -13L-13 13" stroke="url(#red)" stroke-width="8.500" stroke-linecap="round"/>'
def unlink(x, y, s, c=AMBER): return f'<g transform="translate({x} {y}) scale({s})" fill="none" stroke="{c}" stroke-width="5" stroke-linecap="round"><path d="M-5 -8H-11A8 8 0 0 0 -11 8H-5M5 -8H11A8 8 0 0 1 11 8H5M-7 17L7 -17"/></g>'
DEFS = f'''<defs><linearGradient id="ice" x2="0" y2="1"><stop stop-color="#C5E9FF"/><stop offset="1" stop-color="#2E9BFF"/></linearGradient>
<linearGradient id="apple" x2="0" y2="1"><stop stop-color="#FF9C8F"/><stop offset="1" stop-color="#F0473F"/></linearGradient>
<linearGradient id="red" gradientUnits="userSpaceOnUse" x1="0" x2="0" y1="-16" y2="16"><stop stop-color="#FFB0B0"/><stop offset="1" stop-color="#FF4A4A"/></linearGradient>
<linearGradient id="base" x2="0" y2="1"><stop stop-color="#2D3944"/><stop offset=".83" stop-color="#121416"/></linearGradient>
<linearGradient id="hair" x2="0" y2="1"><stop stop-color="#fff" stop-opacity=".75"/><stop offset=".54" stop-color="#555" stop-opacity=".5"/></linearGradient>
<filter id="lift" x="-20%" y="-20%" width="140%" height="150%"><feDropShadow dy="4" stdDeviation="6" flood-opacity=".8"/></filter></defs>'''
def key(x, y, w, h, tint, r=None, a=(.42, .14), solid=None):
    "Garmin's own button: dark gradient, colour laid over it, a lit hairline along the top."
    global uid; uid += 1; k = f"k{uid}"; r = r or h/2; rc = f'x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}"'
    if solid: return f'<defs><linearGradient id="{k}" x2="0" y2="1"><stop stop-color="{solid[0]}"/><stop offset="1" stop-color="{solid[1]}"/></linearGradient></defs><rect {rc} fill="url(#{k})" stroke="url(#hair)" stroke-width="1.500" filter="url(#lift)"/>'
    return f'<defs><linearGradient id="{k}" x2="0" y2="1"><stop stop-color="{tint}" stop-opacity="{a[0]}"/><stop offset=".93" stop-color="{tint}" stop-opacity="{a[1]}"/></linearGradient></defs><rect {rc} fill="url(#base)" filter="url(#lift)"/><rect {rc} fill="url(#{k})" stroke="url(#hair)" stroke-width="1.500"/>'
def glow(c, o=.55): 
    global uid; uid += 1
    return f'<defs><radialGradient id="w{uid}" gradientUnits="userSpaceOnUse" cx="227" cy="-60" r="250"><stop offset=".2" stop-color="{c}" stop-opacity="{o}"/><stop offset="1" stop-color="{c}" stop-opacity="0"/></radialGradient></defs><rect width="454" height="454" fill="url(#w{uid})"/>'
VAL = {"live": (142, 45, "3 min ago"), "day": (142, 45, "3 min ago"), "old": (64, -45, "18 min ago"), "low": (64, -45, "3 min ago")}
def reading(cx, y, px, st, f="Roboto", w=700):
    v, deg, _ = VAL[st]; c = "#8b9099" if st == "old" else "#fff" if 70 <= v <= 180 else zone(v); wide = px*.56*len(str(v)); a = px*.5; g = px*.2; x = cx-(wide+g+a)/2
    return T(x, y, v, px, c, w, "start", f, f'textLength="{wide}"') + arrow(x+wide+g+a/2, y-px*.03, a, deg, "#8b9099" if st == "old" else zone(v))
def age(x, y, st, px=27, a="middle"): return T(x, y, VAL[st][2], px, AMBER if st == "old" else GREY, 500, a)
LAST = {"ok": "Last bolus 3.2 U, 40 min ago", "run": "Bolus 5.0 U sent", "off": "Last bolus 3.2 U, 40 min ago"}
def facts(y, st, gap=33):
    if st == "off": return unlink(102, y, .62) + T(246, y+1, "Pump not connected", 27, AMBER) + T(R, y+gap, LAST[st], 24, GREY)
    return drop(130, y-1, .62) + T(242, y+1, '<tspan font-weight="700">2.4 U</tspan> on board', 28) + T(R, y+gap, LAST[st], 24, GREY)

# 1. Garmin's stock look: tinted header, number, filled graph; two wide keys
def one(st): return (glow(zone(VAL[st][0])) if st == "low" else "") + reading(R, 72, 96, st) + age(R, 130, st) + graph(st, 34, 410, 158, 330, labels=58, foot=350) + drop(130, 365, .62) + T(242, 367, '<tspan font-weight="700">2.4 U</tspan> on board', 28) + hours(R, 412, st) + pages(0)
def one2(st):
    b = key(42, 206, 370, 100, BLUE, a=(.75, .34)); lab = drop(150, 255, 1.15) + T(184, 257, "Bolus", 38, a="start", w=700)
    if st == "run": b = key(42, 206, 370, 100, "#FA2121", a=(.62, .28)); lab = cross(110, 256, 1.1) + T(144, 257, "Cancel bolus", 38, a="start", w=700)
    if st == "off": b = f'<g opacity=".45">{key(42, 206, 370, 100, "#777")}</g>'; lab = unlink(150, 256, 1, "#8b9099") + T(184, 257, "Bolus", 38, "#8b9099", 700, "start")
    return reading(R, 56, 76, "live") + age(R, 102, "live", 25) + facts(139, st) + b + lab + key(78, 322, 298, 92, "#FF8E7E", a=(.30, .10)) + apple(132, 368, 1.02) + T(164, 369, "Log carbs", 36, a="start", w=700) + pages(1)

# 2. The graph is the whole screen, and the number is pinned to its last point
def two(st):
    v, deg, _ = VAL[st]; x0, x1, y0, y1 = 0, 338, 60, 372; Y = y1-(v-40)/220*(y1-y0); X = x1-x1*.16 if st == "old" else x1; c = "#8b9099" if st == "old" else zone(v)
    bw, bh = 200, 124; bx, by = (X-48 if st == "old" else X-102 if st == "low" else X-170), Y-158
    bub = f'<path d="M{X-16} {by+bh-2}L{X} {by+bh+17}L{X+16} {by+bh-2}Z" fill="#20262d"/>' + key(bx, by, bw, bh, c, 40, (.34, .10)) + reading(bx+bw/2, by+46, 76, st) + age(bx+bw/2, by+95, st, 26)
    return graph(st, x0, x1, y0, y1, 9, foot=440) + T(412, 372-140/220*312-17, "180", 24, GREY) + T(388, 372-30/220*312+17, "70", 24, GREY) + bub + hours(R, 40, st) + key(119, 384, 216, 48, BLUE, a=(.30, .12)) + drop(146, 407, .56) + T(164, 409, '<tspan font-weight="700">2.4 U</tspan> on board', 24, a="start") + pages(0)
def two2(st):
    a, off = (122, 284), st == "off"
    if st == "run": b = key(34, 196, 176, 176, "#FA2121", 88, (.62, .28)) + cross(122, 250, 1.2) + T(122, 300, "Cancel", 30, w=700) + T(122, 332, "bolus", 30, w=700)
    elif off: b = f'<g opacity=".45">{key(34, 196, 176, 176, "#777", 88)}</g>' + unlink(122, 262, 1.3, "#8b9099") + T(122, 316, "Bolus", 32, "#8b9099", 700)
    else: b = key(34, 196, 176, 176, BLUE, 88, (.75, .34)) + drop(122, 262, 1.6) + T(122, 318, "Bolus", 32, w=700)
    return reading(R, 60, 84, "live") + age(R, 109, "live", 25) + facts(144, st, 31) + b + key(244, 196, 176, 176, "#FF8E7E", 88, (.34, .12)) + apple(332, 258, 1.45) + T(332, 318, "Log carbs", 32, w=700) + pages(1)

# 3. A glucose drop you read like a face
def buddy(cx, cy, s, st, num=True):
    v = VAL[st][0]; c = {INRANGE: ("#DDD3FF", "#8F78EE"), REDC: ("#FFB0A8", "#E5403C"), AMBER: ("#FFE59A", "#F0A51E")}[zone(v)] if st != "old" else ("#8d949e", "#4d535c")
    global uid; uid += 1
    eye = '<path d="M-30 -14q8 8 16 0M14 -14q8 8 16 0" fill="none" stroke="#0d1a12" stroke-width="5" stroke-linecap="round"/>' if st == "old" else '<circle cx="-22" cy="-14" r="7" fill="#0d1a12"/><circle cx="22" cy="-14" r="7" fill="#0d1a12"/><circle cx="-20" cy="-17" r="2.400" fill="#fff"/><circle cx="24" cy="-17" r="2.400" fill="#fff"/>'
    mouth = '<circle cx="0" cy="0" r="4" fill="#0d1a12"/>' if st == "old" else '<path d="M-9 -5q9 9 18 0" fill="none" stroke="#0d1a12" stroke-width="5" stroke-linecap="round"/><ellipse cx="-38" cy="-2" rx="8" ry="5" fill="#fff" opacity=".35"/><ellipse cx="38" cy="-2" rx="8" ry="5" fill="#fff" opacity=".35"/>'
    if st == "low": mouth = '<path d="M-9 1q9 -9 18 0" fill="none" stroke="#0d1a12" stroke-width="5" stroke-linecap="round"/><path d="M-32 -27l14 -5M32 -27l-14 -5" stroke="#0d1a12" stroke-width="4.5" stroke-linecap="round"/><path d="M58 -40C63 -32 67 -28 67 -22A8 8 0 0 1 51 -22C51 -28 54 -32 58 -40Z" fill="#CDEBFF"/>'
    return f'<g transform="translate({cx} {cy}) scale({s})"><defs><linearGradient id="b{uid}" x2="0" y2="1"><stop stop-color="{c[0]}"/><stop offset="1" stop-color="{c[1]}"/></linearGradient></defs><path d="M0 -118C10 -118 18 -104 32 -86C58 -54 88 -26 88 18A88 88 0 0 1 -88 18C-88 -26 -58 -54 -32 -86C-18 -104 -10 -118 0 -118Z" fill="url(#b{uid})" filter="url(#lift)"/><path d="M-66 8C-64 -18 -50 -38 -36 -54" fill="none" stroke="#fff" stroke-opacity=".55" stroke-width="9" stroke-linecap="round"/>{eye}{mouth}' + (T(0, 46, v, 70, "#0b140e", 800, f="Nunito") if num else "") + '</g>'
def three(st):
    c = "#8b9099" if st == "old" else zone(VAL[st][0]); t = VAL[st][2].split(" ")
    return buddy(R, 136, 1, st) + drop(80, 112, .85) + T(80, 154, "2.4 U", 32, w=800, f="Nunito") + T(80, 184, "on board", 23, GREY, 600, f="Nunito") + arrow(374, 112, 46, VAL[st][1], c) + T(374, 154, t[0]+" min", 32, AMBER if st == "old" else "#fff", 800, f="Nunito") + T(374, 184, "ago", 23, GREY, 600, f="Nunito") + graph(st, 60, 382, 246, 384, 6, foot=392) + hours(R, 414, st) + pages(0)
def three2(st):
    if st == "run": b = key(52, 206, 166, 166, "", 46, solid=("#FF8A8A", "#D92F2F")) + f'<path transform="translate(135 248) scale(1.200)" d="M-13 -13L13 13M13 -13L-13 13" stroke="#fff" stroke-width="8.500" stroke-linecap="round"/>' + T(135, 302, "Cancel", 30, w=800, f="Nunito") + T(135, 333, "bolus", 30, w=800, f="Nunito")
    elif st == "off": b = key(52, 206, 166, 166, "", 46, solid=("#3a3f46", "#23262b")) + unlink(135, 258, 1.2, "#8b9099") + T(135, 322, "Bolus", 32, "#8b9099", 800, f="Nunito")
    else: b = key(52, 206, 166, 166, "", 46, solid=("#63BEFF", "#1E78DC")) + drop(135, 262, 1.5, "#fff").replace("#fff\" stroke-opacity", "#1E78DC\" stroke-opacity") + T(135, 322, "Bolus", 32, w=800, f="Nunito")
    return buddy(146, 74, .46, "live", False) + T(190, 66, "142", 72, "#fff", 800, "start", "Nunito") + arrow(350, 64, 40, 45, INRANGE) + T(192, 110, "3 min ago", 24, GREY, 600, "start", f="Nunito") + facts(147, st, 31).replace('"Roboto"', '"Nunito"') + b + key(236, 206, 166, 166, "", 46, solid=("#FFF3E4", "#F0CFA8")) + apple(319, 258, 1.5) + T(319, 322, "Log carbs", 31, "#3A2414", 800, f="Nunito") + pages(1)

MARK = f'<path d="M-19 6C-12 6 -12 -12 -4 -12C4 -12 3 11 10 11C15 11 15 2 20 0" fill="none" stroke="{INRANGE}" stroke-width="6" stroke-linecap="round"/>'
def glance(k, st="live"):
    "Chart first, inside Garmin's 318x150 content box. under: number below it. left: number beside it."
    bg = b64(f"{CIQ}/Devices/venu445mm/dglance_default.png"); o = f'<image href="data:image/png;base64,{bg}" width="454" height="170"/>'
    v, deg, t = VAL[st]; c = "#8b9099" if st == "old" else zone(v); n = c if st != "live" else "#fff"; tc = AMBER if st == "old" else GREY
    o += f'<g transform="translate(59 85)">{MARK.replace(INRANGE, c)}</g>' if k != 3 else buddy(62, 94, .36, st, False)
    if k == 1: return o + f'<svg x="113" y="10" width="322" height="104" viewBox="0 0 322 104">{graph(st, 4, 302, 4, 98, 6.5, lo=50, hi=212, foot=104)}</svg>' + T(115, 138, v, 48, n, 700, "start") + arrow(115+27*len(str(v))+26, 137, 28, deg, c) + T(431, 139, t, 27, tc, 500, "end")
    w = 32*len(str(v))
    return o + f'<svg x="222" y="10" width="214" height="150" viewBox="0 0 214 150">{graph(st, 4, 194, 6, 140, 6.5, lo=50, hi=212, foot=150)}</svg>' + T(162, 48, v, 56, n, 700) + arrow(162, 92, 30, deg, c) + T(162, 133, t.replace(" ago", ""), 27, tc)

NU = os.path.expanduser("~/Code/ConnorGriffin/garmin-glucose-face/render/fonts/NunitoSans.ttf")
FACE = "".join(f"@font-face{{font-family:Roboto;font-weight:{w};src:url(data:font/ttf;base64,{b64(f'{CIQ}/Fonts/{n}.ttf')})}}" for w, n in ((500, "Roboto-Regular"), (700, "Roboto-Medium"))) + (f"@font-face{{font-family:Nunito;font-weight:200 1000;src:url(data:font/ttf;base64,{b64(NU)})}}" if os.path.exists(NU) else "")
G, CAP = 30, 56; W, H = 3*N+4*G, 3*(N+CAP)+G
HEADS = ["Screen 1", "Graph at 24 hours", "Old reading", "Screen 2", "Bolus running", "Pump not connected"]
def sheet(k, a, b):
    s = f'<clipPath id="disc"><circle cx="227" cy="227" r="227"/></clipPath>'
    for i, body in enumerate([a("live"), a("day"), a("old"), b("ok"), b("run"), b("off")]):
        x, y = G+i%3*(N+G), G+i//3*(N+CAP); s += f'<g transform="translate({x} {y})"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{body}</g>{T(R, N+26, HEADS[i], 28, "#2a2c31")}</g>'
    y = G+2*(N+CAP)+120; s += f'<g transform="translate({G} {y})"><clipPath id="gl"><rect width="454" height="170" rx="20"/></clipPath><g clip-path="url(#gl)">{glance(k)}</g></g>' + T(G+R, y+200, "Glance list", 28, "#2a2c31") + f'<g transform="translate({2*G+N} {G+2*(N+CAP)})"><g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{a("low")}</g>{T(R, N+26, "Low", 28, "#2a2c31")}</g>'
    html = f'<!doctype html><meta charset="utf-8"><style>{FACE}body{{margin:0;background:#ecedf0}}</style><svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}">{DEFS}{s}</svg>'
    open(f"{OUT}/idea-{k}.html", "w").write(html)
    subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", f"--window-size={W},{H}", "--virtual-time-budget=3000", f"--screenshot={OUT}/idea-{k}.png", f"file://{OUT}/idea-{k}.html"], check=True, capture_output=True, timeout=60)
for k, a, b in ((1, one, one2), (2, two, two2), (3, three, three2)): sheet(k, a, b)

def glances():
    z = 1.45; cw, ch = 454*z, 170*z; W2, H2 = int(2*cw+90), int(3*(ch+64)+90)
    s = '<clipPath id="gl"><rect width="454" height="170" rx="20"/></clipPath>' + T(30+cw/2, 42, "A. Number under the chart", 32, "#2a2c31", 700) + T(60+cw*1.5, 42, "B. Number to the left", 32, "#2a2c31", 700)
    for i, (st, cap) in enumerate((("live", "In range"), ("low", "Low"), ("old", "Old reading"))):
        for k in (1, 2):
            x, y = 30+(k-1)*(cw+30), 76+i*(ch+64); s += f'<g transform="translate({x} {y}) scale({z})"><g clip-path="url(#gl)">{glance(k, st)}</g></g>' + T(x+cw/2, y+ch+28, cap, 26, "#2a2c31")
    p = f"{OUT}/glance"; open(p+".html", "w").write(f'<!doctype html><meta charset="utf-8"><style>{FACE}body{{margin:0;background:#ecedf0}}</style><svg xmlns="http://www.w3.org/2000/svg" width="{W2}" height="{H2}">{DEFS}{s}</svg>')
    subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", f"--window-size={W2},{H2}", f"--screenshot={p}.png", f"file://{p}.html"], check=True, capture_output=True, timeout=60)
glances()
