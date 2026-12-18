import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

// Glucose's chart: the line between its target lines, the bolus dots under it, its
// numbers and its hours. Tapping it steps through 1, 3, 6, 12 and 24 hours.
// The data field draws the same chart in its own rectangle (place), with only the line,
// its target lines and the old reading's trail (data field design, Bans); so does the
// glance, over Garmin's grey card (ground).
(:glance)
class Chart {
    const HOURS = [1, 3, 6, 12, 24];
    // Where the line runs, in the screen's or the field's pixels: Glucose's by default.
    var X0 as Number = 34;
    var X1 as Number = 414;
    var Y0 as Number = 168;
    var Y1 as Number = 326;
    const DOT_Y = 329;
    // Glucose's chart has its numbers, bolus dots and hours; the field's has none.
    private var _full as Boolean = true;
    // A bolus dot left of this would cover the "70" (design: the scale beats an old dot).
    const DOT_CLEAR_X = 86;
    // Readings further apart than this are not joined.
    const BREAK = 15 * 60;

    var hours as Number = 3;

    // The card under the chart, where it is not black: the glance's, a grey that darkens
    // evenly from the chart's left (the first colour) to its right. The glow is mixed with
    // the card under it as it is with black, the edges round the last reading's dot and
    // the ring at now take the card's colour, and the shading, the target lines and the
    // halo round the last reading are drawn see-through.
    var ground as [Number, Number] or Null = null;

    // The field's chart: the line in this rectangle, and its picture just around it.
    function place(x0 as Number, y0 as Number, x1 as Number, y1 as Number) as Void {
        X0 = x0;
        X1 = x1;
        Y0 = y0;
        Y1 = y1;
        _full = false;
        PICTURE_Y = y0 - 32;
        PICTURE_H = y1 + 22 - PICTURE_Y;
        PICTURE_W = x1 + 24;
        _picture = null;
        _shadeTop = -1;
    }

    function next() as Void {
        var i = HOURS.indexOf(hours);
        hours = HOURS[(i + 1) % HOURS.size()] as Number;
    }

    // The time shown, [start, end]. It ends at the last reading while that is current,
    // and at now once it is old, so the dotted trail can run from one to the other.
    function span(s as Snapshot) as [Number, Number] {
        var n = s.readings.size();
        var level = levelOf(s);
        var end = (n == 0 || level == Status.OLD || level == Status.NONE) ? s.now : s.readings[n - 1][0];
        return [end - hours * 3600, end];
    }

    // The mg/dL at the bottom and top of the chart: 45 to 215, widened to fit a reading
    // outside it.
    function scale(s as Snapshot) as [Number, Number] {
        var sp = span(s);
        var lo = 45;
        var hi = 215;
        for (var i = 0; i < s.readings.size(); i++) {
            var r = s.readings[i];
            if (r[0] < sp[0] || r[0] > sp[1]) { continue; }
            if (r[1] - 5 < lo) { lo = r[1] - 5; }
            if (r[1] + 5 > hi) { hi = r[1] + 5; }
        }
        return [lo, hi];
    }

    // The reading's level: worked out once per draw, while one runs.
    private var _drawing as Status.Level or Null = null;

    private function levelOf(s as Snapshot) as Status.Level {
        var l = _drawing;
        return l != null ? l : new Status(s).level();
    }

    function x(t as Number, sp as [Number, Number]) as Float {
        return X0 + (X1 - X0) * (t - sp[0]) / (sp[1] - sp[0]).toFloat();
    }

    function y(v as Numeric, sc as [Number, Number]) as Float {
        return Y1 - _oy - (v - sc[0]) * (Y1 - Y0) / (sc[1] - sc[0]).toFloat();
    }

    // Where the bolus dots go: one per bolus in the time shown, except any that would
    // cover the chart's numbers.
    function dots(s as Snapshot) as Array<Float> {
        var sp = span(s);
        var out = [] as Array<Float>;
        for (var i = 0; i < s.boluses.size(); i++) {
            var t = s.boluses[i][0];
            if (t < sp[0] || t > sp[1]) { continue; }
            var at = x(t, sp);
            if (at > DOT_CLEAR_X) { out.add(at); }
        }
        return out;
    }

    // Draws the chart from a picture, made again only when what it shows changes: the
    // readings, the boluses, the hours, the reading's level and, while the reading is
    // old, the minute (the dotted trail runs to now).
    // The picture is held, which locks it in the watch's graphics memory: one that is
    // not held can be dropped when that memory fills, and comes back blank. With no room
    // for it, the chart is drawn straight onto the screen instead.
    // False when what it drew is the quick picture (see quick): draw again soon for the
    // whole chart.
    function draw(dc as Graphics.Dc, s as Snapshot, level as Status.Level) as Boolean {
        _drawing = level;
        var minute = level == Status.OLD || level == Status.NONE ? s.now / 60 : 0;
        var bmp = _picture;
        if (bmp == null || _plain || s.readings != _readings || s.boluses != _boluses || hours != _hours || level != _level || minute != _minute) {
            if (bmp == null) {
                try {
                    var o = {:width => PICTURE_W, :height => PICTURE_H};
                    if (ground != null) { o[:alphaBlending] = Graphics.ALPHA_BLENDING_FULL; }
                    bmp = Graphics.createBufferedBitmap(o).get() as Graphics.BufferedBitmap or Null;
                } catch (e) {
                    bmp = null;
                }
                if (bmp == null) {
                    paint(dc, s, false);
                    _drawing = null;
                    return true;
                }
                _picture = bmp;
            }
            var bdc = bmp.getDc();
            bdc.setColor(Graphics.COLOR_TRANSPARENT, Graphics.COLOR_TRANSPARENT);
            bdc.clear();
            bdc.setAntiAlias(true);
            _plain = quick;
            quick = false;
            _oy = PICTURE_Y;
            paint(bdc, s, _plain);
            _oy = 0;
            _readings = s.readings;
            _boluses = s.boluses;
            _hours = hours;
            _level = level;
            _minute = minute;
        }
        dc.drawBitmap(0, PICTURE_Y, bmp);
        _drawing = null;
        return !_plain;
    }

    // Set by a screen as it opens: the next picture made is the quick one, the line
    // without the glow and shading round it, which take most of the chart's time to draw.
    // The draw after makes the whole picture.
    var quick as Boolean = false;
    private var _plain as Boolean = false;   // the picture held is the quick one

    // The picture covers the chart from its glow's top to the hours under it.
    private var PICTURE_Y as Number = 136;
    private var PICTURE_H as Number = 300;
    private var PICTURE_W as Number = 454;
    private var _picture as Graphics.BufferedBitmap or Null = null;   // held: see draw()
    private var _oy as Number = 0;   // PICTURE_Y while painting the picture
    private var _readings as Object or Null = null;
    private var _boluses as Object or Null = null;
    private var _hours as Number = 0;
    private var _level as Number = -1;
    private var _minute as Number = 0;

    // plain: the quick picture, without the glow, the halo round the last reading and
    // the shading.
    private function paint(dc as Graphics.Dc, s as Snapshot, plain as Boolean) as Void {
        var sp = span(s);
        var sc = scale(s);
        var level = levelOf(s);
        var runs = lines(s, sp, sc);
        var n = s.readings.size();
        var shown = n > 0 && s.readings[n - 1][0] >= sp[0];
        var late = level == Status.OLD || level == Status.NONE;
        // The watch cannot blend a line over what is under it, so the glow is drawn
        // first, solid, and the shading then covers the half of it below the line.
        if (!plain) {
            trace(dc, runs, sc, [[20, 0.07], [14, 0.13], [10, 0.22]], true);
            if (shown && !late) {
                var last = s.readings[n - 1];
                tint(dc, zoneColour(last[1]), 0.30);
                dc.fillCircle(x(last[0], sp), y(last[1], sc), 17);
            }
            shade(dc, runs);
        }
        if (_full) {
            targetLine(dc, y(180, sc));
            targetLine(dc, y(70, sc));
        } else {
            greenDots(dc, y(180, sc) - 2, X0 - 6, X1 + 6);
            greenDots(dc, y(70, sc) - 2, X0 - 6, X1 + 6);
        }
        trace(dc, runs, sc, [[6, 1.0]], !plain);

        if (shown) {
            var last = s.readings[n - 1];
            var lx = x(last[0], sp);
            var ly = y(last[1], sc);
            var c = zoneColour(last[1]);
            if (late) {
                var count = (s.now - last[0]) / 60 / 7;
                var under = ground != null ? cardAt(X1) : 0;
                Draw.pen(dc, Draw.META);
                for (var k = 1; k <= count; k++) { dc.fillCircle(lx + (X1 - lx) * k / (count + 1), ly, 3); }
                dc.fillCircle(X1, ly, 11);
                Draw.pen(dc, under);
                dc.fillCircle(X1, ly, 7);
                if (ground != null) { Draw.pen(dc, cardAt(lx)); }
                dc.fillCircle(lx, ly, 10.5);
                Draw.pen(dc, c);
                dc.fillCircle(lx, ly, 7.5);
            } else {
                Draw.pen(dc, c);
                dc.fillCircle(lx, ly, 12);
                Draw.pen(dc, 0xFFFFFF);
                dc.fillCircle(lx, ly, 7);
            }
        }

        if (!_full) { return; }
        var f = Draw.words(31);
        Draw.textAt(dc, 32, y(180, sc) - 20, "180", f, Draw.META);
        Draw.textAt(dc, 38, y(70, sc) + 22, "70", f, Draw.META);

        var d = dots(s);
        for (var i = 0; i < d.size(); i++) {
            Draw.pen(dc, 0);
            dc.fillCircle(d[i], DOT_Y - _oy, 11);
            Draw.pen(dc, Draw.BLUE);
            dc.fillCircle(d[i], DOT_Y - _oy, 7);
        }
        drawHours(dc);
    }

    // The hours under the chart, the one shown on a raised key.
    private function drawHours(dc as Graphics.Dc) as Void {
        var widths = [34, 36, 34, 49, 51];
        var f = Draw.words(31);
        var at = Draw.R - 114;
        for (var i = 0; i < HOURS.size(); i++) {
            var h = HOURS[i] as Number;
            var w = (widths[i] as Number) + (h == hours ? 21 : 0);
            if (h == hours) {
                Draw.pen(dc, 0x3A404A);
                dc.fillRoundedRectangle(at + 2, 384 - _oy, w - 4, 42, 11);
                dc.setStroke(Draw.hair([0x3A404A, 0x3A404A], 42));
                dc.setPenWidth(1.5);
                dc.drawRoundedRectangle(at + 2, 384 - _oy, w - 4, 42, 11);
            }
            Draw.text(dc, at + w / 2.0, 406 - _oy, h == hours ? h + "h" : h.toString(), f, h == hours ? Draw.INK : Draw.META);
            at += w;
        }
    }

    // The readings in the time shown as smoothed runs of points, broken at gaps.
    private function lines(s as Snapshot, sp as [Number, Number], sc as [Number, Number]) as Array<Array<[Float, Float]>> {
        var runs = [] as Array<Array<[Float, Float]>>;
        var run = [] as Array<[Float, Float]>;
        var prev = 0;
        // Every reading up to 6 hours; every second at 12 and every fourth at 24, as in the
        // design's 24-hour picture, so the watch draws at most about 75 points.
        var every = hours <= 6 ? 1 : hours / 6;
        var n = s.readings.size();
        for (var i = 0; i < n; i++) {
            var r = s.readings[i];
            if (r[0] < sp[0] || r[0] > sp[1]) { continue; }
            if ((n - 1 - i) % every != 0) { continue; }
            if (run.size() > 0 && r[0] - prev > BREAK + (every - 1) * 300) {
                runs.add(smooth(run));
                run = [] as Array<[Float, Float]>;
            }
            run.add([x(r[0], sp), y(r[1], sc)]);
            prev = r[0];
        }
        if (run.size() > 0) { runs.add(smooth(run)); }
        return runs;
    }

    // The same curve as draw4's smooth(): a Catmull-Rom spline through the readings.
    private function smooth(p as Array<[Float, Float]>) as Array<[Float, Float]> {
        var n = p.size();
        if (n < 3) { return p; }
        var out = [p[0]] as Array<[Float, Float]>;
        for (var i = 0; i < n - 1; i++) {
            var a = p[i > 0 ? i - 1 : 0];
            var b = p[i];
            var c = p[i + 1];
            var e = p[i + 2 < n ? i + 2 : n - 1];
            var c1x = b[0] + (c[0] - a[0]) / 6;
            var c1y = b[1] + (c[1] - a[1]) / 6;
            var c2x = c[0] - (e[0] - b[0]) / 6;
            var c2y = c[1] - (e[1] - b[1]) / 6;
            var m = ((c[0] - b[0]) / 3).toNumber();
            if (m < 1) { m = 1; }
            if (m > 8) { m = 8; }
            for (var k = 1; k <= m; k++) {
                var t = k / m.toFloat();
                var u = 1 - t;
                out.add([u * u * u * b[0] + 3 * u * u * t * c1x + 3 * u * t * t * c2x + t * t * t * c[0],
                         u * u * u * b[1] + 3 * u * u * t * c1y + 3 * u * t * t * c2y + t * t * t * c[1]]);
            }
        }
        return out;
    }

    // Blue-grey shading under the line, fading out below the chart.
    private function shade(dc as Graphics.Dc, runs as Array<Array<[Float, Float]>>) as Void {
        var top = Y1 - _oy;
        for (var i = 0; i < runs.size(); i++) {
            for (var k = 0; k < runs[i].size(); k++) {
                if (runs[i][k][1] < top) { top = runs[i][k][1].toNumber(); }
            }
        }
        var foot = Y1 + 18 - _oy;
        if (top >= foot) { return; }
        var h = foot - top;
        if (_shadeTop != top) {
            _shade = shading(h);
            _shadeTop = top;
        }
        // With no room for the shading's picture, it is one colour, its strongest.
        var flat = strength(0x7F9BBF, ground == null ? 0.62 : SHADE_ON_CARD);
        if (ground != null) {
            columns(dc, runs, top, foot, flat);
            return;
        }
        // One four-sided piece per step: the watch fills only convex shapes.
        dc.setAntiAlias(false);
        var quad = [[0, 0], [0, 0], [0, foot], [0, foot]] as Array<Graphics.Point2D>;
        for (var i = 0; i < runs.size(); i++) {
            var run = runs[i];
            for (var k = 0; k < run.size() - 1; k++) {
                var a = run[k];
                var b = run[k + 1];
                // The texture starts at this piece's top; shift it to the chart's.
                var high = (a[1] < b[1] ? a[1] : b[1]).toNumber();
                var t = _shade;
                dc.setFill(t != null ? new Graphics.BitmapTexture({:bitmap => t, :offsetX => 0, :offsetY => high - top}) : flat);
                quad[0] = [a[0], a[1]];
                quad[1] = [b[0] + 1, b[1]];
                quad[2] = [b[0] + 1, foot];
                quad[3] = [a[0], foot];
                dc.fillPolygon(quad);
            }
        }
        dc.setAntiAlias(true);
    }

    // Over the card the shading is see-through, so no two pieces may overlap: one column
    // a pixel wide per x, from the line down.
    private function columns(dc as Graphics.Dc, runs as Array<Array<[Float, Float]>>, top as Number, foot as Number, flat as Number) as Void {
        dc.setAntiAlias(false);
        for (var i = 0; i < runs.size(); i++) {
            var run = runs[i];
            for (var k = 0; k < run.size() - 1; k++) {
                var a = run[k];
                var b = run[k + 1];
                var x0 = Math.ceil(a[0]).toNumber();
                var x1 = Math.ceil(b[0]).toNumber();
                for (var x = x0; x < x1; x++) {
                    var yy = (a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0])).toNumber();
                    if (yy >= foot) { continue; }
                    var t = _shade;
                    dc.setFill(t != null ? new Graphics.BitmapTexture({:bitmap => t, :offsetX => 0, :offsetY => yy - top}) : flat);
                    dc.fillRectangle(x, yy, 1, foot - yy);
                }
            }
        }
        dc.setAntiAlias(true);
    }

    // The glance's picture shades a little more strongly than Glucose's (draw4: glance).
    const SHADE_ON_CARD = 0.75;
    private var _shade as Graphics.BufferedBitmap or Null = null;   // held, as the chart's picture
    private var _shadeTop as Number = -1;

    // The shading's colours, h rows deep, as a picture; null with no room for one.
    private function shading(h as Number) as Graphics.BufferedBitmap or Null {
        var shade = null;
        try {
            // Two spare rows of the last colour, so a piece's bottom edge never wraps to the top.
            var o = {:width => 2, :height => h + 2};
            if (ground != null) { o[:alphaBlending] = Graphics.ALPHA_BLENDING_FULL; }
            shade = Graphics.createBufferedBitmap(o).get() as Graphics.BufferedBitmap or Null;
        } catch (e) {
            return null;
        }
        if (shade == null) { return null; }
        var bdc = shade.getDc();
        for (var i = 0; i < h + 2; i++) {
            var f = i < h ? i / (h - 1.0) : 1.0;
            var c = Draw.mix(0x7F9BBF, 0x2D3944, f);
            if (ground == null) {
                bdc.setColor(Draw.dim(c, 0.62 * (1 - f)), Graphics.COLOR_TRANSPARENT);
            } else {
                bdc.setStroke(strength(c, SHADE_ON_CARD * (1 - f)));
            }
            bdc.drawLine(0, i, 2, i);
        }
        return shade;
    }

    // A dotted target line centred on y: green dots, drawn once into a picture. With no
    // room for the picture, the dots are drawn one by one.
    private function targetLine(dc as Graphics.Dc, y as Float) as Void {
        var b = _dotted;
        if (b == null) {
            try {
                b = Graphics.createBufferedBitmap({:width => 454, :height => 5, :alphaBlending => Graphics.ALPHA_BLENDING_FULL}).get() as Graphics.BufferedBitmap or Null;
            } catch (e) {
                b = null;
            }
            if (b != null) {
                var bdc = b.getDc();
                bdc.setColor(Graphics.COLOR_TRANSPARENT, Graphics.COLOR_TRANSPARENT);
                bdc.clear();
                greenDots(bdc, 0, 0, 454);
                _dotted = b;
            }
        }
        if (b != null) {
            dc.drawBitmap(0, y - 2, b);
        } else {
            greenDots(dc, y - 2, 0, 454);
        }
    }

    private function greenDots(dc as Graphics.Dc, y as Numeric, from as Number, to as Number) as Void {
        tint(dc, Draw.GREEN, 0.8);
        for (var tx = from + 1; tx < to; tx += 9) { dc.fillRectangle(tx, y + 1, 3, 3); }
    }

    private var _dotted as Graphics.BufferedBitmap or Null = null;

    // The line in its zone colours, in layers of [width, strength over black]. round:
    // a round join at every point, half the line's time; the quick picture goes without.
    private function trace(dc as Graphics.Dc, runs as Array<Array<[Float, Float]>>, sc as [Number, Number], layers as Array<Array<Numeric> >,
                           round as Boolean) as Void {
        var hy = y(180, sc);
        var ly = y(70, sc);
        var zones = [Draw.HIGH, Draw.SAGE, Draw.LOW];
        for (var l = 0; l < layers.size(); l++) {
            var w = layers[l][0] as Number;
            var a = layers[l][1] as Float;
            var pens = new Array<Number>[3];
            for (var z = 0; z < 3; z++) { pens[z] = Draw.argb(255, Draw.dim(zones[z] as Number, a)); }
            var over = ground != null && a < 1.0;   // a glow, mixed with the card under it
            dc.setPenWidth(w);
            for (var i = 0; i < runs.size(); i++) {
                var run = runs[i];
                var was = -1;
                if (run.size() > 1) {
                    var z0 = run[0][1] < hy ? 0 : run[0][1] > ly ? 2 : 1;
                    dc.setFill(over ? onCard(zones[z0] as Number, a, run[0][0]) : pens[z0]);
                    dc.fillCircle(run[0][0], run[0][1], w / 2);
                }
                for (var k = 0; k < run.size() - 1; k++) {
                    var p = run[k];
                    var q = run[k + 1];
                    var my = (p[1] + q[1]) / 2;
                    var z = my < hy ? 0 : my > ly ? 2 : 1;
                    if (over) {
                        var p2 = onCard(zones[z] as Number, a, q[0]);
                        dc.setStroke(p2);
                        dc.setFill(p2);
                    } else if (z != was) {
                        dc.setStroke(pens[z]);
                        dc.setFill(pens[z]);
                        was = z;
                    }
                    dc.drawLine(p[0], p[1], q[0], q[1]);
                    if (round || k == run.size() - 2) { dc.fillCircle(q[0], q[1], w / 2); }
                }
            }
        }
    }

    // The card's colour at x.
    private function cardAt(x as Numeric) as Number {
        var g = ground as [Number, Number];
        var t = (x - X0) / (X1 - X0).toFloat();
        return Draw.mix(g[0], g[1], t < 0 ? 0.0 : t > 1 ? 1.0 : t);
    }

    // A colour at a strength over the card at x, as one solid colour.
    private function onCard(c as Number, a as Float, x as Numeric) as Number {
        return Draw.argb(255, Draw.mix(cardAt(x), c, a));
    }

    // A colour at a strength: over black, as one solid colour; over the card, see-through.
    private function strength(c as Number, a as Float) as Number {
        return ground == null ? Draw.argb(255, Draw.dim(c, a)) : Draw.argb((a * 255).toNumber(), c);
    }

    private function tint(dc as Graphics.Dc, c as Number, a as Float) as Void {
        if (ground == null) {
            Draw.pen(dc, Draw.dim(c, a));
        } else {
            var p = strength(c, a);
            dc.setFill(p);
            dc.setStroke(p);
        }
    }

    static function zoneColour(v as Numeric) as Number {
        return v < 70 ? Draw.LOW : v > 180 ? Draw.HIGH : Draw.SAGE;
    }
}
