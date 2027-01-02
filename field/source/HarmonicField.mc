import Toybox.Activity;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

// Harmonic's activity data field (data field design, docs/design/data-field.md): the
// reading and its arrow in every cell, with its age, chart and insulin on board where the
// cell has room. Fed by the phone's state, as the watch app is (Feed).
class HarmonicField extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    // A test build (`monkeyc -t`) has the made-up phone and talks only to it, as the watch
    // app's does (start/Start.mc). Every other build has Garmin Connect.
    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        if ($ has :FakeFieldView) { return [new $.FakeFieldView() as WatchUi.Views]; }
        var link = new FieldLink();
        var feed = new Feed(link.method(:send));
        link.listen(feed.method(:heard));
        return [new FieldView(feed)];
    }
}

class FieldView extends WatchUi.DataField {
    private var _feed as Feed;
    private var _layout as Layout or Null = null;
    private var _chart as Chart = new Chart();
    private var _placed as Layout or Null = null;   // the layout the chart is placed for
    private var _glow as Graphics.BufferedBitmap or Null = null;   // the top light shown, at its size, held
    private var _glowFor as Number = -1;

    function initialize(feed as Feed) {
        DataField.initialize();
        _feed = feed;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        var l = Cell.layout(dc, dc.getWidth(), dc.getHeight(), getObscurityFlags());
        _layout = l;
    }

    function compute(info as Activity.Info) as Void {
        _feed.tick(Time.now().value());
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var l = _layout;
        if (l == null) {
            onLayout(dc);
            l = _layout as Layout;
        }
        draw(dc, l, _feed.snapshot());
    }

    // The cell, in its state. Public for the tests' pictures.
    function draw(dc as Graphics.Dc, l as Layout, s as Snapshot) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var st = new Status(s);
        var level = st.level();
        var c = l.chart;
        if (c != null && _placed != l) {
            _chart.place(c[0], c[1], c[2], c[3]);
            _placed = l;
        }
        dc.setAntiAlias(false);
        Draw.pen(dc, 0);
        dc.fillRectangle(0, 0, w, h);
        if (l.size == :full) { light(dc, level, w, h); }
        dc.setAntiAlias(true);

        var p = l.px;
        var cy = l.rowY + p * 0.37;
        var late = level == Status.OLD || level == Status.NONE;
        if (level == Status.NONE) {
            Draw.text(dc, l.rowX + l.rowW / 2.0, cy, "No reading", Draw.words(Cell.nonePx(p)), Draw.WARN);
        } else {
            reading(dc, l, st, level, cy);
            if (l.age) { Draw.text(dc, l.rowX + l.rowW / 2.0, l.rowY + p * 0.96 + 15.5, st.ageText(), Draw.words(31), late ? Draw.WARN : Draw.META); }
        }
        if (l.chart != null) { _chart.draw(dc, s, level); }
        var iob = st.iobText();
        if (l.iobY != null && iob != null) { Draw.dropLineAt(dc, w / 2.0, l.iobY as Number, iob, Draw.INK, Draw.MEAL); }
    }

    // The reading and its arrow, centred in the row; an old reading with no age line has
    // its short age after the arrow.
    private function reading(dc as Graphics.Dc, l as Layout, st as Status, level as Status.Level, cy as Float) as Void {
        var p = l.px;
        var v = st.value() as Number;
        var f = Draw.nums(p);
        var s = v.toString();
        var nw = dc.getTextWidthInPixels(s, f);
        var deg = st.arrow();
        var a = p * 0.40;
        var g = p * 0.16;
        var old = level == Status.OLD;
        var rw = deg == null ? nw : nw + g + a;
        var short = null;
        var sf = Draw.words(Cell.shortPx(p));
        var sw = 0;
        if (old && !l.age) {
            short = ((st.age() as Number) / 60) + "m";
            sw = dc.getTextWidthInPixels(short, sf);
            rw += p * 0.10 + sw;
        }
        var x = l.rowX + (l.rowW - rw) / 2.0;
        var c = old ? Draw.OLD : level == Status.LOW ? Draw.LOW : level == Status.HIGH ? Draw.HIGH : Draw.INK;
        Draw.textAt(dc, x, cy + p * 0.04, s, f, c);
        if (deg != null) { Draw.arrow(dc, x + nw + g + a / 2, cy, Rez.Fonts.Arrows, Cell.SIZES.indexOf(p), deg as Number, old ? Draw.OLD : Chart.zoneColour(v)); }
        if (short != null) { Draw.textAt(dc, x + rw - sw, cy + 2, short, sf, Draw.WARN); }
    }

    // The full screen's top light: the watch app's light, scaled to the cell as a radial
    // light from above it (data field design, Tokens). Smaller cells are plain black. It is
    // scaled once into a picture, made again only when the level changes. With no room for
    // the picture, it is scaled straight onto the screen instead, and tried again at the
    // next draw.
    private function light(dc as Graphics.Dc, level as Status.Level, w as Number, h as Number) as Void {
        if (level != _glowFor) {
            _glow = null;
            _glowFor = -1;
            var id = level == Status.LOW ? Rez.Drawables.GlowRed : level == Status.HIGH ? Rez.Drawables.GlowYellow
                   : level == Status.IN_RANGE ? Rez.Drawables.GlowBlue : Rez.Drawables.GlowGrey;
            var k = (0.62 * h + w * 0.25) / 265.0;
            var y = -0.32 * h + 70 * k;
            var b = null;
            var glow = null;
            try {
                b = (WatchUi.loadResource(id) as Graphics.BitmapReference).get() as WatchUi.BitmapResource or Null;
                glow = Graphics.createBufferedBitmap({:width => w, :height => (y + 196 * k).toNumber() + 1}).get() as Graphics.BufferedBitmap or Null;
            } catch (e) {
                glow = null;
            }
            if (b == null) { return; }
            if (glow == null) {
                dc.drawScaledBitmap(w / 2.0 - 227 * k, y, 454 * k, 196 * k, b);
                return;
            }
            var gdc = glow.getDc();
            Draw.pen(gdc, 0);
            gdc.fillRectangle(0, 0, w, glow.getHeight());
            gdc.drawScaledBitmap(w / 2.0 - 227 * k, y, 454 * k, 196 * k, b);
            _glow = glow;
            _glowFor = level;
        }
        if (_glow != null) { dc.drawBitmap(0, 0, _glow); }
    }
}
