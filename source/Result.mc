import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// How long a result that closes by itself stays: Sent, Logged and Canceled.
// The evidence build sets it to 0, which keeps them open.
var closeAfterMs as Number = 2500;

// Starts a request and shows its screen: pushed over the home screen, or in place of the
// keypad or dose screen that sent it, so a result always returns home.
function openResult(ask as Ask, push as Boolean) as ResultView {
    ask.start();
    var v = new ResultView(ask);
    if (push) { WatchUi.pushView(v, new ResultDelegate(v), WatchUi.SLIDE_LEFT); }
    else { WatchUi.switchToView(v, new ResultDelegate(v), WatchUi.SLIDE_LEFT); }
    return v;
}

// A request on its way and what came of it: Sending, Checking, Canceling, Logging,
// then the result. A result that closes by itself has no button. After Next it waits for
// the quote, then moves on to the dose screen, or back to the keypad with no quote.
class ResultView extends WatchUi.View {
    var ask as Ask;
    var entry as Entry = new Entry();           // the carbs typed, while quoting
    var padKind as Symbol = :bolus;             // the keypad the carbs came from
    var next as WatchUi.View or Null = null;    // where a quote moved this screen on to
    var held as Boolean = false;                // the button shows held after a tap

    private var _turn as Number = 90;
    private var _spin as Timer.Timer or Null = null;
    private var _close as Timer.Timer or Null = null;
    private var _shown as Boolean = false;
    private var _notSent as Number or Null = null;   // System.getTimer() when Not sent showed

    function initialize(ask as Ask) {
        View.initialize();
        self.ask = ask;
    }

    function onShow() as Void {
        _shown = true;
        ask.onChange = method(:changed);
        settled();
    }

    // Its pictures are let go when it closes.
    function onHide() as Void {
        _shown = false;
        stop();
        Draw.release(Draw.resultPictures());
        Draw.release(Draw.footPictures());
    }

    // Try again after Not sent takes no tap in its first half second.
    function justShown() as Boolean { return ask.kind == :notSent && tooSoon(_notSent); }

    function changed() as Void {
        settled();
        WatchUi.requestUpdate();
    }

    // "4.50 U" or "20 g".
    function amount() as String {
        var k = ask.kind;
        if (k == :quoting && ask.pre == :preBolus) { return ""; }
        return k == :quoting || k == :logging || k == :logged || k == :notLogged
            ? ask.grams + " g" : Status.hundredths(ask.hundredths) + " U";
    }

    // Starts the spinner while waiting, and the closing timer once a result that closes
    // by itself is on screen. Moves on once the quote is in, or back to the keypad.
    private function settled() as Void {
        stop();
        if (!_shown || next != null) { return; }
        var kind = ask.kind;
        if (kind == :notSent) { _notSent = System.getTimer(); }
        if (kind == :quoted) {
            var pre = ask.pre;
            next = openDose(Dose.quoted(pre == null ? :bolus : pre as Symbol, entry, ask.quote as Answer), false);
        } else if (kind == :quoteNoAnswer) {
            var pad = openPad(padKind, entry, null, false);
            pad.silent = true;
            next = pad;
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

    // Returns home, only while this screen is the one showing.
    function close() as Void {
        stop();
        if (WatchUi.getCurrentView()[0] == self) { WatchUi.popView(WatchUi.SLIDE_RIGHT); }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        Draw.top(dc, Status.IN_RANGE);
        var kind = ask.kind;
        var amount = amount();
        var big = Draw.nums(78);
        if (ask.waiting()) {
            var c = kind == :canceling ? Draw.LOW : kind == :logging ? Draw.MEAL : Draw.BLUE;
            dc.setPenWidth(9);
            Draw.pen(dc, 0x2A2F37);
            dc.drawCircle(Draw.R, 154, 52);
            Draw.pen(dc, c);
            dc.drawArc(Draw.R, 154, 52, Graphics.ARC_CLOCKWISE, _turn, _turn - 108);
            for (var k = 0; k < 2; k++) {
                var a = Math.toRadians(_turn - 108 * k);
                dc.fillCircle(Draw.R + 52 * Math.cos(a), 154 - 52 * Math.sin(a), 4);
            }
            if (kind == :logging) { Draw.carbs(dc, Draw.R, 154, true); }
            else { Draw.drop(dc, Draw.R, 154, 44, c); }
            Draw.text(dc, Draw.R, 256, amount, big, Draw.INK);
            // Waiting for a quote has no word of its own.
            var word = kind == :sending ? "Sending" : kind == :checking ? "Checking" : kind == :canceling ? "Canceling"
                     : kind == :logging ? "Logging" : null;
            if (word != null) { Draw.text(dc, Draw.R, 314, word, Draw.words(31), Draw.META); }
        } else if (kind == :sent || kind == :logged) {
            var teal = kind == :logged;
            Draw.button(dc, Draw.R - 46, 108, teal ? Rez.Drawables.B92x92Teal : Rez.Drawables.B92x92Blue);
            Draw.sign(dc, Draw.R + 1, 155, Draw.TICK, teal ? Draw.ON_TEAL : Draw.ON_BLUE);
            Draw.text(dc, Draw.R, 256, amount, big, Draw.INK);
            Draw.text(dc, Draw.R, 314, teal ? "Logged" : "Sent to pump", Draw.words(31), Draw.META);
            var had = ask.had;
            if (had != null) {
                Draw.text(dc, Draw.R, 352, Draw.cut(dc, had[1] + " " + had[0].name, Draw.words(31), 340), Draw.words(31), Draw.META);
            }
        } else if (kind == :notSent || kind == :notLogged) {
            var log = kind == :notLogged;
            mark(dc, 52, :cross);
            Draw.text(dc, Draw.R, 200, amount, big, Draw.INK);
            Draw.text(dc, Draw.R, 258, log ? "Not logged" : "Not sent", Draw.words(31), Draw.LOW);
            if (ask.hasButton()) { Draw.foot(dc, "Try again", log ? :teal : :blue, held); }
        } else if (kind == :noAnswer) {
            mark(dc, 52, :question);
            Draw.text(dc, Draw.R, 200, amount, big, Draw.INK);
            Draw.text(dc, Draw.R, 258, "No answer from pump", Draw.words(31), Draw.WARN);
            Draw.foot(dc, "Check again", :blue, held);
        } else if (kind == :canceled) {
            mark(dc, 108, :cross);
            Draw.text(dc, Draw.R, 254, "Bolus canceled", Draw.words(42), Draw.INK);
            if (ask.delivered != null) {
                var line = Status.thousandths(ask.delivered as Number) + " U of " + Status.hundredths(ask.hundredths) + " U delivered";
                Draw.text(dc, Draw.R, 314, line, Draw.words(31), Draw.META);
            }
        } else if (kind == :ended) {
            Draw.button(dc, Draw.R - 46, 52, Rez.Drawables.B92x92Blue);
            Draw.sign(dc, Draw.R, 98, Draw.CROSS, Draw.ON_BLUE);
            Draw.text(dc, Draw.R, 200, "Pre-bolus ended", Draw.words(42), Draw.INK);
            Draw.text(dc, Draw.R, 258, amount + " given", Draw.words(31), Draw.META);
            Draw.foot(dc, "Undo", :blue, held);
        } else if (kind == :cancelNoAnswer) {
            mark(dc, 52, :bang);
            Draw.text(dc, Draw.R, 200, "Bolus may still be running", Draw.words(35), Draw.INK);
            Draw.text(dc, Draw.R, 258, "No answer from pump", Draw.words(31), Draw.WARN);
            Draw.foot(dc, "Try again", :red, held);
        }
    }

    // The lit circle at the top of a result: a red cross, or an amber ? or !.
    private function mark(dc as Graphics.Dc, y as Number, what as Symbol) as Void {
        if (what == :cross) {
            Draw.button(dc, Draw.R - 46, y, Rez.Drawables.B92x92Red);
            Draw.sign(dc, Draw.R, y + 46, Draw.CROSS, Draw.ON_RED);
        } else {
            Draw.button(dc, Draw.R - 46, y, Rez.Drawables.B92x92Amber);
            Draw.text(dc, Draw.R, y + 49, what == :question ? "?" : "!", Draw.words(62), Draw.ON_AMBER);
        }
    }
}

class ResultDelegate extends WatchUi.BehaviorDelegate {
    var flash as Flash;
    private var _view as ResultView;

    function initialize(view as ResultView) {
        BehaviorDelegate.initialize();
        flash = new Flash(method(:hold), method(:tap));
        _view = view;
    }

    function onNextPage() as Boolean { return true; }

    function onPreviousPage() as Boolean { return true; }

    // Swiping back does nothing while a request waits.
    function onBack() as Boolean { return _view.ask.waiting(); }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var p = event.getCoordinates();
        touch(p[0], p[1]);
        return true;
    }

    // A tap: the control under it shows held for a moment, then the tap acts (see Flash).
    function touch(x as Number, y as Number) as Void { flash.tap(takes(x, y) ? true : null, x, y); }

    function hold(id as Object or Null) as Void { _view.held = id != null; }

    private function takes(x as Number, y as Number) as Boolean {
        return _view.ask.hasButton() && Draw.onFoot(x, y) && !_view.justShown();
    }

    function tap(x as Number, y as Number) as Boolean {
        if (takes(x, y)) { _view.ask.retry(); }
        return true;
    }
}
