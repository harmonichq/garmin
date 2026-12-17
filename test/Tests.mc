import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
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
        return ok;
    }

    // When the age or its colour next changes, so a screen left open redraws then.
    (:test)
    function ageRedraw(logger as Logger) as Boolean {
        var ok = true;
        ok &= check(logger, "next minute", new Status(snap(142, 3 * MIN + 20, 2.4, [])).nextChange(), 40);
        ok &= check(logger, "on the minute", new Status(snap(142, 4 * MIN, 2.4, [])).nextChange(), 60);
        ok &= check(logger, "turns old just after 10 min", new Status(snap(142, 10 * MIN, 2.4, [])).nextChange(), 1);
        ok &= check(logger, "old, next minute", new Status(snap(64, 25 * MIN, 2.4, [])).nextChange(), 60);
        ok &= check(logger, "turns to no reading just after 30 min", new Status(snap(64, 30 * MIN, 2.4, [])).nextChange(), 1);
        ok &= check(logger, "no reading still redraws each minute", new Status(snap(64, 40 * MIN + 20, 2.4, [])).nextChange(), 40);
        var empty = new Snapshot();
        empty.now = NOW;
        ok &= check(logger, "no readings at all, each minute", new Status(empty).nextChange(), 60);
        var s = snap(142, 3 * MIN + 20, 2.4, []);
        s.bolus = new Bolus("a", 45, 45, "sending");
        s.bolus.until = NOW + 20;
        ok &= check(logger, "the saved bolus's end comes first", new Status(s).nextChange(), 20);
        return ok;
    }

    (:test)
    function noInsulinOnBoard(logger as Logger) as Boolean {
        var s = snap(142, 3 * MIN, null, [[NOW - 40 * MIN, 3.2]] as Array<[Number, Float]>);
        var ok = check(logger, "no line", new Status(s).iobText(), null);
        ok &= check(logger, "no last bolus either", new Status(s).lastBolusText(), null);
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
        s.bolus = new Bolus("a", 50, 0, "sent");
        s.bolus.running = true;
        ok &= check(logger, "running state", new Status(s).bolusState(), :running);
        ok &= check(logger, "running line", new Status(s).bolusLine(), "5.0 U bolus sent");
        s.bolus.running = false;
        ok &= check(logger, "sent and finished offers Bolus", new Status(s).bolusState(), :none);
        ok &= check(logger, "finished shows the last bolus", new Status(s).bolusLine(), "Bolus 3.2 U, 40m ago");
        s.bolus = new Bolus("b", 45, 45, "noAnswer");
        ok &= check(logger, "no answer state", new Status(s).bolusState(), :noAnswer);
        ok &= check(logger, "no answer line", new Status(s).bolusLine(), "4.5 U bolus, no answer");
        s.pump = false;
        ok &= check(logger, "pump not connected keeps Check again", new Status(s).bolusState(), :noAnswer);
        s.pump = true;
        s.bolus = null;
        s.pump = false;
        ok &= check(logger, "pump not connected", new Status(s).bolusState(), :off);
        ok &= check(logger, "pump not connected keeps the last bolus", new Status(s).bolusLine(), "Bolus 3.2 U, 40m ago");
        return ok;
    }

    // With the pump not connected, a bolus still going out keeps its line and Cancel bolus.
    (:test)
    function pumpOffKeepsCancel(logger as Logger) as Boolean {
        var ok = true;
        var names = ["canceling", "cancelNoAnswer", "sent"];
        for (var i = 0; i < names.size(); i++) {
            var s = snap(142, 3 * MIN, 2.4, []);
            s.pump = false;
            s.bolus = new Bolus("a", 50, 0, names[i] as String);
            s.bolus.running = true;
            ok &= check(logger, names[i] as String, new Status(s).bolusState(), :running);
            ok &= check(logger, names[i] + " line", new Status(s).bolusLine(), "5.0 U bolus sent");
        }
        return ok;
    }

    // Bolus is offered only when no bolus could still be going out.
    (:test)
    function oneBolusAtATime(logger as Logger) as Boolean {
        var ok = true;
        var want = {"sending" => :noAnswer, "noAnswer" => :noAnswer, "somethingNew" => :noAnswer,
                    "canceling" => :running, "cancelNoAnswer" => :running,
                    "notSent" => :none, "canceled" => :none};
        var names = want.keys();
        for (var i = 0; i < names.size(); i++) {
            var s = snap(142, 3 * MIN, 2.4, []);
            s.bolus = new Bolus("a", 45, 45, names[i] as String);
            ok &= check(logger, names[i] as String, new Status(s).bolusState(), want[names[i]]);
        }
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

    // The pump reports units delivered in thousandths; the watch shows the nearest tenth.
    (:test)
    function deliveredRounded(logger as Logger) as Boolean {
        var ok = check(logger, "1215", Status.thousandths(1215), "1.2");
        ok &= check(logger, "1250 rounds up", Status.thousandths(1250), "1.3");
        ok &= check(logger, "1249 rounds down", Status.thousandths(1249), "1.2");
        ok &= check(logger, "under a twentieth", Status.thousandths(49), "0.0");
        return ok;
    }

    (:test)
    function unitsAdjust(logger as Logger) as Boolean {
        var ok = true;
        var d = new Dose(45);
        ok &= check(logger, "the quote as sent", d.text(), "4.5");
        d.plus();
        ok &= check(logger, "plus a tenth", d.text(), "4.6");
        ok &= check(logger, "held in tenths", d.tenths(), 46);
        d.minus();
        d.minus();
        ok &= check(logger, "minus a tenth", d.text(), "4.4");
        ok &= check(logger, "a small quote", new Dose(3).text(), "0.3");
        d = new Dose(1);
        d.minus();
        d.minus();
        ok &= check(logger, "never below zero", d.text(), "0.0");
        ok &= check(logger, "zero cannot be delivered", d.deliverable(), false);
        d = new Dose(249);
        d.plus();
        d.plus();
        ok &= check(logger, "never above the pump's 25 U", d.text(), "25.0");
        ok &= check(logger, "a big quote is held to 25 U", new Dose(310).text(), "25.0");
        return ok;
    }

    // A made-up phone whose state a test sets outright, once `state` is given.
    class StatePhone extends Phone {
        var state as Snapshot or Null = null;
        function initialize() { Phone.initialize(); }
        function snapshot() as Snapshot { return state != null ? state as Snapshot : Phone.snapshot(); }
    }

    // Requests, through the screens that send them. The made-up phone never answers by
    // itself here; answerNext() plays the phone's next answer.

    function quiet() as Phone {
        Application.Storage.deleteValue("bolus");
        var p = new Phone();
        p.answerMs = 0;
        app().phone = p;
        return p;
    }

    function kinds(p as Phone) as String {
        var out = "";
        for (var i = 0; i < p.asked.size(); i++) { out += (p.asked[i] as Array)[0] + " "; }
        return out;
    }

    (:test)
    function quoteInTenths(logger as Logger) as Boolean {
        var p = quiet();
        var d = new PadDelegate(new PadView(:bolus, typed("45")));
        d.tap(227, 410);
        var v = d.opened as ResultView;
        v.onShow();
        p.answerNext();
        var u = v.next as UnitsView;
        var ok = check(logger, "quote shown as sent", u.dose.text(), "4.5");
        var ud = new UnitsDelegate(u);
        ud.tap(382, 194);
        ud.tap(227, 356);
        var b = p.asked[1] as Array;
        ok &= check(logger, "asked", kinds(p), "quote bolus ");
        ok &= check(logger, "bolus sent in tenths", b[2], 46);
        ok &= check(logger, "with its carbs", b[3], 45);
        return ok;
    }

    (:test)
    function correctionWithoutCarbs(logger as Logger) as Boolean {
        var p = quiet();
        var d = new PadDelegate(new PadView(:bolus, typed("")));
        d.tap(227, 410);
        var ok = check(logger, "Next asks for 0 g", (p.asked[0] as Array)[2], 0);
        var l = new PadDelegate(new PadView(:log, typed("")));
        l.tap(227, 410);
        ok &= check(logger, "Log still needs carbs", p.asked.size(), 1);
        return ok;
    }

    // A quote is a request like the others: matched by id, for the carbs on screen, to a
    // screen still showing, and given up after the same wait.
    (:test)
    function quoteMatched(logger as Logger) as Boolean {
        var p = quiet();
        var ok = true;
        var a = new Ask(:quoting);
        a.grams = 45;
        a.start();
        var id = (p.asked[0] as Array)[1] as String;
        var wrong = new Answer(id, "");
        wrong.carbs = 20;
        wrong.tenths = 20;
        a.onQuote(wrong);
        ok &= check(logger, "a quote for other carbs is ignored", a.kind, :quoting);
        a.timeout();
        ok &= check(logger, "no quote in time", a.kind, :quoteNoAnswer);
        p.answerNext();
        ok &= check(logger, "a late quote is ignored", a.kind, :quoteNoAnswer);

        var d = new PadDelegate(new PadView(:bolus, typed("45")));
        d.tap(227, 410);
        var v = d.opened as ResultView;
        v.onShow();
        v.onHide();
        p.answerNext();
        ok &= check(logger, "a quote for a screen no longer showing opens nothing", v.next, null);
        return ok;
    }

    (:test)
    function quoteWaitEnds(logger as Logger) as Boolean {
        quiet();
        var d = new PadDelegate(new PadView(:bolus, typed("45")));
        d.tap(227, 410);
        var v = d.opened as ResultView;
        var ok = check(logger, "Next shows a wait", v.ask.waiting(), true);
        ok &= check(logger, "which back cannot leave", new ResultDelegate(v).onBack(), true);
        v.onShow();
        v.ask.timeout();
        var pad = v.next as PadView;
        ok &= check(logger, "back to the keypad", pad.kind, :bolus);
        ok &= check(logger, "carbs still typed", pad.entry.text(), "45 g");
        return ok;
    }

    // Deliver and Try again look again at the phone's state before sending.
    (:test)
    function bolusRechecked(logger as Logger) as Boolean {
        var p = quiet();
        p.startBolus(50, 50, "sent");
        var u = new UnitsDelegate(new UnitsView(typed("45"), new Dose(45)));
        u.tap(227, 356);
        var ok = check(logger, "Deliver sends nothing", kinds(p), "");
        var a = new Ask(:notSent);
        a.tenths = 45;
        a.retry();
        ok &= check(logger, "Try again sends nothing", kinds(p), "");
        ok &= check(logger, "and goes back to Actions", a.kind, :gone);
        return ok;
    }

    // A restart keeps a bolus the watch was still waiting on.
    (:test)
    function restartKeepsBolus(logger as Logger) as Boolean {
        quiet();
        var a = new Ask(:sending);
        a.tenths = 45;
        a.grams = 30;
        a.start();
        var restarted = new Phone();
        var s = restarted.snapshot();
        var ok = check(logger, "the bolus is still there", s.bolus != null && (s.bolus as Bolus).id.equals(a.bolusId), true);
        ok &= check(logger, "with its carbs", (s.bolus as Bolus).carbs, 30);
        ok &= check(logger, "Actions shows Check again", new Status(s).bolusState(), :noAnswer);
        Application.Storage.setValue("bolus", ["old", 45, 30, s.now - 71]);
        ok &= check(logger, "forgotten 70 s after sending", new Phone().snapshot().bolus, null);
        return ok;
    }

    // A check that finds the bolus canceled, or being canceled, shows that.
    (:test)
    function checkFindsCancel(logger as Logger) as Boolean {
        var p = quiet();
        p.startBolus(45, 45, "sent");
        var id = (p.snapshot().bolus as Bolus).id;
        var x = new Ask(:canceling);
        x.bolusId = id;
        x.tenths = 45;
        x.start();
        p.answerNext();
        var c = new Ask(:checking);
        c.bolusId = id;
        c.tenths = 45;
        c.start();
        p.answerNext();
        var ok = check(logger, "canceled", c.kind, :canceled);
        ok &= check(logger, "with the units delivered, as the pump reports them", c.delivered, 1215);

        p = quiet();
        p.startBolus(45, 45, "canceling");
        var b = p.snapshot().bolus as Bolus;
        c = new Ask(:checking);
        c.bolusId = b.id;
        c.tenths = 45;
        c.start();
        p.answerNext();
        ok &= check(logger, "canceling", c.kind, :canceling);
        b.outcome = "cancelNoAnswer";
        c.tick(System.getTimer() + 1000);
        ok &= check(logger, "then how the cancel ended, from the phone's state", c.kind, :cancelNoAnswer);
        return ok;
    }

    // A cancel the phone keeps answering "canceling" for, with the bolus gone from its
    // state: one check every 10 seconds at most, and the whole cancel ends within 70
    // seconds of its start.
    (:test)
    function cancelEndsInTime(logger as Logger) as Boolean {
        var p = quiet();
        p.startBolus(45, 45, "canceling");
        var b = p.snapshot().bolus as Bolus;
        var c = new Ask(:checking);
        c.bolusId = b.id;
        c.tenths = 45;
        c.start();
        var t0 = System.getTimer();
        p.answerNext();
        p.namesBolus = false;
        c.tick(t0 + 1000);
        var ok = check(logger, "gone from the state: a check", kinds(p), "check check ");
        p.answerNext();
        ok &= check(logger, "answered canceling", c.kind, :canceling);
        c.tick(t0 + 3000);
        c.tick(t0 + 5000);
        ok &= check(logger, "no second check within 10 s", kinds(p), "check check ");
        c.tick(t0 + 12000);
        ok &= check(logger, "another after 10 s", kinds(p), "check check check ");
        p.answerNext();
        c.tick(t0 + 69000);
        ok &= check(logger, "still waiting before 70 s", c.waiting(), true);
        c.tick(t0 + 71000);
        ok &= check(logger, "ends within 70 s of the start", c.kind, :cancelNoAnswer);
        return ok;
    }

    // Canceled seen in the phone's state shows the units delivered.
    (:test)
    function canceledFromState(logger as Logger) as Boolean {
        var p = new StatePhone();
        p.answerMs = 0;
        Application.Storage.deleteValue("bolus");
        app().phone = p;
        p.startBolus(45, 45, "sent");
        p.cancelOutcome = "canceling";
        var id = (p.snapshot().bolus as Bolus).id;
        var x = new Ask(:canceling);
        x.bolusId = id;
        x.tenths = 45;
        x.start();
        p.answerNext();
        var s = new Snapshot();
        var b = new Bolus(id, 45, 45, "canceled");
        b.delivered = 1215;
        s.bolus = b;
        p.state = s;
        x.tick(System.getTimer() + 1000);
        var ok = check(logger, "canceled", x.kind, :canceled);
        ok &= check(logger, "with the units delivered", x.delivered, 1215);
        return ok;
    }

    // A cancel that succeeds while the watch follows it ends in Bolus canceled, even
    // though the phone then stops naming the bolus.
    (:test)
    function followedCancelEnds(logger as Logger) as Boolean {
        var p = quiet();
        p.startBolus(45, 45, "canceling");
        var b = p.snapshot().bolus as Bolus;
        var c = new Ask(:checking);
        c.bolusId = b.id;
        c.tenths = 45;
        c.start();
        p.answerNext();
        b.outcome = "canceled";
        c.tick(System.getTimer() + 1000);
        var ok = check(logger, "the bolus left the state: check it", c.kind, :checking);
        ok &= check(logger, "a check for that bolus", (p.asked[1] as Array)[1], b.id);
        p.answerNext();
        ok &= check(logger, "canceled", c.kind, :canceled);
        return ok;
    }

    (:test)
    function cancelAnsweredCanceling(logger as Logger) as Boolean {
        var p = quiet();
        p.cancelOutcome = "canceling";
        p.startBolus(45, 45, "sent");
        var x = new Ask(:canceling);
        x.bolusId = (p.snapshot().bolus as Bolus).id;
        x.tenths = 45;
        x.start();
        p.answerNext();
        return check(logger, "keeps Canceling", x.kind, :canceling);
    }

    // Not sent for the saved bolus clears it, so Try again works straight away.
    (:test)
    function notSentClearsSaved(logger as Logger) as Boolean {
        var p = quiet();
        p.deliverOutcome = "notSent";
        var a = new Ask(:sending);
        a.tenths = 45;
        a.grams = 45;
        a.start();
        p.answerNext();
        var ok = check(logger, "not sent", a.kind, :notSent);
        a.retry();
        ok &= check(logger, "Try again sends", kinds(p), "bolus bolus ");
        return ok;
    }

    (:test)
    function everyWaitEnds(logger as Logger) as Boolean {
        quiet();
        var ok = true;
        var want = [[:sending, :noAnswer], [:checking, :noAnswer], [:canceling, :cancelNoAnswer], [:logging, :notLogged]];
        for (var i = 0; i < want.size(); i++) {
            var a = new Ask(want[i][0] as Symbol);
            a.tenths = 45;
            a.grams = 20;
            a.bolusId = "b";
            a.start();
            a.timeout();
            ok &= check(logger, (want[i][0] as Symbol).toString(), a.kind, want[i][1]);
        }
        return ok;
    }

    (:test)
    function noBackWhileWaiting(logger as Logger) as Boolean {
        quiet();
        var a = new Ask(:sending);
        a.tenths = 45;
        a.start();
        var d = new ResultDelegate(new ResultView(a));
        var ok = check(logger, "back held while sending", d.onBack(), true);
        a.timeout();
        ok &= check(logger, "back allowed once answered", d.onBack(), false);
        return ok;
    }

    (:test)
    function answersMatchById(logger as Logger) as Boolean {
        var p = quiet();
        var a = new Ask(:sending);
        a.tenths = 45;
        a.grams = 45;
        a.start();
        var first = (p.asked[0] as Array)[1];
        a.timeout();
        a.retry();
        var ok = check(logger, "check names the bolus", (p.asked[1] as Array)[1], first);
        p.answerNext();
        ok &= check(logger, "the bolus's late answer does not settle the check", a.kind, :checking);
        p.answerNext();
        ok &= check(logger, "the check's own answer does", a.kind, :sent);
        return ok;
    }

    (:test)
    function checkAndCancelNameTheBolus(logger as Logger) as Boolean {
        var p = quiet();
        p.checkOutcome = "notSent";
        p.cancelOutcome = "cancelNoAnswer";
        p.startBolus(45, 45, "noAnswer");
        var ok = true;
        // Check again, then Try again: a new bolus with the first one's carbs.
        var c = new Ask(:checking);
        c.bolusId = "first";
        c.tenths = 45;
        c.grams = 45;
        c.start();
        p.answerNext();
        ok &= check(logger, "check answered", c.kind, :notSent);
        c.retry();
        var b = p.asked[1] as Array;
        ok &= check(logger, "check names it", (p.asked[0] as Array)[1], "first");
        ok &= check(logger, "Try again is a new bolus", b[0], "bolus");
        ok &= check(logger, "with a new id", b[1].equals("first"), false);
        ok &= check(logger, "with the carbs", b[3], 45);
        // Cancel, no answer, Try again: the same bolus again.
        var x = new Ask(:canceling);
        x.bolusId = "second";
        x.tenths = 45;
        x.start();
        p.answerNext();
        p.answerNext();
        ok &= check(logger, "cancel had no answer", x.kind, :cancelNoAnswer);
        x.retry();
        ok &= check(logger, "repeat names the same bolus", (p.asked[3] as Array)[1], "second");
        return ok;
    }

    (:test)
    function checkAgainKeepsCarbs(logger as Logger) as Boolean {
        var p = quiet();
        p.startBolus(45, 30, "noAnswer");
        var a = new ActionsView();
        new PageDelegate(1, a).tap(227, 256);
        return check(logger, "check carries the bolus's carbs", (a.opened as Ask).grams, 30);
    }

    (:test)
    function oneRequestPerScreen(logger as Logger) as Boolean {
        var p = quiet();
        var ok = true;
        var pad = new PadDelegate(new PadView(:bolus, typed("45")));
        pad.tap(227, 410);
        pad.tap(227, 410);
        ok &= check(logger, "Next twice", kinds(p), "quote ");
        var units = new UnitsDelegate(new UnitsView(typed("45"), new Dose(45)));
        units.tap(227, 356);
        units.tap(227, 356);
        ok &= check(logger, "Deliver twice", kinds(p), "quote bolus ");
        var log = new PadDelegate(new PadView(:log, typed("20")));
        log.tap(227, 410);
        log.tap(227, 410);
        ok &= check(logger, "Log twice", kinds(p), "quote bolus carbs ");
        p = quiet();

        p = quiet();
        p.startBolus(45, 45, "sent");
        var actions = new PageDelegate(1, new ActionsView());
        actions.tap(227, 256);
        actions.tap(227, 256);
        ok &= check(logger, "Cancel bolus twice", kinds(p), "cancel ");
        p = quiet();
        p.startBolus(45, 45, "noAnswer");
        actions = new PageDelegate(1, new ActionsView());
        actions.tap(227, 256);
        actions.tap(227, 256);
        ok &= check(logger, "Check again twice", kinds(p), "check ");
        p = quiet();
        var view = new ActionsView();
        actions = new PageDelegate(1, view);
        actions.tap(227, 256);
        var pad1 = view.opened;
        actions.tap(227, 256);
        ok &= check(logger, "Bolus twice opens one keypad", pad1 instanceof PadView && view.opened == pad1, true);
        ok &= check(logger, "and asks nothing", p.asked.size(), 0);

        p = quiet();
        p.deliverOutcome = "notSent";
        var a = new Ask(:sending);
        a.tenths = 45;
        a.start();
        p.answerNext();
        var r = new ResultDelegate(new ResultView(a));
        r.tap(227, 356);
        r.tap(227, 356);
        ok &= check(logger, "Try again twice", kinds(p), "bolus bolus ");
        return ok;
    }
}
