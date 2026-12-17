import Toybox.Lang;

// What the screens say about the reading, insulin on board and the last bolus.
class Status {
    enum Level { IN_RANGE, LOW, HIGH, OLD, NONE }

    // A reading turns old after two missed Dexcom readings, and counts as no reading
    // after 30 minutes (design: "old reading [...] up to 30 minutes").
    const OLD_AFTER = 10 * 60;
    const NONE_AFTER = 30 * 60;
    // The last bolus line goes after five hours (design amendment, last bolus).
    const BOLUS_FOR = 5 * 60 * 60;

    private var _s as Snapshot;

    function initialize(snapshot as Snapshot) {
        _s = snapshot;
    }

    function value() as Number or Null {
        var n = _s.readings.size();
        return n == 0 ? null : _s.readings[n - 1][1];
    }

    // Seconds since the last reading, or null with none at all.
    function age() as Number or Null {
        var n = _s.readings.size();
        return n == 0 ? null : _s.now - _s.readings[n - 1][0];
    }

    function level() as Level {
        var age = age();
        if (age == null || age > NONE_AFTER) { return NONE; }
        if (age > OLD_AFTER) { return OLD; }
        var v = value() as Number;
        return v < 70 ? LOW : v > 180 ? HIGH : IN_RANGE;
    }

    // "3 min ago", or "No reading" after 30 minutes.
    function ageText() as String {
        if (level() == NONE) { return "No reading"; }
        return ((age() as Number) / 60).toString() + " min ago";
    }

    // Seconds until the age's minute or its level next changes, so a screen left open
    // redraws then. At most a minute, so the chart's end and the last bolus keep moving
    // with no reading too, and no later than a saved bolus's end.
    function nextChange() as Number {
        var next = 60;
        var age = age();
        if (age != null) {
            next = 60 - age % 60;
            if (age <= NONE_AFTER) { next = min(next, (age > OLD_AFTER ? NONE_AFTER : OLD_AFTER) + 1 - age); }
        }
        // A bolus the watch saved stops showing at its end.
        var b = _s.bolus;
        if (b != null && b.until != null) { next = min(next, (b.until as Number) - _s.now); }
        return next < 1 ? 1 : next;
    }

    private function min(a as Number, b as Number) as Number { return a < b ? a : b; }

    // The arrow's angle in degrees: 90 up, 0 level, -90 down. Null for no trend
    // ("none") or a name the watch does not know: then no arrow is drawn.
    function arrow() as Number or Null {
        var t = _s.trend;
        var names = ["doubleUp", "singleUp", "fortyFiveUp", "flat", "fortyFiveDown", "singleDown", "doubleDown"];
        var angles = [90, 90, 45, 0, -45, -90, -90];
        for (var i = 0; i < names.size(); i++) {
            if (t.equals(names[i])) { return angles[i]; }
        }
        return null;
    }

    // "2.4 U on board", or null when the phone has no number.
    function iobText() as String or Null {
        var iob = _s.iob;
        return iob == null ? null : thousandths(iob) + " U on board";
    }

    // "Bolus 3.2 U, 40m ago". Null with no insulin on board, no bolus, or one over
    // five hours ago.
    function lastBolusText() as String or Null {
        var n = _s.boluses.size();
        var iob = _s.iob;
        if (n == 0 || iob == null || iob < 50) { return null; }
        var last = _s.boluses[n - 1];
        var ago = _s.now - last[0];
        if (ago > BOLUS_FOR) { return null; }
        var m = ago / 60;
        var when = m < 60 ? m + "m" : (m / 60) + "h " + (m % 60) + "m";
        return "Bolus " + thousandths(last[1]) + " U, " + when + " ago";
    }

    // The bolus the phone is working on, as Actions shows it. Bolus is offered only when
    // no bolus could still be going out: none, not sent, canceled, or sent and finished.
    // A bolus still going out shows the same with the pump connected or not.
    function bolusState() as Symbol {
        var b = _s.bolus;
        if (!allows(b)) {
            var o = (b as Bolus).outcome;
            return o.equals("canceling") || o.equals("cancelNoAnswer") || o.equals("sent") ? :running : :noAnswer;
        }
        return _s.pump ? :none : :off;
    }

    // Whether this bolus, or none, leaves room for a new one. Any outcome this watch does
    // not know does not.
    static function allows(b as Bolus or Null) as Boolean {
        if (b == null) { return true; }
        var o = b.outcome;
        return o.equals("notSent") || o.equals("canceled") || (o.equals("sent") && !b.running);
    }

    // Actions' second line: the bolus in progress, or the last bolus.
    function bolusLine() as String or Null {
        var state = bolusState();
        if (state == :running) { return tenths((_s.bolus as Bolus).tenths) + " U bolus sent"; }
        if (state == :noAnswer) { return tenths((_s.bolus as Bolus).tenths) + " U bolus, no answer"; }
        return lastBolusText();
    }

    // Units the pump reports in thousandths (delivered, on board, past boluses), shown
    // to the nearest tenth: 1250 is "1.3".
    static function thousandths(t as Number) as String {
        return tenths((t + 50) / 100);
    }

    // Tenths of a unit as the watch shows them: 45 is "4.5".
    static function tenths(t as Number) as String {
        return (t / 10) + "." + (t % 10);
    }
}

// Whether Actions offers Bolus right now, from the phone's latest state.
function bolusOffered() as Boolean {
    return new Status(app().phone.snapshot()).bolusState() == :none;
}
