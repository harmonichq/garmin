import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Timer;
import Toybox.WatchUi;

// How long a result that closes by itself stays: Sent, Logged and Canceled.
// The evidence build sets it to 0, which keeps them open.
var closeAfterMs as Number = 2500;

// A request on its way and what came of it: Sending, Checking, Canceling, Logging,
// then the result. A result that closes by itself has no button.
class ResultView extends WatchUi.View {
    var kind as Symbol;
    var amount as String;   // "4.5 U" or "20 g"
    var units as Float = 0.0;
    var grams as Number = 0;
    var delivered as Float or Null = null;

    private var _turn as Number = 90;
    private var _spin as Timer.Timer or Null = null;
    private var _close as Timer.Timer or Null = null;
    private var _asked as Boolean = false;

    function initialize(kind as Symbol, amount as String) {
        View.initialize();
        self.kind = kind;
        self.amount = amount;
    }

    function onShow() as Void {
        if (!_asked) { ask(); }
        settled();
    }

    function onHide() as Void {
        stop();
    }

    // Sends this screen's request: the bolus, a check, a cancel or the carbs.
    function ask() as Void {
        _asked = true;
        var phone = app().phone;
        if (kind == :sending) { phone.bolus(units, grams, method(:onBolus)); }
        else if (kind == :checking) { phone.check(method(:onBolus)); }
        else if (kind == :canceling) { phone.cancel(method(:onCancel)); }
        else if (kind == :logging) { phone.logCarbs(grams, method(:onLog)); }
        settled();
    }

    // Try again and Check again: the same screen, asking again.
    function retry() as Void {
        if (kind == :notSent) { kind = :sending; }
        else if (kind == :noAnswer) { kind = :checking; }
        else if (kind == :cancelNoAnswer) { kind = :canceling; }
        else if (kind == :notLogged) { kind = :logging; }
        else { return; }
        ask();
        WatchUi.requestUpdate();
    }

    function hasButton() as Boolean {
        return kind == :notSent || kind == :noAnswer || kind == :cancelNoAnswer || kind == :notLogged;
    }

    function onBolus(r as Request) as Void {
        kind = r.outcome.equals("sent") ? :sent : r.outcome.equals("notSent") ? :notSent : :noAnswer;
        after();
    }

    function onCancel(r as Request) as Void {
        kind = r.outcome.equals("canceled") ? :canceled : :cancelNoAnswer;
        delivered = r.delivered;
        if (delivered != null) { units = r.units; }
        after();
    }

    function onLog(outcome as String) as Void {
        kind = outcome.equals("logged") ? :logged : :notLogged;
        after();
    }

    private function after() as Void {
        settled();
        WatchUi.requestUpdate();
    }

    private function waiting() as Boolean {
        return kind == :sending || kind == :checking || kind == :canceling || kind == :logging;
    }

    // Starts the spinner while waiting, and the closing timer once there is a result
    // that closes by itself.
    private function settled() as Void {
        stop();
        if (waiting()) {
            _spin = new Timer.Timer();
            (_spin as Timer.Timer).start(method(:spin), 80, true);
        } else if ((kind == :sent || kind == :logged || kind == :canceled) && closeAfterMs > 0) {
            _close = new Timer.Timer();
            (_close as Timer.Timer).start(method(:close), closeAfterMs, false);
        }
    }

    private function stop() as Void {
        if (_spin != null) { (_spin as Timer.Timer).stop(); _spin = null; }
        if (_close != null) { (_close as Timer.Timer).stop(); _close = null; }
    }

    function spin() as Void {
        _turn = (_turn + 336) % 360;
        WatchUi.requestUpdate();
    }

    function close() as Void {
        stop();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        Draw.top(dc, Status.IN_RANGE);
        var big = Draw.nums(78);
        if (waiting()) {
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
            if (kind == :logging) { Draw.carbs(dc, Draw.R, 154, true); }
            else { Draw.drop(dc, Draw.R, 154, 44, c); }
            Draw.text(dc, Draw.R, 256, amount, big, Draw.INK);
            var word = kind == :sending ? "Sending" : kind == :checking ? "Checking" : kind == :canceling ? "Canceling" : "Logging";
            Draw.text(dc, Draw.R, 314, word, Draw.words(32), Draw.META);
        } else if (kind == :sent || kind == :logged) {
            var teal = kind == :logged;
            Draw.button(dc, Draw.R - 46, 108, 92, 92, 46, teal ? Draw.LIT_TEAL : Draw.LIT_BLUE);
            Draw.tick(dc, 108, teal ? Draw.ON_TEAL : Draw.ON_BLUE);
            Draw.text(dc, Draw.R, 256, amount, big, Draw.INK);
            Draw.text(dc, Draw.R, 314, teal ? "Logged" : "Sent to pump", Draw.words(32), Draw.META);
        } else if (kind == :notSent || kind == :notLogged) {
            var log = kind == :notLogged;
            mark(dc, 52, :cross);
            Draw.text(dc, Draw.R, 200, amount, big, Draw.INK);
            Draw.text(dc, Draw.R, log ? 262 : 258, log ? "Not logged" : "Not sent", Draw.words(32), Draw.LOW);
            Draw.button(dc, 77, 310, 300, 90, 45, log ? Draw.LIT_TEAL : Draw.LIT_BLUE);
            Draw.text(dc, Draw.R, 357, "Try again", Draw.words(34), log ? Draw.ON_TEAL : Draw.ON_BLUE);
        } else if (kind == :noAnswer) {
            mark(dc, 52, :question);
            Draw.text(dc, Draw.R, 200, amount, big, Draw.INK);
            Draw.text(dc, Draw.R, 258, "No answer from pump", Draw.words(32), Draw.WARN);
            Draw.button(dc, 77, 310, 300, 90, 45, Draw.LIT_BLUE);
            Draw.text(dc, Draw.R, 357, "Check again", Draw.words(34), Draw.ON_BLUE);
        } else if (kind == :canceled) {
            mark(dc, 96, :cross);
            Draw.text(dc, Draw.R, 240, "Bolus canceled", Draw.words(42), Draw.INK);
            if (delivered != null) {
                var line = Status.units(delivered as Float) + " U of " + Status.units(units) + " U delivered";
                Draw.text(dc, Draw.R, 298, line, Draw.words(31), Draw.META);
            }
        } else if (kind == :cancelNoAnswer) {
            mark(dc, 62, :bang);
            Draw.text(dc, Draw.R, 205, "Bolus may still be running", Draw.words(35), Draw.INK);
            Draw.text(dc, Draw.R, 258, "No answer from pump", Draw.words(31), Draw.WARN);
            Draw.button(dc, 64, 310, 326, 90, 45, Draw.LIT_RED);
            Draw.text(dc, Draw.R, 357, "Try again", Draw.words(34), Draw.ON_RED);
        }
    }

    // The lit circle at the top of a result: a red cross, or an amber ? or !.
    private function mark(dc as Graphics.Dc, y as Number, what as Symbol) as Void {
        if (what == :cross) {
            Draw.button(dc, Draw.R - 46, y, 92, 92, 46, Draw.LIT_RED);
            Draw.cross(dc, Draw.R, y + 46, 56, 2.6, Draw.ON_RED);
        } else {
            Draw.button(dc, Draw.R - 46, y, 92, 92, 46, Draw.LIT_AMBER);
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

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var p = event.getCoordinates();
        if (_view.hasButton() && p[1] >= 310 && p[1] <= 400 && p[0] >= 64 && p[0] <= 390) {
            _view.retry();
        }
        return true;
    }
}
