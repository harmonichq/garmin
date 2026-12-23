"""The watch app designed again from what it has to do: forecast, suggested bolus, Carbs needed, a dose that can be typed.
One screen, tappable (Connor, 2026-12-23: "One screen"). Every reading is made up.
Usage: python3 redesign.py   (writes bin/redesign/index.html, which git ignores)"""
import base64, json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.argv = [sys.argv[0], "-"]
ns = {"__file__": HERE + "/prebolus.py", "__name__": "parts"}
exec(open(HERE + "/prebolus.py").read(), ns)
globals().update({k: v for k, v in ns.items() if not k.startswith("__")})
LIT[MEAL] = ("#A9D8D8", "#5E9C9C"); LIT["#3A1C1A"] = ("#6A2F2A", "#32140F")
GLOW = {"live": header("live"), "low": header("low"), "high": header("live").replace("#4F86D6", "#B98A1E"), "old": header("old")}

def keys(done, point, teal=False):
    b = pad31(middle(b_two()), "Bolus", "45 g", META).replace(T(R, 73, "45 g", 54, INK, 400, "middle", NUM), "").replace(T(R, 28, "Bolus", 31, META), "").replace(">Next<", f">{done}<")
    b = re.sub(r"^<defs><radialGradient.*?</defs><rect [^>]*/>", "", b, count=1)
    if teal: b = b.replace("url(#kb)", "url(#kt)").replace("</defs>", '<linearGradient id="kt" x2="0" y2="1"><stop stop-color="#A9D8D8"/><stop offset="1" stop-color="#5E9C9C"/></linearGradient></defs>', 1)
    return re.sub(r'<text x="([\d.]+)" y="([\d.]+)"[^>]*>\+</text>', lambda m: f'<circle cx="{m[1]}" cy="{float(m[2])}" r="5" fill="{INK}"/>', b) if point else b
def side(x, y, t): return btn(x-42, y-42, 84, 84, 42, SURF) + f'<path d="M{x-14} {y}H{x+14}' + (f'M{x} {y-14}V{y+14}' if t == "+" else "") + f'" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>'
def three(name, *a):
    "A button in each fill it takes."
    return {name + k: btn(*a, c, line) for k, c, line in (("Blue", BLUE, None), ("Red", LOW, None), ("Teal", MEAL, None), ("Surf", SURF, RULE), ("Tint", "#1B2C46", BLUE), ("Warn", "#3A1C1A", LOW), ("Dark", "#14120F", RULE))}

ART = {"glow": GLOW, "carbs": keys("Next", False), "log": keys("Log", False, True), "logNeed": keys("Log carbs", False, True), "dose": keys("Done", True),
       "steps": side(72, 204, "-") + side(382, 204, "+") + btn(124, 156, 206, 96, 26, "#14120F", RULE), "deliver": btn(77, 312, 300, 80, 40, BLUE),
       "deliverOff": btn(77, 312, 300, 80, 40, "#14120F", RULE), "mark": {k: btn(R-46, 0, 92, 92, 46, c) for k, c in (("cross", LOW), ("ask", "#D7A75C"), ("tick", BLUE), ("teal", MEAL))}, "again": {k: btn(77, 312, 300, 80, 40, c) for k, c in (("blue", BLUE), ("teal", MEAL), ("red", LOW))},
       "icon": "data:image/png;base64," + base64.b64encode(open(HERE + "/../resources/drawables/icon.png", "rb").read()).decode(),
       "icons": {"drop": icon(0, 0, 24, "drop", "currentColor", 2.4), "carbs": icon(0, 0, 24, "carbs", "currentColor", 1.9), "cross": icon(0, 0, 24, "cross", "currentColor", 2.4), "clock": clock(0, 0, 24, "currentColor"), "again": '<path d="M8.200 -3.500A9 9 0 1 0 8.800 2.200M9 -9.500V-3H2.500" fill="none" stroke="currentColor" stroke-width="2.400" stroke-linecap="round" stroke-linejoin="round"/>'}}
for name, box in {"xl": (64, 336, 159, 56, 28), "xr": (231, 336, 159, 56, 28), "pill": (62, 88, 330, 46, 23)}.items(): ART.update(three(name, *box))
DEFS = re.search(r'<defs><linearGradient id="hair".*?</defs>', open(HERE + "/draw4.py").read()).group(0)
html = open(HERE + "/redesign.html").read().replace("/*FACE*/", FACE).replace("<!--DEFS-->", DEFS).replace("/*ART*/", "const ART=" + json.dumps(ART))
os.makedirs(HERE + "/../bin/redesign", exist_ok=True)
open(HERE + "/../bin/redesign/index.html", "w").write(html)
