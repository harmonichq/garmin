import Toybox.Lang;

// What the screens say about the reading, insulin and carbs on board and the last bolus.
(:background :glance)
class Status {
    enum Level { IN_RANGE, LOW, HIGH, OLD, NONE }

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
        if (age == null || age > Reading.NONE_AFTER) { return NONE; }
        if (age > Reading.OLD_AFTER) { return OLD; }
        var v = value() as Number;
        return v < Reading.LOW_BELOW ? LOW : v > Reading.HIGH_ABOVE ? HIGH : IN_RANGE;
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
            if (age <= Reading.NONE_AFTER) {
                next = min(next, (age > Reading.OLD_AFTER ? Reading.NONE_AFTER : Reading.OLD_AFTER) + 1 - age);
            }
        }
        // A bolus the watch saved stops showing at its end.
        var b = _s.bolus;
        if (b != null && b.until != null) { next = min(next, (b.until as Number) - _s.now); }
        // A waiting pre-bolus lapses then.
        var p = _s.preBolus;
        if (p != null) { next = min(next, p.sentAt + PreBolus.LAPSES_AFTER - _s.now); }
        // So does what the phone asked or forecast.
        var f = _s.forecast;
        if (f != null) { next = min(next, f.at + Reading.OLD_AFTER + 1 - _s.now); }
        var u = _s.suggestion;
        if (u != null) { next = min(next, u.at + Reading.OLD_AFTER + 1 - _s.now); }
        var c = _s.carbsNeeded;
        if (c != null) { next = min(next, c.at + Reading.OLD_AFTER + 1 - _s.now); }
        if (_s.opening) { next = min(next, 5); }   // and the wait for the phone ends
        return next < 1 ? 1 : next;
    }

    private function min(a as Number, b as Number) as Number { return a < b ? a : b; }

    // The arrow's angle in degrees: 90 up, 0 level, -90 down. Null for no trend
    // ("none") or a name the watch does not know: then no arrow is drawn.
    function arrow() as Number or Null {
        var t = _s.trend;
        var angles = [90, 90, 45, 0, -45, -90, -90];
        for (var i = 0; i < Reading.TRENDS.size(); i++) {
            if (t.equals(Reading.TRENDS[i])) { return angles[i]; }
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
        var since = _s.now - last[0];
        if (since > BOLUS_FOR) { return null; }
        return "Bolus " + thousandths(last[1]) + " U, " + ago(since) + " ago";
    }

    // The bolus the phone is working on, as the home screen shows it. Bolus is offered only
    // when no bolus could still be going out: none, not sent, canceled, or sent and finished.
    // A bolus still going out shows the same with the pump connected or not.
    function bolusState() as Symbol {
        var b = _s.bolus;
        if (!allows(b)) {
            var o = (b as Bolus).outcome;
            return o.equals("canceling") || o.equals("cancelNoAnswer") || o.equals("sent") ? :running : :noAnswer;
        }
        return _s.pump ? :none : :off;
    }

    // The pump is not connected, as far as the phone has said: not while the watch still
    // waits for its first answer.
    function pumpAway() as Boolean { return !_s.pump && !_s.opening; }

    // Whether this bolus, or none, leaves room for a new one. Any outcome this watch does
    // not know does not.
    static function allows(b as Bolus or Null) as Boolean {
        if (b == null) { return true; }
        var o = b.outcome;
        return o.equals("notSent") || o.equals("canceled") || (o.equals("sent") && !b.running);
    }

    // Carbs on board, or "–" with none, or with their reading old.
    function carbsText() as String {
        var c = _s.carbs;
        return c == null || _s.now - c[0] > Reading.OLD_AFTER ? "–" : c[1].toString();
    }

    // Glucose the phone worked out: under 40 it is not a number to read.
    static function glucose(v as Number) as String { return v < 40 ? "<40" : v.toString(); }

    // "40m", or "4h 48m" from an hour.
    static function ago(s as Number) as String {
        var m = (s < 0 ? 0 : s) / 60;
        return m < 60 ? m + "m" : (m / 60) + "h " + (m % 60) + "m";
    }

    // Units the pump reports in thousandths (delivered, on board, past boluses), shown
    // to the nearest hundredth: 1215 is "1.22".
    static function thousandths(t as Number) as String {
        return hundredths((t + 5) / 10);
    }

    // Hundredths of a unit as the watch shows them: 670 is "6.70", 5 is "0.05".
    static function hundredths(h as Number) as String {
        return (h / 100) + "." + (h % 100).format("%02d");
    }
}
