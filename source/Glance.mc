import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

// The reading and its arrow, starting at x and centred on y, at draw4's size px.
(:glance)
function drawReading(dc as Graphics.Dc, x as Number, y as Number, px as Number, st as Status) as Void {
    var level = st.level();
    var v = st.value() as Number;
    var size = (px * 1.12 + 0.5).toNumber();
    var f = Draw.nums(size);
    var s = v.toString();
    var deg = st.arrow();
    var a = size * 0.40;
    var old = level == Status.OLD;
    Draw.textAt(dc, x, y, s, f, old ? Draw.OLD : level == Status.LOW ? Draw.LOW : level == Status.HIGH ? Draw.HIGH : Draw.INK);
    if (deg != null) {
        Draw.arrow(dc, x + dc.getTextWidthInPixels(s, f) + size * 0.16 + a / 2, y, Rez.Fonts.Glance, 0, deg as Number, old ? Draw.OLD : Chart.zoneColour(v));
    }
}

// Harmonic's glance in Garmin's glance list (design: Glance): the chart as large as the
// card allows, with the reading, its arrow and its age under it. Over
// 30 minutes without a reading, amber "No reading" takes the number's place. Garmin draws
// the card and the app's icon; the glance draws in the card's content box, 318 x 150 on
// this watch. It shows the last 3 hours of the last state saved, by the app or by the
// listener while the app is closed, and reads them again every few seconds while it shows, so a new reading
// appears without opening the app. Tapping it opens the app, as Garmin does for any glance.
// Its first draw has everything, and it is drawn again only when something on it changes.
// The Venu 4 keeps its glance live, so a glance may ask to be drawn again (simulator.json,
// liveUpdates).
(:glance)
class Glance extends WatchUi.GlanceView {
    // Positions from mockups/draw4.py's glance, less the content box's corner (113, 10).
    const RIGHT = 318;
    const ROW_Y = 129;
    // Garmin's card under the chart's left and right ends (dglance_default.png).
    const CARD = [0x41474E, 0x1F2224];
    // How often it reads the saved state again while it shows.
    const READ_MS = 10000;

    private var _chart as GlanceChart;
    private var _state as Snapshot or Null = null;
    private var _next as Number = 0;   // when the age drawn next changes
    private var _timer as Timer.Timer or Null = null;

    function initialize() {
        GlanceView.initialize();
        _chart = new GlanceChart();
        _chart.place(5, 10, 301, 96);
        _chart.ground = CARD as [Number, Number];
    }

    function onShow() as Void {
        _state = savedState("recent");
        var t = new Timer.Timer();
        t.start(method(:reread), READ_MS, true);
        _timer = t;
    }

    function onHide() as Void {
        if (_timer != null) { (_timer as Timer.Timer).stop(); }
        _timer = null;
    }

    // A state the phone has not changed is kept, and with it the chart's picture. A new
    // one replaces it, the old going first, so the glance never holds two in its 64 KB.
    // It asks for a draw only with a new state or once the age has changed.
    function reread() as Void {
        var m = Application.Storage.getValue("recent");
        var t = _state;
        var same = t != null && m instanceof Dictionary && State.number(m["now"]) == t.now;
        m = null;
        t = null;
        if (!same) {
            _state = null;
            _state = savedState("recent");
        }
        if (!same || Time.now().value() >= _next) { WatchUi.requestUpdate(); }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var s = new Snapshot();
        var t = _state;
        if (t != null) {
            s.readings = t.readings;   // the same as at the last draw, so the chart's picture is kept
            s.trend = t.trend;
        }
        s.now = Time.now().value();
        var st = new Status(s);
        _next = s.now + st.nextChange();
        var level = st.level();
        dc.setAntiAlias(true);
        _chart.draw(dc, s, level);
        if (level == Status.NONE) {
            Draw.textAt(dc, 1, ROW_Y, "No reading", Draw.words(36), Draw.WARN);
            return;
        }
        drawReading(dc, 1, ROW_Y, 46, st);
        Draw.textTo(dc, RIGHT, ROW_Y, st.ageText(), Draw.words(31), level == Status.OLD ? Draw.WARN : Draw.META);
    }
}

// The glance's chart, cut down to appear sooner: straight lines from reading to reading,
// not a curve, and a thin solid line at each target, not dots. A line to or from a reading
// out of range takes that reading's colour, so a single low one still shows.
(:glance)
class GlanceChart extends Chart {
    function initialize() { Chart.initialize(); }

    protected function paint(dc as Graphics.Dc, s as Snapshot) as Void {
        var sp = span(s);
        var sc = scale(s);
        var level = levelOf(s);
        var late = level == Status.OLD || level == Status.NONE;
        var n = s.readings.size();
        var shown = n > 0 && s.readings[n - 1][0] >= sp[0];
        if (shown && !late) {
            var last = s.readings[n - 1];
            halo(dc, x(last[0], sp), y(last[1], sc), zoneColour(last[1]));
        }
        dc.setFill(Draw.argb(140, Draw.GREEN));
        dc.fillRectangle(X0 - 5, y(180, sc).toNumber(), X1 - X0 + 10, 2);
        dc.fillRectangle(X0 - 5, y(70, sc).toNumber(), X1 - X0 + 10, 2);
        dc.setPenWidth(6);
        var was = null;
        var px = 0.0;
        var py = 0.0;
        for (var i = 0; i < n; i++) {
            var r = s.readings[i];
            if (r[0] < sp[0] || r[0] > sp[1]) { continue; }
            var rx = x(r[0], sp);
            var ry = y(r[1], sc);
            if (was == null || r[0] - was[0] > BREAK) {
                Draw.pen(dc, zoneColour(r[1]));
                dc.fillCircle(rx, ry, 2.5);
            } else {
                var lower = r[1] < was[1] ? r[1] : was[1];
                var higher = r[1] < was[1] ? was[1] : r[1];
                Draw.pen(dc, zoneColour(lower < Reading.LOW_BELOW ? lower : higher));
                dc.drawLine(px, py, rx, ry);
            }
            was = r;
            px = rx;
            py = ry;
        }
        if (shown) { mark(dc, s, sp, sc, late); }
    }
}
