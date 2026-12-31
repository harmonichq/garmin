import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

// The one screen: what is in him now, where it is going, and what he can do, with
// anything asked of him just above the buttons (design: watch-app-one-screen.md). At
// start the reading comes first, alone; the chart follows at the next draw, whole.
class HomeView extends WatchUi.View {
    // How soon after it settles the work ahead starts, in ms, and the gap between its two
    // pieces, the watch's shortest timer.
    const SETTLE_MS = 1000;
    const AHEAD_MS = 50;

    const BAR_Y = 303;
    const MIC_Y = 424;

    // What a tap here opened: the keypad, a dose, a request, or listening. One tap opens one screen;
    // the home screen takes taps again when it shows again.
    var opened as Object or Null = null;
    var held as Symbol or Null = null;   // :main, :log, :bar or :mic, shown held after a tap
    var shown as Asked or PreBolus or Extended or Null = null;   // the bar as last drawn
    var since as Number = 0;             // System.getTimer() when that one came up
    var until as Number = 0;             // when what it shows next changes, in Unix seconds

    private var _charted as Boolean = false;   // the chart has been drawn once
    private var _loaded as Boolean = false;    // the keypad's pictures are loaded ahead
    private var _timer as Timer.Timer or Null = null;

    function initialize() { View.initialize(); }

    // Back from a screen opened here, which let its pictures go. What Open asked for
    // meanwhile is not opened late, over whatever stands by now: its bar shows it.
    function onShow() as Void {
        if (opened != null) { app().wanted = null; }
        opened = null;
        shown = null;
        _loaded = false;
    }

    function onHide() as Void {
        if (_timer != null) { (_timer as Timer.Timer).stop(); }
    }

    // What stands over the buttons: Carbs needed, a suggested bolus, a waiting pre-bolus
    // or an extended bolus that runs. Null with nothing, and the chart has its room.
    static function bar(s as Snapshot) as Asked or PreBolus or Extended or Null {
        if (s.carbsNeeded != null) { return s.carbsNeeded; }
        if (s.suggestion != null) { return s.suggestion; }
        var st = new Status(s);
        if (st.pumpAway()) { return null; }
        return s.preBolus != null && Status.allows(s.bolus) ? s.preBolus : s.extended;
    }

    // The same thing on the bar, whatever the phone's next state made of its figures.
    static function same(a as Asked or PreBolus or Extended or Null, b as Asked or PreBolus or Extended or Null) as Boolean {
        if (a instanceof Extended) { return b instanceof Extended && a.bolus == b.bolus; }
        if (a instanceof PreBolus) { return b instanceof PreBolus && a.id.equals(b.id); }
        if (a instanceof Asked) { return b instanceof Asked && a.run.equals(b.run); }
        return b == null;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var s = phone().snapshot();
        var st = new Status(s);
        var level = st.level();
        Draw.top(dc, level);
        var late = level == Status.OLD || level == Status.NONE;
        var f = Draw.words(31);
        Draw.text(dc, Draw.R, 28, level == Status.NONE ? "No reading" : Status.ago(st.age() as Number) + " ago", f, late ? Draw.WARN : Draw.META);
        reading(dc, st, level);
        if (!st.pumpAway()) { onBoard(dc, s, st); }
        var line = bolusLine(s);
        if (line != null) { Draw.text(dc, Draw.R, 146, line[0], f, line[1]); }
        var asked = bar(s);
        if (!same(asked, shown)) { since = System.getTimer(); }
        shown = asked;
        var next = st.nextChange();
        if (_charted) {
            var c = chart();
            c.bar = asked != null;
            c.draw(dc, s, level);
        } else {
            _charted = true;
            next = 0;
            WatchUi.requestUpdate();
        }
        if (asked != null) { drawBar(dc, asked); }
        buttons(dc, s, st);
        until = s.now + next;
        after(SETTLE_MS);
    }

    private function reading(dc as Graphics.Dc, st as Status, level as Status.Level) as Void {
        if (level == Status.NONE) { return; }
        var v = st.value() as Number;
        var deg = st.arrow();
        var f = Draw.nums(78);
        var words = v.toString();
        var w = dc.getTextWidthInPixels(words, f);
        var old = level == Status.OLD;
        // Beside insulin and carbs, or centred without them.
        var x = st.pumpAway() ? Draw.R - (w + (deg == null ? 0 : 40)) / 2 : 196 - w;
        var c = old ? Draw.META : level == Status.LOW ? Draw.LOW : level == Status.HIGH ? Draw.HIGH : Draw.INK;
        Draw.textAt(dc, x, 90, words, f, c);
        if (deg != null) { Draw.arrow(dc, x + w + 25, 88, Rez.Fonts.Marks, 0, deg as Number, old ? Draw.META : Chart.zoneColour(v)); }
    }

    // Carbs and insulin on board, their numbers over their units in brightness.
    private function onBoard(dc as Graphics.Dc, s as Snapshot, st as Status) as Void {
        var iob = s.iob;
        var g = st.carbsText();
        Draw.carbs(dc, 268, 71, false);
        Draw.drop(dc, 268, 108, 28, Draw.BLUE);
        amount(dc, 72, g, g.equals("–") ? "" : "g");
        amount(dc, 109, iob == null ? "–" : Status.thousandths(iob), iob == null ? "" : "U");
    }

    private function amount(dc as Graphics.Dc, y as Number, n as String, unit as String) as Void {
        var f = Draw.nums(35);
        Draw.textAt(dc, 289, y + 1, n, f, Draw.INK);
        Draw.textAt(dc, 296 + dc.getTextWidthInPixels(n, f), y, unit, Draw.words(31), Draw.META);
    }

    // The line under the reading, [words, colour]: no pump, the bolus going out or with no
    // answer, or else the last bolus. Null with none.
    static function bolusLine(s as Snapshot) as [String, Number] or Null {
        var st = new Status(s);
        if (st.pumpAway()) { return ["Pump not connected", Draw.WARN]; }
        if (!Status.allows(s.bolus)) {
            var u = Status.hundredths((s.bolus as Bolus).hundredths) + " U";
            return st.bolusState() == :running ? ["Delivering " + u, Draw.BLUE] : [u + ", no answer", Draw.WARN];
        }
        var last = st.lastBolusText();
        return last == null ? null : [last, Draw.META];
    }

    private function drawBar(dc as Graphics.Dc, asked as Asked or PreBolus or Extended) as Void {
        var h = held == :bar;
        var d = h ? Draw.HELD_DROP : 0;
        var warn = asked instanceof CarbsNeeded;
        Draw.button(dc, 62, BAR_Y - 23 + d, warn ? (h ? Rez.Drawables.B330x46WarnHeld : Rez.Drawables.B330x46Warn)
                                                 : h ? Rez.Drawables.B330x46TintHeld : Rez.Drawables.B330x46Tint);
        var c = Draw.held(Draw.INK, h);
        Draw.text(dc, 203, BAR_Y + 1 + d, asked instanceof PreBolus ? "Pre-bolus waiting"
                  : asked instanceof Extended ? "Extended " + Status.thousandths(asked.toCome) + " U" : Asks.title(asked as Asked), Draw.words(31), c);
        Draw.sign(dc, 363, BAR_Y + d, Draw.CROSS_SMALL, c);
    }

    private function buttons(dc as Graphics.Dc, s as Snapshot, st as Status) as Void {
        var state = st.bolusState();
        var h = held == :main;
        if (state == :running) {
            Draw.pair(dc, 0, h ? Rez.Drawables.B159x56RedHeld : Rez.Drawables.B159x56Red, "Cancel", Draw.ON_RED, h);
        } else if (state == :off) {
            Draw.pair(dc, 0, Rez.Drawables.B159x56Dark, s.preBolus != null ? "Finish" : "Bolus", Draw.OFF, false);
        } else {
            Draw.pair(dc, 0, h ? Rez.Drawables.B159x56BlueHeld : Rez.Drawables.B159x56Blue,
                   state == :noAnswer ? "Check" : s.preBolus != null ? "Finish" : "Bolus", Draw.ON_BLUE, h);
        }
        h = held == :log;
        Draw.pair(dc, 1, h ? Rez.Drawables.B159x56SurfHeld : Rez.Drawables.B159x56Surf, "Log carbs", Draw.INK, h);
        if (s.speak != null) {
            h = held == :mic;
            var d = h ? Draw.HELD_DROP : 0;
            Draw.button(dc, Draw.R - 25, MIC_Y - 25 + d, h ? Rez.Drawables.B50x50SurfHeld : Rez.Drawables.B50x50Surf);
            Draw.sign(dc, Draw.R, MIC_Y + d, Draw.MIC_SMALL, Draw.held(Draw.INK, h));
        }
    }

    // Runs ahead() once, ms from now, in place of any run still to come.
    private function after(ms as Number) as Void {
        if (_timer == null) { _timer = new Timer.Timer(); }
        var t = _timer as Timer.Timer;
        t.stop();
        t.start(method(:ahead), app().wanted != null || ms < AHEAD_MS ? AHEAD_MS : ms, false);
    }

    // Once the screen has settled: what the notification's Open asked for, else the
    // keypad's pictures, loaded ahead of a tap. Then it waits until the reading's age, or
    // anything else here, next changes, and draws it.
    function ahead() as Void {
        if (app().wanted != null) {
            openWanted();
            return;
        }
        if (!_loaded) {
            _loaded = true;
            Draw.load(Draw.padPictures());
            Draw.padFonts();
        }
        var left = until - Time.now().value();
        if (left <= 0) { WatchUi.requestUpdate(); }
        else { after(left * 1000); }
    }

    // Opens what is asked now of the kind he opened. With nothing standing, he is home.
    function openWanted() as Void {
        var what = app().wanted;
        app().wanted = null;
        if (what == null || opened != null) { return; }
        var s = phone().snapshot();
        var a = what.equals(Asks.BOLUS) ? s.suggestion : s.carbsNeeded;
        if (a != null) { opened = openDose(Dose.of(a), true); }
    }
}

class HomeDelegate extends WatchUi.BehaviorDelegate {
    var flash as Flash;
    private var _view as HomeView;
    private var _crossed as Asked or PreBolus or Extended or Null = null;   // what the X he touched was on

    function initialize(view as HomeView) {
        BehaviorDelegate.initialize();
        flash = new Flash(method(:hold), method(:tap));
        _view = view;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var p = event.getCoordinates();
        touch(p[0], p[1]);
        return true;
    }

    // A tap: the button under it shows held for a moment, then the tap acts (see Flash). One
    // still waiting acts first, so a second tap finds what that opened, and does nothing.
    function touch(x as Number, y as Number) as Void {
        flash.done();
        var b = _view.opened != null ? null : button(x, y);
        _crossed = b == :cross ? _view.shown : null;
        flash.tap(b == :cross ? :bar : b == :chart ? null : b, x, y);
    }

    function hold(id as Object or Null) as Void { _view.held = id as Symbol or Null; }

    // What takes a tap at (x, y): :bar, its X (:cross), :main, :log, :mic, :chart or null.
    private function button(x as Number, y as Number) as Symbol or Null {
        var s = phone().snapshot();
        var asked = HomeView.bar(s);
        var bar = asked != null;
        if (bar && x >= 62 && x <= 392 && y >= 276 && y <= 330) {
            // Only the X acts on an extended bolus, and not as soon as its bar comes up: that tap
            // was meant for the bar before it, and a stop has no Undo.
            if (asked instanceof Extended && (x < 340 || tooSoon(_view.since))) { return null; }
            // The X is for the bar he saw, not for one that has come since.
            return x < 340 ? :bar : HomeView.same(asked, _view.shown) ? :cross : null;
        }
        if (y >= 331 && y <= 400) {
            if (x >= Draw.R) { return :log; }
            return new Status(s).bolusState() == :off ? null : :main;
        }
        if (y > 400) { return s.speak != null && x >= 100 && x <= 354 ? :mic : null; }
        return y > 162 && y < (bar ? 276 : 328) ? :chart : null;
    }

    function tap(x as Number, y as Number) as Boolean {
        if (_view.opened != null) { return true; }
        var b = button(x, y);
        var s = phone().snapshot();
        if (b == :chart) {
            phone().whole();
            chart().next();
            WatchUi.requestUpdate();
        } else if (b == :log) {
            _view.opened = openPad(:log, new Entry(), null, true);
        } else if (b == :mic) {
            _view.opened = openListen();
        } else if (b == :main) {
            main(s);
        } else if (b == :bar) {
            var a = HomeView.bar(s);
            _view.opened = a instanceof PreBolus ? openPad(:finish, new Entry(), null, true) : openDose(Dose.of(a as Asked), true);
        } else if (b == :cross) {
            var on = HomeView.bar(s);
            if (on != null && HomeView.same(on, _crossed)) { cross(on); }
        }
        return true;
    }

    // Bolus or Finish, Cancel for one going out, Check for one with no answer.
    private function main(s as Snapshot) as Void {
        var state = new Status(s).bolusState();
        if (state == :none) {
            _view.opened = openPad(s.preBolus != null ? :finish : :bolus, new Entry(), null, true);
            return;
        }
        var b = s.bolus as Bolus;
        var a = new Ask(state == :running ? :canceling : :checking);
        a.canResend = false;
        a.bolusId = b.id;
        a.hundredths = b.hundredths;
        a.grams = b.carbs;
        _view.opened = a;
        openResult(a, true);
    }

    // The X puts away what is asked, ends the pre-bolus at once, with Undo on the screen it
    // opens, or stops the extended bolus.
    private function cross(asked as Asked or PreBolus or Extended) as Void {
        if (asked instanceof PreBolus) {
            phone().endPreBolus(asked.id);
            var e = new Ask(:ended);
            e.hundredths = asked.hundredths;
            e.preBolusId = asked.id;
            _view.opened = e;
            openResult(e, true);
        } else if (asked instanceof Extended) {
            var a = new Ask(:stopping);
            a.extended = asked;
            _view.opened = a;
            openResult(a, true);
        } else {
            phone().dismiss(Asks.what(asked as Asked), (asked as Asked).id, (asked as Asked).run);
        }
    }
}
