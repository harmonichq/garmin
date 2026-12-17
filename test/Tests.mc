import Toybox.Lang;
import Toybox.Test;

// Unit tests, run in the simulator: see the README. Every reading here is made up.
(:test)
module Tests {
    const NOW = 1800000000;
    const MIN = 60;

    // A snapshot with one reading `ago` seconds old and the given boluses.
    function snap(value as Number, ago as Number, iob as Float or Null, boluses as Array<[Number, Float]>) as Snapshot {
        var s = new Snapshot();
        s.now = NOW;
        s.readings = [[NOW - ago - 10 * MIN, 120], [NOW - ago - 5 * MIN, 130], [NOW - ago, value]] as Array<[Number, Number]>;
        s.iob = iob;
        s.boluses = boluses;
        return s;
    }

    function check(logger as Logger, what as String, got as Object or Null, want as Object or Null) as Boolean {
        var same = (got == null && want == null) || (got != null && want != null && got.equals(want));
        if (!same) { logger.error(what + ": got " + got + ", want " + want); }
        return same;
    }

    // Reading age and the 30-minute rule

    (:test)
    function readingAgeAndLevel(logger as Logger) as Boolean {
        var ok = true;
        ok &= check(logger, "3 min", new Status(snap(142, 3 * MIN, 2.4, [])).ageText(), "3 min ago");
        ok &= check(logger, "level at 3 min", new Status(snap(142, 3 * MIN, 2.4, [])).level(), Status.IN_RANGE);
        ok &= check(logger, "10 min is still current", new Status(snap(142, 10 * MIN, 2.4, [])).level(), Status.IN_RANGE);
        ok &= check(logger, "just over 10 min is old", new Status(snap(142, 10 * MIN + 1, 2.4, [])).level(), Status.OLD);
        ok &= check(logger, "old shows its age", new Status(snap(64, 25 * MIN, 2.4, [])).ageText(), "25 min ago");
        ok &= check(logger, "30 min is still old", new Status(snap(64, 30 * MIN, 2.4, [])).level(), Status.OLD);
        ok &= check(logger, "over 30 min is no reading", new Status(snap(64, 30 * MIN + 1, 2.4, [])).level(), Status.NONE);
        ok &= check(logger, "no reading words", new Status(snap(64, 40 * MIN, 2.4, [])).ageText(), "No reading");
        var empty = new Snapshot();
        empty.now = NOW;
        ok &= check(logger, "no readings at all", new Status(empty).level(), Status.NONE);
        return ok;
    }

    (:test)
    function readingBands(logger as Logger) as Boolean {
        var ok = true;
        ok &= check(logger, "69 is low", new Status(snap(69, MIN, 0.0, [])).level(), Status.LOW);
        ok &= check(logger, "70 is in range", new Status(snap(70, MIN, 0.0, [])).level(), Status.IN_RANGE);
        ok &= check(logger, "180 is in range", new Status(snap(180, MIN, 0.0, [])).level(), Status.IN_RANGE);
        ok &= check(logger, "181 is high", new Status(snap(181, MIN, 0.0, [])).level(), Status.HIGH);
        ok &= check(logger, "an old low keeps its zone", new Status(snap(64, 25 * MIN, 0.0, [])).zone(), Status.LOW);
        return ok;
    }

    (:test)
    function trendArrow(logger as Logger) as Boolean {
        var ok = true;
        var names = ["doubleUp", "singleUp", "fortyFiveUp", "flat", "fortyFiveDown", "singleDown", "doubleDown"];
        var angles = [90, 90, 45, 0, -45, -90, -90];
        for (var i = 0; i < names.size(); i++) {
            var s = snap(142, MIN, 0.0, []);
            s.trend = names[i] as String;
            ok &= check(logger, names[i] as String, new Status(s).arrow(), angles[i]);
        }
        return ok;
    }

    // The last bolus on Actions

    (:test)
    function lastBolusShown(logger as Logger) as Boolean {
        var ok = true;
        var s = snap(142, 3 * MIN, 2.4, [[NOW - 135 * MIN, 2.0], [NOW - 40 * MIN, 3.2]] as Array<[Number, Float]>);
        ok &= check(logger, "under an hour", new Status(s).lastBolusText(), "Bolus 3.2 U, 40m ago");
        s = snap(288, 3 * MIN, 12.4, [[NOW - (4 * 60 + 48) * MIN, 12.6]] as Array<[Number, Float]>);
        ok &= check(logger, "longest", new Status(s).lastBolusText(), "Bolus 12.6 U, 4h 48m ago");
        s = snap(142, 3 * MIN, 0.4, [[NOW - 5 * 60 * MIN, 5.0]] as Array<[Number, Float]>);
        ok &= check(logger, "exactly five hours", new Status(s).lastBolusText(), "Bolus 5.0 U, 5h 0m ago");
        return ok;
    }

    (:test)
    function lastBolusHidden(logger as Logger) as Boolean {
        var ok = true;
        var s = snap(142, 3 * MIN, 0.0, [[NOW - 40 * MIN, 3.2]] as Array<[Number, Float]>);
        ok &= check(logger, "no insulin on board", new Status(s).lastBolusText(), null);
        s = snap(142, 3 * MIN, 0.3, [[NOW - 5 * 60 * MIN - 1, 5.0]] as Array<[Number, Float]>);
        ok &= check(logger, "over five hours ago", new Status(s).lastBolusText(), null);
        s = snap(142, 3 * MIN, 2.4, []);
        ok &= check(logger, "no bolus", new Status(s).lastBolusText(), null);
        return ok;
    }

    (:test)
    function bolusInProgress(logger as Logger) as Boolean {
        var ok = true;
        var s = snap(142, 3 * MIN, 2.4, [[NOW - 40 * MIN, 3.2]] as Array<[Number, Float]>);
        s.bolus = new Request("a", 5.0, "sent");
        ok &= check(logger, "running state", new Status(s).bolusState(), :running);
        ok &= check(logger, "running line", new Status(s).bolusLine(), "5.0 U bolus sent");
        s.bolus = new Request("b", 4.5, "noAnswer");
        ok &= check(logger, "no answer state", new Status(s).bolusState(), :noAnswer);
        ok &= check(logger, "no answer line", new Status(s).bolusLine(), "4.5 U bolus, no answer");
        s.bolus = null;
        s.pump = false;
        ok &= check(logger, "pump not connected", new Status(s).bolusState(), :off);
        ok &= check(logger, "pump not connected keeps the last bolus", new Status(s).bolusLine(), "Bolus 3.2 U, 40m ago");
        return ok;
    }

    // The chart's ranges

    (:test)
    function chartHoursStep(logger as Logger) as Boolean {
        var c = new Chart();
        var seen = [c.hours];
        for (var i = 0; i < 5; i++) {
            c.next();
            seen.add(c.hours);
        }
        return check(logger, "steps", seen.toString(), [3, 6, 12, 24, 1, 3].toString());
    }

    (:test)
    function chartSpan(logger as Logger) as Boolean {
        var ok = true;
        var c = new Chart();
        var s = snap(142, 3 * MIN, 2.4, []);
        ok &= check(logger, "current: ends at the reading", c.span(s).toString(), [NOW - 3 * MIN - 3 * 3600, NOW - 3 * MIN].toString());
        s = snap(64, 25 * MIN, 2.4, []);
        ok &= check(logger, "old: ends at now", c.span(s).toString(), [NOW - 3 * 3600, NOW].toString());
        c.hours = 24;
        ok &= check(logger, "24 hours", c.span(s).toString(), [NOW - 24 * 3600, NOW].toString());
        c.hours = 1;
        ok &= check(logger, "1 hour", c.span(s).toString(), [NOW - 3600, NOW].toString());
        return ok;
    }

    (:test)
    function chartScale(logger as Logger) as Boolean {
        var ok = true;
        var c = new Chart();
        ok &= check(logger, "usual", c.scale(snap(142, MIN, 0.0, [])).toString(), [45, 215].toString());
        ok &= check(logger, "high reading widens the top", c.scale(snap(300, MIN, 0.0, [])).toString(), [45, 305].toString());
        ok &= check(logger, "40 widens the bottom", c.scale(snap(40, MIN, 0.0, [])).toString(), [35, 215].toString());
        return ok;
    }

    (:test)
    function chartBolusDots(logger as Logger) as Boolean {
        var ok = true;
        var c = new Chart();
        c.hours = 24;
        // With the chart ending now: 1280 min ago sits left of the "70", 900 and 40 do not,
        // and 25 hours ago is off the chart.
        var s = snap(64, 25 * MIN, 2.4, [[NOW - 25 * 60 * MIN, 1.0], [NOW - 1280 * MIN, 4.0], [NOW - 900 * MIN, 6.5], [NOW - 40 * MIN, 3.2]] as Array<[Number, Float]>);
        var d = c.dots(s);
        ok &= check(logger, "kept", d.size(), 2);
        ok &= check(logger, "first kept is 900 min ago", (d[0] + 0.5).toNumber(), (34 + 380 * (1440 - 900) / 1440.0 + 0.5).toNumber());
        c.hours = 3;
        ok &= check(logger, "3 hours keeps only the recent one", c.dots(s).size(), 1);
        return ok;
    }

    // Key entry and its limits

    function typed(keys as String) as Entry {
        var e = new Entry();
        var chars = keys.toCharArray();
        for (var i = 0; i < chars.size(); i++) { e.press(chars[i].toString()); }
        return e;
    }

    (:test)
    function keyEntry(logger as Logger) as Boolean {
        var ok = true;
        ok &= check(logger, "empty", typed("").text(), "0 g");
        ok &= check(logger, "45", typed("45").text(), "45 g");
        ok &= check(logger, "45 grams", typed("45").grams(), 45);
        ok &= check(logger, "added", typed("45+120").text(), "45+120 g");
        ok &= check(logger, "added grams", typed("45+120").grams(), 165);
        ok &= check(logger, "backspace", typed("456<").text(), "45 g");
        ok &= check(logger, "backspace past +", typed("45+2<<<").text(), "4 g");
        ok &= check(logger, "backspace on empty", typed("<<").text(), "0 g");
        return ok;
    }

    (:test)
    function keyLimits(logger as Logger) as Boolean {
        var ok = true;
        ok &= check(logger, "no leading zero", typed("05").text(), "5 g");
        ok &= check(logger, "zero after a digit", typed("50").text(), "50 g");
        ok &= check(logger, "three digits a term", typed("1234").text(), "123 g");
        ok &= check(logger, "no + first", typed("+5").text(), "5 g");
        ok &= check(logger, "no ++", typed("5++6").text(), "5+6 g");
        ok &= check(logger, "seven characters", typed("120+1205").text(), "120+120 g");
        ok &= check(logger, "trailing + counts nothing", typed("45+").grams(), 45);
        return ok;
    }

    (:test)
    function unitsAdjust(logger as Logger) as Boolean {
        var ok = true;
        var d = new Dose(4.5);
        ok &= check(logger, "from the quote", d.text(), "4.5");
        d.plus();
        ok &= check(logger, "plus a tenth", d.text(), "4.6");
        d.minus();
        d.minus();
        ok &= check(logger, "minus a tenth", d.text(), "4.4");
        ok &= check(logger, "rounds the quote", new Dose(4.53).text(), "4.5");
        d = new Dose(0.1);
        d.minus();
        d.minus();
        ok &= check(logger, "never below zero", d.text(), "0.0");
        ok &= check(logger, "zero cannot be delivered", d.deliverable(), false);
        d = new Dose(24.9);
        d.plus();
        d.plus();
        ok &= check(logger, "never above the pump's 25 U", d.text(), "25.0");
        ok &= check(logger, "a big quote is held to 25 U", new Dose(31.0).text(), "25.0");
        return ok;
    }
}
