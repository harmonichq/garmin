import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

const KEYS = "123456789+0<";
const KEY_X = [0, 171, 285];
const KEY_W = [169, 112, 169];
const KEY_CX = [115, 227, 339];
// Number keys 66 px tall, Next and Log 78 px (design: Tokens).
const PAD_DONE_Y = 376;
const MOST_CARBS = 999;   // the most the phone's Log carbs takes
const NAME_W = 220;  // a candy's name, with its chevron inside the round edge
const KEY_H = 67;   // a key's picture's height (tools/lit.py)

function keyTop(row as Number) as Number { return (102 + row * 68.5 + 0.5).toNumber(); }

// Opens a keypad over the home screen, or in place of the screen after it. entry: the
// carbs typed so far. dose: the one it types over, for :units and :needed.
function openPad(kind as Symbol, entry as Entry or Null, dose as Dose or Null, push as Boolean) as PadView {
    var v = new PadView(kind, entry, dose);
    if (push) { WatchUi.pushView(v, new PadDelegate(v), WatchUi.SLIDE_LEFT); }
    else { WatchUi.switchToView(v, new PadDelegate(v), WatchUi.SLIDE_RIGHT); }
    return v;
}

// The keypad: a bolus's or a Finish's carbs, Log carbs, Carbs needed typed over, or a
// dose's units. With candies from the phone, Log carbs counts the one chosen, the default
// first, or takes Grams; a tap at the top opens the list (CandyList.mc). Its still parts (the glow, the keys and the bar under them) are drawn
// once into a picture; each draw puts that picture on screen, then the amount typed and a
// held key on top. The watch draws the keypad several times while it slides in, so those
// draws are copies (docs/performance.md, rule 13). Its pictures are let go when it closes.
class PadView extends WatchUi.View {
    var kind as Symbol;   // :bolus, :finish (a waiting pre-bolus's), :log, :needed or :units
    var entry as Entry or UnitsEntry;
    var dose as Dose or Null;
    var silent as Boolean = false;       // the phone gave no dose for these carbs
    var held as Number or Null = null;   // the key shown held after a tap, 0 to 11, 12 for the bar, 13 for Pre-bolus, 14 for the list

    var candies as Array<Candy> = [];     // Log carbs' choices beside Grams; with none it is Grams alone
    var candy as Candy or Null = null;    // the one counted, or null for Grams
    var listed as Boolean = false;        // the list is over it, so it takes no tap

    private var _face as Graphics.BufferedBitmap or Null = null;

    function initialize(kind as Symbol, entry as Entry or Null, dose as Dose or Null) {
        View.initialize();
        self.kind = kind;
        self.dose = dose;
        if (kind == :units) {
            var u = new UnitsEntry();
            u.start((dose as Dose).amount());
            self.entry = u;
        } else {
            var e = entry == null ? new Entry() : entry;
            if (kind == :needed) { e.start((dose as Dose).amount()); }
            self.entry = e;
        }
        if (kind == :log) {
            candies = phone().snapshot().candies;
            if (candies.size() > 0) { choose(candies[0]); }
        }
    }

    // Counts this candy, or Grams for null, for this entry only. Another choice clears
    // what is typed, which counted something else.
    function choose(c as Candy or Null) as Void {
        if (c == candy) { return; }
        candy = c;
        var e = new Entry();
        e.counts = c != null;
        entry = e;
    }

    // The carbs the bar logs or asks a dose for.
    function grams() as Number {
        var n = (entry as Entry).grams();
        return candy == null ? n : (candy as Candy).grams(n);
    }

    // Pre-bolus stands on Bolus's keypad until a number is typed.
    function offersPreBolus() as Boolean {
        var e = entry;
        return kind == :bolus && e instanceof Entry && e.empty();
    }

    // Whether the bar takes a tap. No carbs is a correction alone.
    function ready() as Boolean {
        var e = entry;
        if (e instanceof UnitsEntry) { return e.hundredths() >= Dose.MIN_HUNDREDTHS && e.hundredths() <= Dose.MAX_HUNDREDTHS; }
        if (candy != null && grams() > MOST_CARBS) { return false; }
        return kind == :bolus || kind == :finish || (grams() > 0 && (kind == :log || phone().snapshot().heard));
    }

    private function teal() as Boolean { return kind == :log || kind == :needed; }

    function onShow() as Void { listed = false; }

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
        top(dc);
        if (!ready() || candies.size() > 0) { bar(dc, false, !ready()); }
        var h = held;
        if (h != null) {
            // The key drops 2 px: the screen behind it is put back first, so none of the
            // key it covers shows past its edges.
            if (h == 12) {
                Draw.uncover(dc, Status.IN_RANGE, 0, PAD_DONE_Y, 454, 454 - PAD_DONE_Y);
                bar(dc, true, false);
            } else if (h < 12) {
                var col = h % 3;
                Draw.uncover(dc, Status.IN_RANGE, KEY_X[col] as Number, keyTop(h / 3), KEY_W[col] as Number, KEY_H + Draw.HELD_DROP);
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
        Draw.top(dc, Status.IN_RANGE);
        dc.setAntiAlias(true);
        for (var i = 0; i < 12; i++) { key(dc, i, false); }
        bar(dc, false, false);
    }

    // The title and the amount typed, or Pre-bolus in its place.
    private function top(dc as Graphics.Dc) as Void {
        var f = Draw.words(31);
        if (candies.size() > 0) {
            var c = candy;
            var tint = Draw.held(Draw.MEAL, held == 14);
            var name = Draw.cut(dc, c == null ? GRAMS : c.name, f, NAME_W);
            var w = dc.getTextWidthInPixels(name, f);
            Draw.text(dc, Draw.R, 36, (entry as Entry).text(), Draw.nums(46), Draw.INK);
            Draw.textAt(dc, Draw.R - (w + 30) / 2, 77, name, f, tint);
            Draw.sign(dc, Draw.R + (w + 30) / 2 - 10, 78, Draw.MORE, tint);
            return;
        }
        var words = kind == :log ? "Log carbs" : kind == :units ? "Units" : kind == :finish ? "Finish" : "Bolus";
        var c = kind == :log ? Draw.MEAL : Draw.META;
        if (kind == :needed) {
            var a = (dose as Dose).asked as CarbsNeeded;
            words = a.lowIn > 0 ? "Low in " + a.minutesLeft(phone().snapshot().now) + "m" : "Low now";
            c = Draw.LOW;
        } else if (silent) {
            words = "No answer";
            c = Draw.WARN;
        }
        Draw.text(dc, Draw.R, 28, words, f, c);
        if (offersPreBolus()) {
            var on = canPreBolus();
            var h = held == 13;
            var d = h ? Draw.HELD_DROP : 0;
            Draw.pen(dc, Draw.held(on ? Draw.BLUE : Draw.OFF, h));
            dc.fillRoundedRectangle(126, 48 + d, 202, 48, 24);
            Draw.pen(dc, Draw.held(on ? 0x1B2C46 : 0x14120F, h));
            dc.fillRoundedRectangle(128, 50 + d, 198, 44, 22);
            Draw.sign(dc, 152, 72 + d, Draw.CLOCK_28, Draw.held(on ? Draw.BLUE : Draw.OFF, h));
            Draw.textAt(dc, 174, 73 + d, "Pre-bolus", f, Draw.held(on ? Draw.INK : Draw.OFF, h));
            return;
        }
        var e = entry;
        var over = e instanceof UnitsEntry && e.hundredths() > Dose.MAX_HUNDREDTHS;
        Draw.text(dc, Draw.R, 73, e.text(), Draw.nums(54), over ? Draw.LOW : Draw.INK);
    }

    // A pre-bolus needs a reading.
    function canPreBolus() as Boolean { return new Status(phone().snapshot()).level() != Status.NONE; }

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
            Draw.sign(dc, cx + 5, by, Draw.DELETE, Draw.held(0x17191C, h));
        } else if (kind == :units && t.equals("+")) {
            Draw.pen(dc, Draw.held(Draw.INK, h));
            dc.fillCircle(cx, y + 35, 5);
        } else {
            Draw.text(dc, cx, y + 35.5, t, Draw.nums(46), Draw.held(Draw.INK, h));
        }
    }

    // The bar under the keys, held or not, or dark while it takes no tap.
    private function bar(dc as Graphics.Dc, h as Boolean, off as Boolean) as Void {
        var teal = teal();
        var d = h ? Draw.HELD_DROP : 0;
        Draw.bitmap(dc, 0, PAD_DONE_Y + d, teal ? (off ? Rez.Drawables.BarTealOff : h ? Rez.Drawables.BarTealHeld : Rez.Drawables.BarTeal)
                                                : off ? Rez.Drawables.BarBlueOff : h ? Rez.Drawables.BarBlueHeld : Rez.Drawables.BarBlue);
        Draw.text(dc, Draw.R, 410 + d, kind == :log ? (candies.size() > 0 && grams() > 0 ? "Log " + grams() + " g" : "Log") : kind == :needed ? "Log carbs" : kind == :units ? "Done" : "Next",
                  Draw.words(34), Draw.held(teal ? Draw.ON_TEAL : Draw.ON_BLUE, h));
    }
}

class PadDelegate extends WatchUi.BehaviorDelegate {
    var flash as Flash;
    var opened as WatchUi.View or Null = null;   // the screen that took this one's place

    private var _view as PadView;

    function initialize(view as PadView) {
        BehaviorDelegate.initialize();
        flash = new Flash(method(:hold), method(:tap));
        _view = view;
    }

    // Back from typing over a dose goes to it, unchanged.
    function onBack() as Boolean {
        if (opened != null) { return true; }
        if (_view.dose == null) { return false; }
        opened = openDose(_view.dose as Dose, false);
        return true;
    }

    function onNextPage() as Boolean { return true; }

    function onPreviousPage() as Boolean { return true; }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var p = event.getCoordinates();
        touch(p[0], p[1]);
        return true;
    }

    // A tap: the control under it shows held for a moment, then the tap acts (see Flash).
    function touch(x as Number, y as Number) as Void { flash.tap(opened != null || _view.listed ? null : key(x, y), x, y); }

    function hold(id as Object or Null) as Void { _view.held = id as Number or Null; }

    // What takes a tap at (x, y): a key, 0 to 11 along the rows, 12 for the bar, 13 for
    // Pre-bolus, 14 for the list of candies, or null.
    private function key(x as Number, y as Number) as Number or Null {
        if (y >= PAD_DONE_Y) { return _view.ready() ? 12 : null; }
        if (y < keyTop(0)) {
            if (_view.candies.size() > 0) { return 14; }
            return _view.offersPreBolus() && _view.canPreBolus() && y >= 42 && x >= 116 && x <= 338 ? 13 : null;
        }
        var row = 3;
        while (row > 0 && y < keyTop(row)) { row -= 1; }
        return row * 3 + (x < 170 ? 0 : x < 284 ? 1 : 2);
    }

    function tap(x as Number, y as Number) as Boolean {
        if (opened != null || _view.listed) { return true; }
        var i = key(x, y);
        if (i == null) { return true; }
        if (i == 12) {
            done();
        } else if (i == 13) {
            quote(:preBolus);
        } else if (i == 14) {
            _view.listed = true;
            openCandies(_view);
        } else {
            _view.silent = false;
            _view.entry.press(KEYS.substring(i, i + 1) as String);
            WatchUi.requestUpdate();
        }
        return true;
    }

    // The bar: Next asks for the dose, Log logs, Done puts the units on the dose screen.
    private function done() as Void {
        var e = _view.entry;
        var dose = _view.dose;
        if (e instanceof UnitsEntry) {
            if (e.typed()) { (dose as Dose).type(e.hundredths()); }
            opened = openDose(dose as Dose, false);
        } else if (dose != null) {
            dose.type(e.grams());
            opened = openResult(dose.request(), false);
        } else if (_view.kind == :log) {
            var a = new Ask(:logging);
            a.grams = _view.grams();
            if (_view.candy != null) { a.had = [_view.candy as Candy, e.grams()]; }
            opened = openResult(a, false);
        } else {
            quote(null);
        }
    }

    private function quote(pre as Symbol or Null) as Void {
        var e = _view.entry as Entry;
        var q = new Ask(:quoting);
        q.grams = e.grams();
        q.pre = pre;
        var v = openResult(q, false);
        v.entry = e;
        v.padKind = _view.kind;
        opened = v;
    }
}
