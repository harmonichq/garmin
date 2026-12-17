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
    var held as Number or Null = null;   // the key under the finger, 0 to 11, or 12 for Next or Log

    function initialize(kind as Symbol, entry as Entry) {
        View.initialize();
        self.kind = kind;
        self.entry = entry;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        var r = [[0, PAD_DONE_Y, 454, 78]] as Array<[Number, Number, Number, Number]>;
        for (var i = 0; i < 12; i++) {
            r.add([KEY_X[i % 3] as Number, keyTop(i / 3), KEY_W[i % 3] as Number, 66]);
        }
        setLayout(Press.zones(r));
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
            var h = held == i;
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
                Draw.text(dc, cx, y + 35.5, t, f, Draw.held(Draw.INK, h));
            }
        }
        var h = held == 12;
        var d = h ? Draw.HELD_DROP : 0;
        Draw.bitmap(dc, 0, PAD_DONE_Y + d, log ? (h ? Rez.Drawables.BarTealHeld : Rez.Drawables.BarTeal)
                                            : h ? Rez.Drawables.BarBlueHeld : Rez.Drawables.BarBlue);
        Draw.text(dc, Draw.R, 410 + d, log ? "Log" : "Next", Draw.words(34), Draw.held(log ? Draw.ON_TEAL : Draw.ON_BLUE, h));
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

    // The watch's touch-down on a control: see Press.
    function onSelectable(event as WatchUi.SelectableEvent) as Boolean {
        var t = Press.at(event);
        press(t[0], t[1], t[2]);
        return false;
    }

    // A finger down, moving or lifting: the key under it looks held.
    function onDrag(event as WatchUi.DragEvent) as Boolean {
        var p = event.getCoordinates();
        press(p[0], p[1], event.getType() != WatchUi.DRAG_TYPE_STOP);
        return false;
    }

    function press(x as Number, y as Number, down as Boolean) as Void {
        var h = down && !_done ? key(x, y) : null;
        if (h != _view.held) {
            _view.held = h;
            WatchUi.requestUpdate();
        }
    }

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

// Bolus's second step: the units for the carbs, adjusted, then Deliver.
class UnitsView extends WatchUi.View {
    var entry as Entry;
    var dose as Dose;
    var held as Symbol or Null = null;   // :minus, :plus or :deliver, under the finger

    function initialize(entry as Entry, dose as Dose) {
        View.initialize();
        self.entry = entry;
        self.dose = dose;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        setLayout(Press.zones([[28, 150, 88, 88], [338, 150, 88, 88], [77, 310, 300, 92]]));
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

    // The watch's touch-down on a control: see Press.
    function onSelectable(event as WatchUi.SelectableEvent) as Boolean {
        var t = Press.at(event);
        press(t[0], t[1], t[2]);
        return false;
    }

    // A finger down, moving or lifting: the button under it looks held.
    function onDrag(event as WatchUi.DragEvent) as Boolean {
        var p = event.getCoordinates();
        press(p[0], p[1], event.getType() != WatchUi.DRAG_TYPE_STOP);
        return false;
    }

    function press(x as Number, y as Number, down as Boolean) as Void {
        var h = down && !_done ? button(x, y) : null;
        if (h != _view.held) {
            _view.held = h;
            WatchUi.requestUpdate();
        }
    }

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
