"""Draws Harmonic's carbs glyph (from icons.tsx, as in mockups/draw4.py) into the
app's resources at the two sizes the screens use. Usage: python3 tools/icons.py"""
import os, subprocess, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "resources", "drawables")
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
MEAL = "#86BDBD"
CARBS = ('<path d="M10 7v10.900"/><path d="M14 6.100V17"/><path d="M16 7V3a1 1 0 0 1 1.707-.707 2.500 2.500 0 0 0 2.152.717 1 1 0 0 1 1.131 1.131 2.500 2.500 0 0 0 .717 2.152A1 1 0 0 1 21 8h-4"/>'
         '<path d="M16.536 7.465a5 5 0 0 0-7.072 0l-2 2a5 5 0 0 0 0 7.070 5 5 0 0 0 7.072 0l2-2a5 5 0 0 0 0-7.070"/><path d="M8 17v4a1 1 0 0 1-1.707.707 2.500 2.500 0 0 0-2.152-.717 1 1 0 0 1-1.131-1.131 2.500 2.500 0 0 0-.717-2.152A1 1 0 0 1 3 16h4"/>')
for name, size, stroke in (("carbs28", 28, 1.9), ("carbs44", 44, 1.8)):
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 24 24" fill="none" stroke="{MEAL}" '
           f'stroke-width="{stroke}" stroke-linecap="round" stroke-linejoin="round">{CARBS}</svg>')
    with tempfile.TemporaryDirectory() as d:
        page = os.path.join(d, "i.html")
        open(page, "w").write(f'<!doctype html><style>body{{margin:0;background:transparent}}</style>{svg}')
        subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", f"--window-size={size},{size}",
                        "--default-background-color=00000000", f"--screenshot={OUT}/{name}.png", f"file://{page}"],
                       check=True, capture_output=True, timeout=60)
    print(f"{OUT}/{name}.png")
