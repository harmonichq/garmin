"""Pre-bolus to target on the watch (#31): the design rounds, drawn with draw4's parts. Every reading is made up.
Usage: python3 prebolus.py [picture ...]"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
want = sys.argv[1:]
sys.argv = [sys.argv[0], "-"]          # draw4's own pictures: none
ns = {"__file__": os.path.join(HERE, "draw4.py")}
exec(open(os.path.join(HERE, "draw4.py")).read(), ns)
g = globals()
for k, v in ns.items():
    if not k.startswith("__"): g[k] = v
sys.argv = [sys.argv[0]] + want
OUT = HERE + "/prebolus"; os.makedirs(OUT, exist_ok=True)
ns["OUT"] = OUT
ns["IOB"] = "2.40 U on board"

def hundredths(b): return swap(b, ("Bolus 3.2 U, 40m ago", "Bolus 3.20 U, 40m ago"))
def disc(b): return f'<g clip-path="url(#disc)"><rect width="454" height="454" fill="#000"/>{b}</g>'
def pair(name, a, b, ca, cb):
    shoot(name, 1356, 730, "".join(f'<g transform="translate({30+i*660} 70) scale(1.4)">{disc(x)}</g>' + T(30+i*660+318, 36, n, 32, CAPC) for i, (x, n) in enumerate(((a, ca), (b, cb)))))

def clock(x, y, s, c, stroke=2.2):
    "Harmonic's clock glyph, the phone's Pre-bolus row icon."
    k = s/24
    return f'<g transform="translate({x-s/2} {y-s/2}) scale({k})" fill="none" stroke="{c}" stroke-width="{stroke}" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="9"/><path d="M12 7V12L15 14"/></g>'

def top():
    return header("live") + reading(R, 66, 78, "live") + IOB31(126) + T(R, 168, "Bolus 3.20 U, 40m ago", 31, META)

# Question 1: where Start goes.
def start_three():
    "A. Pre-bolus as its own button between Bolus and Log carbs; the buttons get shorter."
    body = top() + btn(40, 196, 374, 74, 37, BLUE) + icon(176, 233, 32, "drop", "#0A1526", 2.4) + T(202, 235, "Bolus", 34, "#0A1526", 650, "start")
    body += btn(52, 280, 350, 70, 35, SURF, RULE) + clock(146, 315, 32, BLUE) + T(172, 317, "Pre-bolus", 32, INK, 650, "start")
    body += btn(92, 360, 270, 70, 35, SURF, RULE) + icon(141, 395, 32, "carbs", MEAL, 1.9) + T(166, 397, "Log carbs", 32, INK, 650, "start")
    return body + pages(1)
def start_split():
    "B. Pre-bolus beside Bolus, in Bolus's row; Log carbs stays as it is."
    body = top() + btn(40, 208, 200, 96, 48, BLUE) + icon(90, 255, 34, "drop", "#0A1526", 2.4) + T(116, 257, "Bolus", 34, "#0A1526", 650, "start")
    body += btn(250, 208, 164, 96, 48, SURF, RULE) + clock(332, 234, 30, BLUE) + T(332, 274, "Pre-bolus", 31, INK, 650, "middle")
    body += btn(78, 320, 298, 90, 45, SURF, RULE) + icon(141, 364, 36, "carbs", MEAL, 1.9) + T(168, 366, "Log carbs", 32, INK, 650, "start")
    return body + pages(1)

# Question 1b: all three buttons in one style.
def same_stacked():
    "A. Icon over word on all three; Log carbs the same size, under them."
    on = "#0A1526"
    body = top() + btn(40, 200, 182, 104, 30, BLUE) + icon(131, 230, 32, "drop", on, 2.4) + T(131, 274, "Bolus", 31, on, 650)
    body += btn(232, 200, 182, 104, 30, SURF, RULE) + clock(323, 230, 32, BLUE) + T(323, 274, "Pre-bolus", 31, INK, 650)
    body += btn(136, 314, 182, 104, 30, SURF, RULE) + icon(227, 344, 32, "carbs", MEAL, 1.9) + T(227, 388, "Log carbs", 31, INK, 650)
    return body + pages(1)
def same_beside():
    "B. Icon beside word on all three, one height; Bolus and Pre-bolus share the top row."
    on = "#0A1526"
    body = top() + btn(36, 214, 160, 90, 45, BLUE) + icon(74, 259, 30, "drop", on, 2.4) + T(96, 261, "Bolus", 31, on, 650, "start")
    body += btn(204, 214, 214, 90, 45, SURF, RULE) + clock(240, 259, 30, BLUE) + T(262, 261, "Pre-bolus", 31, INK, 650, "start")
    body += btn(78, 314, 298, 90, 45, SURF, RULE) + icon(141, 359, 32, "carbs", MEAL, 1.9) + T(166, 361, "Log carbs", 31, INK, 650, "start")
    return body + pages(1)

# Question 1c: icon beside word, Bolus the biggest.
def star_row():
    "A. Bolus and Pre-bolus share the top row, Bolus wider; Log carbs shrinks to Pre-bolus's size."
    on = "#0A1526"
    body = top() + btn(20, 208, 226, 96, 48, BLUE) + icon(85, 255, 34, "drop", on, 2.4) + T(111, 257, "Bolus", 34, on, 650, "start")
    body += btn(254, 214, 180, 84, 42, SURF, RULE) + clock(279, 256, 28, BLUE) + T(299, 258, "Pre-bolus", 31, INK, 650, "start")
    body += btn(132, 314, 190, 84, 42, SURF, RULE) + icon(160, 356, 28, "carbs", MEAL, 1.9) + T(180, 358, "Log carbs", 31, INK, 650, "start")
    return body + pages(1)
def star_top():
    "B. Bolus alone and full width on top; Pre-bolus and Log carbs share a smaller row under it."
    on = "#0A1526"
    body = top() + btn(44, 200, 366, 90, 45, BLUE) + icon(176, 245, 34, "drop", on, 2.4) + T(202, 247, "Bolus", 34, on, 650, "start")
    body += btn(46, 298, 178, 76, 38, SURF, RULE) + clock(68, 336, 26, BLUE) + T(86, 338, "Pre-bolus", 31, INK, 650, "start")
    body += btn(230, 298, 178, 76, 38, SURF, RULE) + icon(250, 336, 26, "carbs", MEAL, 1.9) + T(268, 338, "Log carbs", 31, INK, 650, "start")
    return body + pages(1)

def star_roomy():
    "B, roomier: Bolus a little shorter, so the row under it sits higher, where the round screen is wider."
    on = "#0A1526"
    body = top() + btn(44, 196, 366, 80, 40, BLUE) + icon(176, 236, 34, "drop", on, 2.4) + T(202, 238, "Bolus", 34, on, 650, "start")
    body += btn(30, 286, 193, 78, 39, SURF, RULE) + clock(64, 325, 28, BLUE) + T(86, 327, "Pre-bolus", 31, INK, 650, "start")
    body += btn(231, 286, 193, 78, 39, SURF, RULE) + icon(262, 325, 28, "carbs", MEAL, 1.9) + T(284, 327, "Log carbs", 31, INK, 650, "start")
    return body + pages(1)

def pill(x, y, w, h, fill, line, glyph, word, px, c, ic_px=28, gap=8):
    "A button with its icon and word centred together as one."
    tw = wide(word, px); gx = x + (w - (ic_px + gap + tw))/2; cy = y + h/2
    return btn(x, y, w, h, h/2, fill, line) + glyph(gx + ic_px/2, cy, ic_px) + T(gx + ic_px + gap, cy + 2, word, px, c, 650, "start")
def star_centred():
    "B with room, each icon and word centred in its button."
    on = "#0A1526"
    body = top() + pill(44, 196, 366, 80, BLUE, None, lambda x, y, s: icon(x, y, s, "drop", on, 2.4), "Bolus", 34, on, 34)
    body += pill(30, 286, 193, 78, SURF, RULE, lambda x, y, s: clock(x, y, s, BLUE), "Pre-bolus", 31, INK)
    body += pill(231, 286, 193, 78, SURF, RULE, lambda x, y, s: icon(x, y, s, "carbs", MEAL, 1.9), "Log carbs", 31, INK)
    return body + pages(1)

def star_small(px):
    "B as first drawn (Bolus 90 tall), the lower words at px, icon and word centred."
    on = "#0A1526"
    body = top() + pill(44, 200, 366, 90, BLUE, None, lambda x, y, s: icon(x, y, s, "drop", on, 2.4), "Bolus", 34, on, 34)
    body += pill(46, 298, 178, 76, SURF, RULE, lambda x, y, s: clock(x, y, s, BLUE), "Pre-bolus", px, INK, 26)
    body += pill(230, 298, 178, 76, SURF, RULE, lambda x, y, s: icon(x, y, s, "carbs", MEAL, 1.9), "Log carbs", px, INK, 26)
    return body + pages(1)

# Question 2: what Pre-bolus opens.
def units(title, line, value):
    "The units screen, as built: title, its line, the units between − and +, Deliver."
    side = lambda x, t: btn(x-44, 150, 88, 88, 44, SURF) + f'<path d="M{x-14} 194H{x+14}' + (f'M{x} 180V208' if t == "+" else "") + f'" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>'
    return (header("live") + T(R, 50, title, 31, META) + T(R, 98, line, 31, INK) + side(72, "-") + side(382, "+")
            + T(R, 196, value, 112, INK, 400, "middle", NUM) + T(R, 262, "units", 31, META) + btn(77, 310, 300, 92, 46, BLUE) + T(R, 358, "Deliver", 36, "#0A1526"))
def target_pad():
    "Type the target first, filled with the phone's setting, then Next to the units."
    b = swap(b_two(), (T(R, 24, "Bolus", 22, META), T(R, 24, "Pre-bolus", 22, META)), (T(R, 68, "45 g", 58, INK, 400, "middle", NUM), T(R, 68, "80 mg/dL", 58, INK, 400, "middle", NUM)))
    return pad31(b, "Pre-bolus", "80 mg/dL", META)

LIT["#1B2C46"] = ("#2E4A72", "#15233A")
# Question 3: Actions while a pre-bolus is pending. Bolus reads Finish.
def pend_top(line):
    return header("live") + reading(R, 66, 78, "live") + IOB31(126) + T(R, 168, line, 31, META)
def pending_block():
    "A. The Pre-bolus block becomes the pending one: blue-tinted, its minutes; tapping it ends it."
    on = "#0A1526"
    body = pend_top("Pre-bolus 3.08 U, 12m ago") + btn(40, 200, 182, 104, 30, BLUE) + icon(131, 230, 32, "drop", on, 2.4) + T(131, 274, "Finish", 31, on, 650)
    body += btn(232, 200, 182, 104, 30, "#1B2C46", BLUE) + icon(323, 230, 30, "cross", BLUE, 2.4) + T(323, 274, "Pre-bolus", 31, INK, 650)
    body += btn(136, 314, 182, 104, 30, SURF, RULE) + icon(227, 344, 32, "carbs", MEAL, 1.9) + T(227, 388, "Log carbs", 31, INK, 650)
    return body + pages(1)
def pending_line():
    "B. The last-bolus line names the pending pre-bolus; the Pre-bolus block goes dim."
    on = "#0A1526"
    body = pend_top("Pre-bolus 3.08 U, 12m ago") + btn(40, 200, 182, 104, 30, BLUE) + icon(131, 230, 32, "drop", on, 2.4) + T(131, 274, "Finish", 31, on, 650)
    body += btn(232, 200, 182, 104, 30, "#14120F", RULE) + clock(323, 230, 32, "#7A736A") + T(323, 274, "Pre-bolus", 31, "#7A736A", 650)
    body += btn(136, 314, 182, 104, 30, SURF, RULE) + icon(227, 344, 32, "carbs", MEAL, 1.9) + T(227, 388, "Log carbs", 31, INK, 650)
    return body + pages(1)

# Question 4: after tapping the X.
def ended(undo):
    "A: just the message, closes by itself. B: the message and Undo, stays until he acts or swipes back."
    dy = 22 if not undo else 0
    x = btn(R-46, 66+dy, 92, 92, 46, BLUE) + icon(R, 112+dy, 52, "cross", "#0A1526", 2.6)
    body = header("live") + x + T(R, 210+dy, "Pre-bolus ended", 42, INK)
    if undo:
        body += T(R, 262, "3.08 U", 31, META, 400, "middle", NUM) + btn(77, 310, 300, 90, 45, BLUE) + T(R, 357, "Undo", 34, "#0A1526")
    return body

# Question 5: the units screen at Finish, after the carbs keypad.
def strip(name, screens):
    "The whole flow, in order, one row."
    n = len(screens)
    shoot(name, 30 + n*530, 640, "".join(f'<g transform="translate({30+i*530} 70) scale(1.1)">{disc(x)}</g>' + T(30+i*530+250, 36, c, 30, CAPC) for i, (x, c) in enumerate(screens)))

# Build question: Cancel bolus in a block.
def running(w):
    "Bolus running: Cancel bolus in the Bolus block, blocks w wide."
    g = 10; x0 = R - w - g/2; x1 = R + g/2
    body = header("live") + reading(R, 66, 78, "live") + IOB31(126) + T(R, 168, "3.20 U bolus sent", 31, META)
    body += btn(x0, 200, w, 104, 30, LOW) + icon(x0 + w/2, 230, 30, "cross", "#1F0A08", 2.4) + T(x0 + w/2, 274, "Cancel bolus", 31, "#1F0A08", 650)
    body += btn(x1, 200, w, 104, 30, "#14120F", RULE) + clock(x1 + w/2, 230, 32, "#7A736A") + T(x1 + w/2, 274, "Pre-bolus", 31, "#7A736A", 650)
    body += btn(R - w/2, 314, w, 104, 30, SURF, RULE) + icon(R, 344, 32, "carbs", MEAL, 1.9) + T(R, 388, "Log carbs", 31, INK, 650)
    return body + pages(1)

if __name__ == "__main__":
    pair("q1-start", start_three(), start_split(), "A. Its own button", "B. Beside Bolus")
    pair("q1b-same", same_stacked(), same_beside(), "A. Icon over word", "B. Icon beside word")
    pair("q1c-star", star_row(), star_top(), "A. Bolus wider in the top row", "B. Bolus alone on top")
    pair("q1d-roomy", star_top(), star_roomy(), "B as drawn", "B with room")
    pair("q1e-centred", star_roomy(), star_centred(), "As drawn", "Centred")
    pair("q1f-smaller", star_small(31), star_small(28), "31 px, the floor", "28 px")
    pair("q2-opens", units("Pre-bolus", "Target 80", "3.08"), target_pad(), "A. Straight to the units", "B. Type the target first")
    pair("q3-pending", pending_block(), pending_line(), "A. Tap it to end it", "B. Finish only")
    pair("q4-ended", ended(False), ended(True), "A. Just the message", "B. With Undo")
    pair("q5-finish", units("Finish", "45 g", "2.92"), units("Finish", "45 g, Pre-bolus −3.08", "2.92"), "A. Just the units", "B. Says what it took off")
    strip("flow", [(same_stacked(), "1. Actions"), (units("Pre-bolus", "Target 80", "3.08"), "2. Pre-bolus"), (pending_block(), "3. Waiting"),
                   (ended(True), "4. After the X"), (units("Finish", "45 g, Pre-bolus −3.08", "2.92"), "5. Finish")])
    pair("b1-cancel", running(182), running(200), "A. Blocks as locked", "B. Blocks 18 px wider")
