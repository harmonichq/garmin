import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

// The reading and its arrow, centred together on (cx, y), at draw4's size px. With no
// trend, the reading is centred alone.
function drawReading(dc as Graphics.Dc, cx as Number, y as Number, px as Number, st as Status) as Void {
    var level = st.level();
    var v = st.value() as Number;
    var size = (px * 1.12 + 0.5).toNumber();
    var f = Draw.nums(size);
    var s = v.toString();
    var wide = dc.getTextWidthInPixels(s, f);
    var deg = st.arrow();
    var a = size * 0.40;
    var g = size * 0.16;
    var x = deg == null ? cx - wide / 2 : cx - (wide + g + a) / 2;
    var old = level == Status.OLD;
    var c = old ? Draw.OLD : level == Status.LOW ? Draw.LOW : level == Status.HIGH ? Draw.HIGH : Draw.INK;
    Draw.textAt(dc, x, y, s, f, c);
    if (deg != null) { Draw.arrow(dc, x + wide + g + a / 2, y, a, deg as Number, old ? Draw.OLD : Chart.zoneColour(v)); }
}

// Glucose: the reading, its age, the chart and insulin on board.
class GlucoseView extends WatchUi.View {
    private var _tick as Tick = new Tick();

    function initialize() { View.initialize(); }

    function onUpdate(dc as Graphics.Dc) as Void {
        var s = app().phone.snapshot();
        var st = new Status(s);
        var level = st.level();
        Draw.top(dc, level);
        if (level == Status.NONE) {
            Draw.pen(dc, Draw.WARN);
            Draw.line(dc, 172, 74, 212, 74, 9);
            Draw.line(dc, 242, 74, 282, 74, 9);
        } else {
            drawReading(dc, Draw.R, 72, 92, st);
        }
        var late = level == Status.OLD || level == Status.NONE;
        Draw.text(dc, Draw.R, 129, st.ageText(), Draw.words(31), late ? Draw.WARN : Draw.META);
        app().chart.draw(dc, s);
        var iob = st.iobText();
        if (iob != null) { Draw.iconLine(dc, 362, :drop, iob, Draw.INK, Draw.MEAL); }
        _tick.at(st.nextChange());
    }

    function onHide() as Void { _tick.stop(); }
}

// Actions: the reading again, insulin on board, the last bolus, Bolus and Log carbs.
class ActionsView extends WatchUi.View {
    // What a tap here opened: the keypad, or a check's or cancel's request. One tap opens
    // one screen; Actions takes taps again when it shows again.
    var opened as Object or Null = null;

    private var _tick as Tick = new Tick();

    function initialize() { View.initialize(); }

    function onShow() as Void { opened = null; }

    function onHide() as Void { _tick.stop(); }

    function onUpdate(dc as Graphics.Dc) as Void {
        var s = app().phone.snapshot();
        var st = new Status(s);
        var level = st.level();
        Draw.top(dc, level);
        if (level == Status.NONE) {
            Draw.text(dc, Draw.R, 69, "No reading", Draw.words(46), Draw.WARN);
        } else {
            drawReading(dc, Draw.R, 66, 78, st);
        }
        var iob = st.iobText();
        if (!s.pump) {
            Draw.iconLine(dc, 126, :unlink, "Pump not connected", Draw.WARN, Draw.WARN);
        } else if (iob != null) {
            Draw.iconLine(dc, 126, :drop, iob, Draw.INK, Draw.MEAL);
        }
        var state = st.bolusState();
        var line = st.bolusLine();
        if (line != null) {
            Draw.text(dc, Draw.R, 168, line, Draw.words(31), state == :noAnswer ? Draw.WARN : Draw.META);
        }

        var f = Draw.words(34);
        if (state == :running) {
            Draw.button(dc, 44, 208, Rez.Drawables.B366x96Red);
            label(dc, :cross, "Cancel bolus", Draw.ON_RED);
        } else if (state == :off) {
            Draw.button(dc, 44, 208, Rez.Drawables.B366x96Dark);
            label(dc, :unlink, "Bolus", 0x7A736A);
        } else if (state == :noAnswer) {
            Draw.button(dc, 44, 208, Rez.Drawables.B366x96Blue);
            Draw.text(dc, Draw.R, 257, "Check again", f, Draw.ON_BLUE);
        } else {
            Draw.button(dc, 44, 208, Rez.Drawables.B366x96Blue);
            label(dc, :drop, "Bolus", Draw.ON_BLUE);
        }
        Draw.button(dc, 78, 320, Rez.Drawables.B298x90Surf);
        Draw.carbs(dc, 141, 364, false);
        Draw.textAt(dc, 168, 366, "Log carbs", Draw.words(32), Draw.INK);
        _tick.at(st.nextChange());
    }

    // An icon and its word, centred together on the Bolus button.
    private function label(dc as Graphics.Dc, icon as Symbol, words as String, c as Number) as Void {
        var f = Draw.words(34);
        var w = dc.getTextWidthInPixels(words, f);
        var x = Draw.R - (40 + w) / 2;
        if (icon == :drop) { Draw.drop(dc, x + 14, 255, 34, c); }
        else if (icon == :cross) { Draw.cross(dc, x + 14, 255, 34, 2.4, c); }
        else { Draw.unlink(dc, x + 14, 255, 34, 2.4, c); }
        Draw.textAt(dc, x + 42, 257, words, f, c);
    }
}

// Redraws a screen when its reading's age next changes.
class Tick {
    private var _timer as Timer.Timer or Null = null;

    function at(seconds as Number) as Void {
        stop();
        _timer = new Timer.Timer();
        (_timer as Timer.Timer).start(new Lang.Method(WatchUi, :requestUpdate), seconds * 1000, false);
    }

    function stop() as Void {
        if (_timer != null) { (_timer as Timer.Timer).stop(); _timer = null; }
    }
}

// Glucose and Actions, Garmin's page loop, swiped up and down. The watch slides the pages
// and shows its own page dots, which stay in place while the pages move.
function pages() as [WatchUi.Views, WatchUi.InputDelegates] {
    var loop = new WatchUi.ViewLoop(new PageFactory(), {:page => 0, :wrap => true, :color => Draw.INK});
    return [loop, new WatchUi.ViewLoopDelegate(loop)];
}

class PageFactory extends WatchUi.ViewLoopFactory {
    function initialize() { ViewLoopFactory.initialize(); }

    function getSize() as Number { return 2; }

    function getView(page as Number) as [WatchUi.ViewLoopFactory.Views] or [WatchUi.ViewLoopFactory.Views, WatchUi.ViewLoopFactory.Delegates] {
        if (page == 0) { return [new GlucoseView(), new PageDelegate(0, null)]; }
        var v = new ActionsView();
        return [v, new PageDelegate(1, v)];
    }
}

// Taps on Glucose and Actions. Swipes are the page loop's.
class PageDelegate extends WatchUi.BehaviorDelegate {
    private var _page as Number;
    private var _actions as ActionsView or Null;

    function initialize(page as Number, actions as ActionsView or Null) {
        BehaviorDelegate.initialize();
        _page = page;
        _actions = actions;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var p = event.getCoordinates();
        return tap(p[0], p[1]);
    }

    function tap(x as Number, y as Number) as Boolean {
        if (_page == 0) {
            if ((y >= 150 && y <= 345) || (y >= 380 && y <= 430)) {
                app().chart.next();
                WatchUi.requestUpdate();
                return true;
            }
            return false;
        }
        var view = _actions as ActionsView;
        if (view.opened != null) { return true; }
        var s = app().phone.snapshot();
        if (x >= 44 && x <= 410 && y >= 208 && y <= 304) {
            var state = new Status(s).bolusState();
            if (state == :none) {
                view.opened = openPad(:bolus, new Entry(), true);
            } else if (state == :running || state == :noAnswer) {
                var b = s.bolus as Bolus;
                var a = new Ask(state == :running ? :canceling : :checking);
                a.bolusId = b.id;
                a.tenths = b.tenths;
                a.grams = b.carbs;
                view.opened = a;
                openResult(a, true);
            }
            return true;
        }
        if (x >= 78 && x <= 376 && y >= 320 && y <= 410) {
            view.opened = openPad(:log, new Entry(), true);
            return true;
        }
        return false;
    }
}
