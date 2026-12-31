import Toybox.Graphics;
import Toybox.Lang;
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
// the quote, then moves on to the dose screen, or with no quote back to the keypad, or the
// meal he said.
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
        if (ask.extended != null) { return Status.thousandths((ask.extended as Extended).toCome) + " U"; }
        return k == :quoting || k == :saving || k == :logging || k == :logged || k == :notLogged
            ? ask.grams + " g" : Status.hundredths(ask.hundredths) + " U";
    }

    // Starts the spinner while waiting, and the closing timer once a result that closes
    // by itself is on screen. Moves on once the quote is in, or back without one.
    private function settled() as Void {
        stop();
        if (!_shown || next != null) { return; }
        var kind = ask.kind;
        if (kind == :notSent) { _notSent = System.getTimer(); }
        if (kind == :quoted) {
            var pre = ask.pre;
            var dose = Dose.quoted(pre == null ? :bolus : pre as Symbol, entry, ask.quote as Answer);
            dose.meal = ask.meal;
            next = openDose(dose, false);
        } else if (kind == :quoteNoAnswer && ask.meal != null) {
            next = openMeal(ask.meal as Meal, WatchUi.SLIDE_RIGHT);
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
            var teal = kind == :logging || kind == :saving;
            var c = kind == :canceling || kind == :stopping ? Draw.LOW : teal ? Draw.MEAL : Draw.BLUE;
            Draw.ring(dc, c, _turn, 108);
            if (teal) { Draw.carbs(dc, Draw.R, 154, true); }
            else { Draw.drop(dc, Draw.R, 154, 44, c); }
            Draw.text(dc, Draw.R, 256, amount, big, Draw.INK);
            // Waiting for a quote has no word of its own.
            var word = kind == :sending ? "Sending" : kind == :checking ? "Checking" : kind == :canceling || kind == :stopping ? "Canceling"
                     : kind == :logging ? "Logging" : kind == :saving ? "Saving" : null;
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
            Draw.badge(dc, 52, :cross);
            Draw.text(dc, Draw.R, 200, amount, big, Draw.INK);
            Draw.text(dc, Draw.R, 258, log ? "Not logged" : "Not sent", Draw.words(31), Draw.LOW);
            if (ask.hasButton()) { Draw.foot(dc, "Try again", log ? :teal : :blue, held); }
        } else if (kind == :notSaved) {
            Draw.badge(dc, 52, :cross);
            Draw.text(dc, Draw.R, 200, "Meal not saved", Draw.words(42), Draw.INK);
            Draw.text(dc, Draw.R, 258, Draw.cut(dc, ask.why as String, Draw.words(31), 420), Draw.words(31), Draw.LOW);
            Draw.foot(dc, "Try again", ask.saveFor == :logging ? :teal : :blue, held);
        } else if (kind == :changedOnPhone) {
            Draw.badge(dc, 108, :bang);
            Draw.text(dc, Draw.R, 254, "Changed on phone", Draw.words(42), Draw.INK);
        } else if (kind == :noAnswer) {
            Draw.badge(dc, 52, :question);
            Draw.text(dc, Draw.R, 200, amount, big, Draw.INK);
            Draw.text(dc, Draw.R, 258, "No answer from pump", Draw.words(31), Draw.WARN);
            Draw.foot(dc, "Check again", :blue, held);
        } else if (kind == :canceled) {
            Draw.badge(dc, 108, :cross);
            Draw.text(dc, Draw.R, 254, "Bolus canceled", Draw.words(42), Draw.INK);
            if (ask.delivered != null) {
                var line = Status.thousandths(ask.delivered as Number) + " U of " + Status.hundredths(ask.hundredths) + " U delivered";
                Draw.text(dc, Draw.R, 314, line, Draw.words(31), Draw.META);
            }
        } else if (kind == :stopped) {
            // What it gave in all, when the pump says.
            Draw.badge(dc, 108, :cross);
            if (ask.delivered == null) {
                Draw.text(dc, Draw.R, 254, "Bolus stopped", Draw.words(42), Draw.INK);
            } else {
                Draw.text(dc, Draw.R, 256, Status.thousandths(ask.delivered as Number) + " U", big, Draw.INK);
                Draw.text(dc, Draw.R, 314, "Stopped", Draw.words(31), Draw.META);
            }
        } else if (kind == :ended) {
            Draw.button(dc, Draw.R - 46, 52, Rez.Drawables.B92x92Blue);
            Draw.sign(dc, Draw.R, 98, Draw.CROSS, Draw.ON_BLUE);
            Draw.text(dc, Draw.R, 200, "Pre-bolus ended", Draw.words(42), Draw.INK);
            Draw.text(dc, Draw.R, 258, amount + " given", Draw.words(31), Draw.META);
            Draw.foot(dc, "Undo", :blue, held);
        } else if (kind == :cancelNoAnswer) {
            Draw.badge(dc, 52, :bang);
            Draw.text(dc, Draw.R, 200, "Bolus may still be running", Draw.words(35), Draw.INK);
            Draw.text(dc, Draw.R, 258, "No answer from pump", Draw.words(31), Draw.WARN);
            Draw.foot(dc, "Try again", :red, held);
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

    // Swiping back does nothing while a request waits. From a meal not saved it goes to the meal.
    function onBack() as Boolean {
        var a = _view.ask;
        if (a.kind == :notSaved) {
            openMeal(a.meal as Meal, WatchUi.SLIDE_RIGHT);
            return true;
        }
        return a.waiting();
    }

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
