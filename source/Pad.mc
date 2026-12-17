import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

const KEYS = "123456789+0<";
const KEY_X = [0, 171, 285];
const KEY_W = [169, 112, 169];
const KEY_CX = [115, 227, 339];
// Number keys 66 px tall, Next and Log 78 px (design: Tokens).
const PAD_DONE_Y = 376;

function keyTop(row as Number) as Number { return (102 + row * 68.5 + 0.5).toNumber(); }

// Opens a keypad over Actions, or in place of the units screen when going back to it.
function openPad(kind as Symbol, entry as Entry, push as Boolean) as PadView {
    var v = new PadView(kind, entry);
    if (push) { WatchUi.pushView(v, new PadDelegate(v), WatchUi.SLIDE_LEFT); }
    else { WatchUi.switchToView(v, new PadDelegate(v), WatchUi.SLIDE_RIGHT); }
    return v;
}

// Bolus's first step, and Log carbs: type the carbs.
class PadView extends WatchUi.View {
    var kind as Symbol;   // :bolus or :log
    var entry as Entry;

    function initialize(kind as Symbol, entry as Entry) {
        View.initialize();
        self.kind = kind;
        self.entry = entry;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var log = kind == :log;
        Draw.top(dc, Status.IN_RANGE);
        Draw.text(dc, Draw.R, 28, log ? "Log carbs" : "Bolus", Draw.words(31), log ? Draw.MEAL : Draw.META);
        Draw.text(dc, Draw.R, 73, entry.text(), Draw.nums(54), Draw.INK);
        dc.setAntiAlias(true);
        var f = Draw.nums(46);
        for (var i = 0; i < 12; i++) {
            var col = i % 3;
            var y = keyTop(i / 3);
            var x = KEY_X[col] as Number;
            var w = KEY_W[col] as Number;
            var cx = KEY_CX[col] as Number;
            var t = KEYS.substring(i, i + 1) as String;
            var lit = t.equals("+") || t.equals("<") ? Draw.KEY_DARK : Draw.KEY;
            dc.setFill(Draw.gradient(lit, 67));
            dc.fillRoundedRectangle(x, y, w, 66.5, 5);
            Draw.pen(dc, Draw.mix(lit[0], 0xFFFFFF, 0.22));
            dc.setPenWidth(1.5);
            dc.drawLine(x + 4, y + 1, x + w - 4, y + 1);
            if (t.equals("<")) {
                var by = y + 33;
                Draw.pen(dc, Draw.INK);
                dc.fillPolygon([[cx - 21, by], [cx - 9, by - 13], [cx + 19, by - 13], [cx + 19, by + 13], [cx - 9, by + 13]]);
                Draw.pen(dc, 0x17191C);
                Draw.line(dc, cx, by - 5, cx + 10, by + 5, 3);
                Draw.line(dc, cx + 10, by - 5, cx, by + 5, 3);
            } else {
                Draw.text(dc, cx, y + 35.5, t, f, Draw.INK);
            }
        }
        var lit = log ? Draw.LIT_TEAL : Draw.LIT_BLUE;
        dc.setFill(Draw.gradient(lit, 78));
        dc.fillRectangle(0, PAD_DONE_Y, 454, 78);
        Draw.pen(dc, Draw.mix(lit[0], 0xFFFFFF, 0.8));
        dc.setPenWidth(2);
        dc.drawLine(70, PAD_DONE_Y + 1, 384, PAD_DONE_Y + 1);
        Draw.text(dc, Draw.R, 410, log ? "Log" : "Next", Draw.words(34), log ? Draw.ON_TEAL : Draw.ON_BLUE);
    }
}

class PadDelegate extends WatchUi.BehaviorDelegate {
    var opened as ResultView or Null = null;   // the wait Next or Log opened

    private var _view as PadView;
    private var _done as Boolean = false;    // Next or Log was tapped

    function initialize(view as PadView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    // Swipes do not turn pages here.
    function onNextPage() as Boolean { return true; }

    function onPreviousPage() as Boolean { return true; }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var p = event.getCoordinates();
        return tap(p[0], p[1]);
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
                opened = v;
            }
            return true;
        }
        if (y < keyTop(0)) { return true; }
        var row = 3;
        while (row > 0 && y < keyTop(row)) { row -= 1; }
        var col = x < 170 ? 0 : x < 284 ? 1 : 2;
        var i = row * 3 + col;
        entry.press(KEYS.substring(i, i + 1) as String);
        WatchUi.requestUpdate();
        return true;
    }
}

// Bolus's second step: the units for the carbs, adjusted, then Deliver.
class UnitsView extends WatchUi.View {
    var entry as Entry;
    var dose as Dose;

    function initialize(entry as Entry, dose as Dose) {
        View.initialize();
        self.entry = entry;
        self.dose = dose;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        Draw.top(dc, Status.IN_RANGE);
        var f = Draw.words(31);
        Draw.text(dc, Draw.R, 50, "Bolus", f, Draw.META);
        Draw.text(dc, Draw.R, 98, entry.grams() + " g", f, Draw.INK);
        Draw.text(dc, Draw.R, 196, dose.text(), Draw.nums(112), Draw.INK);
        Draw.text(dc, Draw.R, 264, "units", f, Draw.META);
        for (var k = 0; k < 2; k++) {
            var x = k == 0 ? 72 : 382;
            Draw.button(dc, x - 44, 150, 88, 88, 44, Draw.LIT_SURF);
            Draw.pen(dc, Draw.INK);
            Draw.line(dc, x - 14, 194, x + 14, 194, 5);
            if (k == 1) { Draw.line(dc, x, 180, x, 208, 5); }
        }
        Draw.button(dc, 77, 310, 300, 92, 46, Draw.LIT_BLUE);
        Draw.text(dc, Draw.R, 358, "Deliver", Draw.words(36), Draw.ON_BLUE);
    }
}

class UnitsDelegate extends WatchUi.BehaviorDelegate {
    private var _view as UnitsView;
    private var _done as Boolean = false;   // Deliver was tapped

    function initialize(view as UnitsView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() as Boolean { return true; }

    function onPreviousPage() as Boolean { return true; }

    // Back goes to the carbs, as typed.
    function onBack() as Boolean {
        if (!_done) { openPad(:bolus, _view.entry, false); }
        return true;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var p = event.getCoordinates();
        return tap(p[0], p[1]);
    }

    function tap(x as Number, y as Number) as Boolean {
        if (_done) { return true; }
        var dose = _view.dose;
        if (y >= 140 && y <= 248 && x <= 126) {
            dose.minus();
        } else if (y >= 140 && y <= 248 && x >= 328) {
            dose.plus();
        } else if (y >= 310 && y <= 402 && x >= 77 && x <= 377) {
            if (!bolusOffered()) {
                // A bolus showed up since Bolus was tapped: Actions shows what to do now.
                _done = true;
                WatchUi.popView(WatchUi.SLIDE_RIGHT);
            } else if (dose.deliverable()) {
                _done = true;
                var a = new Ask(:sending);
                a.tenths = dose.tenths();
                a.grams = _view.entry.grams();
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
