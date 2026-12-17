import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

// The reading and its arrow, centred together on (cx, y), at draw4's size px. With no
// trend, the reading is centred alone.
function drawReading(dc as Graphics.Dc, cx as Number, y as Number, px as Number, st as Status) as Void {
    var level = st.level();
    var v = st.value() as Number;
    var size = (px * 1.12 + 0.5).toNumber();
    var f = Draw.nums(size);
    var s = v.toString();
    var wide = dc.getTextWidthInPixels(s, f);
    var deg = st.arrow();
    var a = size * 0.40;
    var g = size * 0.16;
    var x = deg == null ? cx - wide / 2 : cx - (wide + g + a) / 2;
    var old = level == Status.OLD;
    var c = old ? Draw.OLD : level == Status.LOW ? Draw.LOW : level == Status.HIGH ? Draw.HIGH : Draw.INK;
    Draw.textAt(dc, x, y, s, f, c);
    if (deg != null) { Draw.arrow(dc, x + wide + g + a / 2, y, a, deg as Number, old ? Draw.OLD : Chart.zoneColour(v)); }
}

// Glucose: the reading, its age, the chart and insulin on board. At start the chart
// comes a moment after the reading: its first draw is the slowest part of the screen.
class GlucoseView extends WatchUi.View {
    var until as Number = 0;          // when what it shows next changes, in Unix seconds
    var charted as Boolean = false;   // the chart has been drawn once

    private var _tick as Tick = new Tick();

    function initialize() { View.initialize(); }

    function onUpdate(dc as Graphics.Dc) as Void {
        var s = phone().snapshot();
        var st = new Status(s);
        var level = st.level();
        Draw.top(dc, level);
        if (level == Status.NONE) {
            Draw.pen(dc, Draw.WARN);
            Draw.line(dc, 172, 74, 212, 74, 9);
            Draw.line(dc, 242, 74, 282, 74, 9);
        } else {
            drawReading(dc, Draw.R, 72, 92, st);
        }
        var late = level == Status.OLD || level == Status.NONE;
        Draw.text(dc, Draw.R, 129, st.ageText(), Draw.words(31), late ? Draw.WARN : Draw.META);
        var next = st.nextChange();
        if (charted) {
            chart().draw(dc, s, level);
        } else {
            charted = true;
            next = 0;   // drawn again at once, with the chart (PagesView.ahead)
        }
        var iob = st.iobText();
        if (iob != null) { Draw.iconLine(dc, 362, :drop, iob, Draw.INK, Draw.MEAL); }
        until = s.now + next;
        arm(until);
    }

    // Redraws when what it shows next changes.
    function arm(at as Number) as Void { _tick.at(at - Time.now().value()); }

    function onHide() as Void { _tick.stop(); }
}

// Actions: the reading again, insulin on board, the last bolus, Bolus and Log carbs.
class ActionsView extends WatchUi.View {
    // What a tap here opened: the keypad, or a check's or cancel's request. One tap opens
    // one screen; Actions takes taps again when it shows again.
    var opened as Object or Null = null;
    var held as Symbol or Null = null;   // :bolus or :log, shown held after a tap
    var until as Number = 0;             // when what it shows next changes, in Unix seconds

    private var _tick as Tick = new Tick();

    function initialize() { View.initialize(); }

    function onShow() as Void { opened = null; }

    function onHide() as Void { _tick.stop(); }

    function arm(at as Number) as Void { _tick.at(at - Time.now().value()); }

    function onUpdate(dc as Graphics.Dc) as Void {
        var s = phone().snapshot();
        var st = new Status(s);
        var level = st.level();
        Draw.top(dc, level);
        if (level == Status.NONE) {
            Draw.text(dc, Draw.R, 69, "No reading", Draw.words(46), Draw.WARN);
        } else {
            drawReading(dc, Draw.R, 66, 78, st);
        }
        var iob = st.iobText();
        if (!s.pump) {
            Draw.iconLine(dc, 126, :unlink, "Pump not connected", Draw.WARN, Draw.WARN);
        } else if (iob != null) {
            Draw.iconLine(dc, 126, :drop, iob, Draw.INK, Draw.MEAL);
        }
        var state = st.bolusState();
        var line = st.bolusLine();
        if (line != null) {
            Draw.text(dc, Draw.R, 168, line, Draw.words(31), state == :noAnswer ? Draw.WARN : Draw.META);
        }

        var f = Draw.words(34);
        var h = held == :bolus;
        var d = h ? Draw.HELD_DROP : 0;
        if (state == :running) {
            Draw.button(dc, 44, 208 + d, h ? Rez.Drawables.B366x96RedHeld : Rez.Drawables.B366x96Red);
            label(dc, d, :cross, "Cancel bolus", Draw.held(Draw.ON_RED, h));
        } else if (state == :off) {
            Draw.button(dc, 44, 208, Rez.Drawables.B366x96Dark);
            label(dc, 0, :unlink, "Bolus", 0x7A736A);
        } else if (state == :noAnswer) {
            Draw.button(dc, 44, 208 + d, h ? Rez.Drawables.B366x96BlueHeld : Rez.Drawables.B366x96Blue);
            Draw.text(dc, Draw.R, 257 + d, "Check again", f, Draw.held(Draw.ON_BLUE, h));
        } else {
            Draw.button(dc, 44, 208 + d, h ? Rez.Drawables.B366x96BlueHeld : Rez.Drawables.B366x96Blue);
            label(dc, d, :drop, "Bolus", Draw.held(Draw.ON_BLUE, h));
        }
        h = held == :log;
        d = h ? Draw.HELD_DROP : 0;
        Draw.button(dc, 78, 320 + d, h ? Rez.Drawables.B298x90SurfHeld : Rez.Drawables.B298x90Surf);
        Draw.carbs(dc, 141, 364 + d, false, h);
        Draw.textAt(dc, 168, 366 + d, "Log carbs", Draw.words(32), Draw.held(Draw.INK, h));
        until = s.now + st.nextChange();
        arm(until);
    }

    // An icon and its word, centred together on the Bolus button, d px lower when held.
    private function label(dc as Graphics.Dc, d as Number, icon as Symbol, words as String, c as Number) as Void {
        var f = Draw.words(34);
        var w = dc.getTextWidthInPixels(words, f);
        var x = Draw.R - (40 + w) / 2;
        if (icon == :drop) { Draw.drop(dc, x + 14, 255 + d, 34, c); }
        else if (icon == :cross) { Draw.cross(dc, x + 14, 255 + d, 34, 2.4, c); }
        else { Draw.unlink(dc, x + 14, 255 + d, 34, 2.4, c); }
        Draw.textAt(dc, x + 42, 257 + d, words, f, c);
    }
}

// Redraws a screen when its reading's age next changes.
class Tick {
    private var _timer as Timer.Timer or Null = null;

    function at(seconds as Number) as Void {
        stop();
        if (seconds < 1) { seconds = 1; }
        _timer = new Timer.Timer();
        (_timer as Timer.Timer).start(new Lang.Method(WatchUi, :requestUpdate), seconds * 1000, false);
    }

    function stop() as Void {
        if (_timer != null) { (_timer as Timer.Timer).stop(); _timer = null; }
    }
}

// Glucose and Actions, swiped up and down. One view draws both and the page dots over
// them, so the dots stay still while the pages slide: during a slide the two pages move
// as pictures under the dots. Garmin's own slides move the whole view, dots included,
// and its page loop draws its own indicator instead of these dots.
function pages() as [WatchUi.Views, WatchUi.InputDelegates] {
    var v = new PagesView();
    return [v, new PagesDelegate(v)];
}

// Each page is kept as a held picture, drawn again only when what it shows changes, and
// put on screen whole. Just after the page on screen settles, the other page is drawn
// ahead and the next screen's pictures are loaded, so a swipe or a tap starts with
// nothing to draw (docs/performance.md, rules 6 and 21).
class PagesView extends WatchUi.View {
    // How long a slide takes, in seconds, close to the watch's own.
    const SLIDE_S = 0.3;
    // How soon after a page settles the work ahead starts, in ms: the watch's shortest timer.
    const AHEAD_MS = 50;

    var page as Number = 0;   // 0 Glucose, 1 Actions
    var glucose as GlucoseView = new GlucoseView();
    var actions as ActionsView = new ActionsView();

    private var _slide as Slide or Null = null;
    // Each page's picture, what it was drawn from (shows()) and until when it holds.
    // The pictures are held, so the watch cannot drop them.
    private var _pictures as Array<Graphics.BufferedBitmap or Null> = [null, null];
    private var _shown as Array<String or Null> = [null, null];
    private var _until as Array<Number> = [0, 0];
    private var _ahead as Timer.Timer or Null = null;
    private var _loaded as Number = -1;   // the page whose next screen's pictures are loaded

    function initialize() { View.initialize(); }

    // Back from a screen a tap opened, which let its pictures go.
    function onShow() as Void {
        if (page == 1) { actions.onShow(); }
        _loaded = -1;
    }

    function onHide() as Void {
        glucose.onHide();
        actions.onHide();
        if (_ahead != null) { (_ahead as Timer.Timer).stop(); }
    }

    function current() as GlucoseView or ActionsView { return page == 0 ? glucose : actions; }

    function sliding() as Boolean { return _slide != null; }

    function onUpdate(dc as Graphics.Dc) as Void {
        var s = _slide;
        if (s != null) {
            s.draw(dc);
            Draw.pages(dc, s.locY < 227 ? 1 - page : page);
            return;
        }
        if (fresh(page) || draw(page)) {
            dc.drawBitmap(0, 0, _pictures[page] as Graphics.BufferedBitmap);
            current().arm(_until[page]);
        } else {
            // With no room for the picture, the page draws straight onto the screen.
            current().onUpdate(dc);
        }
        Draw.pages(dc, page);
        if (_ahead == null) { _ahead = new Timer.Timer(); }
        (_ahead as Timer.Timer).start(method(:ahead), AHEAD_MS, false);
    }

    // The work ahead, one piece a tick: the chart Glucose left for later, then the other
    // page's picture, then the pictures of the screen a tap here would open.
    function ahead() as Void {
        if (_slide != null) { return; }
        if (current().until <= Time.now().value()) {
            WatchUi.requestUpdate();
            return;
        }
        var other = 1 - page;
        if (!fresh(other)) {
            if (draw(other)) { (_ahead as Timer.Timer).start(method(:ahead), AHEAD_MS, false); }
            return;
        }
        if (_loaded != page) {
            _loaded = page;
            if (page == 0) {
                Draw.load(Draw.actionsPictures());
            } else {
                Draw.load(Draw.padPictures());
                Draw.padFonts();
            }
        }
    }

    // What a page's picture shows apart from the time: the phone's state, and on Glucose
    // the chart's hours, on Actions the button shown held.
    private function shows(k as Number) as String {
        var v = phone().version;
        return k == 0 ? v + "/" + chart().hours : v + "/" + actions.held;
    }

    private function fresh(k as Number) as Boolean {
        var shown = _shown[k];
        return _pictures[k] != null && shown != null && shown.equals(shows(k)) && Time.now().value() < _until[k];
    }

    // Draws page k into its picture. False with no room for the picture.
    private function draw(k as Number) as Boolean {
        var p = _pictures[k];
        if (p == null) {
            try {
                p = Graphics.createBufferedBitmap({:width => 454, :height => 454}).get() as Graphics.BufferedBitmap or Null;
            } catch (e) {
                p = null;
            }
            if (p == null) { return false; }
            _pictures[k] = p;
        }
        var v = k == 0 ? glucose : actions;
        v.onUpdate(p.getDc());
        _shown[k] = shows(k);
        _until[k] = v.until;
        // Only the page on screen keeps a timer to redraw itself.
        if (k != page) { v.onHide(); }
        return true;
    }

    // Turns to the other page: the next one comes up from below, the previous one down
    // from above. With no room for the two pictures a slide needs, the page changes at once.
    function turn(next as Boolean) as Void {
        if (_slide != null) { return; }
        var from = page;
        var to = 1 - page;
        page = to;
        if (to == 1) { actions.onShow(); }
        var a = _pictures[from];
        if (a != null && (fresh(to) || draw(to))) {
            var s = new Slide(a, _pictures[to] as Graphics.BufferedBitmap, next);
            _slide = s;
            WatchUi.animate(s, :locY, WatchUi.ANIM_TYPE_EASE_IN_OUT, 0, 454, SLIDE_S, method(:slid));
        } else {
            WatchUi.requestUpdate();
        }
        // The page left behind stops its redraws.
        (from == 0 ? glucose : actions).onHide();
    }

    function slid() as Void {
        _slide = null;
        WatchUi.requestUpdate();
    }
}

// Two page pictures moving together by locY (0 to 454) while a slide runs.
class Slide extends WatchUi.Drawable {
    private var _from as Graphics.BufferedBitmap;
    private var _to as Graphics.BufferedBitmap;
    private var _up as Boolean;

    function initialize(from as Graphics.BufferedBitmap, to as Graphics.BufferedBitmap, up as Boolean) {
        Drawable.initialize({:locX => 0, :locY => 0});
        _from = from;
        _to = to;
        _up = up;
    }

    function draw(dc as Graphics.Dc) as Void {
        var y = locY.toNumber();
        if (_up) {
            dc.drawBitmap(0, -y, _from);
            dc.drawBitmap(0, 454 - y, _to);
        } else {
            dc.drawBitmap(0, y, _from);
            dc.drawBitmap(0, y - 454, _to);
        }
    }
}

class PagesDelegate extends WatchUi.BehaviorDelegate {
    private var _view as PagesView;
    private var _pages as Array<PageDelegate>;

    function initialize(view as PagesView) {
        BehaviorDelegate.initialize();
        _view = view;
        _pages = [new PageDelegate(0, null), new PageDelegate(1, view.actions)];
    }

    function onNextPage() as Boolean {
        _view.turn(true);
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.turn(false);
        return true;
    }

    // Taps go to the page showing, and none while the pages slide.
    function onTap(event as WatchUi.ClickEvent) as Boolean {
        return _view.sliding() ? true : here().onTap(event);
    }

    private function here() as PageDelegate { return _pages[_view.page]; }
}

// Taps and touches on Glucose or Actions, from PagesDelegate.
class PageDelegate extends WatchUi.BehaviorDelegate {
    var flash as Flash;
    private var _page as Number;
    private var _actions as ActionsView or Null;

    function initialize(page as Number, actions as ActionsView or Null) {
        BehaviorDelegate.initialize();
        flash = new Flash(method(:hold), method(:tap));
        _page = page;
        _actions = actions;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var p = event.getCoordinates();
        touch(p[0], p[1]);
        return true;
    }

    // A tap: the button under it shows held for a moment, then the tap acts (see Flash).
    function touch(x as Number, y as Number) as Void { flash.tap(_page == 0 ? null : button(x, y), x, y); }

    function hold(id as Object or Null) as Void { (_actions as ActionsView).held = id as Symbol or Null; }

    // The Actions button at (x, y) that takes a tap now: :bolus, :log or null.
    private function button(x as Number, y as Number) as Symbol or Null {
        var view = _actions as ActionsView;
        if (view.opened != null) { return null; }
        if (x >= 44 && x <= 410 && y >= 208 && y <= 304) {
            return new Status(phone().snapshot()).bolusState() == :off ? null : :bolus;
        }
        if (x >= 78 && x <= 376 && y >= 320 && y <= 410) { return :log; }
        return null;
    }

    function tap(x as Number, y as Number) as Boolean {
        if (_page == 0) {
            if ((y >= 150 && y <= 345) || (y >= 380 && y <= 430)) {
                chart().next();
                WatchUi.requestUpdate();
                return true;
            }
            return false;
        }
        var view = _actions as ActionsView;
        if (view.opened != null) { return true; }
        var s = phone().snapshot();
        if (x >= 44 && x <= 410 && y >= 208 && y <= 304) {
            var state = new Status(s).bolusState();
            if (state == :none) {
                view.opened = openPad(:bolus, new Entry(), true);
            } else if (state == :running || state == :noAnswer) {
                var b = s.bolus as Bolus;
                var a = new Ask(state == :running ? :canceling : :checking);
                a.bolusId = b.id;
                a.hundredths = b.hundredths;
                a.grams = b.carbs;
                view.opened = a;
                openResult(a, true);
            }
            return true;
        }
        if (x >= 78 && x <= 376 && y >= 320 && y <= 410) {
            view.opened = openPad(:log, new Entry(), true);
            return true;
        }
        return false;
    }
}
