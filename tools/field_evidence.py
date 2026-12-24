"""Takes a simulator picture of the data field in every cell and state its design page
locks, beside the locked picture's own.

For each cell and state it writes a Shot module naming them, builds the field's test
program (made-up readings, no phone), runs it in a fresh Connect IQ simulator, and
captures the simulator's screen once the field shows. A simulator that has run one
program does not always load the next, so each shot starts its own; it starts and quits
only its own copy (tools/simulator-link.sh's, by its pid file), and refuses to run while
another copy is open. The field draws that cell, with its
own code, where the layout puts it on the round screen. Pictures go to docs/evidence/w5/:
<cell>-<state>.png, and pairs.png with each beside its part of mockups/field/field-chosen.png.

Usage: python3 tools/field_evidence.py DEVELOPER_KEY [cell ...]
"""
import json, os, shutil, signal, subprocess, sys, time
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from evidence import capture, window, SDK

OUT = os.path.join(ROOT, "docs", "evidence", "w5")
GEN = os.path.join(ROOT, "bin", "field-evidence")
CIQ = os.path.expanduser("~/Library/Application Support/Garmin/ConnectIQ")
SIM = json.load(open(f"{CIQ}/Devices/venu445mm/simulator.json"))
LAYOUTS = {d["name"]: d["fields"] for L in SIM["layouts"] if "datafields" in L for d in L["datafields"]["datafields"]}
BIT = {"left": 1, "top": 2, "right": 4, "bottom": 8}
# The locked picture's rows (mockups/draw5.py CELLS), then its columns.
CELLS = (("1-field", "1 Field", 0), ("2-fields", "2 Fields", 0), ("3-fields-middle", "3 Fields A", 1), ("3-fields-top", "3 Fields B", 0),
         ("4-fields-corner", "4 Fields B", 0), ("4-fields-side", "4 Fields A", 1), ("4-fields-row", "4 Fields C", 1),
         ("6-fields-side", "6 Fields", 1), ("8-fields-side", "8 Fields", 1), ("8-fields-top", "8 Fields", 0))
STATES = (("inRange", "In range"), ("low", "Low"), ("high", "High"), ("old", "Old reading"), ("none", "No reading"))


PIDFILE = "/tmp/harmonic-simulator-link/simulator.pid"


def sims():
    r = subprocess.run(["pgrep", "-f", "ConnectIQ.app/Contents/MacOS/simulator"], capture_output=True, text=True)
    return r.stdout.split()


def quit_simulator():
    if not os.path.exists(PIDFILE): return
    pid = int(open(PIDFILE).read().strip())
    try:
        os.kill(pid, signal.SIGTERM)
        for _ in range(20):
            time.sleep(0.25)
            os.kill(pid, 0)
        os.kill(pid, signal.SIGKILL)
    except ProcessLookupError:
        pass
    os.remove(PIDFILE)


def fresh_simulator():
    quit_simulator()
    if sims(): sys.exit(f"a simulator this script did not start is running (pid {' '.join(sims())}); quit it first")
    os.makedirs(os.path.dirname(PIDFILE), exist_ok=True)
    subprocess.run(["open", "-a", f"{SDK}/bin/ConnectIQ.app"], check=True)
    for _ in range(60):
        time.sleep(0.5)
        if sims() and subprocess.run(["lsof", "-nP", "-a", "-p", sims()[0], "-iTCP:1234", "-sTCP:LISTEN"], capture_output=True).returncode == 0:
            open(PIDFILE, "w").write(sims()[0])
            time.sleep(1)
            return
    sys.exit("the simulator did not start")


def shows_field(path):
    """True once the screen shows a drawn field: no white loading screen, and some lit text."""
    img = Image.open(path).convert("L")
    px = list(img.getdata())
    return sum(v > 235 for v in px) < len(px) * 0.2 and sum(v > 90 for v in px) > 150


ONSCREEN = ('import CoreGraphics; let l = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as! [[String:Any]]; '
            'for w in l { if let o = w["kCGWindowOwnerName"] as? String, o.lowercased().contains("simulator"), '
            '(w["kCGWindowLayer"] as? Int) == 0, let b = w["kCGWindowBounds"] as? [String:Any], '
            '(b["Height"] as? Double ?? 0) > 400 { print("yes"); break } }')


def wait_on_screen():
    """Waits, up to 30 minutes, for the simulator's window to be on screen: one on another Space is not drawn."""
    for i in range(360):
        if subprocess.run(["swift", "-e", ONSCREEN], capture_output=True, text=True).stdout.strip(): return
        if i % 12 == 0: print("waiting for the simulator's window to be on screen", flush=True)
        time.sleep(5)
    sys.exit("the simulator's window never came on screen")


def take(prg, out):
    """Runs the program in a fresh simulator and captures it once the field shows. False if it never does."""
    fresh_simulator()
    wait_on_screen()
    # Its own process group, so stopping it also stops the shell it starts.
    run = subprocess.Popen([f"{SDK}/bin/monkeydo", prg, "venu445mm"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                           start_new_session=True)
    try:
        for _ in range(15):
            time.sleep(2)
            wait_on_screen()
            try:
                capture(window(), out)
                if not shows_field(out): continue
                time.sleep(2)
                capture(window(), out)
                return True
            except subprocess.CalledProcessError:
                pass   # the window went away between finding and capturing it
        return False
    finally:
        os.killpg(run.pid, signal.SIGTERM)
        run.wait()


def shot(layout, index, state):
    fields = LAYOUTS[layout]
    cells = ", ".join(f"[{f['location']['x']}, {f['location']['y']}, {f['location']['width']}, {f['location']['height']}]" for f in fields)
    flags = sum(BIT[o] for o in fields[index]["obscurity"])
    return ("import Toybox.Lang;\n\n(:test)\nmodule Shot {\n    const SHOW = true;\n"
            f'    const STATE = "{state}";\n    const CELLS = [{cells}];\n    const INDEX = {index};\n    const FLAGS = {flags};\n}}\n')


def pairs():
    "Each picture beside the locked picture's own, row by row."
    locked = Image.open(os.path.join(ROOT, "mockups", "field", "field-chosen.png")).convert("RGB")
    k = locked.width / 1630   # the sheet's own pixels (draw5: LEFT 230, TOP 70, COLW 280, ROWH 300, scale .56)
    z = round(454 * .56)
    out = Image.new("RGB", (60 + len(STATES) * (2 * z + 40), 70 + len(CELLS) * (z + 30)), (236, 237, 240))
    d = ImageDraw.Draw(out)
    f = ImageFont.truetype(f"{CIQ}/Fonts/Roboto-Regular.ttf", 22)
    for j, (_, cap) in enumerate(STATES):
        d.text((40 + j * (2 * z + 40) + z, 30), f"{cap}: locked | built", fill=(42, 44, 49), font=f, anchor="mm")
    for i, (name, _, _) in enumerate(CELLS):
        for j, (st, _) in enumerate(STATES):
            x, y = 40 + j * (2 * z + 40), 60 + i * (z + 30)
            lx, ly = round((230 + j * 280) * k), round((100 + i * 300) * k)
            out.paste(locked.crop((lx, ly, lx + round(z * k), ly + round(z * k))).resize((z, z)), (x, y))
            p = os.path.join(OUT, f"{name}-{st}.png")
            if os.path.exists(p): out.paste(Image.open(p).convert("RGB").resize((z, z), Image.LANCZOS), (x + z + 4, y))
    out.save(os.path.join(OUT, "pairs.png"))


def main():
    key, names = sys.argv[1], sys.argv[2:]
    os.makedirs(GEN, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    field = os.path.join(ROOT, "field")
    shutil.copy(os.path.join(field, "test", "FieldTests.mc"), GEN)
    jungle = os.path.join(ROOT, "bin", "field-evidence.jungle")
    open(jungle, "w").write(f"project.manifest = {field}/manifest.xml\nbase.sourcePath = {field}/source;{ROOT}/shared;{GEN}\nbase.resourcePath = {field}/resources\n")
    prg = os.path.join(ROOT, "bin", "field-evidence.prg")
    for name, layout, index in CELLS:
        if names and name not in names: continue
        for st, _ in STATES:
            out = os.path.join(OUT, f"{name}-{st}.png")
            if not names and os.path.exists(out): continue
            open(os.path.join(GEN, "Shot.mc"), "w").write(shot(layout, index, st))
            b = subprocess.run([f"{SDK}/bin/monkeyc", "-f", jungle, "-d", "venu445mm", "-t", "-o", prg, "-y", key], capture_output=True, text=True)
            if "BUILD SUCCESSFUL" not in b.stdout:
                sys.exit(f"{name} {st}: build failed\n{b.stdout}{b.stderr}")
            # Now and then a fresh simulator shows no program: try again, a while later.
            for _ in range(6):
                if take(prg, out): break
                quit_simulator()
                time.sleep(15)
            else:
                sys.exit(f"{name} {st}: the field did not show")
            print(name, st, flush=True)
    quit_simulator()
    pairs()


if __name__ == "__main__":
    try:
        main()
    finally:
        quit_simulator()
