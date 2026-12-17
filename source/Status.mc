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

    // The colour band of the reading itself, whatever its age.
    function zone() as Level {
        var v = value();
        return v == null ? NONE : v < 70 ? LOW : v > 180 ? HIGH : IN_RANGE;
    }

    // "3 min ago", or "No reading" after 30 minutes.
    function ageText() as String {
        if (level() == NONE) { return "No reading"; }
        return ((age() as Number) / 60).toString() + " min ago";
    }

    // The arrow's angle in degrees: 90 up, 0 level, -90 down.
    function arrow() as Number {
        var t = _s.trend;
        if (t.find("Up") != null) { return t.find("fortyFive") != null ? 45 : 90; }
        if (t.find("Down") != null) { return t.find("fortyFive") != null ? -45 : -90; }
        return 0;
    }

    function iobText() as String {
        return units(_s.iob as Float) + " U on board";
    }

    // "Bolus 3.2 U, 40m ago". Null with no insulin on board, no bolus, or one over
    // five hours ago.
    function lastBolusText() as String or Null {
        var n = _s.boluses.size();
        var iob = _s.iob;
        if (n == 0 || iob == null || iob < 0.05) { return null; }
        var last = _s.boluses[n - 1];
        var ago = _s.now - last[0];
        if (ago > BOLUS_FOR) { return null; }
        var m = ago / 60;
        var when = m < 60 ? m + "m" : (m / 60) + "h " + (m % 60) + "m";
        return "Bolus " + units(last[1]) + " U, " + when + " ago";
    }

    // The bolus the phone is working on, as Actions shows it.
    function bolusState() as Symbol {
        var b = _s.bolus;
        if (!_s.pump) { return :off; }
        if (b == null) { return :none; }
        if (b.outcome.equals("noAnswer")) { return :noAnswer; }
        if (b.outcome.equals("sent") || b.outcome.equals("cancelNoAnswer")) { return :running; }
        return :none;
    }

    // Actions' second line: the bolus in progress, or the last bolus.
    function bolusLine() as String or Null {
        var state = bolusState();
        if (state == :running) { return units((_s.bolus as Request).units) + " U bolus sent"; }
        if (state == :noAnswer) { return units((_s.bolus as Request).units) + " U bolus, no answer"; }
        return lastBolusText();
    }

    static function units(u as Float) as String {
        return u.format("%.1f");
    }
}
