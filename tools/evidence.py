"""Takes a simulator picture of every screen state in the design, beside the design's own.

For each state it builds the app, with the tests' made-up phone at the far end of the
link, and a Start module that opens straight onto that state (the made-up phone never answers and results never close, so the screen holds
still), runs it in the Connect IQ simulator, which must already be open, and captures
the simulator's window. Pictures go to docs/evidence/w1/: the simulator's as <state>.png,
the design's as design/<state>.png.

Usage: python3 tools/evidence.py DEVELOPER_KEY [state ...]
"""
import os, re, subprocess, sys, tempfile, time
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SDK = open(os.path.expanduser("~/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")).read().strip()
# Pictures go to docs/evidence/w1/, or to the folder EVIDENCE_OUT names (#31's in w6).
OUT = os.environ.get("EVIDENCE_OUT") or os.path.join(ROOT, "docs", "evidence", "w1")
GEN = os.path.join(ROOT, "bin", "evidence")

HEAD = ("import Toybox.Lang;\nimport Toybox.WatchUi;\n\nmodule Start {\n    var made as MadeUp or Null = null;\n\n"
        "    function link() as Link {\n        made = new MadeUp();\n        return made as MadeUp;\n    }\n\n"
        "    function views() as [WatchUi.Views, WatchUi.InputDelegates] {\n        $.closeAfterMs = 0;\n        var phone = made as MadeUp;\n        phone.answerMs = 0;\n")
TAIL = "    }\n}\n"


def reading(r): return f'        phone.reading = "{r}";\n'
def glucose(r, extra=""): return reading(r) + extra + "        phone.push();\n        return [new GlucoseView(), new PageDelegate(0, null)];\n"
def actions(r, extra=""): return reading(r) + extra + "        phone.push();\n        var v = new ActionsView();\n        return [v, new PageDelegate(1, v)];\n"
def typed(n): return "        var e = new Entry();\n" + "".join(f'        e.press("{c}");\n' for c in n)
def pad(kind, n): return typed(n) + f"        var v = new PadView(:{kind}, e);\n        return [v, new PadDelegate(v)];\n"
def result(kind, grams=45, extra=""):
    return f'        var a = new Ask(:{kind});\n        a.hundredths = 450;\n        a.grams = {grams};\n' + extra + "        var v = new ResultView(a);\n        return [v, new ResultDelegate(v)];\n"


def quoted(pre):
    return (f"        var q = new Ask(:quoted);\n        q.pre = {pre};\n        q.target = 80;\n        q.belowTarget = 120;\n"
            "        q.preBolusId = \"p\";\n        q.takenOff = 308;\n")
def units(e, h, q="new Ask(:quoted)"): return f"        var v = new UnitsView({e}, new Dose({h}), {q});\n        return [v, new UnitsDelegate(v)];\n"


STATES = {
    "glucose-in-range": glucose("inRange"),
    "glucose-24-hours": glucose("inRange", "        app().chart.hours = 24;\n"),
    "glucose-low": glucose("low"),
    "glucose-high": glucose("high"),
    "glucose-old-reading": glucose("old"),
    "glucose-no-reading": glucose("none"),
    "actions": actions("inRange"),
    "actions-low": actions("low"),
    "actions-high": actions("high"),
    "actions-old-reading": actions("old"),
    "actions-no-reading": actions("none"),
    "actions-bolus-running": actions("inRange", '        phone.startBolus(500, 50, "sent");\n'),
    "actions-no-answer-yet": actions("inRange", '        phone.startBolus(450, 45, "noAnswer");\n'),
    "actions-pump-not-connected": actions("inRange", "        phone.pumpConnected = false;\n"),
    "actions-pump-not-connected-no-answer": actions("inRange", '        phone.pumpConnected = false;\n        phone.startBolus(450, 45, "noAnswer");\n'),
    "actions-pump-not-connected-bolus-running": actions("inRange", '        phone.pumpConnected = false;\n        phone.startBolus(450, 45, "sent");\n'),
    "bolus-carbs": pad("bolus", "45"),
    "bolus-quote-waiting": result("quoting"),
    "bolus-units": typed("45") + units("e", 450),
    "bolus-units-no-carbs": typed("") + units("e", 0),
    "bolus-sending": result("sending"),
    "bolus-sent": result("sent"),
    "bolus-not-sent": result("notSent"),
    "bolus-no-answer": result("noAnswer"),
    "bolus-checking": result("checking"),
    "bolus-canceling": result("canceling"),
    "bolus-canceled": result("canceled", 45, "        a.delivered = 1200;\n"),
    "bolus-cancel-no-answer": result("cancelNoAnswer"),
    "log-carbs": pad("log", "20"),
    "log-carbs-logging": result("logging", 20),
    "log-carbs-logged": result("logged", 20),
    "log-carbs-not-logged": result("notLogged", 20),
    # Pre-bolus (#31): its quote is 3.08 U to a target of 80; a Finish takes 3.08 U off.
    "actions-pre-bolus-waiting": actions("inRange", "        phone.startPreBolus(308, 12 * 60);\n"),
    "actions-pre-bolus-waiting-pump-not-connected": actions("inRange", "        phone.pumpConnected = false;\n        phone.startPreBolus(308, 12 * 60);\n"),
    "pre-bolus-quote-waiting": result("quoting", 0, "        a.pre = :preBolus;\n"),
    "pre-bolus-units": quoted(":preBolus") + "        var e = null;\n" + units("e", 308, "q"),
    "pre-bolus-ended": result("ended", 0, "        a.hundredths = 308;\n"),
    "finish-carbs": pad("finish", "45"),
    "finish-units": quoted(":finish") + typed("45") + units("e", 292, "q"),
}

# The simulator's device window (by its title: the simulator has other, untitled ones), on screen or not (another Space, or covered), so a
# capture does not depend on what is in front.
WINDOW = ('import CoreGraphics; let l = CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID) as! [[String:Any]]; '
          'for w in l { if let o = w["kCGWindowOwnerName"] as? String, o.lowercased().contains("simulator"), (w["kCGWindowName"] as? String ?? "").hasPrefix("CIQ Simulator"), '
          '(w["kCGWindowLayer"] as? Int) == 0, let b = w["kCGWindowBounds"] as? [String:Any], '
          '(b["Height"] as? Double ?? 0) > 400 { print(w["kCGWindowNumber"]!); break } }')


def capture(path):
    wid = subprocess.run(["swift", "-e", WINDOW], capture_output=True, text=True, check=True).stdout.strip()
    with tempfile.TemporaryDirectory() as d:
        raw = os.path.join(d, "w.png")
        subprocess.run(["screencapture", "-x", "-o", "-l", wid, raw], check=True)
        img = Image.open(raw).convert("RGB")
    # The simulator draws the 454 px screen at (98, 223) of its device picture, under a
    # 28 pt title bar; the capture is at the display's scale.
    k = img.width / 650
    x, y = round(98 * k), round((28 + 223) * k)
    screen = img.crop((x, y, x + round(454 * k), y + round(454 * k))).resize((454, 454), Image.LANCZOS)
    disc = Image.new("L", (454, 454), 0)
    ImageDraw.Draw(disc).ellipse((0, 0, 453, 453), fill=255)
    out = Image.new("RGB", (454, 454), (0, 0, 0))
    out.paste(screen, (0, 0), disc)
    out.save(path)


def main():
    key, names = sys.argv[1], sys.argv[2:] or list(STATES)
    os.makedirs(GEN, exist_ok=True)
    os.makedirs(os.path.join(OUT, "design") if "EVIDENCE_OUT" not in os.environ else OUT, exist_ok=True)
    jungle = os.path.join(ROOT, "bin", "evidence.jungle")
    open(jungle, "w").write(f"project.manifest = {ROOT}/manifest.xml\nbase.sourcePath = {ROOT}/source;{ROOT}/shared;{ROOT}/test;{GEN}\nbase.resourcePath = {ROOT}/resources\n")
    prg = os.path.join(ROOT, "bin", "evidence.prg")
    for name in names:
        open(os.path.join(GEN, "Start.mc"), "w").write(HEAD + STATES[name] + TAIL)
        b = subprocess.run([f"{SDK}/bin/monkeyc", "-f", jungle, "-d", "venu445mm", "-t", "-o", prg, "-y", key], capture_output=True, text=True)
        if "BUILD SUCCESSFUL" not in b.stdout:
            sys.exit(f"{name}: build failed\n{b.stdout}{b.stderr}")
        run = subprocess.Popen([f"{SDK}/bin/monkeydo", prg, "venu445mm"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        time.sleep(5)
        capture(os.path.join(OUT, f"{name}.png"))
        run.terminate()
        print(name)
    if "EVIDENCE_OUT" not in os.environ:
        subprocess.run([sys.executable, os.path.join(HERE, "design_refs.py"), os.path.join(OUT, "design")], check=True, capture_output=True)


if __name__ == "__main__":
    main()
