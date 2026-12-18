import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

// Harmonic's glance in Garmin's glance list (design: Glance): the chart as large as the
// card allows, with the reading, its arrow and its age under it, and no bolus dots. Over
// 30 minutes without a reading, amber "No reading" takes the number's place. Garmin draws
// the card and the app's icon; the glance draws in the card's content box, 318 x 150 on
// this watch. It shows the last state saved, by the app or by the listener while the
// app is closed, and reads it again every few seconds while it shows, so a new reading
// appears without opening the app. Tapping it opens the app, as Garmin does for any glance.
(:glance)
class Glance extends WatchUi.GlanceView {
    // Positions from mockups/draw4.py's glance, less the content box's corner (113, 10).
    const RIGHT = 318;
    const ROW_Y = 129;
    // Garmin's card under the chart's left and right ends (dglance_default.png).
    const CARD = [0x41474E, 0x1F2224];
    // How often it reads the saved state again while it shows.
    const READ_MS = 10000;

    private var _chart as Chart;
    private var _state as Snapshot or Null = null;
    private var _timer as Timer.Timer or Null = null;

    function initialize() {
        GlanceView.initialize();
        _chart = new Chart();
        _chart.place(5, 10, 301, 96);
        _chart.ground = CARD as [Number, Number];
    }

    function onShow() as Void {
        _state = savedState();
        var t = new Timer.Timer();
        t.start(method(:reread), READ_MS, true);
        _timer = t;
    }

    function onHide() as Void {
        if (_timer != null) { (_timer as Timer.Timer).stop(); }
        _timer = null;
    }

    // The old state goes first, so the glance never holds two in its 64 KB.
    function reread() as Void {
        _state = null;
        _state = savedState();
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var s = new Snapshot();
        var t = _state;
        if (t != null) {
            s.readings = t.readings;
            s.trend = t.trend;
        }
        s.now = Time.now().value();
        var st = new Status(s);
        var level = st.level();
        dc.setAntiAlias(true);
        _chart.draw(dc, s, level);
        if (level == Status.NONE) {
            Draw.textAt(dc, 1, ROW_Y, "No reading", Draw.words(36), Draw.WARN);
            return;
        }
        drawReading(dc, 1, ROW_Y, 46, st, true);
        Draw.pen(dc, level == Status.OLD ? Draw.WARN : Draw.META);
        dc.drawText(RIGHT, ROW_Y, Draw.words(31), st.ageText(), Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
