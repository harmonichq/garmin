import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

// The reading and its arrow, centred together on (cx, y), at draw4's size px. With no
// trend, the reading is centred alone. With left, they start at cx instead (the glance).
(:glance)
function drawReading(dc as Graphics.Dc, cx as Number, y as Number, px as Number, st as Status, left as Boolean) as Void {
    var level = st.level();
    var v = st.value() as Number;
    var size = (px * 1.12 + 0.5).toNumber();
    var f = Draw.nums(size);
    var s = v.toString();
    var wide = dc.getTextWidthInPixels(s, f);
    var deg = st.arrow();
    var a = size * 0.40;
    var g = size * 0.16;
    var x = left ? cx : deg == null ? cx - wide / 2 : cx - (wide + g + a) / 2;
    var old = level == Status.OLD;
    var c = old ? Draw.OLD : level == Status.LOW ? Draw.LOW : level == Status.HIGH ? Draw.HIGH : Draw.INK;
    Draw.textAt(dc, x, y, s, f, c);
    if (deg != null) { Draw.arrow(dc, x + wide + g + a / 2, y, a, deg as Number, old ? Draw.OLD : Chart.zoneColour(v)); }
}

// Glucose: the reading, its age, the chart and insulin on board. At start the reading
// comes first, alone; the chart follows at the next draw, whole.
class GlucoseView extends WatchUi.View {
    var until as Number = 0;          // when what it shows next changes, in Unix seconds
    var charted as Boolean = false;   // the chart has been drawn once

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
            drawReading(dc, Draw.R, 72, 92, st, false);
        }
        var late = level == Status.OLD || level == Status.NONE;
        Draw.text(dc, Draw.R, 129, st.ageText(), Draw.words(31), late ? Draw.WARN : Draw.META);
        var next = st.nextChange();
        if (charted) {
            chart().draw(dc, s, level);
        } else {
            charted = true;
            next = 0;   // drawn again at once, with the chart (PagesView.onUpdate)
        }
        var iob = st.iobText();
        if (iob != null) { Draw.iconLine(dc, 362, :drop, iob, Draw.INK, Draw.MEAL); }
        until = s.now + next;
    }
}

// Actions: the reading again, insulin on board, the last bolus, Bolus, Pre-bolus and Log
// carbs. While a pre-bolus waits, Bolus reads Finish and Pre-bolus's block ends it.
class ActionsView extends WatchUi.View {
    // What a tap here opened: the keypad, or a check's or cancel's request. One tap opens
    // one screen; Actions takes taps again when it shows again.
    var opened as Object or Null = null;
    var held as Symbol or Null = null;   // :bolus, :pre or :log, shown held after a tap
    var until as Number = 0;             // when what it shows next changes, in Unix seconds

    function initialize() { View.initialize(); }

    function onShow() as Void { opened = null; }

    function onUpdate(dc as Graphics.Dc) as Void {
        var s = phone().snapshot();
        var st = new Status(s);
        var level = st.level();
        Draw.top(dc, level);
        if (level == Status.NONE) {
            Draw.text(dc, Draw.R, 69, "No reading", Draw.words(46), Draw.WARN);
        } else {
            drawReading(dc, Draw.R, 66, 78, st, false);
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

        var waiting = s.preBolus != null;
        var dark = 0x7A736A;
        var h = held == :bolus;
        if (state == :running) {
            block(dc, BOLUS_X, h ? Rez.Drawables.B200x104RedHeld : Rez.Drawables.B200x104Red, h, :cross, "Cancel bolus", Draw.ON_RED, Draw.ON_RED);
        } else if (state == :off) {
            block(dc, BOLUS_X, Rez.Drawables.B200x104Dark, false, :unlink, waiting ? "Finish" : "Bolus", dark, dark);
        } else if (state == :noAnswer) {
            block(dc, BOLUS_X, h ? Rez.Drawables.B200x104BlueHeld : Rez.Drawables.B200x104Blue, h, null, "Check again", Draw.ON_BLUE, Draw.ON_BLUE);
        } else {
            block(dc, BOLUS_X, h ? Rez.Drawables.B200x104BlueHeld : Rez.Drawables.B200x104Blue, h, :drop, waiting ? "Finish" : "Bolus", Draw.ON_BLUE, Draw.ON_BLUE);
        }
        h = held == :pre;
        if (waiting) {
            block(dc, PRE_X, h ? Rez.Drawables.B200x104TintHeld : Rez.Drawables.B200x104Tint, h, :cross, "Pre-bolus", Draw.INK, Draw.BLUE);
        } else if (state == :none) {
            block(dc, PRE_X, h ? Rez.Drawables.B200x104SurfHeld : Rez.Drawables.B200x104Surf, h, :clock, "Pre-bolus", Draw.INK, Draw.BLUE);
        } else {
            block(dc, PRE_X, Rez.Drawables.B200x104Dark, false, :clock, "Pre-bolus", dark, dark);
        }
        h = held == :log;
        var d = h ? Draw.HELD_DROP : 0;
        Draw.button(dc, LOG_X, LOG_Y + d, h ? Rez.Drawables.B200x104SurfHeld : Rez.Drawables.B200x104Surf);
        Draw.carbs(dc, Draw.R, LOG_Y + 30 + d, false, h);
        Draw.text(dc, Draw.R, LOG_Y + 74 + d, "Log carbs", Draw.words(31), Draw.held(Draw.INK, h));
        until = s.now + st.nextChange();
    }

    // A block in the top row at x: its picture, then its icon over its word, 2 px lower
    // when held. With no icon, the word alone is centred.
    private function block(dc as Graphics.Dc, x as Number, id as ResourceId, h as Boolean, icon as Symbol or Null,
                           words as String, c as Number, ic as Number) as Void {
        var d = h ? Draw.HELD_DROP : 0;
        var cx = x + BLOCK_W / 2;
        var y = TOP_Y + d;
        Draw.button(dc, x, y, id);
        c = Draw.held(c, h);
        ic = Draw.held(ic, h);
        if (icon == :drop) { Draw.drop(dc, cx, y + 30, 32, ic); }
        else if (icon == :cross) { Draw.cross(dc, cx, y + 30, 32, 2.4, ic); }
        else if (icon == :clock) { Draw.clock(dc, cx, y + 30, 32, ic); }
        else if (icon == :unlink) { Draw.unlink(dc, cx, y + 30, 32, 2.4, ic); }
        Draw.text(dc, cx, icon == null ? y + BLOCK_H / 2 : y + 74, words, Draw.words(31), c);
    }
}

// Actions' blocks (design: Actions, 200 x 104): Bolus and Pre-bolus side by side, Log
// carbs under them.
const BLOCK_W = 200;
const BLOCK_H = 104;
const TOP_Y = 200;
const BOLUS_X = 22;
const PRE_X = 232;
const LOG_X = 127;
const LOG_Y = 314;

function inBlock(x as Number, y as Number, bx as Number, by as Number) as Boolean {
    return x >= bx && x <= bx + BLOCK_W && y >= by && y <= by + BLOCK_H;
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
// put on screen whole. A second after the page on screen settles, the other page is drawn
// ahead and the next screen's pictures are loaded, so a swipe or a tap starts with
// nothing to draw (docs/performance.md, rules 6 and 21). Until then the watch is free
// for a tap or a swipe, which draws only what it needs. One timer does that work and
// redraws the page when its reading's age next changes: the watch allows few timers.
class PagesView extends WatchUi.View {
    // How long a slide takes, in seconds, close to the watch's own.
    const SLIDE_S = 0.3;
    // How soon after a page settles the work ahead starts, in ms.
    const SETTLE_MS = 1000;
    // The gap between two pieces of the work ahead, in ms: the watch's shortest timer.
    const AHEAD_MS = 50;

    var page as Number = 0;   // 0 Glucose, 1 Actions
    var glucose as GlucoseView = new GlucoseView();
    var actions as ActionsView = new ActionsView();

    private var _slide as Slide or Null = null;
    // Each page's picture, what it was drawn from (the phone's change count and shows())
    // and until when it holds. The pictures are held, so the watch cannot drop them.
    private var _pictures as Array<Graphics.BufferedBitmap or Null> = [null, null];
    private var _version as Array<Number> = [-1, -1];
    private var _shown as Array<Number> = [-1, -1];
    private var _until as Array<Number> = [0, 0];
    private var _timer as Timer.Timer or Null = null;
    private var _wake as Method() as Void or Null = null;   // ahead(), made once
    private var _loaded as Number = -1;   // the page whose next screen's pictures are loaded

    function initialize() { View.initialize(); }

    // Back from a screen a tap opened, which let its pictures go.
    function onShow() as Void {
        if (page == 1) { actions.onShow(); }
        _loaded = -1;
    }

    function onHide() as Void {
        if (_timer != null) { (_timer as Timer.Timer).stop(); }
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
        } else {
            // With no room for the picture, the page draws straight onto the screen.
            current().onUpdate(dc);
        }
        Draw.pages(dc, page);
        // A page still filling in (Glucose at start) is drawn again straight away; the
        // work ahead waits until it is whole.
        if (current().until <= Time.now().value()) {
            WatchUi.requestUpdate();
        } else {
            after(SETTLE_MS);
        }
    }

    // Runs ahead() once, ms from now, in place of any run still to come.
    private function after(ms as Number) as Void {
        if (_timer == null) {
            _timer = new Timer.Timer();
            _wake = method(:ahead);
        }
        var t = _timer as Timer.Timer;
        t.stop();
        t.start(_wake as Method() as Void, ms < AHEAD_MS ? AHEAD_MS : ms, false);
    }

    // The work ahead, one piece a tick: the other page's picture, then the pictures of
    // the screen a tap here would open. Then it waits until the page's reading's age
    // next changes, and redraws it.
    function ahead() as Void {
        if (_slide != null) { return; }
        var now = Time.now().value();
        var until = current().until;
        if (until <= now) {
            WatchUi.requestUpdate();
            return;
        }
        if (!fresh(1 - page) && draw(1 - page)) {
            after(AHEAD_MS);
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
        after((until - now) * 1000);
    }

    // What a page's picture shows apart from the time and the phone's state: on Glucose
    // the chart's hours, on Actions the button shown held.
    private function shows(k as Number) as Number {
        if (k == 0) { return chart().hours; }
        var h = actions.held;
        return h == :bolus ? 1 : h == :log ? 2 : h == :pre ? 3 : 0;
    }

    private function fresh(k as Number) as Boolean {
        return _pictures[k] != null && _version[k] == phone().version && _shown[k] == shows(k)
            && Time.now().value() < _until[k];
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
        _version[k] = phone().version;
        _shown[k] = shows(k);
        _until[k] = v.until;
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

    // The Actions block at (x, y) that takes a tap now: :bolus, :pre, :log or null.
    private function button(x as Number, y as Number) as Symbol or Null {
        var view = _actions as ActionsView;
        if (view.opened != null) { return null; }
        if (inBlock(x, y, BOLUS_X, TOP_Y)) {
            return new Status(phone().snapshot()).bolusState() == :off ? null : :bolus;
        }
        if (inBlock(x, y, PRE_X, TOP_Y)) { return preTakes(phone().snapshot()) ? :pre : null; }
        if (inBlock(x, y, LOG_X, LOG_Y)) { return :log; }
        return null;
    }

    // Pre-bolus takes a tap while one waits (its X), or while Bolus is offered.
    private function preTakes(s as Snapshot) as Boolean {
        return s.preBolus != null || new Status(s).bolusState() == :none;
    }

    function tap(x as Number, y as Number) as Boolean {
        if (_page == 0) {
            if ((y >= 150 && y <= 345) || (y >= 380 && y <= 430)) {
                phone().whole();
                chart().next();
                WatchUi.requestUpdate();
                return true;
            }
            return false;
        }
        var view = _actions as ActionsView;
        if (view.opened != null) { return true; }
        var s = phone().snapshot();
        if (inBlock(x, y, BOLUS_X, TOP_Y)) {
            var state = new Status(s).bolusState();
            if (state == :none) {
                view.opened = openPad(s.preBolus != null ? :finish : :bolus, new Entry(), true);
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
        if (inBlock(x, y, PRE_X, TOP_Y)) {
            var p = s.preBolus;
            if (p != null) {
                // The X: ends it at once, with Undo on the screen it opens.
                phone().endPreBolus(p.id);
                var e = new Ask(:ended);
                e.hundredths = p.hundredths;
                e.preBolusId = p.id;
                view.opened = e;
                openResult(e, true);
            } else if (preTakes(s)) {
                var q = new Ask(:quoting);
                q.pre = :preBolus;
                view.opened = q;
                openResult(q, true);
            }
            return true;
        }
        if (inBlock(x, y, LOG_X, LOG_Y)) {
            view.opened = openPad(:log, new Entry(), true);
            return true;
        }
        return false;
    }
}
