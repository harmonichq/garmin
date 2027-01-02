import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Test;
import Toybox.Time;
import Toybox.WatchUi;

// The made-up phone for the data field's tests and pictures: the locked picture's
// made-up readings (mockups/draw5.py), as the phone's `state` messages. Every reading here
// is made up.
(:test)
module FieldFake {
    const MIN = 60;

    // A state message: "inRange", "low", "high", "old" (18 minutes old) or "none" (40).
    function state(kind as String, now as Number) as Dictionary {
        var v = new Array<Number>[37];
        for (var i = 0; i < 37; i++) {
            var x = kind.equals("inRange") ? 118 + 84 * Math.pow(Math.E, -Math.pow((i - 13) / 7.0, 2)) - 16 * Math.pow(Math.E, -Math.pow((i - 28) / 4.0, 2)) + Math.pow(0.9 * (i > 28 ? i - 28 : 0), 1.55)
                  : kind.equals("high") ? 112 + 4 * Math.sin(i / 3.0) + 93 / (1 + Math.pow(Math.E, -(i - 22) / 4.2))
                  : 156 - 2.5 * i + 5 * Math.sin(i / 3.0);
            v[i] = x.toNumber();
        }
        v[36] = kind.equals("inRange") ? 142 : kind.equals("high") ? 206 : 64;
        var ago = kind.equals("old") ? 18 * MIN : kind.equals("none") ? 40 * MIN : 3 * MIN;
        var readings = [] as Array<Array<Number>>;
        for (var i = 0; i < 37; i++) { readings.add([now - ago - (36 - i) * 5 * MIN, v[i]]); }
        return {"v" => PROTOCOL, "type" => "state", "now" => now, "readings" => readings,
                "trend" => kind.equals("inRange") || kind.equals("high") ? "fortyFiveUp" : "fortyFiveDown",
                "iob" => 850, "boluses" => [], "pump" => true};
    }

    function drop(message as Dictionary) as Void {}
}

// The field in a test build: fed one made-up state and talking to nothing. With a Shot
// that shows (tools/field_evidence.py writes one), the screen shows one cell of one layout
// on the round screen, the layout's other cells empty: the locked picture's frame, drawn
// by the field's own code.
(:test)
class FakeFieldView extends FieldView {
    function initialize() {
        var feed = new Feed(new Lang.Method(FieldFake, :drop) as Method(message as Dictionary) as Void);
        feed.heard(FieldFake.state(Shot.STATE, Time.now().value()));
        FieldView.initialize(feed);
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        if (!Shot.SHOW) {
            FieldView.onUpdate(dc);
            return;
        }
        Draw.pen(dc, 0);
        dc.fillRectangle(0, 0, 454, 454);
        var cells = Shot.CELLS as Array<Array<Number>>;
        dc.setPenWidth(3);
        for (var i = 0; i < cells.size(); i++) {
            if (i == Shot.INDEX || cells.size() == 1) { continue; }
            var o = cells[i];
            Draw.pen(dc, 0x2C2C2C);
            dc.drawRectangle(o[0], o[1], o[2], o[3]);
        }
        var c = cells[Shot.INDEX];
        var w = c[2] < 454 - c[0] ? c[2] : 454 - c[0];
        var bmp = Graphics.createBufferedBitmap({:width => w, :height => c[3]}).get() as Graphics.BufferedBitmap;
        var bdc = bmp.getDc();
        var feed = new Feed(new Lang.Method(FieldFake, :drop) as Method(message as Dictionary) as Void);
        feed.heard(FieldFake.state(Shot.STATE, Time.now().value()));
        new FieldView(feed).draw(bdc, Cell.layout(bdc, w, c[3], Shot.FLAGS), feed.snapshot());
        dc.drawBitmap(c[0], c[1], bmp);
    }
}

// A picture's drawing tools that count the top lights drawn: only the top light is a
// picture at the cell's top edge, or a scaled one. Everything else goes to the picture.
(:test)
class LightCounter {
    var lights as Number = 0;
    var scaled as Number = 0;   // those scaled straight onto it
    private var _dc as Graphics.Dc;

    function initialize(dc as Graphics.Dc) { _dc = dc; }

    function drawScaledBitmap(x, y, w, h, b) {
        lights++;
        scaled++;
    }

    function getWidth() { return _dc.getWidth(); }
    function getHeight() { return _dc.getHeight(); }
    function getFontHeight(f) { return _dc.getFontHeight(f); }
    function getTextWidthInPixels(s, f) { return _dc.getTextWidthInPixels(s, f); }
    function setAntiAlias(on) { _dc.setAntiAlias(on); }
    function setColor(c, back) { _dc.setColor(c, back); }
    function setFill(c) { _dc.setFill(c); }
    function setStroke(c) { _dc.setStroke(c); }
    function setPenWidth(w) { _dc.setPenWidth(w); }
    function drawLine(x, y, x2, y2) { _dc.drawLine(x, y, x2, y2); }
    function fillRectangle(x, y, w, h) { _dc.fillRectangle(x, y, w, h); }
    function fillCircle(x, y, r) { _dc.fillCircle(x, y, r); }
    function fillPolygon(p) { _dc.fillPolygon(p); }
    function drawText(x, y, f, s, j) { _dc.drawText(x, y, f, s, j); }
    function drawBitmap(x, y, b) {
        if (y == 0) { lights++; }
        _dc.drawBitmap(x, y, b);
    }
}

// Unit tests, run in the simulator. Every reading here is made up.
(:test)
module FieldTests {
    const NOW = 1800000000;

    function check(logger as Logger, what as String, got as Object or Null, want as Object or Null) as Boolean {
        var same = (got == null && want == null) || (got != null && want != null && got.equals(want));
        if (!same) { logger.error(what + ": got " + got + ", want " + want); }
        return same;
    }

    // The locked picture's cells (data field design, Size classes): width, height, cut
    // sides, then the size class, the number's size and whether the age line shows.
    (:test)
    function everyDrawnCellHasTheLockedLayout(logger as Logger) as Boolean {
        var dc = (Graphics.createBufferedBitmap({:width => 8, :height => 8}).get() as Graphics.BufferedBitmap).getDc();
        var want = [
            ["1 field", 454, 454, 15, :full, 132, true],
            ["2 fields", 454, 225, 7, :half, 77, false],
            ["3 fields, middle", 454, 128, 5, :small, 132, false],
            ["3 fields, top", 454, 146, 7, :small, 77, true],
            ["4 fields, corner", 225, 225, 3, :small, 77, true],
            ["4 fields, side", 225, 135, 1, :small, 87, true],
            ["4 fields, row", 454, 109, 5, :small, 117, false],
            ["6 fields, side", 225, 109, 1, :small, 59, true],
            ["8 fields, side", 225, 94, 1, :small, 59, false],
            ["8 fields, top", 454, 78, 7, :small, 59, false]];
        var ok = true;
        for (var i = 0; i < want.size(); i++) {
            var w = want[i];
            var l = Cell.layout(dc, w[1] as Number, w[2] as Number, w[3] as Number);
            ok &= check(logger, w[0] + ": size class", l.size, w[4]);
            ok &= check(logger, w[0] + ": number", l.px, w[5]);
            ok &= check(logger, w[0] + ": age line", l.age, w[6]);
            ok &= check(logger, w[0] + ": chart", l.chart != null, w[4] != :small);
            ok &= check(logger, w[0] + ": insulin on board", l.iobY != null, w[4] == :full);
        }
        return ok;
    }

    // The bottom half takes the half screen's layout too, with its chart.
    (:test)
    function theBottomHalfHasItsChart(logger as Logger) as Boolean {
        var dc = (Graphics.createBufferedBitmap({:width => 8, :height => 8}).get() as Graphics.BufferedBitmap).getDc();
        var l = Cell.layout(dc, 454, 226, 13);
        return check(logger, "size class", l.size, :half) & check(logger, "chart", l.chart != null, true);
    }

    // The top light shows on the full screen only, in every state; every smaller cell is
    // plain black behind its reading.
    (:test)
    function onlyTheFullScreenHasTheTopLight(logger as Logger) as Boolean {
        var cells = [["1 field", 454, 454, 15, 1], ["2 fields", 454, 225, 7, 0], ["4 fields, corner", 225, 225, 3, 0], ["8 fields, side", 225, 94, 1, 0]];
        var states = ["inRange", "low", "high", "old", "none"];
        var ok = true;
        for (var i = 0; i < cells.size(); i++) {
            var c = cells[i];
            var bmp = Graphics.createBufferedBitmap({:width => c[1] as Number, :height => c[2] as Number}).get() as Graphics.BufferedBitmap;
            var l = Cell.layout(bmp.getDc(), c[1] as Number, c[2] as Number, c[3] as Number);
            for (var k = 0; k < states.size(); k++) {
                var feed = new Feed(new Lang.Method(FieldFake, :drop) as Method(message as Dictionary) as Void);
                feed.heard(FieldFake.state(states[k], Time.now().value()));
                var dc = new LightCounter(bmp.getDc());
                new FieldView(feed).draw(dc as Object as Graphics.Dc, l, feed.snapshot());
                ok &= check(logger, c[0] + ", " + states[k] + ": top lights", dc.lights, c[4]);
            }
        }
        return ok;
    }

    // Pictures that fill the watch's picture memory for as long as they are held, the top
    // light's own picture among them.
    function full() as Array<Object or Null> {
        var held = [(WatchUi.loadResource(Rez.Drawables.GlowBlue) as Graphics.BitmapReference).get()] as Array<Object or Null>;
        for (var side = 454; side > 20; side /= 2) {
            try {
                while (held.size() < 200) { held.add(Graphics.createBufferedBitmap({:width => side, :height => side}).get()); }
            } catch (e) {}
        }
        return held;
    }

    // With no room for its picture, the full screen still has its top light.
    (:test)
    function theTopLightShowsWithNoRoom(logger as Logger) as Boolean {
        var dc = new LightCounter((Graphics.createBufferedBitmap({:width => 454, :height => 454}).get() as Graphics.BufferedBitmap).getDc());
        var feed = new Feed(new Lang.Method(FieldFake, :drop) as Method(message as Dictionary) as Void);
        feed.heard(FieldFake.state("inRange", Time.now().value()));
        var v = new FieldView(feed);
        v.onUpdate(dc as Object as Graphics.Dc);
        var ok = check(logger, "kept with room", dc.scaled, 0);
        v = new FieldView(feed);
        var held = full();
        v.onUpdate(dc as Object as Graphics.Dc);
        ok &= check(logger, "scaled onto the screen with none", dc.scaled, 1);
        held = null;
        v.onUpdate(dc as Object as Graphics.Dc);
        return ok & check(logger, "kept once there is room", dc.scaled, 1) & check(logger, "top lights", dc.lights, 3);
    }

    // Swiping to the full screen is quick: in the simulator its first draw takes under
    // 200 ms, as does a draw after a new state, and the draw each second under 60 ms.
    (:test)
    function theFullScreenOpensFast(logger as Logger) as Boolean {
        var bdc = (Graphics.createBufferedBitmap({:width => 454, :height => 454}).get() as Graphics.BufferedBitmap).getDc();
        var now = Time.now().value();
        var feed = new Feed(new Lang.Method(FieldFake, :drop) as Method(message as Dictionary) as Void);
        feed.heard(FieldFake.state("inRange", now));
        var v = new FieldView(feed);
        var l = Cell.layout(bdc, 454, 454, 15);
        var t0 = System.getTimer();
        v.draw(bdc, l, feed.snapshot());
        var tFirst = System.getTimer() - t0;
        feed.heard(FieldFake.state("inRange", now + 1));
        t0 = System.getTimer();
        v.draw(bdc, l, feed.snapshot());
        var tNew = System.getTimer() - t0;
        t0 = System.getTimer();
        v.draw(bdc, l, feed.snapshot());
        var tAgain = System.getTimer() - t0;
        logger.debug("Full screen: first " + tFirst + " ms, new state " + tNew + " ms, redraw " + tAgain + " ms");
        var ok = check(logger, "the first draw under 200 ms", tFirst < 200, true);
        ok &= check(logger, "a new state's draw under 200 ms", tNew < 200, true);
        ok &= check(logger, "a redraw under 60 ms", tAgain < 60, true);
        return ok;
    }

    var sent as Array<Dictionary> = [];

    function keep(message as Dictionary) as Void { sent.add(message); }

    // The field asks for the state when it starts, and again after ASK_AGAIN_S.
    (:test)
    function asksForTheStateAtStartAndEveryFiveMinutes(logger as Logger) as Boolean {
        sent = [];
        var f = new Feed(new Lang.Method(FieldTests, :keep) as Method(message as Dictionary) as Void);
        f.tick(NOW);
        var ok = check(logger, "asked at start", sent.size(), 1);
        var m = sent[0];
        ok &= check(logger, "a refresh", m["type"], "refresh") & check(logger, "version 2", m["v"], 2) & check(logger, "sent at", m["sentAt"], NOW);
        ok &= check(logger, "with an id", m["id"] instanceof String, true);
        f.tick(NOW + ASK_AGAIN_S - 1);
        ok &= check(logger, "not again before five minutes", sent.size(), 1);
        f.tick(NOW + ASK_AGAIN_S);
        ok &= check(logger, "again at five minutes", sent.size(), 2);
        ok &= check(logger, "a new id", (sent[1]["id"] as String).equals(m["id"]), false);
        return ok;
    }

    // It shows the phone's latest state, and ignores what the watch app ignores.
    (:test)
    function takesTheLatestStateOnly(logger as Logger) as Boolean {
        var f = new Feed(new Lang.Method(FieldTests, :keep) as Method(message as Dictionary) as Void);
        var now = Time.now().value();
        var ok = check(logger, "no state: no reading", new Status(f.snapshot()).level(), Status.NONE);
        f.heard(FieldFake.state("low", now));
        ok &= check(logger, "a state", new Status(f.snapshot()).value(), 64);
        ok &= check(logger, "its insulin on board", new Status(f.snapshot()).iobText(), "0.85 U on board");
        f.heard(FieldFake.state("high", now - 60));
        ok &= check(logger, "an older state is ignored", new Status(f.snapshot()).value(), 64);
        var v1 = FieldFake.state("high", now + 60);
        v1["v"] = 1;
        f.heard(v1);
        ok &= check(logger, "another version is ignored", new Status(f.snapshot()).value(), 64);
        var bad = FieldFake.state("high", now + 60);
        bad["readings"] = "none";
        f.heard(bad);
        ok &= check(logger, "a malformed state is ignored", new Status(f.snapshot()).value(), 64);
        f.heard({"v" => 2, "type" => "result", "id" => "x", "outcome" => "sent"});
        ok &= check(logger, "an answer is not a state", new Status(f.snapshot()).value(), 64);
        f.heard(FieldFake.state("high", now + 60));
        ok &= check(logger, "a newer state", new Status(f.snapshot()).value(), 206);
        return ok;
    }
}
