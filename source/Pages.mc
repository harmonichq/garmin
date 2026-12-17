import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// The reading and its arrow, centred together on (cx, y), at draw4's size px.
function drawReading(dc as Graphics.Dc, cx as Number, y as Number, px as Number, st as Status) as Void {
    var level = st.level();
    var v = st.value() as Number;
    var size = (px * 1.12 + 0.5).toNumber();
    var f = Draw.nums(size);
    var s = v.toString();
    var wide = dc.getTextWidthInPixels(s, f);
    var a = size * 0.40;
    var g = size * 0.16;
    var x = cx - (wide + g + a) / 2;
    var old = level == Status.OLD;
    var c = old ? Draw.OLD : level == Status.LOW ? Draw.LOW : level == Status.HIGH ? Draw.HIGH : Draw.INK;
    Draw.textAt(dc, x, y, s, f, c);
    Draw.arrow(dc, x + wide + g + a / 2, y, a, st.arrow(), old ? Draw.OLD : Chart.zoneColour(v));
}

// Glucose: the reading, its age, the chart and insulin on board.
class GlucoseView extends WatchUi.View {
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
        Draw.iconLine(dc, 362, :drop, st.iobText(), Draw.INK, Draw.MEAL);
        Draw.pages(dc, 0);
    }
}

// Actions: the reading again, insulin on board, the last bolus, Bolus and Log carbs.
class ActionsView extends WatchUi.View {
    function initialize() { View.initialize(); }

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
        if (s.pump) {
            Draw.iconLine(dc, 126, :drop, st.iobText(), Draw.INK, Draw.MEAL);
        } else {
            Draw.iconLine(dc, 126, :unlink, "Pump not connected", Draw.WARN, Draw.WARN);
        }
        var state = st.bolusState();
        var line = st.bolusLine();
        if (line != null) {
            Draw.text(dc, Draw.R, 168, line, Draw.words(31), state == :noAnswer ? Draw.WARN : Draw.META);
        }

        var f = Draw.words(34);
        if (state == :running) {
            Draw.button(dc, 44, 208, 366, 96, 48, Draw.LIT_RED);
            label(dc, :cross, "Cancel bolus", Draw.ON_RED);
        } else if (state == :off) {
            Draw.button(dc, 44, 208, 366, 96, 48, Draw.LIT_DARK);
            label(dc, :unlink, "Bolus", 0x7A736A);
        } else if (state == :noAnswer) {
            Draw.button(dc, 44, 208, 366, 96, 48, Draw.LIT_BLUE);
            Draw.text(dc, Draw.R, 257, "Check again", f, Draw.ON_BLUE);
        } else {
            Draw.button(dc, 44, 208, 366, 96, 48, Draw.LIT_BLUE);
            label(dc, :drop, "Bolus", Draw.ON_BLUE);
        }
        Draw.button(dc, 78, 320, 298, 90, 45, Draw.LIT_SURF);
        Draw.carbs(dc, 141, 364, false);
        Draw.textAt(dc, 168, 366, "Log carbs", Draw.words(32), Draw.INK);
        Draw.pages(dc, 1);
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

// Glucose and Actions, a page loop swiped up and down.
class PageDelegate extends WatchUi.BehaviorDelegate {
    private var _page as Number;

    function initialize(page as Number) {
        BehaviorDelegate.initialize();
        _page = page;
    }

    function onNextPage() as Boolean { return turn(WatchUi.SLIDE_UP); }

    function onPreviousPage() as Boolean { return turn(WatchUi.SLIDE_DOWN); }

    private function turn(slide as WatchUi.SlideType) as Boolean {
        if (_page == 0) {
            WatchUi.switchToView(new ActionsView(), new PageDelegate(1), slide);
        } else {
            WatchUi.switchToView(new GlucoseView(), new PageDelegate(0), slide);
        }
        return true;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var p = event.getCoordinates();
        var x = p[0];
        var y = p[1];
        if (_page == 0) {
            if ((y >= 150 && y <= 345) || (y >= 380 && y <= 430)) {
                app().chart.next();
                WatchUi.requestUpdate();
                return true;
            }
            return false;
        }
        var phone = app().phone;
        var s = phone.snapshot();
        if (x >= 44 && x <= 410 && y >= 208 && y <= 304) {
            var state = new Status(s).bolusState();
            if (state == :none) {
                openPad(:bolus, new Entry(), true);
            } else if (state == :running) {
                var r = s.bolus as Request;
                var v = new ResultView(:canceling, Status.units(r.units) + " U");
                v.units = r.units;
                WatchUi.pushView(v, new ResultDelegate(v), WatchUi.SLIDE_LEFT);
            } else if (state == :noAnswer) {
                var r = s.bolus as Request;
                var v = new ResultView(:checking, Status.units(r.units) + " U");
                v.units = r.units;
                WatchUi.pushView(v, new ResultDelegate(v), WatchUi.SLIDE_LEFT);
            }
            return true;
        }
        if (x >= 78 && x <= 376 && y >= 320 && y <= 410) {
            openPad(:log, new Entry(), true);
            return true;
        }
        return false;
    }
}
