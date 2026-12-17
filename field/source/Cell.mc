import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

// Where the field draws in its cell, in the cell's own pixels (data field design, Size
// classes): the number's row, whether the age line shows under it, and, by class, the
// chart and insulin on board.
class Layout {
    var size as Symbol = :small;   // :full, :half or :small
    var px as Number = 50;          // the number's size
    var age as Boolean = false;     // the age line under the number
    var rowX as Number = 0;         // the number's row: left, top and width
    var rowY as Number = 0;
    var rowW as Number = 0;
    var chart as [Number, Number, Number, Number] or Null = null;   // x0, y0, x1, y1
    var iobY as Number or Null = null;

    function initialize() {}
}

// Fits the locked picture's layout to any cell: the number as large as the cell and the
// round edge leave, sized for its widest reading so it never changes size with the state.
module Cell {
    const R = 227;
    // Garmin's number sizes on this watch, in px.
    const SIZES = [161, 132, 117, 102, 87, 77, 68, 59, 50];
    // The Venu 4 45mm's cells, from its simulator.json: width, height, the sides the round
    // edge cuts (WatchUi.DataField.OBSCURE_*), and where the cell sits on the screen.
    const CELLS = [[454, 454, 15, 0, 0], [454, 225, 7, 0, 0], [454, 226, 13, 0, 228], [454, 158, 7, 0, 0], [454, 128, 5, 0, 158],
        [454, 163, 13, 0, 291], [454, 146, 7, 0, 0], [454, 157, 5, 0, 149], [454, 145, 13, 0, 309], [255, 226, 9, 0, 228],
        [226, 226, 12, 228, 228], [454, 161, 7, 0, 0], [225, 135, 1, 0, 164], [225, 135, 4, 228, 164], [454, 152, 13, 0, 302],
        [225, 225, 3, 0, 0], [225, 225, 6, 228, 0], [225, 226, 9, 0, 228], [225, 226, 12, 228, 228], [454, 113, 7, 0, 0],
        [454, 109, 5, 0, 116], [454, 112, 5, 0, 228], [454, 111, 13, 0, 343], [225, 112, 1, 0, 228], [225, 112, 4, 228, 228],
        [225, 109, 1, 0, 116], [225, 109, 4, 229, 116], [454, 78, 7, 0, 0], [225, 94, 1, 0, 83], [225, 94, 4, 228, 83],
        [454, 82, 5, 0, 185], [225, 94, 1, 0, 277], [225, 94, 4, 228, 277], [454, 78, 13, 0, 376], [225, 94, 1, 0, 180],
        [225, 94, 4, 228, 180]];

    // Where a cell of this size and these cut sides sits on the screen. Where several fit,
    // the one the round edge cuts most, so what is laid out fits in any of them; for a cell
    // this watch does not list, the sides say where it is.
    function where(w as Number, h as Number, flags as Number) as [Number, Number] {
        var best = null;
        var far = -1.0;
        for (var i = 0; i < CELLS.size(); i++) {
            var c = CELLS[i] as Array<Number>;
            if (c[0] != w || c[1] != h || c[2] != flags) { continue; }
            var d = (c[3] + w / 2.0 - R).abs() + (c[4] + h / 2.0 - R).abs();
            if (d > far) {
                far = d;
                best = [c[3], c[4]];
            }
        }
        if (best != null) { return best as [Number, Number]; }
        var x = (flags & WatchUi.DataField.OBSCURE_LEFT) != 0 ? 0 : (flags & WatchUi.DataField.OBSCURE_RIGHT) != 0 ? 454 - w : (454 - w) / 2;
        var y = (flags & WatchUi.DataField.OBSCURE_TOP) != 0 ? 0 : (flags & WatchUi.DataField.OBSCURE_BOTTOM) != 0 ? 454 - h : (454 - h) / 2;
        return [x, y];
    }

    // The layout for a cell w x h whose cut sides are flags. dc measures the text.
    function layout(dc as Graphics.Dc, w as Number, h as Number, flags as Number) as Layout {
        var at = where(w, h, flags);
        var c = [at[0], at[1], w, h] as Array<Number>;
        var out = null;
        if (w >= 454 && h >= 454) { out = full(dc, c); }
        else if (w >= 454 && h >= 200) { out = half(dc, c); }
        if (out == null) { out = small(dc, c); }
        return out;
    }

    // B: number, age, the chart, then insulin on board where the screen is still wide
    // enough for its line.
    function full(dc as Graphics.Dc, c as Array<Number>) as Layout or Null {
        var ch = 84;
        var iw = dc.getTextWidthInPixels("10.00 U on board", Draw.words(31)) + 31 * 1.02 + 8;
        var tail = c[3] - (R + Math.sqrt(R * R - Math.pow(iw / 2 + 16, 2)) - 31 - 10);
        for (var i = 0; i < SIZES.size(); i++) {
            var p = SIZES[i] as Number;
            if (p < 77) { break; }
            var m = measure(dc, p, true);
            var b = box(c, m[1], 10, null, c[1] + c[3] - 10 - ch - 14 - tail);
            if (b == null || b[2] < m[0]) { continue; }
            var g = box(c, ch, 16, b[1] + m[1] + 14, c[1] + c[3] - 10 - tail);
            if (g == null || g[2] < 170) { continue; }
            var l = row(c, :full, p, true, b);
            l.chart = [g[0] - c[0], g[1] + 8 - c[1], g[0] + g[2] - c[0], g[1] + ch - 8 - c[1]];
            l.iobY = (c[3] - tail + 16).toNumber();
            return l;
        }
        return null;
    }

    // The half screen: number and arrow on top, the chart under it using most of the half.
    function half(dc as Graphics.Dc, c as Array<Number>) as Layout or Null {
        var heights = [112, 100, 90, 80, 70];
        for (var k = 0; k < heights.size(); k++) {
            var ch = heights[k] as Number;
            for (var i = 0; i < SIZES.size(); i++) {
                var p = SIZES[i] as Number;
                if (p < 68) { break; }
                var m = measure(dc, p, false);
                var b = box(c, m[1], 10, null, c[1] + c[3] - 14 - ch - 14);
                if (b == null || b[2] < m[0]) { continue; }
                var g = box(c, ch, 14, b[1] + m[1] + 14, null);
                if (g == null || g[2] < 300) { continue; }
                var l = row(c, :half, p, false, b);
                l.chart = [g[0] - c[0], g[1] + 8 - c[1], g[0] + g[2] - c[0], g[1] + ch - 6 - c[1]];
                return l;
            }
        }
        return null;
    }

    // A: the number alone, with the age line when it fits without shrinking the number by
    // more than a quarter. Lines are cut, never shrunk.
    function small(dc as Graphics.Dc, c as Array<Number>) as Layout {
        var withAge = fit(dc, c, true);
        var alone = fit(dc, c, false);
        var least = alone != null ? (alone[0] as Number) * 0.72 : 0;
        if (withAge != null && (withAge[0] as Number) >= 59 && (withAge[0] as Number) >= least) {
            return row(c, :small, withAge[0] as Number, true, withAge[1] as Array<Number>);
        }
        if (alone != null) { return row(c, :small, alone[0] as Number, false, alone[1] as Array<Number>); }
        var p = SIZES[SIZES.size() - 1] as Number;
        return row(c, :small, p, false, [c[0], c[1] + (c[3] - p * 0.74) / 2, c[2]] as Array<Numeric>);
    }

    // The largest size, and its box, at which the number (and the age) fits.
    function fit(dc as Graphics.Dc, c as Array<Number>, age as Boolean) as Array or Null {
        for (var i = 0; i < SIZES.size(); i++) {
            var p = SIZES[i] as Number;
            var m = measure(dc, p, age);
            var b = box(c, m[1], 10, null, null);
            if (b != null && b[2] >= m[0]) { return [p, b]; }
        }
        return null;
    }

    function row(c as Array<Number>, size as Symbol, p as Number, age as Boolean, b as Array<Numeric>) as Layout {
        var l = new Layout();
        l.size = size;
        l.px = p;
        l.age = age;
        l.rowX = (b[0] - c[0]).toNumber();
        l.rowY = (b[1] - c[1]).toNumber();
        l.rowW = b[2].toNumber();
        return l;
    }

    // The widest the number's row gets, and its height with the age line or without:
    // a high reading with its arrow, or an old one with its short age beside it.
    function measure(dc as Graphics.Dc, p as Number, age as Boolean) as [Numeric, Numeric] {
        var f = Draw.nums(p);
        var w = dc.getTextWidthInPixels("206", f) + p * 0.56;
        var old = dc.getTextWidthInPixels("64", f) + p * 0.56;
        if (!age) { old += p * 0.10 + dc.getTextWidthInPixels("18m", Draw.words(shortPx(p))); }
        if (old > w) { w = old; }
        var h = p * 0.74;
        if (age) {
            var a = dc.getTextWidthInPixels("18 min ago", Draw.words(31));
            if (a > w) { w = a; }
            h += p * 0.22 + 31;
        }
        return [w, h];
    }

    // The short age's size beside the number, never under 31 px.
    function shortPx(p as Number) as Number {
        var s = (p * 0.34 + 0.5).toNumber();
        return s < 31 ? 31 : s;
    }

    // "No reading"'s size where the number goes, between 31 and 52 px.
    function nonePx(p as Number) as Number {
        var s = (p * 0.42 + 0.5).toNumber();
        return s < 31 ? 31 : s > 52 ? 52 : s;
    }

    // The widest rectangle h tall inside the cell (between lo and hi), m px in from its
    // edges and the round screen's; ties go to the cell's middle. [left, top, width] on
    // the screen, or null.
    function box(c as Array<Number>, h as Numeric, m as Number, lo as Numeric or Null, hi as Numeric or Null) as Array<Numeric> or Null {
        var top = c[1] + m;
        if (lo != null && lo > top) { top = lo; }
        var bottom = c[1] + c[3] - m;
        if (hi != null && hi < bottom) { bottom = hi; }
        var best = null;
        var bw = 0.0;
        var bd = 0.0;
        for (var t = top.toNumber(); t <= bottom - h; t += 2) {
            var far = (t - R).abs() > (t + h - R).abs() ? t : t + h;
            var half = chord(far) - m;
            var l = c[0] + m > R - half ? c[0] + m : R - half;
            var r = c[0] + c[2] - m < R + half ? c[0] + c[2] - m : R + half;
            var wd = r - l;
            if (wd <= 0) { continue; }
            var d = (t + h / 2.0 - (c[1] + c[3] / 2.0)).abs();
            if (best == null || wd > bw || (wd == bw && d < bd)) {
                best = [l, t, wd];
                bw = wd;
                bd = d;
            }
        }
        return best;
    }

    // Half the round screen's width at height y.
    function chord(y as Numeric) as Float {
        var d = (y - R).abs();
        return d >= R ? 0.0 : Math.sqrt(R * R - d * d).toFloat();
    }
}
