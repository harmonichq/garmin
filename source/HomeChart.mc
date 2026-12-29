import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

// The home screen's chart: the line to the last reading, then where it is forecast to go,
// with its numbers, its hours and the lowest point ahead. Tapping it steps through 1, 3,
// 6, 12 and 24 hours; at 12 and 24 there is no forecast, as on the phone.
class HomeChart extends Chart {
    const HOURS = [1, 3, 6, 12, 24];
    // The target lines run from X0 to here, whatever the line does.
    const RIGHT = 430;
    // An old reading stays this far left of the ring at now.
    const TRAIL = 26;
    // The radius of the forecast's dots at 15 and 30 minutes.
    const DOT = 5.5;

    // Something is asked of him under the chart, which is then shorter.
    var bar as Boolean = false;

    private var _forecast as Forecast or Null = null;   // the one drawn
    private var _bar as Boolean = false;

    function initialize() {
        Chart.initialize();
        X0 = 84;
        PICTURE_Y = 160;
        PICTURE_H = 170;
        PICTURE_W = 454;
    }

    function next() as Void {
        hours = HOURS[(HOURS.indexOf(hours) + 1) % HOURS.size()] as Number;
    }

    function draw(dc as Graphics.Dc, s as Snapshot, level as Status.Level) as Void {
        var late = level == Status.OLD || level == Status.NONE;
        var f = late || hours >= 12 ? null : s.forecast;
        if (f != _forecast || bar != _bar) { _readings = null; }   // drawn again
        _forecast = f;
        _bar = bar;
        X1 = f != null ? RIGHT : late ? RIGHT - 17 : RIGHT - 26;
        Y0 = bar ? 180 : 182;
        Y1 = bar ? 246 : 290;
        Chart.draw(dc, s, level);
    }

    // It ends 2 hours past the last reading with a forecast, at that reading without one,
    // and at now once the reading is old.
    function span(s as Snapshot) as [Number, Number] {
        var n = s.readings.size();
        var wide = hours * 3600;
        if (n == 0) { return [s.now - wide, s.now]; }
        var end = s.readings[n - 1][0];
        if (_forecast != null) { return [end - wide, end + 7200]; }
        var level = levelOf(s);
        if (level == Status.OLD || level == Status.NONE) {
            end += TRAIL * wide / (X1 - X0);
            if (s.now > end) { end = s.now; }
        }
        return [end - wide, end];
    }

    // 45 to 205, widened to fit the readings and the forecast.
    function scale(s as Snapshot) as [Number, Number] {
        var sp = span(s);
        var lo = 45;
        var hi = 205;
        for (var i = 0; i < s.readings.size(); i++) {
            var r = s.readings[i];
            if (r[0] < sp[0]) { continue; }
            if (r[1] - 5 < lo) { lo = r[1] - 5; }
            if (r[1] + 8 > hi) { hi = r[1] + 8; }
        }
        var f = _forecast;
        if (f != null) {
            for (var i = 0; i < f.line.size(); i++) {
                var v = f.line[i];
                if (v - 5 < lo) { lo = v - 5; }
                if (v + 8 > hi) { hi = v + 8; }
            }
        }
        return [lo, hi];
    }

    // The target lines, with their numbers beside them and the hours under them.
    protected function targets(dc as Graphics.Dc, sc as [Number, Number]) as Void {
        var f = Draw.words(31);
        var high = y(180, sc);
        var low = y(70, sc);
        greenDots(dc, high - 2, X0, RIGHT);
        greenDots(dc, low - 2, X0, RIGHT);
        Draw.textTo(dc, X0 - 10, high, "180", f, Draw.META);
        Draw.textTo(dc, X0 - 10, low, "70", f, Draw.META);
        Draw.textAt(dc, X0, low + 24, hours + "h", f, Draw.META);
    }

    protected function halo(dc as Graphics.Dc, x as Float, y as Float, c as Number) as Void {}

    protected function mark(dc as Graphics.Dc, s as Snapshot, sp as [Number, Number], sc as [Number, Number], late as Boolean) as Void {
        var last = s.readings[s.readings.size() - 1];
        var lx = x(last[0], sp);
        var ly = y(last[1], sc);
        if (_forecast != null) { ahead(dc, _forecast as Forecast, last, sp, sc); }
        if (late) {
            Draw.pen(dc, Draw.META);
            for (var dx = lx + 14; dx < X1 - 9; dx += 11) { dc.fillCircle(dx, ly, 2); }
            ring(dc, X1.toFloat(), ly, 8, Draw.META);
        }
        Draw.pen(dc, late ? Draw.META : zoneColour(last[1]));
        dc.fillCircle(lx, ly, 12);
        Draw.pen(dc, 0xFFFFFF);
        dc.fillCircle(lx, ly, 6);
    }

    private function ring(dc as Graphics.Dc, x as Float, y as Float, r as Number, c as Number) as Void {
        Draw.pen(dc, c);
        dc.fillCircle(x, y, r + 1.75);
        Draw.pen(dc, 0);
        dc.fillCircle(x, y, r - 1.75);
    }

    // The forecast from the last reading on, as the phone's chart draws it: the pump's to
    // 30 minutes, solid and blue with dots at 15 and 30, then Harmonic's, dashed. The
    // lowest point is named, and ringed where no dot is in the way.
    private function ahead(dc as Graphics.Dc, f as Forecast, last as [Number, Number], sp as [Number, Number], sc as [Number, Number]) as Void {
        var from = [x(last[0], sp), y(last[1], sc)] as [Float, Float];
        var rest = [] as Array<[Float, Float]>;   // Harmonic's, from the pump's last point on
        var low = 0;                              // where in it the lowest point is
        var dots = [] as Array<[Float, Float]>;
        for (var i = 0; i < f.line.size(); i++) {
            var t = f.at + (i + 1) * Forecast.STEP;
            if (t <= last[0]) { continue; }
            var to = [x(t, sp), y(f.line[i], sc)] as [Float, Float];
            if (i < Forecast.PUMPS) {
                Draw.pen(dc, Draw.BLUE);
                dc.setPenWidth(5);
                dc.drawLine(from[0], from[1], to[0], to[1]);
                dc.fillCircle(to[0], to[1], 2);
                if (i % 3 == 2) { dots.add(to); }
            } else {
                if (rest.size() == 0) { rest.add(from); }
                rest.add(to);
                if (t == f.lowestAt) { low = rest.size() - 1; }
            }
            from = to;
        }
        Draw.pen(dc, Draw.META);
        if (rest.size() > 0) { dashed(dc, through(rest, low), DOT); }
        Draw.pen(dc, Draw.BLUE);
        for (var i = 0; i < dots.size(); i++) { dc.fillCircle(dots[i][0], dots[i][1], DOT); }

        var c = f.lowest < Reading.LOW_BELOW ? Draw.LOW : Draw.INK;
        var lx = x(f.lowestAt, sp);
        var ly = y(f.lowest < 40 ? 40 : f.lowest, sc);
        if (f.lowestAt > f.at + Forecast.PUMPS * Forecast.STEP) { ring(dc, lx, ly, 7, c); }
        lowest(dc, last[1], Status.glucose(f.lowest), c, lx, ly, y(70, sc));
    }

    // Dashes 9 px long and 8 apart along p, the first `skip` px from its start. The watch
    // draws to whole pixels, so dashes that each round their own ends tilt against each
    // other. On a gentle stretch they are therefore parts of one line from end to end, seen
    // only where the dashes are; on a steep one, where that would cut their ends askew,
    // they are all one shape.
    private function dashed(dc as Graphics.Dc, p as Array<[Float, Float]>, skip as Float) as Void {
        dc.setPenWidth(4);
        var start = skip;   // px from this stretch's start to a dash's
        for (var i = 0; i < p.size() - 1; i++) {
            var a = p[i];
            var b = p[i + 1];
            var dx = b[0] - a[0];
            var dy = b[1] - a[1];
            var long = Math.sqrt(dx * dx + dy * dy).toFloat();
            dx /= long;
            dy /= long;
            for (; start < long; start += 17) {
                var from = start < 0 ? 0.0 : start;   // it began before the bend
                var to = start + 9 > long ? long : start + 9;
                if (dy.abs() < 0.25) {
                    // 1.5 px longer at each end, as the round ends make a steep one.
                    var left = Math.round(a[0] + dx * from - 1.5).toNumber();
                    dc.setClip(left, 0, Math.round(a[0] + dx * to + 1.5).toNumber() - left, 454);
                    dc.drawLine(a[0], a[1], b[0], b[1]);
                    dc.clearClip();
                } else {
                    var fx = Math.round(a[0] + dx * from).toNumber();
                    var fy = Math.round(a[1] + dy * from).toNumber();
                    dc.drawLine(fx, fy, fx + Math.round(dx * (to - from)), fy + Math.round(dy * (to - from)));
                }
                if (start + 9 > long) { break; }   // it goes on past the bend
            }
            start -= long;
        }
    }

    // p with only the points where it turns: a point within a pixel of the straight line
    // between those kept is left out.
    static function turns(p as Array<[Float, Float]>) as Array<[Float, Float]> {
        var n = p.size();
        if (n < 3) { return p; }
        var a = p[0];
        var b = p[n - 1];
        var dx = b[0] - a[0];
        var dy = b[1] - a[1];
        var far = Math.sqrt(dx * dx + dy * dy);
        var at = 0;
        for (var i = 1; i < n - 1; i++) {
            var off = (dx * (p[i][1] - a[1]) - dy * (p[i][0] - a[0])).abs();
            if (off > far) {
                far = off;
                at = i;
            }
        }
        if (at == 0) { return [a, b]; }
        return through(p, at);
    }

    // The same, with the point at `at` kept too: the line runs straight to Lowest's ring.
    static function through(p as Array<[Float, Float]>, at as Number) as Array<[Float, Float]> {
        var out = turns(p.slice(0, at + 1));
        out.addAll(turns(p.slice(at, null)).slice(1, null));
        return out;
    }

    // "Lowest 121", under the 70 line and the point itself, or over the line when he is
    // below 70, kept inside the round screen. Black behind it keeps it off the lines.
    private function lowest(dc as Graphics.Dc, now as Number, v as String, c as Number, lx as Float, ly as Float, low as Float) as Void {
        var foot = Y1 - _oy + 18;
        var at = ly + 27;
        if (at > foot) { at = foot; }
        if (at < low + 24) { at = low + 24; }
        if (now < Reading.LOW_BELOW) { at = low - 34; }
        var f = Draw.words(31);
        var w1 = dc.getTextWidthInPixels("Lowest ", f);
        var w = w1 + dc.getTextWidthInPixels(v, f);
        var off = (at + _oy - Draw.R).abs() + 14;
        var edge = 221 + Math.sqrt(Draw.R * Draw.R - off * off);
        if (edge > RIGHT) { edge = RIGHT; }
        var left = lx - w / 2;
        if (left > edge - w) { left = edge - w; }
        for (var i = 0; i < 8; i++) {
            var a = i * Math.PI / 4;
            Draw.textAt(dc, left + 4 * Math.cos(a), at + 4 * Math.sin(a), "Lowest " + v, f, 0);
        }
        Draw.textAt(dc, left, at, "Lowest ", f, Draw.META);
        Draw.textAt(dc, left + w1, at, v, f, c);
    }
}
