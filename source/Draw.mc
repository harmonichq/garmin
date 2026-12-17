import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

// Harmonic's look in Garmin's manner: sizes, positions and colours from mockups/draw4.py.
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
    var _bitmaps as Dictionary<ResourceId, WatchUi.BitmapResource> = {};   // loaded and held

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

    // The glow is opaque and this tall; the screen below it is black.
    const GLOW_H = 196;

    // The screen's black, and the light at its top: blue in range, red low, yellow high,
    // grey old. A radial glow from above the screen, as draw4's header(). Each pixel is
    // filled once. Only the glow on screen is held.
    function top(dc as Graphics.Dc, level as Status.Level) as Void {
        dc.setAntiAlias(false);
        pen(dc, 0);
        dc.fillRectangle(0, GLOW_H, 454, 454 - GLOW_H);
        var glow = glowFor(level);
        if (_glow != null && _glow != glow) { _bitmaps.remove(_glow as ResourceId); }
        _glow = glow;
        bitmap(dc, 0, 0, glow);
        dc.setAntiAlias(true);
    }

    var _glow as ResourceId or Null = null;

    function glowFor(level as Status.Level) as ResourceId {
        return level == Status.LOW ? Rez.Drawables.GlowRed
             : level == Status.HIGH ? Rez.Drawables.GlowYellow
             : level == Status.OLD || level == Status.NONE ? Rez.Drawables.GlowGrey : Rez.Drawables.GlowBlue;
    }

    // The screen's background in one rectangle: black, with the glow's part of it on top.
    // Lets a control be redrawn without the whole screen.
    function under(dc as Graphics.Dc, level as Status.Level, x as Number, y as Number, w as Number, h as Number) as Void {
        dc.setClip(x, y, w, h);
        pen(dc, 0);
        dc.fillRectangle(x, y, w, h);
        if (y < GLOW_H) { bitmap(dc, 0, 0, glowFor(level)); }
        dc.clearClip();
    }

    // One of the app's pictures, at (x, y). The lit shapes (glow, buttons, keys) are
    // baked by tools/lit.py: drawn here, they would fill through gradient textures, which
    // cost seconds on the watch. A picture is loaded once and held until its screen lets
    // it go (release), so the watch never loads it in the middle of a draw it could
    // have loaded ahead (load). With the watch's picture memory full it is left out.
    function bitmap(dc as Graphics.Dc, x as Numeric, y as Numeric, id as ResourceId) as Void {
        var b = picture(id);
        if (b != null) { dc.drawBitmap(x, y, b); }
    }

    // The picture itself, loaded: loadResource gives only a reference to it, which loads
    // nothing until get(), and holding what get() returns keeps it loaded. Null with no
    // room for it.
    function picture(id as ResourceId) as WatchUi.BitmapResource or Null {
        var b = _bitmaps[id];
        if (b == null) {
            try {
                b = (WatchUi.loadResource(id) as Graphics.BitmapReference).get() as WatchUi.BitmapResource or Null;
            } catch (e) {
                b = null;
            }
            if (b != null) { _bitmaps[id] = b; }
        }
        return b;
    }

    // Loads a screen's pictures ahead of its first draw (docs/performance.md, rule 6).
    function load(ids as Array<ResourceId>) as Void {
        for (var i = 0; i < ids.size(); i++) { picture(ids[i]); }
    }

    // Lets a screen's pictures go when it closes, so the watch may reuse their memory.
    function release(ids as Array<ResourceId>) as Void {
        for (var i = 0; i < ids.size(); i++) { _bitmaps.remove(ids[i]); }
    }

    // Each screen's pictures, held looks included.
    function actionsPictures() as Array<ResourceId> {
        return [Rez.Drawables.B366x96Blue, Rez.Drawables.B366x96BlueHeld, Rez.Drawables.B366x96Red,
                Rez.Drawables.B366x96RedHeld, Rez.Drawables.B366x96Dark, Rez.Drawables.B298x90Surf,
                Rez.Drawables.B298x90SurfHeld, Rez.Drawables.Carbs36, Rez.Drawables.Carbs36Held];
    }

    function padPictures() as Array<ResourceId> {
        return [Rez.Drawables.Key169, Rez.Drawables.Key169Held, Rez.Drawables.KeyDark169,
                Rez.Drawables.KeyDark169Held, Rez.Drawables.Key112, Rez.Drawables.Key112Held,
                Rez.Drawables.BarTeal, Rez.Drawables.BarTealHeld, Rez.Drawables.BarBlue, Rez.Drawables.BarBlueHeld];
    }

    // The keypad's fonts, loaded ahead with its pictures. A font that cannot load now
    // loads when it is drawn.
    function padFonts() as Void {
        try {
            nums(54);
            nums(46);
            words(34);
            words(31);
        } catch (e) {
        }
    }

    function unitsPictures() as Array<ResourceId> {
        return [Rez.Drawables.B88x88Surf, Rez.Drawables.B88x88SurfHeld, Rez.Drawables.B300x92Blue,
                Rez.Drawables.B300x92BlueHeld];
    }

    function resultPictures() as Array<ResourceId> {
        return [Rez.Drawables.B92x92Teal, Rez.Drawables.B92x92Blue, Rez.Drawables.B92x92Red,
                Rez.Drawables.B92x92Amber, Rez.Drawables.B300x90Teal, Rez.Drawables.B300x90TealHeld,
                Rez.Drawables.B300x90Blue, Rez.Drawables.B300x90BlueHeld, Rez.Drawables.B326x90Red,
                Rez.Drawables.B326x90RedHeld, Rez.Drawables.Carbs44];
    }

    // The page dots on the left: Glucose, then Actions.
    function pages(dc as Graphics.Dc, page as Number) as Void {
        for (var k = 0; k < 2; k++) {
            pen(dc, k == page ? INK : DOT_OFF);
            dc.fillCircle(17, R - 12 + 24 * k, k == page ? 6 : 5);
        }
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

    // A held control (pressed look A, design page 2026-12-17) is darker and 2 px lower:
    // its picture is baked darker as "<id>Held", and what is drawn on it takes this colour.
    const HELD_DROP = 2;

    function held(c as Number, h as Boolean) as Number { return h ? dim(c, 0.72) : c; }

    // A raised button at (x, y): its picture holds the soft shadow below, the lit
    // gradient and the bright top edge, 10 px wider each side and 5 px higher.
    function button(dc as Graphics.Dc, x as Number, y as Number, id as ResourceId) as Void {
        bitmap(dc, x - 10, y - 5, id);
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

    // Harmonic's cross, size s, stroke in the icon's 24-unit grid.
    function cross(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Numeric, stroke as Float, c as Number) as Void {
        var k = s / 24.0;
        var x0 = x - s / 2.0;
        var y0 = y - s / 2.0;
        pen(dc, c);
        line(dc, x0 + 6 * k, y0 + 6 * k, x0 + 18 * k, y0 + 18 * k, stroke * k);
        line(dc, x0 + 18 * k, y0 + 6 * k, x0 + 6 * k, y0 + 18 * k, stroke * k);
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

    // Harmonic's carbs glyph, drawn ahead of time at the two sizes the screens use.
    // The small one darkens on a held Log carbs.
    function carbs(dc as Graphics.Dc, x as Numeric, y as Numeric, big as Boolean, h as Boolean) as Void {
        var s = big ? 44 : 36;
        bitmap(dc, x - s / 2, y - s / 2, big ? Rez.Drawables.Carbs44 : h ? Rez.Drawables.Carbs36Held : Rez.Drawables.Carbs36);
    }

    // A tick in a lit circle, as after Sent and Logged.
    function tick(dc as Graphics.Dc, y as Number, c as Number) as Void {
        pen(dc, c);
        line(dc, R - 19, y + 47, R - 5, y + 61, 8);
        line(dc, R - 5, y + 61, R + 21, y + 33, 8);
    }

    // Icon and words centred together as one, as draw4's centred().
    function iconLine(dc as Graphics.Dc, y as Number, icon as Symbol, words as String, c as Number, ic as Number) as Void {
        var f = Draw.words(31);
        var s = 31 * 1.02;
        var w = dc.getTextWidthInPixels(words, f);
        var x = R - (s + 8 + w) / 2;
        if (icon == :drop) { drop(dc, x + s / 2, y - 1, s, ic); }
        else { unlink(dc, x + s / 2, y - 1, s, 1.8, ic); }
        textAt(dc, x + s + 8, y + 1, words, f, c);
    }
}
