import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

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
    const OFF = 0x6B645B;   // words on a control that takes no tap

    var _fonts as Dictionary<Number, Graphics.VectorFont> = {};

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

    // Text ending at x, centred on y.
    function textTo(dc as Graphics.Dc, x as Numeric, y as Numeric, s as String, f as Graphics.FontType, c as Number) as Void {
        pen(dc, c);
        dc.drawText(x, y, f, s, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // One of Harmonic's line marks, centred on (x, y): glyph n of a font from tools/marks.py,
    // which draws each at its own size with smooth ends. With the watch's picture memory
    // full it is left out until the next draw.
    function mark(dc as Graphics.Dc, x as Numeric, y as Numeric, id as ResourceId, n as Number, c as Number) as Void {
        var f = marksFont(id);
        if (f == null) { return; }
        var half = dc.getFontHeight(f) / 2;
        pen(dc, c);
        dc.drawText(Math.round(x).toNumber() - half, Math.round(y).toNumber() - half, f, (65 + n).toChar().toString(), Graphics.TEXT_JUSTIFY_LEFT);
    }

    // A font of marks, kept once loaded. Null when it cannot load now.
    function marksFont(id as ResourceId) as WatchUi.FontResource or Null {
        var f = _marks[id];
        if (f == null) {
            try {
                f = (WatchUi.loadResource(id) as Graphics.FontReference).get() as WatchUi.FontResource or Null;
            } catch (e) {
                f = null;
            }
            if (f != null) { _marks[id] = f; }
        }
        return f;
    }

    var _marks as Dictionary<ResourceId, WatchUi.FontResource> = {};

    // Harmonic's trend arrow, pointing deg degrees above level (Status.arrow). size: which
    // of the font's arrow sizes, from 0.
    function arrow(dc as Graphics.Dc, x as Numeric, y as Numeric, id as ResourceId, size as Number, deg as Number, c as Number) as Void {
        mark(dc, x, y, id, size * 5 + (90 - deg) / 45, c);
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

    // The drop and words centred together as one, on cx, as draw4's centred().
    function dropLineAt(dc as Graphics.Dc, cx as Numeric, y as Numeric, words as String, c as Number, ic as Number) as Void {
        var f = Draw.words(31);
        var s = 31 * 1.02;
        var w = dc.getTextWidthInPixels(words, f);
        var x = cx - (s + 8 + w) / 2;
        drop(dc, x + s / 2, y - 1, s, ic);
        textAt(dc, x + s + 8, y + 1, words, f, c);
    }
}
