"""Draws each screen of the locked design (mockups/draw4.py, final.png) on its own,
454 x 454, for side-by-side checks. Usage: python3 tools/design_refs.py OUT_DIR"""
import os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
out = os.path.abspath(sys.argv[1])
src = open(os.path.join(HERE, "..", "mockups", "draw4.py")).read()
sys.argv = ["draw4.py", "-"]          # draw4 skips every picture not named here
g = {"__file__": os.path.join(HERE, "..", "mockups", "draw4.py"), "__name__": "draw4"}
exec(compile(src, "draw4.py", "exec"), g)
g["OUT"] = out
sys.argv = ["draw4.py"]
for caption, body in g["ALL"]:
    name = re.sub(r"[^a-z0-9]+", "-", caption.lower()).strip("-")
    g["shoot"](name, 454, 454, f'<g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{body}</g>')
    print(name)
