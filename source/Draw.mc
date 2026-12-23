import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// The watch app's pictures, controls and screen furniture. Colours, fonts and the
// drawing the data field shares are in shared/Draw.mc.
module Draw {
    var _bitmaps as Dictionary<ResourceId, WatchUi.BitmapResource> = {};   // loaded and held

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
    function uncover(dc as Graphics.Dc, level as Status.Level, x as Number, y as Number, w as Number, h as Number) as Void {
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

    // Each screen's pictures, held looks included. The home screen's stay loaded.
    function padPictures() as Array<ResourceId> {
        return [Rez.Drawables.Key169, Rez.Drawables.Key169Held, Rez.Drawables.KeyDark169,
                Rez.Drawables.KeyDark169Held, Rez.Drawables.Key112, Rez.Drawables.Key112Held,
                Rez.Drawables.BarTeal, Rez.Drawables.BarTealHeld, Rez.Drawables.BarTealOff,
                Rez.Drawables.BarBlue, Rez.Drawables.BarBlueHeld, Rez.Drawables.BarBlueOff];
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

    function dosePictures() as Array<ResourceId> {
        return [Rez.Drawables.B84x84Surf, Rez.Drawables.B84x84SurfHeld, Rez.Drawables.B206x96Dark, Rez.Drawables.B206x96DarkHeld];
    }

    function resultPictures() as Array<ResourceId> {
        return [Rez.Drawables.B92x92Teal, Rez.Drawables.B92x92Blue, Rez.Drawables.B92x92Red,
                Rez.Drawables.B92x92Amber, Rez.Drawables.Carbs44];
    }

    // The one large button at the foot of a screen: Deliver, Log carbs, Try again.
    function footPictures() as Array<ResourceId> {
        return [Rez.Drawables.B300x80Blue, Rez.Drawables.B300x80BlueHeld, Rez.Drawables.B300x80Teal,
                Rez.Drawables.B300x80TealHeld, Rez.Drawables.B300x80Red, Rez.Drawables.B300x80RedHeld, Rez.Drawables.B300x80Dark];
    }

    // It, with its word: :blue, :teal or :red, or :dark while it takes no tap.
    function foot(dc as Graphics.Dc, words as String, look as Symbol, h as Boolean) as Void {
        var id = look == :blue ? (h ? Rez.Drawables.B300x80BlueHeld : Rez.Drawables.B300x80Blue)
               : look == :teal ? (h ? Rez.Drawables.B300x80TealHeld : Rez.Drawables.B300x80Teal)
               : look == :red ? (h ? Rez.Drawables.B300x80RedHeld : Rez.Drawables.B300x80Red) : Rez.Drawables.B300x80Dark;
        var d = h ? HELD_DROP : 0;
        button(dc, FOOT_X, FOOT_Y + d, id);
        text(dc, R, FOOT_Y + 41 + d, words, Draw.words(36), held(look == :blue ? ON_BLUE : look == :teal ? ON_TEAL : look == :red ? ON_RED : OFF, h));
    }

    const FOOT_X = 77;
    const FOOT_Y = 312;

    function onFoot(x as Number, y as Number) as Boolean {
        return x >= FOOT_X && x <= FOOT_X + 300 && y >= FOOT_Y && y <= FOOT_Y + 80;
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

    // Harmonic's cross, size s, stroke in the icon's 24-unit grid.
    function cross(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Numeric, stroke as Float, c as Number) as Void {
        var k = s / 24.0;
        var x0 = x - s / 2.0;
        var y0 = y - s / 2.0;
        pen(dc, c);
        line(dc, x0 + 6 * k, y0 + 6 * k, x0 + 18 * k, y0 + 18 * k, stroke * k);
        line(dc, x0 + 18 * k, y0 + 6 * k, x0 + 6 * k, y0 + 18 * k, stroke * k);
    }

    // Harmonic's clock, the phone's Pre-bolus icon, size s, in its 24-unit grid.
    function clock(dc as Graphics.Dc, x as Numeric, y as Numeric, s as Numeric, c as Number) as Void {
        var k = s / 24.0;
        var x0 = x - s / 2.0;
        var y0 = y - s / 2.0;
        pen(dc, c);
        dc.setPenWidth((2.2 * k + 0.5).toNumber());
        dc.drawCircle(x, y, 9 * k);
        line(dc, x0 + 12 * k, y0 + 7 * k, x0 + 12 * k, y0 + 12 * k, 2.2 * k);
        line(dc, x0 + 12 * k, y0 + 12 * k, x0 + 15 * k, y0 + 14 * k, 2.2 * k);
    }

    // Harmonic's carbs glyph, drawn ahead of time at the two sizes the screens use.
    function carbs(dc as Graphics.Dc, x as Numeric, y as Numeric, big as Boolean) as Void {
        var s = big ? 44 : 28;
        bitmap(dc, x - s / 2, y - s / 2, big ? Rez.Drawables.Carbs44 : Rez.Drawables.Carbs28);
    }

    // A tick in a lit circle, as after Sent and Logged.
    function tick(dc as Graphics.Dc, y as Number, c as Number) as Void {
        pen(dc, c);
        line(dc, R - 19, y + 47, R - 5, y + 61, 8);
        line(dc, R - 5, y + 61, R + 21, y + 33, 8);
    }
}
