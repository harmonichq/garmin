"""Proves Harmonic's complication reaches the glucose face in the Connect IQ simulator.

For each scenario: builds Harmonic's test program with one extra scratch test that hands a
state message to the closed app's listener (Listener.onPhoneAppMessage, the watch's own
path), runs that test, then opens the face (built normally, nothing forced) and captures
it. Then opens the face's forced build with the same reading (tools/force.py) and
captures that. The Glucose window of the two must match.

Usage: python3 prove.py KEY HARMONIC_ROOT FACE_ROOT OUT [scenario ...]
"""
import os, shutil, subprocess, sys, tempfile, time
from PIL import Image, ImageChops, ImageDraw

SDK = open(os.path.expanduser("~/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")).read().strip()
HERE = os.path.dirname(os.path.abspath(__file__))
KEY, HARMONIC, FACE, OUT = sys.argv[1:5]
GEN = os.path.join(HERE, "gen")

# name: (readings as [minutes ago, mg/dL] or [], trend, force.py flags for the same reading)
SCENARIOS = {
    "in-range": ([[8, 130], [3, 142]], "flat", ["--glucose", "142", "--trend", "4", "--age", "3"]),
    "new-reading": ([[3, 142], [1, 64]], "singleDown", ["--glucose", "64", "--trend", "6", "--age", "1"]),
    "old": ([[25, 130], [20, 118]], "fortyFiveUp", ["--glucose", "118", "--trend", "3", "--age", "20"]),
    "too-old": ([[45, 130], [40, 118]], "flat", ["--glucose", "none"]),
    "no-reading": ([], "none", ["--glucose", "none"]),
}

START = """import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

// Scratch Start for the proof: the made-up phone (it never answers), and before the app
// opens, one state handed to the closed app's listener, as the watch does.
module Start {{
    function link() as Link {{
        return new MadeUp() as Link;
    }}

    function views() as [WatchUi.Views, WatchUi.InputDelegates] {{
        var now = Time.now().value();
        var msg = new Communications.PhoneAppMessage();
        msg.data = {{"v" => 2, "type" => "state", "now" => now, "readings" => [{readings}],
                    "trend" => "{trend}", "iob" => 2400, "boluses" => [], "pump" => true}};
        new Listener().onPhoneAppMessage(msg);
        System.println("published " + msg.data["readings"].toString());
        return pages();
    }}
}}
"""

WINDOW = ('import CoreGraphics; let l = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as! [[String:Any]]; '
          'for w in l { if let o = w["kCGWindowOwnerName"] as? String, o.lowercased().contains("simulator"), '
          '((w["kCGWindowName"] as? String) ?? "").hasPrefix("CIQ Simulator") { print(w["kCGWindowNumber"]!); break } }')


def capture(path):
    for _ in range(10):
        try:
            wid = subprocess.run(["swift", "-e", WINDOW], capture_output=True, text=True, check=True).stdout.strip()
            with tempfile.TemporaryDirectory() as d:
                raw = os.path.join(d, "w.png")
                subprocess.run(["screencapture", "-x", "-o", "-l", wid, raw], check=True)
                img = Image.open(raw).convert("RGB")
            k = img.width / 650
            x, y = round(98 * k), round((28 + 223) * k)
            screen = img.crop((x, y, x + round(454 * k), y + round(454 * k))).resize((454, 454), Image.LANCZOS)
            disc = Image.new("L", (454, 454), 0)
            ImageDraw.Draw(disc).ellipse((0, 0, 453, 453), fill=255)
            out = Image.new("RGB", (454, 454), (0, 0, 0))
            out.paste(screen, (0, 0), disc)
            white = sum(1 for v in out.convert("L").getdata() if v > 240)
            if white < 0.3 * 454 * 454:
                out.save(path)
                return out
        except Exception:
            pass
        time.sleep(2)
    raise SystemExit("capture failed: " + path)


def run(cmd, **kw):
    r = subprocess.run(cmd, capture_output=True, text=True, **kw)
    if r.returncode != 0 and "BUILD SUCCESSFUL" not in r.stdout:
        sys.exit(f"failed: {' '.join(cmd)}\n{r.stdout}{r.stderr}")
    return r.stdout


PIDFILE = os.path.join(os.path.dirname(HERE), "sim.pid")


def fresh_simulator():
    # Quits the simulator this script started (its pid is in sim.pid) and starts another: after a face has run,
    # the simulator stops loading programs.
    if os.path.exists(PIDFILE):
        pid = open(PIDFILE).read().strip()
        if pid and subprocess.run(["kill", pid]).returncode == 0:
            time.sleep(3)
    if subprocess.run(["pgrep", "-f", "ConnectIQ.app/Contents/MacOS/simulator"], capture_output=True).returncode == 0:
        sys.exit("a simulator this script did not start is running")
    subprocess.run(["open", "-a", f"{SDK}/bin/ConnectIQ.app"], check=True)
    for _ in range(30):
        r = subprocess.run(["pgrep", "-f", "ConnectIQ.app/Contents/MacOS/simulator"], capture_output=True, text=True)
        pid = r.stdout.strip()
        if pid and subprocess.run(["lsof", "-nP", "-a", "-p", pid, "-iTCP:1234", "-sTCP:LISTEN"], capture_output=True).returncode == 0:
            open(PIDFILE, "w").write(pid)
            time.sleep(2)
            return
        time.sleep(1)
    sys.exit("the simulator did not start")


def publish(readings, trend, path):
    os.makedirs(GEN, exist_ok=True)
    rs = ", ".join(f"[now - {m * 60}, {v}]" for m, v in readings)
    open(os.path.join(GEN, "Start.mc"), "w").write(START.format(readings=rs, trend=trend))
    jungle = os.path.join(HERE, "drive.jungle")
    open(jungle, "w").write(f"project.manifest = {HARMONIC}/manifest.xml\nbase.sourcePath = {HARMONIC}/source;{HARMONIC}/test;{GEN}\n"
                            f"base.resourcePath = {HARMONIC}/resources\n")
    prg = os.path.join(HERE, "drive.prg")
    out = run([f"{SDK}/bin/monkeyc", "-f", jungle, "-d", "venu445mm", "-t", "-o", prg, "-y", KEY])
    assert "BUILD SUCCESSFUL" in out, out
    for attempt in range(4):
        show(prg, path)
        lines = [l for l in open(path + ".log").read().splitlines() if "published" in l or "Harmonic:" in l]
        if any("published" in l for l in lines):
            return lines
        print(f"  publisher run {attempt + 1} printed nothing; again")
    sys.exit("the publisher never ran")


def loaded(img):
    # A face is on screen: more than a tenth of the screen is not the simulator's empty grey (51, 51, 51).
    px = img.convert("RGB").getdata()
    return sum(1 for r, g, b in px if abs(r - 51) + abs(g - 51) + abs(b - 51) > 30) > 0.1 * 454 * 454


def changed(a, b):
    d = ImageChops.difference(a.convert("L"), b.convert("L"))
    return sum(1 for v in d.getdata() if v > 40) > 200


def wait_loaded(path, before, limit=120, fatal=True):
    end = time.time() + limit
    while time.time() < end:
        img = capture(path)
        if loaded(img) and changed(img, before):
            time.sleep(4)  # let the face settle and the push finish
            return capture(path)
        time.sleep(3)
    if fatal:
        sys.exit("the face never loaded: " + path)
    return None


def stop_group(p):
    os.killpg(p.pid, 15)
    p.wait()
    time.sleep(2)


def frames(path, n=4):
    out = []
    for i in range(n):
        out.append(capture(path))
        time.sleep(1.5)
    return out


def show(prg, path, keep=False):
    # The first launch after another program sometimes hangs in its push; stopping it and launching again works.
    for attempt in range(4):
        before = capture(path)
        p = subprocess.Popen([f"{SDK}/bin/monkeydo", prg, "venu445mm"], stdout=open(path + ".log", "w"),
                             stderr=subprocess.STDOUT, start_new_session=True)
        img = wait_loaded(path, before, limit=45, fatal=False)
        if img is not None and keep:
            img = frames(path)
        stop_group(p)
        if img is not None:
            return img
        print(f"  face launch {attempt + 1} hung; again")
    sys.exit("the face never loaded: " + path)


# The Glucose window and its arrow: Lcd.GLUCOSE_X/Y (227, 364), digits 41 high.
BOX = (140, 330, 314, 398)


def main():
    names = sys.argv[5:] or list(SCENARIOS)
    os.makedirs(OUT, exist_ok=True)
    face = os.path.join(HERE, "face.prg")
    out = run([f"{SDK}/bin/monkeyc", "-f", f"{FACE}/monkey.jungle", "-d", "venu445mm", "-o", face, "-y", KEY, "-w"])
    assert "BUILD SUCCESSFUL" in out, out
    shutil.rmtree(os.path.join(FACE, "forced"), ignore_errors=True)
    fresh_simulator()
    ok = True
    for name in names:
        readings, trend, flags = SCENARIOS[name]
        publish(readings, trend, os.path.join(OUT, f"{name}-app0.png"))  # a non-face screen before the forced face
        forceds = None
        for attempt in range(4):
            before = capture(os.path.join(OUT, f"{name}-forced.png"))
            run([sys.executable, f"{FACE}/tools/force.py", *flags], cwd=FACE, timeout=300)
            forced = wait_loaded(os.path.join(OUT, f"{name}-forced.png"), before, limit=45, fatal=False)
            if forced is not None:
                forceds = frames(os.path.join(OUT, f"{name}-forced.png"))
            stop_forced()
            if forceds is not None:
                break
            print(f"  forced launch {attempt + 1} hung; again")
        if forceds is None:
            sys.exit("the forced face never loaded")
        print(name, *publish(readings, trend, os.path.join(OUT, f"{name}-app.png")), sep="\n  ")
        reals = show(face, os.path.join(OUT, f"{name}-face.png"), keep=True)
        best = None
        for r in reals:
            for f in forceds:
                a, b = r.crop(BOX), f.crop(BOX)
                d = ImageChops.difference(a.convert("L"), b.convert("L"))
                off = sum(1 for v in d.getdata() if v > 40) / (a.width * a.height)
                if best is None or off < best[0]:
                    best = (off, r, f, a, b)
        off, r, f, a, b = best
        r.save(os.path.join(OUT, f"{name}-face.png")); f.save(os.path.join(OUT, f"{name}-forced.png"))
        lit = sum(1 for v in a.convert("L").getdata() if v > 90) / (a.width * a.height)
        same = off < 0.03 and lit > 0.01
        ok &= same
        pair = Image.new("RGB", (a.width * 2 + 10, a.height), (40, 40, 40))
        pair.paste(a, (0, 0)); pair.paste(b, (a.width + 10, 0))
        pair.resize((pair.width * 2, pair.height * 2)).save(os.path.join(OUT, f"{name}-window-face-vs-forced.png"))
        print(f"  Glucose window lit share {lit:.1%}; differs from forced in {off:.1%} of pixels: {'match' if same else 'MISMATCH'}")
    shutil.rmtree(os.path.join(FACE, "forced"), ignore_errors=True)
    print("ALL MATCH" if ok else "SOME MISMATCH")
    sys.exit(0 if ok else 1)


def stop_forced():
    # force.py starts monkeydo in its own process group: stop that whole group (bash, java and shell).
    r = subprocess.run(["pgrep", "-f", f"{FACE}/bin/GlucoseFace.prg"], capture_output=True, text=True)
    groups = {subprocess.run(["ps", "-o", "pgid=", "-p", pid], capture_output=True, text=True).stdout.strip() for pid in r.stdout.split()}
    for g in groups - {""}:
        subprocess.run(["kill", "-TERM", "-" + g])
    time.sleep(2)


if __name__ == "__main__":
    main()
