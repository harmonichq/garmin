import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

const KEYS = "123456789+0<";
const KEY_X = [0, 171, 285];
const KEY_W = [169, 112, 169];
const KEY_CX = [115, 227, 339];
// Number keys 66 px tall, Next and Log 78 px (design: Tokens).
const PAD_DONE_Y = 376;
const KEY_H = 67;   // a key's picture's height (tools/lit.py)
// The units' width between the - and + buttons (x 116 to 338), less 8 px each side.
const UNITS_ROOM = 206;

function keyTop(row as Number) as Number { return (102 + row * 68.5 + 0.5).toNumber(); }

// Opens a keypad over Actions, or in place of the units screen when going back to it.
function openPad(kind as Symbol, entry as Entry, push as Boolean) as PadView {
    var v = new PadView(kind, entry);
    if (push) { WatchUi.pushView(v, new PadDelegate(v), WatchUi.SLIDE_LEFT); }
    else { WatchUi.switchToView(v, new PadDelegate(v), WatchUi.SLIDE_RIGHT); }
    return v;
}

// Bolus's first step, and Log carbs: type the carbs. Its still parts (the glow, the
// title, the keys and Next or Log) are drawn once into a picture; each draw puts that
// picture on screen, then the carbs typed and a held key on top. The watch draws the
// keypad several times while it slides in, so those draws are copies (docs/performance.md,
// rule 13). Its pictures are let go when it closes.
class PadView extends WatchUi.View {
    var kind as Symbol;   // :bolus, :finish (a waiting pre-bolus's) or :log
    var entry as Entry;
    var held as Number or Null = null;   // the key shown held after a tap, 0 to 11, or 12 for Next or Log

    private var _face as Graphics.BufferedBitmap or Null = null;

    function initialize(kind as Symbol, entry as Entry) {
        View.initialize();
        self.kind = kind;
        self.entry = entry;
    }

    function onHide() as Void {
        _face = null;
        Draw.release(Draw.padPictures());
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var face = face();
        if (face != null) {
            dc.drawBitmap(0, 0, face);
        } else {
            still(dc);
        }
        Draw.text(dc, Draw.R, 73, entry.text(), Draw.nums(54), Draw.INK);
        var h = held;
        if (h != null) {
            // The key drops 2 px: the screen behind it is put back first, so none of the
            // key it covers shows past its edges.
            if (h == 12) {
                Draw.under(dc, Status.IN_RANGE, 0, PAD_DONE_Y, 454, 454 - PAD_DONE_Y);
                bar(dc, true);
            } else {
                var col = h % 3;
                Draw.under(dc, Status.IN_RANGE, KEY_X[col] as Number, keyTop(h / 3), KEY_W[col] as Number, KEY_H + Draw.HELD_DROP);
                key(dc, h, true);
            }
        }
    }

    // The still parts, into a picture made once; null with no room for it.
    private function face() as Graphics.BufferedBitmap or Null {
        var f = _face;
        if (f == null) {
            try {
                f = Graphics.createBufferedBitmap({:width => 454, :height => 454}).get() as Graphics.BufferedBitmap or Null;
            } catch (e) {
                f = null;
            }
            if (f != null) {
                still(f.getDc());
                _face = f;
            }
        }
        return f;
    }

    private function still(dc as Graphics.Dc) as Void {
        var log = kind == :log;
        Draw.top(dc, Status.IN_RANGE);
        Draw.text(dc, Draw.R, 28, log ? "Log carbs" : kind == :finish ? "Finish" : "Bolus", Draw.words(31), log ? Draw.MEAL : Draw.META);
        dc.setAntiAlias(true);
        for (var i = 0; i < 12; i++) { key(dc, i, false); }
        bar(dc, false);
    }

    // Key i, held or not.
    private function key(dc as Graphics.Dc, i as Number, h as Boolean) as Void {
        var col = i % 3;
        var y = keyTop(i / 3);
        var x = KEY_X[col] as Number;
        var w = KEY_W[col] as Number;
        var cx = KEY_CX[col] as Number;
        var t = KEYS.substring(i, i + 1) as String;
        if (h) { y += Draw.HELD_DROP; }
        var dark = t.equals("+") || t.equals("<");
        Draw.bitmap(dc, x, y, dark ? (h ? Rez.Drawables.KeyDark169Held : Rez.Drawables.KeyDark169)
                            : w == 112 ? (h ? Rez.Drawables.Key112Held : Rez.Drawables.Key112)
                            : h ? Rez.Drawables.Key169Held : Rez.Drawables.Key169);
        if (t.equals("<")) {
            var by = y + 33;
            Draw.pen(dc, Draw.held(Draw.INK, h));
            dc.fillPolygon([[cx - 21, by], [cx - 9, by - 13], [cx + 19, by - 13], [cx + 19, by + 13], [cx - 9, by + 13]]);
            Draw.pen(dc, Draw.held(0x17191C, h));
            Draw.line(dc, cx, by - 5, cx + 10, by + 5, 3);
            Draw.line(dc, cx + 10, by - 5, cx, by + 5, 3);
        } else {
            Draw.text(dc, cx, y + 35.5, t, Draw.nums(46), Draw.held(Draw.INK, h));
        }
    }

    // Next or Log, held or not.
    private function bar(dc as Graphics.Dc, h as Boolean) as Void {
        var log = kind == :log;
        var d = h ? Draw.HELD_DROP : 0;
        Draw.bitmap(dc, 0, PAD_DONE_Y + d, log ? (h ? Rez.Drawables.BarTealHeld : Rez.Drawables.BarTeal)
                                            : h ? Rez.Drawables.BarBlueHeld : Rez.Drawables.BarBlue);
        Draw.text(dc, Draw.R, 410 + d, log ? "Log" : "Next", Draw.words(34), Draw.held(log ? Draw.ON_TEAL : Draw.ON_BLUE, h));
    }
}

class PadDelegate extends WatchUi.BehaviorDelegate {
    var flash as Flash;
    var opened as ResultView or Null = null;   // the wait Next or Log opened

    private var _view as PadView;
    private var _done as Boolean = false;    // Next or Log was tapped

    function initialize(view as PadView) {
        BehaviorDelegate.initialize();
        flash = new Flash(method(:hold), method(:tap));
        _view = view;
    }

    // Swipes do not turn pages here.
    function onNextPage() as Boolean { return true; }

    function onPreviousPage() as Boolean { return true; }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var p = event.getCoordinates();
        touch(p[0], p[1]);
        return true;
    }

    // A tap: the control under it shows held for a moment, then the tap acts (see Flash).
    function touch(x as Number, y as Number) as Void { flash.tap(_done ? null : key(x, y), x, y); }

    function hold(id as Object or Null) as Void { _view.held = id as Number or Null; }

    // The key at (x, y): 0 to 11 along the rows, 12 for Next or Log, null above the keys.
    private function key(x as Number, y as Number) as Number or Null {
        if (y >= PAD_DONE_Y) { return 12; }
        if (y < keyTop(0)) { return null; }
        var row = 3;
        while (row > 0 && y < keyTop(row)) { row -= 1; }
        return row * 3 + (x < 170 ? 0 : x < 284 ? 1 : 2);
    }

    function tap(x as Number, y as Number) as Boolean {
        if (_done) { return true; }
        var entry = _view.entry;
        if (y >= PAD_DONE_Y) {
            var grams = entry.grams();
            if (_view.kind == :log) {
                if (grams == 0) { return true; }
                _done = true;
                var a = new Ask(:logging);
                a.grams = grams;
                opened = openResult(a, false);
            } else {
                // No carbs is a correction alone.
                _done = true;
                var q = new Ask(:quoting);
                q.grams = grams;
                var v = openResult(q, false);
                v.entry = entry;
                v.padKind = _view.kind;
                opened = v;
            }
            return true;
        }
        var i = key(x, y);
        if (i == null) { return true; }
        entry.press(KEYS.substring(i, i + 1) as String);
        WatchUi.requestUpdate();
        return true;
    }
}

// Bolus's second step: the units for the carbs, adjusted, then Deliver. Also Pre-bolus's
// only step, with its target in place of the carbs, and Finish's second, with what it
// took off for the pre-bolus.
class UnitsView extends WatchUi.View {
    var entry as Entry or Null;   // the carbs typed; none for a pre-bolus
    var dose as Dose;
    var quote as Ask;             // the quote these units came from
    var held as Symbol or Null = null;   // :minus, :plus or :deliver, shown held after a tap

    function initialize(entry as Entry or Null, dose as Dose, quote as Ask) {
        View.initialize();
        self.entry = entry;
        self.dose = dose;
        self.quote = quote;
    }

    function grams() as Number { return entry == null ? 0 : (entry as Entry).grams(); }

    // Its pictures are let go when it closes.
    function onHide() as Void { Draw.release(Draw.unitsPictures()); }

    function onUpdate(dc as Graphics.Dc) as Void {
        Draw.top(dc, Status.IN_RANGE);
        var f = Draw.words(31);
        var pre = quote.pre;
        Draw.text(dc, Draw.R, 50, pre == :preBolus ? "Pre-bolus" : pre == :finish ? "Finish" : "Bolus", f, Draw.META);
        var line = pre == :preBolus ? "Target " + quote.target
                 : pre == :finish ? grams() + " g, Pre-bolus −" + Status.hundredths(quote.takenOff) : grams() + " g";
        Draw.text(dc, Draw.R, 98, line, f, Draw.INK);
        // From 10 U, two decimals are wider than the room between - and +: the number
        // is drawn smaller to fit it.
        var s = dose.text();
        var px = 112;
        var w = dc.getTextWidthInPixels(s, Draw.nums(px));
        if (w > UNITS_ROOM) { px = px * UNITS_ROOM / w; }
        Draw.text(dc, Draw.R, 196, s, Draw.nums(px), Draw.INK);
        Draw.text(dc, Draw.R, 264, "units", f, Draw.META);
        for (var k = 0; k < 2; k++) {
            var x = k == 0 ? 72 : 382;
            var h = held == (k == 0 ? :minus : :plus);
            var d = h ? Draw.HELD_DROP : 0;
            Draw.button(dc, x - 44, 150 + d, h ? Rez.Drawables.B88x88SurfHeld : Rez.Drawables.B88x88Surf);
            Draw.pen(dc, Draw.held(Draw.INK, h));
            Draw.line(dc, x - 14, 194 + d, x + 14, 194 + d, 5);
            if (k == 1) { Draw.line(dc, x, 180 + d, x, 208 + d, 5); }
        }
        var h = held == :deliver;
        var d = h ? Draw.HELD_DROP : 0;
        Draw.button(dc, 77, 310 + d, h ? Rez.Drawables.B300x92BlueHeld : Rez.Drawables.B300x92Blue);
        Draw.text(dc, Draw.R, 358 + d, "Deliver", Draw.words(36), Draw.held(Draw.ON_BLUE, h));
    }
}

class UnitsDelegate extends WatchUi.BehaviorDelegate {
    var flash as Flash;
    private var _view as UnitsView;
    private var _done as Boolean = false;   // Deliver was tapped

    function initialize(view as UnitsView) {
        BehaviorDelegate.initialize();
        flash = new Flash(method(:hold), method(:tap));
        _view = view;
    }

    function onNextPage() as Boolean { return true; }

    function onPreviousPage() as Boolean { return true; }

    // Back goes to the carbs, as typed; from Pre-bolus, to Actions.
    function onBack() as Boolean {
        if (_done) { return true; }
        var entry = _view.entry;
        if (entry == null) { WatchUi.popView(WatchUi.SLIDE_RIGHT); }
        else { openPad(_view.quote.pre == :finish ? :finish : :bolus, entry, false); }
        return true;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var p = event.getCoordinates();
        touch(p[0], p[1]);
        return true;
    }

    // A tap: the control under it shows held for a moment, then the tap acts (see Flash).
    function touch(x as Number, y as Number) as Void { flash.tap(_done ? null : button(x, y), x, y); }

    function hold(id as Object or Null) as Void { _view.held = id as Symbol or Null; }

    // The button at (x, y): :minus, :plus, :deliver or null.
    private function button(x as Number, y as Number) as Symbol or Null {
        if (y >= 140 && y <= 248 && x <= 126) { return :minus; }
        if (y >= 140 && y <= 248 && x >= 328) { return :plus; }
        if (y >= 310 && y <= 402 && x >= 77 && x <= 377) { return :deliver; }
        return null;
    }

    function tap(x as Number, y as Number) as Boolean {
        if (_done) { return true; }
        var dose = _view.dose;
        var b = button(x, y);
        if (b == :minus) {
            dose.minus();
        } else if (b == :plus) {
            dose.plus();
        } else if (b == :deliver) {
            if (!bolusOffered()) {
                // A bolus showed up since Bolus was tapped: Actions shows what to do now.
                _done = true;
                WatchUi.popView(WatchUi.SLIDE_RIGHT);
            } else if (dose.deliverable()) {
                _done = true;
                var q = _view.quote;
                var a = new Ask(:sending);
                a.hundredths = dose.hundredths();
                a.grams = _view.grams();
                a.pre = q.pre;
                a.target = q.target;
                a.belowTarget = q.belowTarget;
                a.preBolusId = q.preBolusId;
                a.takenOff = q.takenOff;
                openResult(a, false);
            }
            return true;
        } else {
            return true;
        }
        WatchUi.requestUpdate();
        return true;
    }
}
