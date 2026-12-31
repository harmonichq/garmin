"""Takes a simulator picture of every screen state of the one-screen watch app
(docs/design/watch-app-one-screen.md), in one run.

It builds the app with the tests' made-up phone at the far end of the link and a Start
module that shows each state in turn, held still: the made-up phone never answers and
results never close. The app names each state on its console as it shows; this captures the
simulator's window then. The Connect IQ simulator must already be open.

Pictures go to docs/evidence/w10/, or to the folder EVIDENCE_OUT names: <state>.png, and
all.png with every one of them.

Usage: python3 tools/evidence.py DEVELOPER_KEY [state ...]
"""
import os, subprocess, sys, tempfile, time
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SDK = open(os.path.expanduser("~/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")).read().strip()
OUT = os.environ.get("EVIDENCE_OUT") or os.path.join(ROOT, "docs", "evidence", "w10")
GEN = os.path.join(ROOT, "bin", "evidence")
HOLD_MS = 1700   # how long each state shows

HEAD = """import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

module Start {
    var show as Show or Null = null;

    function link() as Link { return new MadeUp(); }

    function views() as [WatchUi.Views, WatchUi.InputDelegates] {
        $.closeAfterMs = 0;
        show = new Show();
        return (show as Show).at(0);
    }

    // A quote with its parts, in hundredths.
    function quote(units as Number, carbs as Number, correction as Number or Null, off as Number, m as MadeUp) as Answer {
        var q = new Answer("q", "");
        q.hundredths = units;
        q.forCarbs = carbs;
        var last = new Status(phone().snapshot());
        if (correction != null) {
            q.correction = correction;
            q.offUnits = off;
            q.reading = last.value();
            q.readingAt = phone().snapshot().now - (last.age() as Number);
        }
        q.target = 80;
        return q;
    }

    function typed(keys as String) as Entry {
        var e = new Entry();
        var c = keys.toCharArray();
        for (var i = 0; i < c.size(); i++) { e.press(c[i].toString()); }
        return e;
    }

    // A meal he said: each food's name, the line under it, and its carbs.
    function meal(foods as Array, out as Array<String>, total as Number or Null, words as String) as Meal {
        var m = new Meal("m");
        for (var i = 0; i < foods.size(); i++) {
            var f = foods[i] as Array;
            m.foods.add(new Food(f[0] as String, f[1] as String, (f[1] as String).find("unsure") != null, f[2] as Number or Null));
        }
        m.leftOut = out;
        m.total = total;
        m.words = words;
        return m;
    }
}

class Show {
    private var _k as Number = 0;
    private var _timer as Timer.Timer = new Timer.Timer();
    private var _phone as MadeUp or Null = null;

    function initialize() { _timer.start(method(:next), HOLD_MS, true); }

    function next() as Void {
        _k += 1;
        if (_k >= COUNT) { _timer.stop(); return; }
        var v = at(_k);
        WatchUi.switchToView(v[0], v[1], WatchUi.SLIDE_IMMEDIATE);
    }

    function nothing(message as Object or Null) as Void {}

    function at(k as Number) as [WatchUi.Views, WatchUi.InputDelegates] {
        Application.Storage.clearValues();
        // The made-up phone and the watch's end of it hold each other: let the last go.
        if (_phone != null) { (_phone as MadeUp).listen(method(:nothing)); }
        var m = new MadeUp();
        _phone = m;
        m.answerMs = 0;
        app().phone = new Phone(m);
        phone().onChange = new Lang.Method(WatchUi, :requestUpdate) as Method() as Void;
        chart().hours = 3;
"""


def home(body, forecast=121):
    f = f"m.forecasts({forecast}); " if forecast else ""
    return body.format(f=f) + " m.push(); var v = new HomeView(); return [v, new HomeDelegate(v)];"
# A forecast that falls to 85 at 75 minutes, then climbs to 151.
BEND = ('{f}var l = (m.forecast as Dictionary)["line"] as Array<Number>; '
        'for (var i = 0; i < 24; i++) {{ var d = i - 14; l[i] = 85 + (d < 0 ? d * d * 57 / 225 : d * d * 66 / 81); }} ')
def reading(r): return f'm.reading = "{r}"; {{f}}'
def pad(kind, keys="", dose="null"): return f'm.push(); var v = new PadView(:{kind}, Start.typed("{keys}"), {dose}); return [v, new PadDelegate(v)];'
def candy(keys, choose=""):
    return ('m.candies = [["sk", "Skittles", 900], ["st", "Starburst", 4000], ["gt", "Glucose tablets", 4000], ["fr", "Fruit by the Foot rolls", 17000]]; m.push(); '
            f'var v = new PadView(:log, new Entry(), null); {choose} var c = "{keys}".toCharArray(); '
            'for (var i = 0; i < c.size(); i++) { v.entry.press(c[i].toString()); } return [v, new PadDelegate(v)];')
def dose(job, keys, quote, before="", after=""):
    return f'{before} m.push(); var q = Start.quote({quote}, m); {after} var v = new DoseView(Dose.quoted(:{job}, Start.typed("{keys}"), q)); return [v, new DoseDelegate(v)];'
def asked(what, before): return f"{before} m.push(); var v = new DoseView(Dose.of(phone().snapshot().{what} as Asked)); return [v, new DoseDelegate(v)];"
def result(kind, extra=""):
    return f"m.push(); var a = new Ask(:{kind}); a.hundredths = 625; a.grams = 45; {extra} var v = new ResultView(a); return [v, new ResultDelegate(v)];"

# The meals of the locked design (docs/design/watch-meal.md in harmonichq/harmonic-diabetes).
LUNCH = ('Start.meal([["Brown rice", "1/2 cup, as yesterday", 23], ["Grilled zucchini", "150 g, estimated", 5], ["Turkey breast", "4 oz, as yesterday", 2]], '
         '["sweet potatoes", "cherry tomatoes"], 30, "same lunch as yesterday no tomatoes swap sweet potatoes for grilled zucchini 150 grams")')
ONE = 'Start.meal([["Iced latte", "1 cup, as yesterday", 14]], [], 14, "my typical morning latte")'
NONE = 'Start.meal([["The soup I had on Monday", "Not found", null], ["Sourdough toast", "1 slice, estimated", 19]], [], null, "the soup I had on Monday and a slice of sourdough toast")'
MANY = ('Start.meal([["Orange juice", "1 cup, estimated", 26], ["Sourdough toast", "1 slice, estimated", 19], ["Blueberries", "1/2 cup, estimated", 11], '
        '["Peanut butter, crunchy, unsalted", "2 tbsp, unsure", 7], ["Hash brown", "1 piece, estimated", 6], ["Scrambled eggs", "2 eggs, estimated", 2]], [], 71, '
        '"two scrambled eggs a slice of sourdough toast with peanut butter half a cup of blueberries a glass of orange juice and a hash brown")')
def listen(step, extra=""): return f"m.push(); var v = new ListenView(); v.speech.step = :{step}; {extra} return [v, new ListenDelegate(v)];"
def meal(foods, before="", at=""):
    return f"{before} m.push(); var v = new MealView({foods}); {at} return [v, new MealDelegate(v)];"
# Laid out by a draw of its own, then scrolled.
def scrolled(to): return f"v.onUpdate((Toybox.Graphics.createBufferedBitmap({{:width => 454, :height => 454}}).get() as Toybox.Graphics.BufferedBitmap).getDc()); v.scroll({to});"

def extended(more): return dose("bolus", "45", "464, 450, 14, 450").replace("return [v", "v.dose.toggleExtended(); " + more + " return [v")
STOP = "a.extended = new Extended(200, 2320, 1200, 0); "


NEED = 'm.reading = "low"; m.need("c", "r", 5, {n});'
STATES = {
    "home": home("{f}"),
    "home-suggested": home(reading("high") + 'm.suggest("s", "r", 30);', 164),
    "home-carbs-needed": home('{f}m.need("c", "r", 5, 25);', 53),
    "home-low": home(reading("low") + 'm.need("c", "r", 5, 0);', 54),
    "home-low-under-40": home(reading("low"), 38),
    "home-bolus-running": home('m.startBolus(450, 45, "sent");', None),
    "home-pre-bolus-waiting": home("m.startPreBolus(308, 720);", None),
    "home-pump-not-connected": home("m.pumpConnected = false;", None),
    "home-old-reading": home(reading("old"), None),
    "home-no-reading": home(reading("none"), None),
    "home-no-answer": home('m.startBolus(450, 45, "noAnswer");', None),
    "home-1-hour": home("chart().hours = 1; {f}"),
    "home-gentle-forecast": home("{f}", 133),
    "home-gentle-forecast-1-hour": home("chart().hours = 1; {f}", 133),
    "home-gentle-forecast-6-hours": home("chart().hours = 6; {f}", 133),
    "home-forecast-bends": home(BEND, 85),
    "home-forecast-bends-1-hour": home("chart().hours = 1; " + BEND, 85),
    "home-forecast-bends-6-hours": home("chart().hours = 6; " + BEND, 85),
    "home-24-hours": home("chart().hours = 24; {f}"),
    "home-older-phone": home("m.older = true;", None),
    "bolus-carbs-empty": pad("bolus"),
    "bolus-carbs": pad("bolus", "45"),
    "log-carbs-empty": pad("log"),
    "log-candy": candy("12"),
    "log-candy-empty": candy(""),
    "log-candy-long": candy("4", "v.choose(v.candies[2]);"),
    "log-candy-cut": candy("4", "v.choose(v.candies[3]);"),
    "log-candy-grams": candy("15", "v.choose(null);"),
    "log-candy-list": candy("12").replace("return [v, new PadDelegate(v)]", "return [candyMenu(v), new CandyListDelegate(v)]"),
    "bolus": dose("bolus", "45", "464, 450, 14, 450"),
    "bolus-correction-off-low": dose("bolus", "45", "229, 450, -221, 450", 'm.reading = "low";', "q.notTakenOff = 221;").replace("return [v", "v.dose.toggle(); return [v"),
    "bolus-no-reading": dose("bolus", "45", "450, 450, null, 0", 'm.reading = "none";'),
    "bolus-limit": dose("bolus", "300", "2500, 3000, 14, 2500"),
    "finish": dose("finish", "45", "362, 450, 0, 142", "", "q.preBolusId = \"p\"; q.preBolus = 88; q.offPreBolus = 308;"),
    "pre-bolus": dose("preBolus", "", "231, 0, null, 0", "", "q.forCarbs = null;"),
    "suggested": asked("suggestion", 'm.reading = "high"; m.suggest("s", "r", 30);'),
    "carbs-needed": asked("carbsNeeded", 'm.need("c", "r", 5, 25);'),
    "carbs-needed-now": asked("carbsNeeded", 'm.reading = "low"; m.need("c", "r", 5, 0);'),
    "carbs-needed-typed": 'm.need("c", "r", 5, 25); m.push(); var v = new PadView(:needed, null, Dose.of(phone().snapshot().carbsNeeded as Asked)); return [v, new PadDelegate(v)];',
    "units": dose("bolus", "45", "625, 450, 14, 450").replace("var v = new DoseView(", "var v = new PadView(:units, null, ").replace("DoseDelegate", "PadDelegate"),
    "quote-waiting": result("quoting"),
    "sending": result("sending"),
    "sent": result("sent"),
    "not-sent": result("notSent"),
    "not-sent-over": result("notSent", "a.over = true;"),
    "no-answer": result("noAnswer"),
    "checking": result("checking"),
    "canceling": result("canceling"),
    "canceled": result("canceled", "a.delivered = 1200;"),
    "cancel-no-answer": result("cancelNoAnswer"),
    "logging": result("logging"),
    "logged": result("logged"),
    "logged-candy": result("logged", 'a.grams = 11; a.had = [new Candy("sk", "Skittles", 900), 12];'),
    "not-logged": result("notLogged"),
    "pre-bolus-ended": result("ended", "a.hundredths = 308;"),
    "home-microphone": home('m.speak = "ready"; {f}'),
    "home-microphone-suggested": home('m.speak = "ready"; ' + reading("high") + 'm.suggest("s", "r", 30);', 164),
    "home-extended": home('{f}m.extended = [200, 2320, 1200, Time.now().value() + 3600];'),
    "home-extended-low": home(reading("low") + 'm.extended = [200, 2320, 1200, Time.now().value() + 3600];', 54),
    "extended-on": extended(""),
    "extended-on-long": extended("v.dose.type(2500); v.dose.minutes = 450;"),
    "extended-pump-not-connected": extended("m.pumpConnected = false; m.push();"),
    "extended-one-runs": dose("bolus", "45", "464, 450, 14, 450", "m.extended = [200, 2320, 1200, Time.now().value() + 3600];"),
    "extended-share": extended("").replace("return [v, new DoseDelegate(v)]", "var w = new SplitView(v.dose); return [w, new SplitDelegate(w)]"),
    "extended-share-ends": extended("v.dose.type(2500); v.dose.share = 0; v.dose.minutes = 450;").replace("return [v, new DoseDelegate(v)]", "var w = new SplitView(v.dose); return [w, new SplitDelegate(w)]"),
    "extended-stopping": result("stopping", STOP),
    "extended-stopped": result("stopped", STOP + "a.delivered = 3440;"),
    "extended-stopped-no-amount": result("stopped", STOP),
    "extended-stop-no-answer": result("cancelNoAnswer", STOP),
    "listen-starting": listen("starting"),
    "listen-talk-now": listen("talking", "v.speech.since = System.getTimer() - 9000;"),
    "listen-working": listen("working"),
    "listen-words": listen("working", f"v.speech.words = {LUNCH}.words;"),
    "listen-words-cut": listen("working", f"v.speech.words = {MANY}.words;"),
    "meal": meal(LUNCH),
    "meal-end": meal(LUNCH, "", scrolled("9999")),
    "meal-left-out": meal(LUNCH, "", scrolled("168")),
    "meal-many": meal(MANY),
    "meal-many-unsure": meal(MANY, "", scrolled("168")),
    "meal-many-end": meal(MANY, "", scrolled("9999")),
    "meal-one": meal(ONE),
    "meal-no-figures": meal(NONE),
    "meal-pre-bolus": meal(LUNCH, "m.startPreBolus(308, 720);"),
    "meal-pump-not-connected": meal(LUNCH, "m.pumpConnected = false;"),
    "meal-saving": result("saving", "a.grams = 30;"),
    "meal-dose": dose("bolus", "30", "314, 300, 14, 300"),
    "meal-logged": result("logged", "a.grams = 30;"),
    "meal-not-saved": result("notSaved", "a.why = \"Can't reach SparkyFitness\";"),
    "meal-not-saved-log": result("notSaved", "a.saveFor = :logging; a.why = \"Can't reach SparkyFitness\";"),
    "meal-changed": result("changedOnPhone"),
    "listen-nothing-heard": listen("nothing"),
    "listen-no-food": listen("noFood"),
    "listen-no-answer": listen("noAnswer"),
    "listen-open": listen("open"),
    "listen-microphone-off": listen("mic"),
}

# The simulator's device window (by its title: the simulator has other, untitled ones), on screen or not (another Space, or covered), so a
# capture does not depend on what is in front.
WINDOW = ('import CoreGraphics; let l = CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID) as! [[String:Any]]; '
          'for w in l { if let o = w["kCGWindowOwnerName"] as? String, o.lowercased().contains("simulator"), (w["kCGWindowName"] as? String ?? "").hasPrefix("CIQ Simulator"), '
          '(w["kCGWindowLayer"] as? Int) == 0, let b = w["kCGWindowBounds"] as? [String:Any], '
          '(b["Height"] as? Double ?? 0) > 400 { print(w["kCGWindowNumber"]!); break } }')


def window():
    return subprocess.run(["swift", "-e", WINDOW], capture_output=True, text=True, check=True).stdout.strip()


def capture(wid, path):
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
    os.makedirs(OUT, exist_ok=True)
    jungle = os.path.join(ROOT, "bin", "evidence.jungle")
    open(jungle, "w").write(f"project.manifest = {ROOT}/manifest.xml\nbase.sourcePath = {ROOT}/source;{ROOT}/shared;{ROOT}/test;{GEN}\nbase.resourcePath = {ROOT}/resources\n")
    # Each state in a function of its own: the locals of all of them in one overflow the stack.
    cases = "".join(f'        if (k == {i}) {{ System.println("SHOWN {n} " + System.getSystemStats().usedMemory); return state{i}(m); }}\n' for i, n in enumerate(names))
    states = "".join(f'\n    function state{i}(m as MadeUp) as [WatchUi.Views, WatchUi.InputDelegates] {{ {STATES[n]} }}\n' for i, n in enumerate(names))
    start = HEAD.replace("HOLD_MS", str(HOLD_MS)).replace("COUNT", str(len(names))) + cases + "        return [new WatchUi.View(), new WatchUi.BehaviorDelegate()];\n    }\n" + states + "}\n"
    open(os.path.join(GEN, "Start.mc"), "w").write(start)
    prg = os.path.join(ROOT, "bin", "evidence.prg")
    b = subprocess.run([f"{SDK}/bin/monkeyc", "-f", jungle, "-d", "venu445mm", "-t", "-o", prg, "-y", key], capture_output=True, text=True)
    if "BUILD SUCCESSFUL" not in b.stdout + b.stderr:
        sys.exit(f"build failed\n{b.stdout}{b.stderr}")
    wid = window()
    # The console goes to a file: monkeydo holds back what it writes to a pipe.
    log = os.path.join(ROOT, "bin", "evidence.log")
    with open(log, "w") as out:
        run = subprocess.Popen([f"{SDK}/bin/monkeydo", prg, "venu445mm"], stdout=out, stderr=subprocess.STDOUT)
    taken, start = 0, time.time()
    while taken < len(names):
        if time.time() - start > 60 + len(names) * HOLD_MS / 1000:
            sys.exit("the app stopped naming its screens; is Settings > Glance Launch Mode on Launch in Normal Mode?")
        shown = [l.split()[1] for l in open(log) if l.startswith("SHOWN ")]
        if len(shown) == taken:
            time.sleep(0.05)
            continue
        if len(shown) > taken + 1:
            sys.exit(f"{names[taken]} was missed")
        time.sleep(0.8)
        capture(wid, os.path.join(OUT, f"{names[taken]}.png"))
        print(names[taken], flush=True)
        taken += 1
    run.terminate()
    per = 6
    sheet = Image.new("RGB", (per * 470 + 16, -(-len(names) // per) * 470 + 16), (24, 26, 30))
    for i, n in enumerate(names):
        sheet.paste(Image.open(os.path.join(OUT, f"{n}.png")), (16 + i % per * 470, 16 + i // per * 470))
    sheet.save(os.path.join(OUT, "all.png"))


if __name__ == "__main__":
    main()
