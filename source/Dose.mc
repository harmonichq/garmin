import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// The amount on the dose screen: a bolus, a pre-bolus, a Finish or a suggested bolus in
// hundredths of a unit, or Carbs needed in grams. It starts as the phone worked it out,
// and he may adjust it, type it, or turn Correction off.
class Dose {
    // The t:slim X2's largest single bolus. The pump's limit is the only one (system spec, rule 6).
    static const MAX_HUNDREDTHS = 2500;
    // The pump's smallest bolus, 0.05 U: the phone answers notSent under it, and − stops at it.
    static const MIN_HUNDREDTHS = 5;
    const MAX_GRAMS = 1998;   // the most the carbs keypad takes, 999+999
    // − and + move a dose by 0.10 U, and carbs by 1 g.
    const STEP_HUNDREDTHS = 10;

    var job as Symbol;                        // :bolus, :finish, :preBolus, :suggested or :needed
    var entry as Entry;                       // the carbs typed for it
    var quote as Answer or Null = null;       // what it is made of, for a dose the phone worked out
    var asked as Asked or Null = null;        // what Harmonic asked for, for the other two
    var meal as Meal or Null = null;          // the saved meal its carbs are, if he said one
    // Correction is on. It can be off only where the phone sent the dose for that (`offUnits`).
    var correction as Boolean = false;

    // An extended bolus (#324), off on every new dose: `share` percent now, the rest over
    // `minutes`. It is offered for a plain bolus, by a phone that takes one, and can be
    // turned on when none ran as the dose came. Neither changes after that, so nothing the
    // phone sends turns a dose he split into one given all at once.
    const MIN_EXTENDED = 40;   // the pump's smallest, 0.40 U
    var offersLater as Boolean = false;
    var share as Number = 50;
    var minutes as Number = 120;
    var noneRan as Boolean = false;
    private var _extended as Boolean = false;

    private var _amount as Number = 0;
    private var _his as Boolean = false;      // he typed it, or moved it from what was worked out

    function initialize(job as Symbol, entry as Entry) {
        self.job = job;
        self.entry = entry;
    }

    static function quoted(job as Symbol, entry as Entry, quote as Answer) as Dose {
        var d = new Dose(job, entry);
        d.quote = quote;
        d.correction = quote.correction != null;
        d.set(d.worked());
        var s = phone().snapshot();
        d.offersLater = job == :bolus && s.takesLater;
        d.noneRan = s.extended == null;
        return d;
    }

    static function of(asked as Asked) as Dose {
        var d = new Dose(asked instanceof Suggestion ? :suggested : :needed, new Entry());
        d.asked = asked;
        d.set(asked.amount);
        return d;
    }

    function inGrams() as Boolean { return job == :needed; }

    function amount() as Number { return _amount; }

    // The amount as the phone worked it out or asked it.
    function worked() as Number {
        if (asked != null) { return (asked as Asked).amount; }
        var q = quote as Answer;
        var n = q.correction != null && !correction ? q.offUnits as Number : q.hundredths;
        return n > MAX_HUNDREDTHS ? MAX_HUNDREDTHS : n;
    }

    function adjusted() as Number { return _amount - worked(); }

    // The amount typed on a keypad.
    function type(n as Number) as Void {
        set(n);
        _his = true;
    }

    private function move(n as Number) as Void {
        set(n);
        _his = adjusted() != 0;
    }

    function set(n as Number) as Void {
        var most = inGrams() ? MAX_GRAMS : MAX_HUNDREDTHS;
        _amount = n < 0 ? 0 : n > most ? most : n;
    }

    function plus() as Void { move(_amount + step()); }

    // It stops at the smallest that can be sent, and leaves a smaller one alone.
    function minus() as Void {
        var least = inGrams() ? 1 : MIN_HUNDREDTHS;
        if (_amount > least) { move(_amount - step() < least ? least : _amount - step()); }
    }

    private function step() as Number { return inGrams() ? 1 : STEP_HUNDREDTHS; }

    // Turns Correction off or on, where the phone sent both. A dose he made his own stays.
    function toggle() as Void {
        var q = quote;
        if (q == null || q.correction == null || q.offUnits == null) { return; }
        correction = !correction;
        if (!_his) { set(worked()); }
    }

    function canExtend() as Boolean { return offersLater && noneRan && _amount >= MIN_EXTENDED; }

    function extended() as Boolean { return _extended && canExtend(); }

    function toggleExtended() as Void {
        if (canExtend()) { _extended = !_extended; }
    }

    // The part given now, to the nearest hundredth, and the part given later, as the
    // phone's Bolus panel splits it.
    function partNow() as Number { return nowAt(shareNow()); }

    function partLater() as Number { return _amount - partNow(); }

    private function nowAt(percent as Number) as Number { return (_amount * percent + 50) / 100; }

    // The pump takes nothing now, or 0.05 U and up.
    private function takes(percent as Number) as Boolean {
        var n = nowAt(percent);
        return n == 0 || n >= MIN_HUNDREDTHS;
    }

    // The share he chose, or the next higher one the pump takes for this dose.
    function shareNow() as Number {
        for (var p = share; p < 90; p += 10) {
            if (takes(p)) { return p; }
        }
        return 90;
    }

    // The share one step up or down, or null where there is none.
    function nextShare(up as Boolean) as Number or Null {
        var by = up ? 10 : -10;
        for (var p = shareNow() + by; p >= 0 && p <= 90; p += by) {
            if (takes(p)) { return p; }
        }
        return null;
    }

    // The time half an hour longer or shorter, 30 min to 8 h, or null.
    function nextMinutes(up as Boolean) as Number or Null {
        var m = minutes + (up ? 30 : -30);
        return m < 30 || m > 480 ? null : m;
    }

    // "30 min", "2 h", "2.5 h".
    function time() as String {
        return minutes < 60 ? minutes + " min" : minutes / 60 + (minutes % 60 == 0 ? "" : ".5") + " h";
    }

    // What a Finish takes off for its pre-bolus, in hundredths.
    function takenOff() as Number {
        var q = quote as Answer;
        var n = q.correction != null && !correction && q.offPreBolus != null ? q.offPreBolus : q.preBolus;
        return n == null ? 0 : n;
    }

    // What the carbs come to is over the pump's 25 U, and he has not changed it: probably a slip.
    private function overLimit() as Boolean {
        var q = quote;
        if (q == null || job == :preBolus || _amount != MAX_HUNDREDTHS) { return false; }
        if (q.hundredths > MAX_HUNDREDTHS) { return true; }
        var c = q.forCarbs;
        if (c == null) { return false; }
        if (correction) { c += q.correction as Number; }
        return c - (job == :finish ? takenOff() : 0) > MAX_HUNDREDTHS;
    }

    // Whether its button takes a tap. Until the phone has answered, none does.
    function ready(s as Snapshot) as Boolean {
        if (inGrams()) { return s.heard && _amount > 0; }
        return s.pump && _amount >= MIN_HUNDREDTHS && !overLimit();
    }

    // The request that sends or logs it.
    function request() as Ask {
        var a = new Ask(inGrams() ? :logging : :sending);
        a.asked = asked;
        if (inGrams()) {
            a.grams = _amount;
            return a;
        }
        a.hundredths = _amount;
        a.grams = entry.grams();
        var q = quote;
        if (q != null && job == :preBolus) {
            a.more = {"kind" => "preBolus", "target" => q.target == null ? 0 : q.target, "belowTarget" => q.belowTarget == null ? 0 : q.belowTarget};
        } else if (q != null && job == :finish) {
            a.more = {"kind" => "finish", "preBolusId" => q.preBolusId, "preBolus" => takenOff()};
        } else if (extended()) {
            a.more = {"later" => partLater(), "minutes" => minutes};
        }
        if (meal != null) { a.more.put("meal", (meal as Meal).id); }
        return a;
    }

    // The reading it rests on, [mg/dL, time]: the quote's own, else the last one. Null
    // when the phone worked it out without one.
    function reading(s as Snapshot) as [Number, Number] or Null {
        var q = quote;
        if (q != null && q.reading != null && q.readingAt != null) { return [q.reading as Number, q.readingAt as Number]; }
        var n = s.readings.size();
        if (n == 0 || (q != null && q.forCarbs != null && q.correction == null)) { return null; }
        return [s.readings[n - 1][1], s.readings[n - 1][0]];
    }

    // The one line under it, [words, colour]: what is wrong with what it rests on, else
    // the change he made. Null with nothing to say. An extended bolus has its two parts
    // here whenever it can be delivered, so what goes out is always what he sees.
    function fact(s as Snapshot) as [String, Number] or Null {
        var d = adjusted();
        var change = (d < 0 ? "−" : "+") + (inGrams() ? d.abs() + " g" : Status.hundredths(d.abs()));
        if (inGrams()) { return d == 0 ? null : ["Adjusted " + change, Draw.META]; }
        if (new Status(s).pumpAway()) { return ["Pump not connected", Draw.WARN]; }
        if (extended() && ready(s)) { return [Status.hundredths(partNow()) + " now, " + Status.hundredths(partLater()) + " later ›", Draw.BLUE]; }
        var q = quote;
        if (q != null && !correction && q.notTakenOff != null) {
            var n = q.notTakenOff as Number;
            return ["Below 70, " + Status.hundredths(n) + (n < 1000 ? " U" : "") + " not taken off", Draw.LOW];
        }
        if (overLimit()) { return ["Limit 25 U", Draw.WARN]; }
        var r = reading(s);
        var age = r == null ? null : s.now - r[1];
        if (r == null || (age as Number) > Reading.NONE_AFTER) { return ["No reading", Draw.WARN]; }
        if (r[0] < Reading.LOW_BELOW) { return ["Below 70", Draw.LOW]; }
        if ((age as Number) > Reading.OLD_AFTER) { return ["Reading " + (age as Number) / 60 + " min ago", Draw.WARN]; }
        var a = asked;
        if (a instanceof Suggestion) {
            return [(d == 0 ? "" : change + ", ") + "of " + Status.hundredths(a.needed) + " U needed", Draw.META];
        }
        return d == 0 ? null : ["Adjusted " + change + " U", Draw.META];
    }
}

// Opens the dose screen over the home screen, or in place of the screen before it.
function openDose(dose as Dose, push as Boolean) as DoseView {
    var v = new DoseView(dose);
    if (push) { WatchUi.pushView(v, new DoseDelegate(v), WatchUi.SLIDE_LEFT); }
    else { WatchUi.switchToView(v, new DoseDelegate(v), WatchUi.SLIDE_LEFT); }
    return v;
}

// What the dose is made of or why it is asked, the dose, − and +, and Deliver. Carbs
// needed has the same screen in grams, with Log carbs.
class DoseView extends WatchUi.View {
    var dose as Dose;
    var held as Symbol or Null = null;   // :minus, :plus, :type or :foot, shown held after a tap
    private var _since as Number or Null = null;   // System.getTimer() when it showed

    function initialize(dose as Dose) {
        View.initialize();
        self.dose = dose;
    }

    function onShow() as Void { _since = System.getTimer(); }

    // Its pictures are let go when it closes.
    function onHide() as Void {
        Draw.release(Draw.dosePictures());
        Draw.release(Draw.footPictures());
    }

    // In its first half second its button takes no tap: a second tap on the screen before
    // must not deliver.
    function justShown() as Boolean { return tooSoon(_since); }

    // Where the rows a dose is made of stand; empty for the others.
    function rows() as Array<Number> {
        return threeRows() ? [67, 106, 145] : dose.job == :bolus ? [81, 129] : [] as Array<Number>;
    }

    private function threeRows() as Boolean { return dose.job == :finish || dose.offersLater; }

    function onUpdate(dc as Graphics.Dc) as Void {
        var s = phone().snapshot();
        var job = dose.job;
        Draw.top(dc, Status.IN_RANGE);
        var f = Draw.words(31);
        Draw.text(dc, Draw.R, threeRows() ? 28 : dose.asked != null ? 42 : 34,
                  job == :finish ? "Finish" : job == :preBolus ? "Pre-bolus" : job == :suggested ? "Suggested bolus" : job == :needed ? "Carbs needed" : "Bolus",
                  f, job == :needed ? Draw.LOW : Draw.META);
        var a = dose.asked;
        if (a instanceof Suggestion) {
            why(dc, 0, "Lowest", Status.glucose(a.lowest), "mg/dL", Draw.INK);
            why(dc, 1, "Target", a.target.toString(), "mg/dL", Draw.INK);
        } else if (a instanceof CarbsNeeded) {
            needed(dc, s, a);
        } else if (job == :preBolus) {
            var r = dose.reading(s);
            Draw.text(dc, Draw.R, 105, (r == null ? "T" : r[0] + ", t") + "arget " + (dose.quote as Answer).target + " mg/dL", f, Draw.INK);
        } else {
            parts(dc);
        }
        steps(dc);
        var fact = dose.fact(s);
        if (fact != null) { Draw.text(dc, Draw.R, 288, fact[0], f, fact[1]); }
        Draw.foot(dc, job == :needed ? "Log carbs" : "Deliver", !dose.ready(s) ? :dark : job == :needed ? :teal : :blue, held == :foot);
    }

    private function needed(dc as Graphics.Dc, s as Snapshot, a as CarbsNeeded) as Void {
        var n = s.readings.size();
        if (a.lowIn > 0) {
            why(dc, 0, "Low in", a.minutesLeft(s.now).toString(), "min", Draw.INK);
        } else if (n > 0) {
            why(dc, 0, "Now", Status.glucose(s.readings[n - 1][1]), "mg/dL", Draw.LOW);
        }
        why(dc, 1, "Lowest", Status.glucose(a.lowest), "mg/dL", a.lowest < Reading.LOW_BELOW ? Draw.LOW : Draw.INK);
    }

    // A reason: its name, its number and its unit, each in its own column.
    private function why(dc as Graphics.Dc, k as Number, name as String, n as String, unit as String, c as Number) as Void {
        var y = 90 + 40 * k;
        var f = Draw.words(31);
        Draw.textAt(dc, 98, y, name, f, Draw.META);
        Draw.textTo(dc, 260, y, n, f, c);
        Draw.textAt(dc, 268, y, unit, f, Draw.META);
    }

    // The carbs, Correction and a Finish's pre-bolus, each with what it adds or takes off,
    // or Extended with its time.
    // An older phone sends only the dose, so then there is no Correction.
    private function parts(dc as Graphics.Dc) as Void {
        var q = dose.quote as Answer;
        var y = rows();
        Draw.carbs(dc, 102, y[0] - 1, false);
        row(dc, y[0], dose.entry.grams() + " g", q.forCarbs == null ? "" : Status.hundredths(q.forCarbs as Number), Draw.INK);
        if (q.forCarbs != null) {
            var on = dose.correction;
            box(dc, y[1] - 1, on, Draw.META);
            row(dc, y[1], "Correction", on ? signed(q.correction as Number) : "Off", on ? Draw.INK : Draw.META);
        }
        if (dose.job == :finish) {
            Draw.sign(dc, 102, y[2] - 1, Draw.CLOCK_30, Draw.BLUE);
            row(dc, y[2], "Pre-bolus", signed(-dose.takenOff()), Draw.INK);
        } else if (dose.offersLater) {
            var on = dose.extended();
            var can = dose.canExtend();
            box(dc, y[2] - 1, on, can ? Draw.META : Draw.OFF);
            Draw.textAt(dc, 124, y[2], "Extended", Draw.words(31), can ? Draw.INK : Draw.OFF);
            Draw.textTo(dc, 356, y[2], on ? dose.time() : "Off", Draw.words(31), on ? Draw.INK : can ? Draw.META : Draw.OFF);
        }
    }

    // A switch's circle: ticked while it is on.
    private function box(dc as Graphics.Dc, y as Number, on as Boolean, off as Number) as Void {
        if (on) {
            Draw.pen(dc, Draw.BLUE);
            dc.fillCircle(102, y, 14);
            Draw.sign(dc, 102, y, Draw.CHECKED, Draw.ON_BLUE);
        } else {
            Draw.pen(dc, off);
            dc.setPenWidth(3);
            dc.drawCircle(102, y, 12.5);
        }
    }

    private function row(dc as Graphics.Dc, y as Number, name as String, n as String, c as Number) as Void {
        var f = Draw.words(31);
        Draw.textAt(dc, 124, y, name, f, c);
        Draw.textTo(dc, 356, y, n, f, c);
    }

    private function signed(h as Number) as String {
        return (h < 0 ? "−" : h > 0 ? "+" : "") + Status.hundredths(h.abs());
    }

    // − and +, with the dose in its box between them. A dose of 10 U and over is drawn
    // smaller, to fit it.
    private function steps(dc as Graphics.Dc) as Void {
        for (var k = 0; k < 2; k++) {
            var x = k == 0 ? 72 : 382;
            var h = held == (k == 0 ? :minus : :plus);
            var y = 222 + (h ? Draw.HELD_DROP : 0);
            Draw.button(dc, x - 42, y - 42, h ? Rez.Drawables.B84x84SurfHeld : Rez.Drawables.B84x84Surf);
            Draw.sign(dc, x, y, k == 0 ? Draw.MINUS : Draw.PLUS, Draw.held(Draw.INK, h));
        }
        var h = held == :type;
        var d = h ? Draw.HELD_DROP : 0;
        Draw.button(dc, 124, 174 + d, h ? Rez.Drawables.B206x96DarkHeld : Rez.Drawables.B206x96Dark);
        var c = Draw.held(Draw.INK, h);
        if (dose.inGrams()) {
            Draw.text(dc, Draw.R, 224 + d, dose.amount() + " g", Draw.nums(78), c);
            return;
        }
        var t = Status.hundredths(dose.amount());
        var px = 96;
        var w = dc.getTextWidthInPixels(t, Draw.nums(px));
        if (w > 160) {
            px = px * 160 / w;
            w = 160;
        }
        Draw.text(dc, 214, 224 + d, t, Draw.nums(px), c);
        Draw.textAt(dc, 219 + w / 2, 212 + px * 0.33 + d, "U", Draw.words(31), Draw.held(Draw.META, h));
    }
}

// A tap this soon after a screen shows was meant for the one before it. since:
// System.getTimer() when it showed, or null.
function tooSoon(since as Number or Null) as Boolean {
    return since != null && System.getTimer() - since < 500;
}

class DoseDelegate extends WatchUi.BehaviorDelegate {
    var flash as Flash;
    private var _view as DoseView;
    var opened as WatchUi.View or Null = null;   // the screen Back went to
    private var _done as Boolean = false;   // it was sent, or the keypad opened

    function initialize(view as DoseView) {
        BehaviorDelegate.initialize();
        flash = new Flash(method(:hold), method(:tap));
        _view = view;
    }

    function onNextPage() as Boolean { return true; }

    function onPreviousPage() as Boolean { return true; }

    // Back goes to the carbs, as typed, or to the meal; from the others, home.
    function onBack() as Boolean {
        if (_done) { return true; }
        var dose = _view.dose;
        if (dose.meal != null) { opened = openMeal(dose.meal as Meal, WatchUi.SLIDE_RIGHT); }
        else if (dose.job == :bolus || dose.job == :finish) { opened = openPad(dose.job, dose.entry, null, false); }
        else { WatchUi.popView(WatchUi.SLIDE_RIGHT); }
        return true;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var p = event.getCoordinates();
        touch(p[0], p[1]);
        return true;
    }

    // A tap: the control under it shows held for a moment, then the tap acts (see Flash).
    function touch(x as Number, y as Number) as Void {
        var b = _done ? null : button(x, y);
        flash.tap(b == :correction || b == :extended || b == :split ? null : b, x, y);
    }

    function hold(id as Object or Null) as Void { _view.held = id as Symbol or Null; }

    // What takes a tap at (x, y): :minus, :plus, :type, :correction, :extended, :split, :foot or null.
    private function button(x as Number, y as Number) as Symbol or Null {
        if (y >= 174 && y <= 270) { return x <= 118 ? :minus : x >= 336 ? :plus : :type; }
        if (Draw.onFoot(x, y)) { return _view.justShown() || !_view.dose.ready(phone().snapshot()) ? null : :foot; }
        if (y > 270) { return y < Draw.FOOT_Y && _view.dose.extended() ? :split : null; }
        var rows = _view.rows();
        if (_view.dose.offersLater) { return y >= 126 ? :extended : y >= 80 ? :correction : null; }
        return rows.size() > 0 && (y - rows[1]).abs() <= 26 ? :correction : null;
    }

    function tap(x as Number, y as Number) as Boolean {
        if (_done) { return true; }
        var dose = _view.dose;
        var b = button(x, y);
        if (b == :minus) {
            dose.minus();
        } else if (b == :plus) {
            dose.plus();
        } else if (b == :correction) {
            dose.toggle();
        } else if (b == :extended) {
            dose.toggleExtended();
        } else if (b == :split) {
            _done = true;
            opened = openSplit(dose);
        } else if (b == :type) {
            _done = true;
            openPad(dose.inGrams() ? :needed : :units, null, dose, false);
        } else if (b == :foot) {
            _done = true;
            if (!dose.inGrams() && !bolusOffered()) {
                // A bolus showed up since this screen opened: the home screen shows what to do now.
                WatchUi.popView(WatchUi.SLIDE_RIGHT);
            } else {
                openResult(dose.request(), false);
            }
        }
        WatchUi.requestUpdate();
        return true;
    }
}
