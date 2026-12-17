import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// How long a result that closes by itself stays: Sent, Logged and Canceled.
// The evidence build sets it to 0, which keeps them open.
var closeAfterMs as Number = 2500;

// Starts a request and shows its screen: pushed over Actions, or in place of the keypad
// or units screen that sent it, so a result always returns to Actions.
function openResult(ask as Ask, push as Boolean) as ResultView {
    ask.start();
    var v = new ResultView(ask);
    if (push) { WatchUi.pushView(v, new ResultDelegate(v), WatchUi.SLIDE_LEFT); }
    else { WatchUi.switchToView(v, new ResultDelegate(v), WatchUi.SLIDE_LEFT); }
    return v;
}

// A request on its way and what came of it: Sending, Checking, Canceling, Logging,
// then the result. A result that closes by itself has no button. After Next it waits for
// the quote, then moves on to the units screen, or back to the keypad with no quote.
class ResultView extends WatchUi.View {
    var ask as Ask;
    var entry as Entry or Null = null;          // the carbs typed, while quoting
    var next as WatchUi.View or Null = null;    // where a quote moved this screen on to
    var held as Boolean = false;                // the button is under the finger

    private var _turn as Number = 90;
    private var _spin as Timer.Timer or Null = null;
    private var _close as Timer.Timer or Null = null;
    private var _shown as Boolean = false;

    function initialize(ask as Ask) {
        View.initialize();
        self.ask = ask;
    }

    // Try again and Check again: see Press.
    function onLayout(dc as Graphics.Dc) as Void {
        setLayout(Press.zones([[64, 310, 326, 90]]));
    }

    function onShow() as Void {
        _shown = true;
        ask.onChange = method(:changed);
        settled();
    }

    function onHide() as Void {
        _shown = false;
        stop();
    }

    function changed() as Void {
        settled();
        WatchUi.requestUpdate();
    }

    // "4.5 U" or "20 g".
    function amount() as String {
        var k = ask.kind;
        return k == :quoting || k == :logging || k == :logged || k == :notLogged
            ? ask.grams + " g" : Status.tenths(ask.tenths) + " U";
    }

    // Starts the spinner while waiting, and the closing timer once a result that closes
    // by itself is on screen. Moves on once the quote is in, or back to the keypad.
    private function settled() as Void {
        stop();
        if (!_shown || next != null) { return; }
        var kind = ask.kind;
        if (kind == :quoted) {
            var u = new UnitsView(entry as Entry, new Dose(ask.tenths));
            next = u;
            WatchUi.switchToView(u, new UnitsDelegate(u), WatchUi.SLIDE_LEFT);
        } else if (kind == :quoteNoAnswer) {
            next = openPad(:bolus, entry as Entry, false);
        } else if (kind == :gone) {
            close();
        } else if (ask.waiting()) {
            _spin = new Timer.Timer();
            (_spin as Timer.Timer).start(method(:spin), 80, true);
        } else if (ask.closes() && closeAfterMs > 0) {
            _close = new Timer.Timer();
            (_close as Timer.Timer).start(method(:close), closeAfterMs, false);
        }
    }

    private function stop() as Void {
        if (_spin != null) { (_spin as Timer.Timer).stop(); _spin = null; }
        if (_close != null) { (_close as Timer.Timer).stop(); _close = null; }
    }

    function spin() as Void {
        ask.tick(System.getTimer());
        _turn = (_turn + 336) % 360;
        WatchUi.requestUpdate();
    }

    // Returns to Actions, only while this screen is the one showing.
    function close() as Void {
        stop();
        if (WatchUi.getCurrentView()[0] == self) { WatchUi.popView(WatchUi.SLIDE_RIGHT); }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        Draw.top(dc, Status.IN_RANGE);
        var kind = ask.kind;
        var amount = amount();
        var big = Draw.nums(78);
        var d = held ? Draw.HELD_DROP : 0;
        if (ask.waiting()) {
            var c = kind == :canceling ? Draw.LOW : kind == :logging ? Draw.MEAL : Draw.BLUE;
            dc.setPenWidth(9);
            Draw.pen(dc, 0x2A2F37);
            dc.drawCircle(Draw.R, 154, 52);
            Draw.pen(dc, c);
            dc.drawArc(Draw.R, 154, 52, Graphics.ARC_CLOCKWISE, _turn, _turn - 108);
            for (var k = 0; k < 2; k++) {
                var a = Math.toRadians(_turn - 108 * k);
                dc.fillCircle(Draw.R + 52 * Math.cos(a), 154 - 52 * Math.sin(a), 4.5);
            }
            if (kind == :logging) { Draw.carbs(dc, Draw.R, 154, true, false); }
            else { Draw.drop(dc, Draw.R, 154, 44, c); }
            Draw.text(dc, Draw.R, 256, amount, big, Draw.INK);
            // Waiting for a quote has no word of its own.
            var word = kind == :sending ? "Sending" : kind == :checking ? "Checking" : kind == :canceling ? "Canceling"
                     : kind == :logging ? "Logging" : null;
            if (word != null) { Draw.text(dc, Draw.R, 314, word, Draw.words(32), Draw.META); }
        } else if (kind == :sent || kind == :logged) {
            var teal = kind == :logged;
            Draw.button(dc, Draw.R - 46, 108, teal ? Rez.Drawables.B92x92Teal : Rez.Drawables.B92x92Blue);
            Draw.tick(dc, 108, teal ? Draw.ON_TEAL : Draw.ON_BLUE);
            Draw.text(dc, Draw.R, 256, amount, big, Draw.INK);
            Draw.text(dc, Draw.R, 314, teal ? "Logged" : "Sent to pump", Draw.words(32), Draw.META);
        } else if (kind == :notSent || kind == :notLogged) {
            var log = kind == :notLogged;
            mark(dc, 52, :cross);
            Draw.text(dc, Draw.R, 200, amount, big, Draw.INK);
            Draw.text(dc, Draw.R, log ? 262 : 258, log ? "Not logged" : "Not sent", Draw.words(32), Draw.LOW);
            Draw.button(dc, 77, 310 + d, log ? (held ? Rez.Drawables.B300x90TealHeld : Rez.Drawables.B300x90Teal)
                                             : held ? Rez.Drawables.B300x90BlueHeld : Rez.Drawables.B300x90Blue);
            Draw.text(dc, Draw.R, 357 + d, "Try again", Draw.words(34), Draw.held(log ? Draw.ON_TEAL : Draw.ON_BLUE, held));
        } else if (kind == :noAnswer) {
            mark(dc, 52, :question);
            Draw.text(dc, Draw.R, 200, amount, big, Draw.INK);
            Draw.text(dc, Draw.R, 258, "No answer from pump", Draw.words(32), Draw.WARN);
            Draw.button(dc, 77, 310 + d, held ? Rez.Drawables.B300x90BlueHeld : Rez.Drawables.B300x90Blue);
            Draw.text(dc, Draw.R, 357 + d, "Check again", Draw.words(34), Draw.held(Draw.ON_BLUE, held));
        } else if (kind == :canceled) {
            mark(dc, 96, :cross);
            Draw.text(dc, Draw.R, 240, "Bolus canceled", Draw.words(42), Draw.INK);
            if (ask.delivered != null) {
                var line = Status.thousandths(ask.delivered as Number) + " U of " + Status.tenths(ask.tenths) + " U delivered";
                Draw.text(dc, Draw.R, 298, line, Draw.words(31), Draw.META);
            }
        } else if (kind == :cancelNoAnswer) {
            mark(dc, 62, :bang);
            Draw.text(dc, Draw.R, 205, "Bolus may still be running", Draw.words(35), Draw.INK);
            Draw.text(dc, Draw.R, 258, "No answer from pump", Draw.words(31), Draw.WARN);
            Draw.button(dc, 64, 310 + d, held ? Rez.Drawables.B326x90RedHeld : Rez.Drawables.B326x90Red);
            Draw.text(dc, Draw.R, 357 + d, "Try again", Draw.words(34), Draw.held(Draw.ON_RED, held));
        }
    }

    // The lit circle at the top of a result: a red cross, or an amber ? or !.
    private function mark(dc as Graphics.Dc, y as Number, what as Symbol) as Void {
        if (what == :cross) {
            Draw.button(dc, Draw.R - 46, y, Rez.Drawables.B92x92Red);
            Draw.cross(dc, Draw.R, y + 46, 56, 2.6, Draw.ON_RED);
        } else {
            Draw.button(dc, Draw.R - 46, y, Rez.Drawables.B92x92Amber);
            Draw.text(dc, Draw.R, y + 49, what == :question ? "?" : "!", Draw.words(62), Draw.ON_AMBER);
        }
    }
}

class ResultDelegate extends WatchUi.BehaviorDelegate {
    private var _view as ResultView;

    function initialize(view as ResultView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() as Boolean { return true; }

    function onPreviousPage() as Boolean { return true; }

    // Swiping back does nothing while a request waits.
    function onBack() as Boolean { return _view.ask.waiting(); }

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

    // A finger down, moving or lifting: the button looks held while it is under it.
    function onDrag(event as WatchUi.DragEvent) as Boolean {
        var p = event.getCoordinates();
        press(p[0], p[1], event.getType() != WatchUi.DRAG_TYPE_STOP);
        return false;
    }

    function press(x as Number, y as Number, down as Boolean) as Void {
        var h = down && _view.ask.hasButton() && onButton(x, y);
        if (h != _view.held) {
            _view.held = h;
            WatchUi.requestUpdate();
        }
    }

    private function onButton(x as Number, y as Number) as Boolean {
        return y >= 310 && y <= 400 && x >= 64 && x <= 390;
    }

    function tap(x as Number, y as Number) as Boolean {
        if (onButton(x, y)) { _view.ask.retry(); }
        return true;
    }
}
