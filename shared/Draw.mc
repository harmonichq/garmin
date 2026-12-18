import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

// Harmonic's look in Garmin's manner: sizes, positions and colours from mockups/draw4.py.
// This half is shared by the watch app and the data field; the app's pictures and
// controls are in source/Draw.mc.
(:glance)
module Draw {
    const R = 227;

    // Colours from Harmonic's frontend/ui/tokens.css (design page, Tokens).
    const INK = 0xF2EDE2;
    const META = 0xA49C90;
    const SAGE = 0x9BD98F;
    const GREEN = 0x7EC476;
    const HIGH = 0xEFCF4C;
    const LOW = 0xEE6457;
    const BLUE = 0x7AA8E6;
    const ON_BLUE = 0x0A1526;
    const ON_TEAL = 0x071C1C;
    const ON_RED = 0x1F0A08;
    const ON_AMBER = 0x1F1404;
    const MEAL = 0x86BDBD;
    const WARN = 0xD7A75C;
    const OLD = 0x8D8579;
    const DOT_OFF = 0x6B645B;

    var _fonts as Dictionary<Number, Graphics.VectorFont> = {};
    var _textures as Dictionary<String, Graphics.BitmapTexture> = {};

    // Roboto for words, Yantramanav for numbers, both regular weight, at a size in pixels.
    // The watch sizes a font by its line height, not its em, so a size in px is scaled up
    // by each face's ascent plus descent: 1.173 em for Roboto, 1.297 em for Yantramanav.
    function words(px as Number) as Graphics.FontType { return font("RobotoRegular", px, 0, 1.173); }

    function nums(px as Number) as Graphics.FontType { return font("YantramanavRegular", px, 1, 1.297); }

    // With the watch's picture memory full, a font cannot load: the text is then drawn in
    // the watch's own font closest in size, none under 31 px, and the font is tried again
    // at the next draw.
    function font(face as String, px as Number, k as Number, line as Float) as Graphics.FontType {
        var key = px * 2 + k;
        var f = _fonts[key];
        if (f == null) {
            try {
                f = Graphics.getVectorFont({:face => face, :size => (px * line + 0.5).toNumber()}) as Graphics.VectorFont or Null;
            } catch (e) {
                f = null;
            }
            if (f == null) {
                return k == 1 && px >= 60 ? Graphics.FONT_NUMBER_MEDIUM : px >= 40 ? Graphics.FONT_LARGE : Graphics.FONT_SMALL;
            }
            _fonts[key] = f;
        }
        return f;
    }

    // Sets every drawing tool to one opaque colour.
    function pen(dc as Graphics.Dc, c as Number) as Void {
        var argb = argb(255, c);
        dc.setColor(c, Graphics.COLOR_TRANSPARENT);
        dc.setFill(argb);
        dc.setStroke(argb);
    }

    // 0xFFFFFFFF is the watch's "transparent", so opaque white is drawn a hair off white.
    function argb(a as Number, c as Number) as Number {
        if (a == 255 && c == 0xFFFFFF) { c = 0xFFFFFE; }
        return Graphics.createColor(a, (c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF);
    }

    function mix(a as Number, b as Number, t as Float) as Number {
        var r = ((a >> 16) & 0xFF) + ((((b >> 16) & 0xFF) - ((a >> 16) & 0xFF)) * t);
        var g = ((a >> 8) & 0xFF) + ((((b >> 8) & 0xFF) - ((a >> 8) & 0xFF)) * t);
        var l = (a & 0xFF) + (((b & 0xFF) - (a & 0xFF)) * t);
        return (r.toNumber() << 16) | (g.toNumber() << 8) | l.toNumber();
    }

    // A colour at an opacity over black.
    function dim(c as Number, a as Float) as Number { return mix(0, c, a); }

    // Text centred on (x, y), as the mockups' "central" baseline.
    function text(dc as Graphics.Dc, x as Numeric, y as Numeric, s as String, f as Graphics.FontType, c as Number) as Void {
        pen(dc, c);
        dc.drawText(x, y, f, s, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Text starting at x, centred on y.
    function textAt(dc as Graphics.Dc, x as Numeric, y as Numeric, s as String, f as Graphics.FontType, c as Number) as Void {
        pen(dc, c);
        dc.drawText(x, y, f, s, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // The bright top edge on a button: white over the button's own gradient, strong at
    // the top and faint from halfway down (draw4's "hair"). With no room for its picture,
    // the edge is one colour, its middle one.
    function hair(lit as Array<Number>, h as Number) as Graphics.BitmapTexture or Number {
        var key = "h" + lit[0] + "/" + lit[1] + "/" + h;
        var t = _textures[key];
        if (t == null) {
            // Held by its texture, so the watch never drops it (see Chart.draw).
            var edge = null;
            try {
                edge = Graphics.createBufferedBitmap({:width => 2, :height => h}).get() as Graphics.BufferedBitmap or Null;
            } catch (e) {
                edge = null;
            }
            if (edge == null) { return argb(255, mix(mix(lit[0], lit[1], 0.5), 0xFFFFFF, 0.12)); }
            var bdc = edge.getDc();
            for (var i = 0; i < h; i++) {
                var f = i / (h - 1.0);
                var a = f < 0.5 ? 0.85 - (0.73 * f / 0.5) : 0.12;
                bdc.setColor(mix(mix(lit[0], lit[1], f), 0xFFFFFF, a), Graphics.COLOR_TRANSPARENT);
                bdc.drawLine(0, i, 2, i);
            }
            t = new Graphics.BitmapTexture({:bitmap => edge, :offsetX => 0, :offsetY => 0});
            _textures[key] = t;
        }
        return t;
    }

    // A line with round ends.
    function line(dc as Graphics.Dc, x1 as Numeric, y1 as Numeric, x2 as Numeric, y2 as Numeric, w as Numeric) as Void {
        dc.setPenWidth(w);
        dc.drawLine(x1, y1, x2, y2);
        dc.fillCircle(x1, y1, w / 2.0);
        dc.fillCircle(x2, y2, w / 2.0);
    }

    // Harmonic's trend arrow, size s, pointing deg degrees above level.
    function arrow(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Float, deg as Number, c as Number) as Void {
        var k = s / 40.0;
        var a = Math.toRadians(deg);
        var cs = Math.cos(a) * k;
        var sn = Math.sin(a) * k;
        // The path M-17 0H15 M3 -13L17 0L3 13, turned and scaled.
        var px = [-17, 15, 3, 17, 3];
        var py = [0, 0, -13, 0, 13];
        var qx = new Array<Float>[5];
        var qy = new Array<Float>[5];
        for (var i = 0; i < 5; i++) {
            qx[i] = x + px[i] * cs + py[i] * sn;
            qy[i] = y - px[i] * sn + py[i] * cs;
        }
        pen(dc, c);
        var w = 6 * k;
        line(dc, qx[0], qy[0], qx[1], qy[1], w);
        line(dc, qx[2], qy[2], qx[3], qy[3], w);
        line(dc, qx[3], qy[3], qx[4], qy[4], w);
    }

    // Harmonic's drop, size s, centred on (x, y).
    function drop(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Numeric, c as Number) as Void {
        var k = s / 24.0;
        var x0 = x - s / 2.0;
        var y0 = y - s / 2.0;
        pen(dc, c);
        dc.fillCircle(x0 + 12 * k, y0 + 14 * k, 8 * k);
        dc.fillPolygon([[x0 + 12 * k, y0 + 2.69 * k], [x0 + 17.66 * k, y0 + 8.35 * k], [x0 + 12 * k, y0 + 14 * k], [x0 + 6.34 * k, y0 + 8.35 * k]]);
    }

    // Harmonic's broken link, for the pump not connected.
    function unlink(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Numeric, stroke as Float, c as Number) as Void {
        var k = s / 24.0;
        var x0 = x - s / 2.0;
        var y0 = y - s / 2.0;
        var w = stroke * k;
        pen(dc, c);
        dc.setPenWidth(w);
        dc.drawArc(x0 + 7 * k, y0 + 12 * k, 4 * k, Graphics.ARC_COUNTER_CLOCKWISE, 90, 270);
        dc.drawArc(x0 + 17 * k, y0 + 12 * k, 4 * k, Graphics.ARC_CLOCKWISE, 90, 270);
        line(dc, x0 + 9 * k, y0 + 8 * k, x0 + 7 * k, y0 + 8 * k, w);
        line(dc, x0 + 7 * k, y0 + 16 * k, x0 + 9 * k, y0 + 16 * k, w);
        line(dc, x0 + 15 * k, y0 + 8 * k, x0 + 17 * k, y0 + 8 * k, w);
        line(dc, x0 + 17 * k, y0 + 16 * k, x0 + 15 * k, y0 + 16 * k, w);
        line(dc, x0 + 8.5 * k, y0 + 20 * k, x0 + 15.5 * k, y0 + 4 * k, w);
    }

    // Icon and words centred together as one, as draw4's centred().
    function iconLine(dc as Graphics.Dc, y as Number, icon as Symbol, words as String, c as Number, ic as Number) as Void {
        iconLineAt(dc, R, y, icon, words, c, ic);
    }

    // The same, centred on cx.
    function iconLineAt(dc as Graphics.Dc, cx as Numeric, y as Numeric, icon as Symbol, words as String, c as Number, ic as Number) as Void {
        var f = Draw.words(31);
        var s = 31 * 1.02;
        var w = dc.getTextWidthInPixels(words, f);
        var x = cx - (s + 8 + w) / 2;
        if (icon == :drop) { drop(dc, x + s / 2, y - 1, s, ic); }
        else { unlink(dc, x + s / 2, y - 1, s, 1.8, ic); }
        textAt(dc, x + s + 8, y + 1, words, f, c);
    }
}
