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

    // A button's lit gradient, top to bottom.
    const LIT_BLUE = [0xA9CBFA, 0x4F86D6];
    const LIT_RED = [0xFF8F82, 0xD8402F];
    const LIT_AMBER = [0xF2CB86, 0xC08A35];
    const LIT_TEAL = [0xB5E0DF, 0x5E9F9F];
    const LIT_SURF = [0x4A4F58, 0x1D1F23];
    const LIT_DARK = [0x23262A, 0x131416];
    const KEY = [0x454A53, 0x25282D];
    const KEY_DARK = [0x2A2D33, 0x17191C];

    var _fonts as Dictionary<Number, Graphics.VectorFont> = {};
    var _textures as Dictionary<String, Graphics.BitmapTexture> = {};

    // Roboto for words, Yantramanav for numbers, both regular weight, at a size in pixels.
    // The watch sizes a font by its line height, not its em, so a size in px is scaled up
    // by each face's ascent plus descent: 1.173 em for Roboto, 1.297 em for Yantramanav.
    function words(px as Number) as Graphics.VectorFont { return font("RobotoRegular", px, 0, 1.173); }

    function nums(px as Number) as Graphics.VectorFont { return font("YantramanavRegular", px, 1, 1.297); }

    function font(face as String, px as Number, k as Number, line as Float) as Graphics.VectorFont {
        var key = px * 2 + k;
        var f = _fonts[key];
        if (f == null) {
            f = Graphics.getVectorFont({:face => face, :size => (px * line + 0.5).toNumber()}) as Graphics.VectorFont;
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

    // Sets every drawing tool to a colour at an opacity from 0 to 1.
    function penAlpha(dc as Graphics.Dc, c as Number, a as Float) as Void {
        var argb = argb((a * 255).toNumber(), c);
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

    // The screen's black, and the light at its top: blue in range, red low, yellow high,
    // grey old. A radial glow from above the screen, as draw4's header().
    function top(dc as Graphics.Dc, level as Status.Level) as Void {
        dc.setAntiAlias(false);
        pen(dc, 0);
        dc.clear();
        dc.fillRectangle(0, 0, 454, 454);
        var key = level == OLD_LEVEL ? Status.NONE : level;
        var glow = _glowRef != null && _glowKey == key ? (_glowRef as Graphics.BufferedBitmapReference).get() : null;
        if (glow == null) {
            // Drawn once a level, as ~100 large circles; each frame copies the picture.
            var c = 0x4F86D6;
            var o = 0.50;
            if (level == Status.LOW) { c = 0xE0483A; o = 0.62; }
            else if (level == Status.HIGH) { c = 0xB98A1E; }
            else if (level == Status.OLD || level == Status.NONE) { c = 0x5C6470; o = 0.40; }
            var ref = Graphics.createBufferedBitmap({:width => 454, :height => GLOW_H});
            var bdc = (ref.get() as Graphics.BufferedBitmap).getDc();
            bdc.setAntiAlias(false);
            pen(bdc, 0);
            bdc.clear();
            bdc.fillRectangle(0, 0, 454, GLOW_H);
            // Centre (227, -70), radius 265; full strength inside 53 px, fading to none at 265.
            for (var r = 265; r > 70; r -= 2) {
                bdc.setFill(argb(255, dim(c, o * (265 - r) / 212.0)));
                bdc.fillCircle(227, -70, r);
            }
            _glowRef = ref;
            _glowKey = key;
            glow = ref.get();
        }
        dc.drawBitmap(0, 0, glow as Graphics.BufferedBitmap);
        dc.setAntiAlias(true);
    }

    const GLOW_H = 196;   // the glow's circles end at y 195
    var _glowRef as Graphics.BufferedBitmapReference or Null = null;
    var _glowKey as Number = -1;
    const OLD_LEVEL = Status.OLD;

    // The page dots on the left: Glucose, then Actions.
    function pages(dc as Graphics.Dc, page as Number) as Void {
        for (var k = 0; k < 2; k++) {
            pen(dc, k == page ? INK : DOT_OFF);
            dc.fillCircle(17, R - 12 + 24 * k, k == page ? 6 : 5);
        }
    }

    // A vertical gradient as a fill tool. The watch starts a texture at the top of the
    // shape it fills, so one gradient serves every shape of its height.
    function gradient(lit as Array<Number>, h as Number) as Graphics.BitmapTexture {
        var key = lit[0] + "/" + lit[1] + "/" + h;
        var t = _textures[key];
        if (t == null) {
            var ref = Graphics.createBufferedBitmap({:width => 2, :height => h});
            var bdc = (ref.get() as Graphics.BufferedBitmap).getDc();
            for (var i = 0; i < h; i++) {
                bdc.setColor(mix(lit[0], lit[1], i / (h - 1.0)), Graphics.COLOR_TRANSPARENT);
                bdc.drawLine(0, i, 2, i);
            }
            t = new Graphics.BitmapTexture({:bitmap => ref, :offsetX => 0, :offsetY => 0});
            _textures[key] = t;
        }
        return t;
    }

    // The bright top edge on a button: white over the button's own gradient, strong at
    // the top and faint from halfway down (draw4's "hair").
    function hair(lit as Array<Number>, h as Number) as Graphics.BitmapTexture {
        var key = "h" + lit[0] + "/" + lit[1] + "/" + h;
        var t = _textures[key];
        if (t == null) {
            var ref = Graphics.createBufferedBitmap({:width => 2, :height => h});
            var bdc = (ref.get() as Graphics.BufferedBitmap).getDc();
            for (var i = 0; i < h; i++) {
                var f = i / (h - 1.0);
                var a = f < 0.5 ? 0.85 - (0.73 * f / 0.5) : 0.12;
                bdc.setColor(mix(mix(lit[0], lit[1], f), 0xFFFFFF, a), Graphics.COLOR_TRANSPARENT);
                bdc.drawLine(0, i, 2, i);
            }
            t = new Graphics.BitmapTexture({:bitmap => ref, :offsetX => 0, :offsetY => 0});
            _textures[key] = t;
        }
        return t;
    }

    // A raised button: soft shadow below, lit gradient, bright top edge. Each kind of
    // button is drawn once into a picture, which each frame copies: filling with the
    // gradient textures costs hundreds of milliseconds a frame.
    function button(dc as Graphics.Dc, x as Number, y as Number, w as Number, h as Number, r as Number, lit as Array<Number>) as Void {
        var key = lit[0] + "/" + lit[1] + "/" + w + "/" + h + "/" + r;
        var ref = _buttons[key];
        var bmp = ref != null ? ref.get() : null;
        if (bmp == null) {
            ref = Graphics.createBufferedBitmap({:width => w + 20, :height => h + 20});
            var bdc = (ref.get() as Graphics.BufferedBitmap).getDc();
            bdc.setColor(Graphics.COLOR_TRANSPARENT, Graphics.COLOR_TRANSPARENT);
            bdc.clear();
            bdc.setAntiAlias(true);
            drawButton(bdc, 10, 5, w, h, r, lit);
            _buttons[key] = ref;
            bmp = ref.get();
        }
        dc.drawBitmap(x - 10, y - 5, bmp as Graphics.BufferedBitmap);
    }

    var _buttons as Dictionary<String, Graphics.BufferedBitmapReference> = {};

    function drawButton(dc as Graphics.Dc, x as Number, y as Number, w as Number, h as Number, r as Number, lit as Array<Number>) as Void {
        var shade = [[10, 0.10], [7, 0.14], [4, 0.20], [2, 0.28]];
        for (var i = 0; i < shade.size(); i++) {
            var e = shade[i][0] as Number;
            penAlpha(dc, 0, shade[i][1] as Float);
            dc.fillRoundedRectangle(x - e, y + 5 - e, w + 2 * e, h + 2 * e, r + e);
        }
        dc.setFill(gradient(lit, h));
        dc.fillRoundedRectangle(x, y, w, h, r);
        dc.setStroke(hair(lit, h));
        dc.setPenWidth(2);
        dc.drawRoundedRectangle(x + 1, y + 1, w - 2, h - 2, r - 1);
    }

    // A flat lit slab, as a keypad key or its Next/Log bar: the gradient, with a light
    // line inset along its top edge. Drawn once into a picture, like a button.
    function slab(dc as Graphics.Dc, x as Number, y as Number, w as Number, h as Float, r as Number, lit as Array<Number>, edge as Float, inset as Number, pen as Float) as Void {
        var gh = Math.ceil(h).toNumber();
        var key = "s" + lit[0] + "/" + lit[1] + "/" + w + "/" + h + "/" + r + "/" + edge + "/" + inset + "/" + pen;
        var ref = _buttons[key];
        var bmp = ref != null ? ref.get() : null;
        if (bmp == null) {
            ref = Graphics.createBufferedBitmap({:width => w, :height => gh});
            var bdc = (ref.get() as Graphics.BufferedBitmap).getDc();
            bdc.setColor(Graphics.COLOR_TRANSPARENT, Graphics.COLOR_TRANSPARENT);
            bdc.clear();
            bdc.setAntiAlias(true);
            bdc.setFill(gradient(lit, gh));
            if (r > 0) { bdc.fillRoundedRectangle(0, 0, w, h, r); } else { bdc.fillRectangle(0, 0, w, gh); }
            pen(bdc, mix(lit[0], 0xFFFFFF, edge));
            bdc.setPenWidth(pen);
            bdc.drawLine(inset, 1, w - inset, 1);
            _buttons[key] = ref;
            bmp = ref.get();
        }
        dc.drawBitmap(x, y, bmp as Graphics.BufferedBitmap);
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
    function carbs(dc as Graphics.Dc, x as Numeric, y as Numeric, big as Boolean) as Void {
        var b = WatchUi.loadResource(big ? Rez.Drawables.Carbs44 : Rez.Drawables.Carbs36) as WatchUi.BitmapResource;
        dc.drawBitmap(x - b.getWidth() / 2, y - b.getHeight() / 2, b);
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
