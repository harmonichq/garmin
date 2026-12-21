import Toybox.Application;
import Toybox.Background;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;
import Toybox.Time;

// Unit tests, run in the simulator: see the README. Every reading here is made up.
(:test)
module Tests {
    const NOW = 1800000000;
    const MIN = 60;

    // A snapshot with one reading `ago` seconds old and the given boluses.
    function snap(value as Number, ago as Number, iob as Number or Null, boluses as Array<[Number, Number]>) as Snapshot {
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
        ok &= check(logger, "3 min", new Status(snap(142, 3 * MIN, 2400, [])).ageText(), "3 min ago");
        ok &= check(logger, "level at 3 min", new Status(snap(142, 3 * MIN, 2400, [])).level(), Status.IN_RANGE);
        ok &= check(logger, "10 min is still current", new Status(snap(142, 10 * MIN, 2400, [])).level(), Status.IN_RANGE);
        ok &= check(logger, "just over 10 min is old", new Status(snap(142, 10 * MIN + 1, 2400, [])).level(), Status.OLD);
        ok &= check(logger, "old shows its age", new Status(snap(64, 25 * MIN, 2400, [])).ageText(), "25 min ago");
        ok &= check(logger, "30 min is still old", new Status(snap(64, 30 * MIN, 2400, [])).level(), Status.OLD);
        ok &= check(logger, "over 30 min is no reading", new Status(snap(64, 30 * MIN + 1, 2400, [])).level(), Status.NONE);
        ok &= check(logger, "no reading words", new Status(snap(64, 40 * MIN, 2400, [])).ageText(), "No reading");
        var empty = new Snapshot();
        empty.now = NOW;
        ok &= check(logger, "no readings at all", new Status(empty).level(), Status.NONE);
        return ok;
    }

    (:test)
    function readingBands(logger as Logger) as Boolean {
        var ok = true;
        ok &= check(logger, "69 is low", new Status(snap(69, MIN, 0, [])).level(), Status.LOW);
        ok &= check(logger, "70 is in range", new Status(snap(70, MIN, 0, [])).level(), Status.IN_RANGE);
        ok &= check(logger, "180 is in range", new Status(snap(180, MIN, 0, [])).level(), Status.IN_RANGE);
        ok &= check(logger, "181 is high", new Status(snap(181, MIN, 0, [])).level(), Status.HIGH);
        return ok;
    }

    // When the age or its colour next changes, so a screen left open redraws then.
    (:test)
    function ageRedraw(logger as Logger) as Boolean {
        var ok = true;
        ok &= check(logger, "next minute", new Status(snap(142, 3 * MIN + 20, 2400, [])).nextChange(), 40);
        ok &= check(logger, "on the minute", new Status(snap(142, 4 * MIN, 2400, [])).nextChange(), 60);
        ok &= check(logger, "turns old just after 10 min", new Status(snap(142, 10 * MIN, 2400, [])).nextChange(), 1);
        ok &= check(logger, "old, next minute", new Status(snap(64, 25 * MIN, 2400, [])).nextChange(), 60);
        ok &= check(logger, "turns to no reading just after 30 min", new Status(snap(64, 30 * MIN, 2400, [])).nextChange(), 1);
        ok &= check(logger, "no reading still redraws each minute", new Status(snap(64, 40 * MIN + 20, 2400, [])).nextChange(), 40);
        var empty = new Snapshot();
        empty.now = NOW;
        ok &= check(logger, "no readings at all, each minute", new Status(empty).nextChange(), 60);
        var s = snap(142, 3 * MIN + 20, 2400, []);
        s.bolus = new Bolus("a", 450, 45, "sending");
        s.bolus.until = NOW + 20;
        ok &= check(logger, "the saved bolus's end comes first", new Status(s).nextChange(), 20);
        return ok;
    }

    (:test)
    function noInsulinOnBoard(logger as Logger) as Boolean {
        var s = snap(142, 3 * MIN, null, [[NOW - 40 * MIN, 3200]] as Array<[Number, Number]>);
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
            var s = snap(142, MIN, 0, []);
            s.trend = names[i] as String;
            ok &= check(logger, names[i] as String, new Status(s).arrow(), angles[i]);
        }
        return ok;
    }

    // No trend, or a name the watch does not know: no arrow, never a level one.
    (:test)
    function noTrendNoArrow(logger as Logger) as Boolean {
        var ok = true;
        var names = ["none", "notComputable", "rateOutOfRange", "", "sideways"];
        for (var i = 0; i < names.size(); i++) {
            var s = snap(142, MIN, 0, []);
            s.trend = names[i] as String;
            ok &= check(logger, "trend " + names[i], new Status(s).arrow(), null);
        }
        return ok;
    }

    // The last bolus on Actions

    (:test)
    function lastBolusShown(logger as Logger) as Boolean {
        var ok = true;
        var s = snap(142, 3 * MIN, 2400, [[NOW - 135 * MIN, 2000], [NOW - 40 * MIN, 3200]] as Array<[Number, Number]>);
        ok &= check(logger, "under an hour", new Status(s).lastBolusText(), "Bolus 3.20 U, 40m ago");
        s = snap(288, 3 * MIN, 12400, [[NOW - (4 * 60 + 48) * MIN, 12650]] as Array<[Number, Number]>);
        ok &= check(logger, "longest", new Status(s).lastBolusText(), "Bolus 12.65 U, 4h 48m ago");
        s = snap(142, 3 * MIN, 400, [[NOW - 5 * 60 * MIN, 5000]] as Array<[Number, Number]>);
        ok &= check(logger, "exactly five hours", new Status(s).lastBolusText(), "Bolus 5.00 U, 5h 0m ago");
        return ok;
    }

    (:test)
    function lastBolusHidden(logger as Logger) as Boolean {
        var ok = true;
        var s = snap(142, 3 * MIN, 0, [[NOW - 40 * MIN, 3200]] as Array<[Number, Number]>);
        ok &= check(logger, "no insulin on board", new Status(s).lastBolusText(), null);
        s = snap(142, 3 * MIN, 300, [[NOW - 5 * 60 * MIN - 1, 5000]] as Array<[Number, Number]>);
        ok &= check(logger, "over five hours ago", new Status(s).lastBolusText(), null);
        s = snap(142, 3 * MIN, 2400, []);
        ok &= check(logger, "no bolus", new Status(s).lastBolusText(), null);
        return ok;
    }

    (:test)
    function bolusInProgress(logger as Logger) as Boolean {
        var ok = true;
        var s = snap(142, 3 * MIN, 2400, [[NOW - 40 * MIN, 3200]] as Array<[Number, Number]>);
        s.bolus = new Bolus("a", 500, 0, "sent");
        s.bolus.running = true;
        ok &= check(logger, "running state", new Status(s).bolusState(), :running);
        ok &= check(logger, "running line", new Status(s).bolusLine(), "5.00 U bolus sent");
        s.bolus.running = false;
        ok &= check(logger, "sent and finished offers Bolus", new Status(s).bolusState(), :none);
        ok &= check(logger, "finished shows the last bolus", new Status(s).bolusLine(), "Bolus 3.20 U, 40m ago");
        s.bolus = new Bolus("b", 450, 45, "noAnswer");
        ok &= check(logger, "no answer state", new Status(s).bolusState(), :noAnswer);
        ok &= check(logger, "no answer line", new Status(s).bolusLine(), "4.50 U bolus, no answer");
        s.pump = false;
        ok &= check(logger, "pump not connected keeps Check again", new Status(s).bolusState(), :noAnswer);
        s.pump = true;
        s.bolus = null;
        s.pump = false;
        ok &= check(logger, "pump not connected", new Status(s).bolusState(), :off);
        ok &= check(logger, "pump not connected keeps the last bolus", new Status(s).bolusLine(), "Bolus 3.20 U, 40m ago");
        return ok;
    }

    // With the pump not connected, a bolus still going out keeps its line and Cancel bolus.
    (:test)
    function pumpOffKeepsCancel(logger as Logger) as Boolean {
        var ok = true;
        var names = ["canceling", "cancelNoAnswer", "sent"];
        for (var i = 0; i < names.size(); i++) {
            var s = snap(142, 3 * MIN, 2400, []);
            s.pump = false;
            s.bolus = new Bolus("a", 500, 0, names[i] as String);
            s.bolus.running = true;
            ok &= check(logger, names[i] as String, new Status(s).bolusState(), :running);
            ok &= check(logger, names[i] + " line", new Status(s).bolusLine(), "5.00 U bolus sent");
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
            var s = snap(142, 3 * MIN, 2400, []);
            s.bolus = new Bolus("a", 450, 45, names[i] as String);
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
        var s = snap(142, 3 * MIN, 2400, []);
        ok &= check(logger, "current: ends at the reading", c.span(s).toString(), [NOW - 3 * MIN - 3 * 3600, NOW - 3 * MIN].toString());
        s = snap(64, 25 * MIN, 2400, []);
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
        ok &= check(logger, "usual", c.scale(snap(142, MIN, 0, [])).toString(), [45, 215].toString());
        ok &= check(logger, "high reading widens the top", c.scale(snap(300, MIN, 0, [])).toString(), [45, 305].toString());
        ok &= check(logger, "40 widens the bottom", c.scale(snap(40, MIN, 0, [])).toString(), [35, 215].toString());
        return ok;
    }

    (:test)
    function chartBolusDots(logger as Logger) as Boolean {
        var ok = true;
        var c = new Chart();
        c.hours = 24;
        // With the chart ending now: 1280 min ago sits left of the "70", 900 and 40 do not,
        // and 25 hours ago is off the chart.
        var s = snap(64, 25 * MIN, 2400, [[NOW - 25 * 60 * MIN, 1000], [NOW - 1280 * MIN, 4000], [NOW - 900 * MIN, 6500], [NOW - 40 * MIN, 3200]] as Array<[Number, Number]>);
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

    // The pump reports units delivered in thousandths; the watch shows the nearest hundredth.
    (:test)
    function deliveredRounded(logger as Logger) as Boolean {
        var ok = check(logger, "1215 rounds up", Status.thousandths(1215), "1.22");
        ok &= check(logger, "1214 rounds down", Status.thousandths(1214), "1.21");
        ok &= check(logger, "a whole unit", Status.thousandths(1000), "1.00");
        ok &= check(logger, "under a two-hundredth", Status.thousandths(4), "0.00");
        ok &= check(logger, "one hundredth", Status.thousandths(10), "0.01");
        return ok;
    }

    (:test)
    function unitsAdjust(logger as Logger) as Boolean {
        var ok = true;
        var d = new Dose(670);
        ok &= check(logger, "the quote as sent", d.text(), "6.70");
        d.plus();
        ok &= check(logger, "plus a hundredth", d.text(), "6.71");
        ok &= check(logger, "held in hundredths", d.hundredths(), 671);
        d.minus();
        d.minus();
        ok &= check(logger, "minus a hundredth", d.text(), "6.69");
        d = new Dose(6);
        d.minus();
        d.minus();
        ok &= check(logger, "minus stops at the pump's 0.05 U", d.text(), "0.05");
        ok &= check(logger, "0.05 U can be delivered", d.deliverable(), true);
        d = new Dose(3);
        ok &= check(logger, "a quote under 0.05 U as sent", d.text(), "0.03");
        ok &= check(logger, "under 0.05 U cannot be delivered", d.deliverable(), false);
        d.minus();
        ok &= check(logger, "minus does nothing under 0.05 U", d.text(), "0.03");
        d.plus();
        d.plus();
        ok &= check(logger, "plus steps up to 0.05 U", d.text(), "0.05");
        ok &= check(logger, "a zero quote", new Dose(0).deliverable(), false);
        d = new Dose(2499);
        d.plus();
        d.plus();
        ok &= check(logger, "never above the pump's 25 U", d.text(), "25.00");
        ok &= check(logger, "a big quote is held to 25 U", new Dose(3100).text(), "25.00");
        return ok;
    }

    // Requests, through the screens that send them. The watch's phone talks to the
    // made-up phone over the link; it never answers by itself here, and answerNext()
    // plays the phone's next answer.

    // Nothing saved: neither a state nor its last 3 hours.
    function forget() as Void {
        Application.Storage.deleteValue("state");
        Application.Storage.deleteValue("recent");
    }

    function quiet() as MadeUp {
        Application.Storage.deleteValue("bolus");
        Application.Storage.deleteValue("sent");
        forget();
        var p = new MadeUp();
        p.answerMs = 0;
        app().phone = new Phone(p);
        p.push();
        return p;
    }

    function kinds(p as MadeUp) as String {
        var out = "";
        for (var i = 0; i < p.asked.size(); i++) { out += (p.asked[i] as Array)[0] + " "; }
        return out;
    }

    (:test)
    function quoteInHundredths(logger as Logger) as Boolean {
        var p = quiet();
        var d = new PadDelegate(new PadView(:bolus, typed("45")));
        d.tap(227, 410);
        var v = d.opened as ResultView;
        v.onShow();
        p.answerNext();
        var u = v.next as UnitsView;
        var ok = check(logger, "quote shown as sent", u.dose.text(), "4.50");
        var ud = new UnitsDelegate(u);
        ud.tap(382, 194);
        ud.tap(227, 356);
        var b = p.asked[1] as Array;
        ok &= check(logger, "asked", kinds(p), "quote bolus ");
        ok &= check(logger, "bolus sent in hundredths", b[2], 451);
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
        wrong.hundredths = 20;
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
        p.startBolus(500, 50, "sent");
        var u = new UnitsDelegate(new UnitsView(typed("45"), new Dose(450), new Ask(:quoted)));
        u.tap(227, 356);
        var ok = check(logger, "Deliver sends nothing", kinds(p), "");
        var a = new Ask(:notSent);
        a.hundredths = 450;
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
        a.hundredths = 450;
        a.grams = 30;
        a.start();
        var restarted = new Phone(new MadeUp());
        var s = restarted.snapshot();
        var ok = check(logger, "the bolus is still there", s.bolus != null && (s.bolus as Bolus).id.equals(a.bolusId), true);
        ok &= check(logger, "with its carbs", (s.bolus as Bolus).carbs, 30);
        ok &= check(logger, "Actions shows Check again", new Status(s).bolusState(), :noAnswer);
        Application.Storage.setValue("sent", ["old", 450, 30, s.now - 71]);
        ok &= check(logger, "forgotten 70 s after sending", new Phone(new MadeUp()).snapshot().bolus, null);
        return ok;
    }

    // A bolus a version 1 watch saved, in tenths, is kept after the upgrade as ten times
    // as many hundredths, and still shows Check again.
    (:test)
    function savedBolusUpgraded(logger as Logger) as Boolean {
        quiet();
        Application.Storage.setValue("bolus", ["v1", 45, 30, Time.now().value() - 10]);
        var s = new Phone(new MadeUp()).snapshot();
        var ok = check(logger, "still there", s.bolus != null && (s.bolus as Bolus).id.equals("v1"), true);
        ok &= check(logger, "4.5 U is 450 hundredths", (s.bolus as Bolus).hundredths, 450);
        ok &= check(logger, "Actions shows Check again", new Status(s).bolusState(), :noAnswer);
        ok &= check(logger, "the old entry is gone", Application.Storage.getValue("bolus"), null);
        ok &= check(logger, "kept after another restart", new Phone(new MadeUp()).snapshot().bolus != null, true);
        return ok;
    }

    // A check that finds the bolus canceled, or being canceled, shows that.
    (:test)
    function checkFindsCancel(logger as Logger) as Boolean {
        var p = quiet();
        p.startBolus(450, 45, "sent");
        var id = (p.snapshot().bolus as Bolus).id;
        var x = new Ask(:canceling);
        x.bolusId = id;
        x.hundredths = 450;
        x.start();
        p.answerNext();
        var c = new Ask(:checking);
        c.bolusId = id;
        c.hundredths = 450;
        c.start();
        p.answerNext();
        var ok = check(logger, "canceled", c.kind, :canceled);
        ok &= check(logger, "with the units delivered, as the pump reports them", c.delivered, 1215);

        p = quiet();
        p.startBolus(450, 45, "canceling");
        var b = p.snapshot().bolus as Bolus;
        c = new Ask(:checking);
        c.bolusId = b.id;
        c.hundredths = 450;
        c.start();
        p.answerNext();
        ok &= check(logger, "canceling", c.kind, :canceling);
        p.setOutcome("cancelNoAnswer");
        p.push();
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
        p.startBolus(450, 45, "canceling");
        var b = p.snapshot().bolus as Bolus;
        var c = new Ask(:checking);
        c.bolusId = b.id;
        c.hundredths = 450;
        c.start();
        var t0 = System.getTimer();
        p.answerNext();
        p.namesBolus = false;
        p.push();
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
        var p = quiet();
        p.startBolus(450, 45, "sent");
        p.cancelOutcome = "canceling";
        var id = (p.snapshot().bolus as Bolus).id;
        var x = new Ask(:canceling);
        x.bolusId = id;
        x.hundredths = 450;
        x.start();
        p.answerNext();
        p.deliver(state(Time.now().value() + 1, {"id" => id, "units" => 450, "carbs" => 45, "outcome" => "canceled", "delivered" => 1215}));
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
        p.startBolus(450, 45, "canceling");
        var b = p.snapshot().bolus as Bolus;
        var c = new Ask(:checking);
        c.bolusId = b.id;
        c.hundredths = 450;
        c.start();
        p.answerNext();
        p.setOutcome("canceled");
        p.push();
        c.tick(System.getTimer() + 1000);
        var ok = check(logger, "the bolus left the state: check it", c.kind, :checking);
        ok &= check(logger, "a check for that bolus", (p.asked[1] as Array)[1], b.id);
        p.answerNext();
        ok &= check(logger, "canceled", c.kind, :canceled);
        return ok;
    }

    // A cancel whose own answer never reaches the watch still ends in Bolus canceled:
    // it follows the phone's state from the moment it is sent, and checks the bolus once
    // the state stops naming it.
    (:test)
    function cancelAnswerLost(logger as Logger) as Boolean {
        var p = quiet();
        p.startBolus(450, 45, "sent");
        var id = (p.snapshot().bolus as Bolus).id;
        var x = new Ask(:canceling);
        x.bolusId = id;
        x.hundredths = 450;
        x.start();
        var t0 = System.getTimer();
        p.push();   // the phone is canceling it
        x.tick(t0 + 1000);
        var ok = check(logger, "Canceling while the phone cancels", x.kind, :canceling);
        p.setOutcome("canceled");
        p.push();   // the cancel's answer is lost; the state stops naming the bolus
        x.tick(t0 + 11000);
        ok &= check(logger, "the bolus left the state: check it", kinds(p), "cancel check ");
        ok &= check(logger, "for that bolus", sent(p, 1)["bolusId"], id);
        var r = result(sent(p, 1)["id"] as String, "canceled");
        r.put("delivered", 1215);
        p.deliver(r);
        ok &= check(logger, "canceled", x.kind, :canceled);
        ok &= check(logger, "with the units delivered", x.delivered, 1215);

        // The cancel's own answer, late but after a check took over the wait, still ends it.
        p = quiet();
        x = new Ask(:canceling);
        x.bolusId = "b1";
        x.start();
        p.deliver(state(Time.now().value() + 1, null));
        x.tick(System.getTimer() + 1000);
        ok &= check(logger, "checking", x.kind, :checking);
        p.deliver(result(sent(p, 0)["id"] as String, "canceled"));
        ok &= check(logger, "the cancel's own answer", x.kind, :canceled);
        return ok;
    }

    // A check whose answer is lost while a cancel is followed is sent again 10 seconds
    // later, and its answer ends the cancel.
    (:test)
    function cancelCheckAnswerLost(logger as Logger) as Boolean {
        var p = quiet();
        var x = new Ask(:canceling);
        x.bolusId = "b1";
        x.hundredths = 450;
        x.start();
        var t0 = System.getTimer();
        p.deliver(state(Time.now().value() + 1, null));
        x.tick(t0 + 1000);
        var ok = check(logger, "a check", kinds(p), "cancel check ");
        x.tick(t0 + 5000);
        ok &= check(logger, "no second check within 10 s", kinds(p), "cancel check ");
        x.tick(t0 + 12000);
        ok &= check(logger, "its answer lost: another after 10 s", kinds(p), "cancel check check ");
        p.deliver(result(sent(p, 1)["id"] as String, "canceled"));
        ok &= check(logger, "the lost check's late answer is not taken", x.kind, :checking);
        p.deliver(result(sent(p, 2)["id"] as String, "canceled"));
        ok &= check(logger, "canceled", x.kind, :canceled);
        return ok;
    }

    // A cancel whose answer is lost, with the states that would drop the bolus lost too,
    // asks for itself: a check once its answer is 20 seconds late, then one every 10
    // seconds, and the first that says how it ended ends it.
    (:test)
    function cancelAnswerLate(logger as Logger) as Boolean {
        var p = quiet();
        var now = Time.now().value();
        p.deliver(state(now, {"id" => "b1", "units" => 450, "carbs" => 0, "outcome" => "sent", "running" => true}));
        var x = new Ask(:canceling);
        x.bolusId = "b1";
        x.hundredths = 450;
        x.start();
        var t0 = System.getTimer();
        p.deliver(state(now + 1, {"id" => "b1", "units" => 450, "carbs" => 0, "outcome" => "canceling", "running" => true}));
        x.tick(t0 + 1000);
        x.tick(t0 + 19000);
        var ok = check(logger, "no check while the answer may still come", kinds(p), "cancel ");
        x.tick(t0 + 20000);
        ok &= check(logger, "its answer 20 s late: a check", kinds(p), "cancel check ");
        ok &= check(logger, "for that bolus", sent(p, 1)["bolusId"], "b1");
        p.deliver(result(sent(p, 1)["id"] as String, "canceling"));
        ok &= check(logger, "the phone still canceling", x.kind, :canceling);
        x.tick(t0 + 25000);
        ok &= check(logger, "no second check within 10 s", kinds(p), "cancel check ");
        x.tick(t0 + 30000);
        ok &= check(logger, "another after 10 s", kinds(p), "cancel check check ");
        var r = result(sent(p, 2)["id"] as String, "canceled");
        r.put("delivered", 1215);
        p.deliver(r);
        ok &= check(logger, "canceled", x.kind, :canceled);
        ok &= check(logger, "with the units delivered", x.delivered, 1215);
        return ok;
    }

    // Cancel no answer in the state from an earlier cancel does not end a new one before
    // the phone has shown it canceling.
    (:test)
    function cancelNotEndedByEarlierState(logger as Logger) as Boolean {
        var p = quiet();
        var now = Time.now().value();
        var b = {"id" => "b1", "units" => 450, "carbs" => 0, "outcome" => "cancelNoAnswer", "running" => false};
        p.deliver(state(now, b));
        var x = new Ask(:canceling);
        x.bolusId = "b1";
        x.hundredths = 450;
        x.start();
        var t0 = System.getTimer();
        x.tick(t0 + 1000);
        var ok = check(logger, "still Canceling", x.kind, :canceling);
        p.deliver(state(now + 1, {"id" => "b1", "units" => 450, "carbs" => 0, "outcome" => "canceling", "running" => false}));
        x.tick(t0 + 2000);
        ok &= check(logger, "canceling", x.kind, :canceling);
        p.deliver(state(now + 2, b));
        x.tick(t0 + 3000);
        ok &= check(logger, "then how this cancel ended", x.kind, :cancelNoAnswer);
        return ok;
    }

    (:test)
    function cancelAnsweredCanceling(logger as Logger) as Boolean {
        var p = quiet();
        p.cancelOutcome = "canceling";
        p.startBolus(450, 45, "sent");
        var x = new Ask(:canceling);
        x.bolusId = (p.snapshot().bolus as Bolus).id;
        x.hundredths = 450;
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
        a.hundredths = 450;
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
            a.hundredths = 450;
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
        a.hundredths = 450;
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
        a.hundredths = 450;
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
        p.startBolus(450, 45, "noAnswer");
        var ok = true;
        // Check again, then Try again: a new bolus with the first one's carbs.
        var c = new Ask(:checking);
        c.bolusId = "first";
        c.hundredths = 450;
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
        x.hundredths = 450;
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
        p.startBolus(450, 30, "noAnswer");
        var a = new ActionsView();
        new PageDelegate(1, a).tap(122, 252);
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
        var units = new UnitsDelegate(new UnitsView(typed("45"), new Dose(450), new Ask(:quoted)));
        units.tap(227, 356);
        units.tap(227, 356);
        ok &= check(logger, "Deliver twice", kinds(p), "quote bolus ");
        var log = new PadDelegate(new PadView(:log, typed("20")));
        log.tap(227, 410);
        log.tap(227, 410);
        ok &= check(logger, "Log twice", kinds(p), "quote bolus carbs ");
        p = quiet();

        p = quiet();
        p.startBolus(450, 45, "sent");
        var actions = new PageDelegate(1, new ActionsView());
        actions.tap(122, 252);
        actions.tap(122, 252);
        ok &= check(logger, "Cancel bolus twice", kinds(p), "cancel ");
        p = quiet();
        p.startBolus(450, 45, "noAnswer");
        actions = new PageDelegate(1, new ActionsView());
        actions.tap(122, 252);
        actions.tap(122, 252);
        ok &= check(logger, "Check again twice", kinds(p), "check ");
        p = quiet();
        var view = new ActionsView();
        actions = new PageDelegate(1, view);
        actions.tap(122, 252);
        var pad1 = view.opened;
        actions.tap(122, 252);
        ok &= check(logger, "Bolus twice opens one keypad", pad1 instanceof PadView && view.opened == pad1, true);
        ok &= check(logger, "and asks nothing", p.asked.size(), 0);

        p = quiet();
        p.deliverOutcome = "notSent";
        var a = new Ask(:sending);
        a.hundredths = 450;
        a.start();
        p.answerNext();
        var r = new ResultDelegate(new ResultView(a));
        r.tap(227, 356);
        r.tap(227, 356);
        ok &= check(logger, "Try again twice", kinds(p), "bolus bolus ");
        return ok;
    }

    // Swiping turns between Glucose and Actions, one slide at a time, and taps reach
    // the page turned to.
    (:test)
    function pagesTurn(logger as Logger) as Boolean {
        quiet();
        var bdc = (Graphics.createBufferedBitmap({:width => 454, :height => 454}).get() as Graphics.BufferedBitmap).getDc();
        var v = new PagesView();
        var d = new PagesDelegate(v);
        v.onUpdate(bdc);
        d.onNextPage();
        var ok = check(logger, "next is Actions", v.page, 1);
        ok &= check(logger, "sliding", v.sliding(), true);
        d.onPreviousPage();
        ok &= check(logger, "no second turn mid-slide", v.page, 1);
        v.slid();
        ok &= check(logger, "slide over", v.sliding(), false);
        d.onPreviousPage();
        ok &= check(logger, "back to Glucose", v.page, 0);
        v.slid();
        v.onHide();
        return ok;
    }

    // At start Glucose shows the reading first, then the chart's line, then the whole
    // chart, each asking for the next at once; it never leaves the chart for later again.
    (:test)
    function readingBeforeChart(logger as Logger) as Boolean {
        quiet();
        app().chart = null;
        var bdc = (Graphics.createBufferedBitmap({:width => 454, :height => 454}).get() as Graphics.BufferedBitmap).getDc();
        var g = new GlucoseView();
        var now = Time.now().value();
        g.onUpdate(bdc);
        var ok = check(logger, "first draw asks to be drawn again at once", g.until <= now + 1, true);
        g.onUpdate(bdc);
        ok &= check(logger, "then the chart, and a wait until the next change", g.until > now + 1, true);
        chart().hours = 24;
        g.onUpdate(bdc);
        ok &= check(logger, "a new span is drawn whole at once", g.until > now + 1, true);
        chart().hours = 3;
        g.onHide();
        return ok;
    }

    // A swipe starts with nothing left to draw: once Glucose settles and the work ahead
    // has drawn Actions, the slide starts at once, and the page shows again as a copy.
    (:test)
    function swipeStartsDrawn(logger as Logger) as Boolean {
        quiet();
        var bdc = (Graphics.createBufferedBitmap({:width => 454, :height => 454}).get() as Graphics.BufferedBitmap).getDc();
        var v = new PagesView();
        var d = new PagesDelegate(v);
        v.onUpdate(bdc);
        v.onUpdate(bdc);   // with the chart
        v.ahead();         // Actions, drawn ahead
        v.ahead();         // the keypad-to-be's pictures, loaded ahead
        var t0 = System.getTimer();
        d.onNextPage();
        var t = System.getTimer() - t0;
        var ok = check(logger, "sliding", v.sliding(), true);
        logger.debug("Swipe start: " + t + " ms");
        ok &= check(logger, "the swipe starts under 30 ms", t < 30, true);
        v.slid();
        t0 = System.getTimer();
        v.onUpdate(bdc);
        t = System.getTimer() - t0;
        logger.debug("Actions after the slide: " + t + " ms");
        ok &= check(logger, "Actions shows again as a copy, under 30 ms", t < 30, true);
        v.onHide();
        return ok;
    }

    // Sending a bolus, and letting a saved one go, each change what Actions shows, so
    // each counts as a change: Actions' picture is drawn again, never left as it was.
    (:test)
    function sendsRedrawActions(logger as Logger) as Boolean {
        quiet();
        var before = phone().version;
        var a = new Ask(:sending);
        a.hundredths = 450;
        a.grams = 30;
        a.start();
        var ok = check(logger, "a send is a change", phone().version > before, true);
        Application.Storage.setValue("sent", ["old", 450, 30, Time.now().value() - 71]);
        forget();   // so the bolus is let go at the snapshot below
        var p = new Phone(new MadeUp());
        before = p.version;
        p.snapshot();
        ok &= check(logger, "a saved bolus let go is a change", p.version > before, true);
        return ok;
    }

    // A held key or Next draws over the keypad's still picture fast enough not to lag a
    // tap, and the keypad lets its pictures go when it closes.
    (:test)
    function heldKeyOverStillKeypad(logger as Logger) as Boolean {
        quiet();
        var bdc = (Graphics.createBufferedBitmap({:width => 454, :height => 454}).get() as Graphics.BufferedBitmap).getDc();
        var pv = new PadView(:bolus, new Entry());
        pv.onUpdate(bdc);
        pv.held = 4;
        var t0 = System.getTimer();
        pv.onUpdate(bdc);
        var t = System.getTimer() - t0;
        logger.debug("Keypad with 5 held: " + t + " ms");
        var ok = check(logger, "held key under 50 ms", t < 50, true);
        pv.held = 12;
        t0 = System.getTimer();
        pv.onUpdate(bdc);
        t = System.getTimer() - t0;
        ok &= check(logger, "held Next under 50 ms", t < 50, true);
        pv.onHide();
        return ok;
    }

    // A tap shows its control held at once, and acts once the held look is over; a
    // second tap meanwhile acts the first at once. The held screen draws fast enough not
    // to lag the tap.
    (:test)
    function tapsShowHeld(logger as Logger) as Boolean {
        quiet();
        var ok = true;
        var bdc = (Graphics.createBufferedBitmap({:width => 454, :height => 454}).get() as Graphics.BufferedBitmap).getDc();
        var view = new ActionsView();
        var actions = new PageDelegate(1, view);
        view.onUpdate(bdc);
        actions.touch(227, 365);
        ok &= check(logger, "Log carbs held", view.held, :log);
        ok &= check(logger, "not yet opened", view.opened, null);
        var t0 = System.getTimer();
        view.onUpdate(bdc);
        var t = System.getTimer() - t0;
        view.onHide();
        logger.debug("Actions with Log carbs held: " + t + " ms");
        ok &= check(logger, "held Actions under 150 ms", t < 150, true);
        actions.flash.done();
        ok &= check(logger, "then normal", view.held, null);
        ok &= check(logger, "and Log carbs opened", view.opened instanceof PadView, true);
        actions.touch(227, 180);
        ok &= check(logger, "a tap on no button shows nothing held", view.held, null);

        var pv = new PadView(:log, new Entry());
        var pad = new PadDelegate(pv);
        pad.touch(227, 180);
        ok &= check(logger, "key 5 held", pv.held, 4);
        ok &= check(logger, "5 not typed yet", pv.entry.text(), "0 g");
        pad.touch(339, 180);
        ok &= check(logger, "a second tap types the first at once", pv.entry.text(), "5 g");
        ok &= check(logger, "and holds key 6", pv.held, 5);
        pad.flash.done();
        ok &= check(logger, "both typed", pv.entry.text(), "56 g");
        ok &= check(logger, "nothing held", pv.held, null);
        pad.touch(227, 410);
        ok &= check(logger, "Log held", pv.held, 12);
        pad.flash.done();
        ok &= check(logger, "Log acted", pad.opened != null, true);

        var uv = new UnitsView(typed("45"), new Dose(450), new Ask(:quoted));
        var units = new UnitsDelegate(uv);
        units.touch(72, 194);
        ok &= check(logger, "minus held", uv.held, :minus);
        units.touch(382, 194);
        ok &= check(logger, "plus held", uv.held, :plus);
        units.flash.done();
        ok &= check(logger, "minus then plus", uv.dose.text(), "4.50");
        units.touch(227, 356);
        ok &= check(logger, "Deliver held", uv.held, :deliver);

        var rv = new ResultView(new Ask(:notSent));
        var r = new ResultDelegate(rv);
        r.touch(227, 356);
        ok &= check(logger, "Try again held", rv.held, true);
        r.flash.done();
        ok &= check(logger, "Try again normal", rv.held, false);
        var sent = new ResultView(new Ask(:sent));
        new ResultDelegate(sent).touch(227, 356);
        ok &= check(logger, "Sent to pump has no button", sent.held, false);
        return ok;
    }

    // Swiping back and forth many times leaves Glucose's chart drawn from its picture:
    // a redraw at 24 hours stays under 150 ms, which only the picture is fast enough for.
    (:test)
    function swipesKeepTheChart(logger as Logger) as Boolean {
        quiet();
        var bdc = (Graphics.createBufferedBitmap({:width => 454, :height => 454}).get() as Graphics.BufferedBitmap).getDc();
        chart().hours = 24;
        var v = new PagesView();
        var d = new PagesDelegate(v);
        v.onUpdate(bdc);
        for (var i = 0; i < 30; i++) {
            if (i % 2 == 0) { d.onNextPage(); } else { d.onPreviousPage(); }
            v.slid();
            v.onUpdate(bdc);
        }
        var ok = check(logger, "back on Glucose", v.page, 0);
        var t0 = System.getTimer();
        v.glucose.onUpdate(bdc);
        var t = System.getTimer() - t0;
        logger.debug("Glucose at 24 hours after 30 swipes: " + t + " ms");
        ok &= check(logger, "chart from its picture, under 150 ms", t < 150, true);
        v.onHide();
        chart().hours = 3;
        return ok;
    }

    // Messages over the link (system spec: Phone and watch messages). The made-up phone
    // here is only the far end of the link: tests hand the watch messages as the phone
    // would send them, and read what the watch sent.

    function state(now as Number, bolus as Dictionary or Null) as Dictionary {
        var s = {"v" => 2, "type" => "state", "now" => now, "readings" => [[now - 600, 130], [now - 180, 142]],
                 "trend" => "flat", "iob" => 2400, "boluses" => [[now - 3600, 4500]], "pump" => true};
        if (bolus != null) { s.put("bolus", bolus); }
        return s;
    }

    function result(id as String or Null, outcome as String) as Dictionary {
        return {"v" => 2, "type" => "result", "id" => id, "outcome" => outcome};
    }

    function sent(p as MadeUp, i as Number) as Dictionary {
        return p.sent[i] as Dictionary;
    }

    // Each request goes out as the spec shapes it, with a new id and the time it was sent.
    (:test)
    function requestsFollowTheSpec(logger as Logger) as Boolean {
        var p = quiet();
        var now = Time.now().value();
        var asks = [[:quoting, 0], [:sending, 0], [:checking, 0], [:canceling, 0], [:logging, 0]];
        for (var i = 0; i < asks.size(); i++) {
            var a = new Ask(asks[i][0] as Symbol);
            a.hundredths = 450;
            a.grams = 30;
            a.bolusId = "b1";
            a.start();
        }
        var ok = check(logger, "five messages", p.sent.size(), 5);
        var types = ["quote", "bolus", "check", "cancel", "carbs"];
        var ids = {};
        for (var i = 0; i < 5; i++) {
            var m = sent(p, i);
            ok &= check(logger, "v", m["v"], 2);
            ok &= check(logger, "type", m["type"], types[i]);
            ok &= check(logger, "an id", m["id"] instanceof String, true);
            ok &= check(logger, "sent now", (m["sentAt"] as Number) - now <= 1 && (m["sentAt"] as Number) >= now, true);
            ids.put(m["id"], true);
        }
        ok &= check(logger, "every id new", ids.size(), 5);
        ok &= check(logger, "quote carbs", sent(p, 0)["carbs"], 30);
        ok &= check(logger, "bolus units", sent(p, 1)["units"], 450);
        ok &= check(logger, "bolus carbs", sent(p, 1)["carbs"], 30);
        ok &= check(logger, "check names the bolus", sent(p, 2)["bolusId"], "b1");
        ok &= check(logger, "check sends no units", sent(p, 2).hasKey("units"), false);
        ok &= check(logger, "cancel names the bolus", sent(p, 3)["bolusId"], "b1");
        ok &= check(logger, "carbs grams", sent(p, 4)["grams"], 30);
        return ok;
    }

    (:test)
    function refreshAtStart(logger as Logger) as Boolean {
        var p = quiet();
        phone().refresh();
        var ok = check(logger, "refresh", sent(p, 0)["type"], "refresh");
        ok &= check(logger, "with an id", sent(p, 0)["id"] instanceof String, true);
        return ok;
    }

    // A watch left open asks for the state again every 5 minutes it has sent nothing, so
    // the phone, which sends only to a watch it has heard from lately, keeps sending.
    (:test)
    function askAgainWhileOpen(logger as Logger) as Boolean {
        var p = quiet();
        var now = Time.now().value();
        phone().refresh();
        phone().stillOpen(now + ASK_AGAIN_S - 1);
        var ok = check(logger, "not before 5 minutes", p.sent.size(), 1);
        phone().stillOpen(now + ASK_AGAIN_S);
        ok &= check(logger, "asks again", p.sent.size(), 2);
        ok &= check(logger, "for the state", sent(p, 1)["type"], "refresh");
        return ok;
    }

    // Every state the phone sends redraws the screen.
    (:test)
    function everyStateRedraws(logger as Logger) as Boolean {
        quiet();
        var phone = $.phone();
        var count = new Counter();
        phone.onChange = count.method(:add);
        var now = Time.now().value();
        var p = state(now, null);
        p.put("iob", 0);
        phone.heard(p);
        p = state(now, null);
        p.put("iob", 2150);
        phone.heard(p);
        var ok = check(logger, "a redraw for each state", count.n, 2);
        ok &= check(logger, "showing the new insulin on board", new Status(phone.snapshot()).iobText(), "2.15 U on board");
        phone.onChange = null;
        return ok;
    }

    // A restarted watch never reuses an id the phone remembers (rule 1).
    (:test)
    function idsDifferAcrossRestarts(logger as Logger) as Boolean {
        var p = quiet();
        new Ask(:quoting).start();
        var q = new MadeUp();
        app().phone = new Phone(q);
        new Ask(:quoting).start();
        return check(logger, "new id", sent(p, 0)["id"].equals(sent(q, 0)["id"]), false);
    }

    (:test)
    function stateShown(logger as Logger) as Boolean {
        var p = quiet();
        var now = Time.now().value();
        p.deliver(state(now, {"id" => "b1", "units" => 450, "carbs" => 30, "outcome" => "sent", "running" => true, "delivered" => 1215}));
        var s = phone().snapshot();
        var ok = check(logger, "reading", s.readings[1][1], 142);
        ok &= check(logger, "its time", s.readings[1][0], now - 180);
        ok &= check(logger, "trend", s.trend, "flat");
        ok &= check(logger, "insulin on board, in thousandths", s.iob, 2400);
        ok &= check(logger, "last bolus, in thousandths", s.boluses[0][1], 4500);
        ok &= check(logger, "pump", s.pump, true);
        var b = s.bolus as Bolus;
        ok &= check(logger, "bolus id", b.id, "b1");
        ok &= check(logger, "units in hundredths", b.hundredths, 450);
        ok &= check(logger, "carbs", b.carbs, 30);
        ok &= check(logger, "outcome", b.outcome, "sent");
        ok &= check(logger, "running", b.running, true);
        ok &= check(logger, "delivered", b.delivered, 1215);
        ok &= check(logger, "Cancel bolus", new Status(s).bolusState(), :running);
        p.deliver(state(now + 5, null));
        ok &= check(logger, "the phone stops naming it", phone().snapshot().bolus, null);
        return ok;
    }

    // Before any state, the watch does not know whether a bolus is running.
    (:test)
    function noStateNoBolus(logger as Logger) as Boolean {
        quiet();
        forget();
        var p = new MadeUp();
        app().phone = new Phone(p);
        var ok = check(logger, "no state: Bolus is dark", bolusOffered(), false);
        ok &= check(logger, "and no reading", phone().snapshot().readings.size(), 0);
        p.deliver(state(Time.now().value(), null));
        ok &= check(logger, "a state: Bolus", bolusOffered(), true);
        return ok;
    }

    // The app opens on the last state the phone sent, with its real age, before the
    // phone answers. Bolus stays dark until it does.
    (:test)
    function opensOnLastState(logger as Logger) as Boolean {
        var p = quiet();
        var now = Time.now().value();
        p.deliver(state(now, {"id" => "b1", "units" => 450, "carbs" => 30, "outcome" => "sent", "running" => true}));
        var q = new MadeUp();
        app().phone = new Phone(q);
        var s = phone().snapshot();
        var st = new Status(s);
        var ok = check(logger, "the last reading", st.value(), 142);
        ok &= check(logger, "with its age", st.ageText(), "3 min ago");
        ok &= check(logger, "and its history", s.readings.size(), 2);
        ok &= check(logger, "insulin on board", st.iobText(), "2.40 U on board");
        ok &= check(logger, "the last bolus", s.boluses.size(), 1);
        ok &= check(logger, "no bolus in progress taken from it", s.bolus, null);
        ok &= check(logger, "Bolus dark until the phone answers", bolusOffered(), false);
        q.deliver(state(now + 1, null));
        ok &= check(logger, "the phone's answer replaces it", bolusOffered(), true);
        return ok;
    }

    // A saved state whose reading is old shows that reading with its age, and no
    // insulin on board; past 30 minutes, No reading, as with any reading.
    (:test)
    function oldSavedState(logger as Logger) as Boolean {
        quiet();
        var now = Time.now().value();
        keepState(state(now - 20 * 60, null));
        var st = new Status(new Phone(new MadeUp()).snapshot());
        var ok = check(logger, "the old reading's age", st.ageText(), "23 min ago");
        ok &= check(logger, "shown as old", st.level(), Status.OLD);
        ok &= check(logger, "no insulin on board", st.iobText(), null);
        keepState(state(now - 40 * 60, null));
        ok &= check(logger, "No reading after 30 minutes", new Status(new Phone(new MadeUp()).snapshot()).ageText(), "No reading");
        return ok;
    }

    // Nothing saved, a version 1 state or a broken one: No reading, as before.
    (:test)
    function noSavedState(logger as Logger) as Boolean {
        quiet();
        var now = Time.now().value();
        forget();
        var ok = check(logger, "nothing saved", new Status(new Phone(new MadeUp()).snapshot()).ageText(), "No reading");
        var v1 = state(now, null);
        v1.put("v", 1);
        keepState(v1);
        ok &= check(logger, "version 1", new Phone(new MadeUp()).snapshot().readings.size(), 0);
        var broken = state(now, null);
        broken.put("readings", [[now, "high"]]);
        keepState(broken);
        ok &= check(logger, "broken", new Phone(new MadeUp()).snapshot().readings.size(), 0);
        return ok;
    }

    // While the app is closed, a state from the phone is saved, and the app opens on it.
    // Other messages are not saved.
    (:test)
    function closedAppKeepsState(logger as Logger) as Boolean {
        quiet();
        forget();
        var now = Time.now().value();
        var msg = new Communications.PhoneAppMessage();
        msg.data = result("r1", "sent");
        new Listener().onPhoneAppMessage(msg);
        var ok = check(logger, "a result is not saved", Application.Storage.getValue("state"), null);
        msg.data = state(now, null);
        new Listener().onPhoneAppMessage(msg);
        var st = new Status(new Phone(new MadeUp()).snapshot());
        ok &= check(logger, "opens on the state", st.ageText(), "3 min ago");
        ok &= check(logger, "with its reading", st.value(), 142);
        return ok;
    }

    // The app and the glance open on a saved state's last 3 hours, not its day. The rest
    // of the day is read when the chart is tapped for more hours.
    (:test)
    function opensOnTheLastThreeHours(logger as Logger) as Boolean {
        quiet();
        var msg = new Communications.PhoneAppMessage();
        msg.data = new MadeUp().state();
        var day = ((msg.data as Dictionary)["readings"] as Array).size();
        new Listener().onPhoneAppMessage(msg);
        var ok = check(logger, "a day of readings sent", day >= 288, true);
        var g = savedState("recent") as Snapshot;
        ok &= check(logger, "3 hours for the glance", g.readings.size(), 37);
        ok &= check(logger, "from 3 hours before the last", g.readings[36][0] - g.readings[0][0], 3 * 3600);
        app().phone = new Phone(new MadeUp());
        ok &= check(logger, "the app opens on 3 hours", phone().snapshot().readings.size(), 37);
        var d = new PageDelegate(0, new ActionsView());
        d.tap(227, 250);
        ok &= check(logger, "a tap for more hours reads the day", phone().snapshot().readings.size(), day);
        ok &= check(logger, "and shows 6 hours", chart().hours, 6);
        chart().hours = 3;
        forget();
        return ok;
    }

    // While the app is open it hears the phone itself: with the background listener
    // registered, the watch hands it every phone message, open or not, and the open app
    // heard none. The listener is registered again when the app closes.
    (:test)
    function openAppHearsThePhoneItself(logger as Logger) as Boolean {
        quiet();
        Background.registerForPhoneAppMessageEvent();
        app().phone = new Phone(new GarminLink());
        var ok = check(logger, "no listener while open", Background.getPhoneAppMessageEventRegistered(), false);
        app().onStop(null);
        ok &= check(logger, "the listener once closed", Background.getPhoneAppMessageEventRegistered(), true);
        Background.deletePhoneAppMessageEvent();
        return ok;
    }

    // The watch face's reading

    // A published reading as text, [value, unit, ranges], to compare: Monkey C compares
    // dictionaries and arrays by identity. Null for none.
    function shown(d as Object or Null) as String or Null {
        if (d == null) { return null; }
        var x = d as Dictionary;
        return [x[:value], x[:unit], x[:ranges]].toString();
    }

    // Each state is published for faces in CGM+ GB's shape: the last reading, its trend,
    // the limits, and when it turns old and then no reading. The open app and the closed
    // app's listener both publish it; only a face can read it back.
    (:test)
    function faceGetsTheReading(logger as Logger) as Boolean {
        var q = quiet();
        var now = Time.now().value();
        q.deliver(state(now, null));
        var at = now - 180;
        var ok = check(logger, "data", shown(Face.data(state(now, null))),
                       [142, "mg/dL", [0, 4, 70, 180, 54, 250, at, at + 601, at + 1801]].toString());
        var s = state(now, null);
        s.put("readings", [[now - 60, 64]]);
        s.put("trend", "singleDown");
        var msg = new Communications.PhoneAppMessage();
        msg.data = s;
        new Listener().onPhoneAppMessage(msg);
        ok &= check(logger, "closed: low, down",
                    shown(Face.data(s)), [64, "mg/dL", [0, 6, 70, 180, 54, 250, now - 60, now + 541, now + 1741]].toString());
        return ok;
    }

    // Every Dexcom trend has CGM+ GB's number; none, or a name the watch does not know, is 0.
    (:test)
    function faceTrends(logger as Logger) as Boolean {
        var ok = true;
        var names = ["doubleUp", "singleUp", "fortyFiveUp", "flat", "fortyFiveDown", "singleDown", "doubleDown",
                     "none", "notComputable", "sideways"];
        var codes = [1, 2, 3, 4, 5, 6, 7, 0, 0, 0];
        for (var i = 0; i < names.size(); i++) {
            var s = state(NOW, null);
            s.put("trend", names[i]);
            var d = Face.data(s) as Dictionary;
            ok &= check(logger, names[i] as String, (d[:ranges] as Array)[1], codes[i]);
        }
        return ok;
    }

    // No readings: no value, so a face shows none. Not a state, or a broken one: nothing.
    (:test)
    function faceWithoutAReading(logger as Logger) as Boolean {
        var s = state(NOW, null);
        s.put("readings", []);
        var ok = check(logger, "no readings", shown(Face.data(s)), [null, "mg/dL", null].toString());
        ok &= check(logger, "a result", Face.data(result("r1", "sent")), null);
        var v1 = state(NOW, null);
        v1.put("v", 1);
        ok &= check(logger, "version 1", Face.data(v1), null);
        var broken = state(NOW, null);
        broken.put("readings", [[NOW, "high"]]);
        ok &= check(logger, "broken reading", Face.data(broken), null);
        broken.put("readings", "none");
        ok &= check(logger, "broken readings", Face.data(broken), null);
        ok &= check(logger, "not a dictionary", Face.data("state"), null);
        return ok;
    }

    // States arriving out of order or twice: an older one is ignored.
    (:test)
    function olderStateIgnored(logger as Logger) as Boolean {
        var p = quiet();
        var now = Time.now().value();
        p.deliver(state(now, null));
        p.deliver(state(now, null));
        var older = state(now - 60, {"id" => "b1", "units" => 450, "carbs" => 30, "outcome" => "sent", "running" => true});
        p.deliver(older);
        var s = phone().snapshot();
        var ok = check(logger, "older state ignored", s.bolus, null);
        return ok;
    }

    // Malformed messages are ignored and never shown.
    (:test)
    function malformedIgnored(logger as Logger) as Boolean {
        var p = quiet();
        var now = Time.now().value();
        p.deliver(state(now, null));
        var a = new Ask(:sending);
        a.hundredths = 450;
        a.start();
        var id = a.bolusId as String;
        var bad = [null, "state", 5, [1, 2], {}, {"type" => "state"},
            {"v" => 1, "type" => "result", "id" => id, "outcome" => "sent"},
            {"v" => 2, "type" => "news", "id" => id, "outcome" => "sent"},
            {"v" => 2, "type" => 7, "id" => id, "outcome" => "sent"},
            result(null, "sent"), {"v" => 2, "type" => "result", "id" => id},
            {"v" => 2, "type" => "result", "id" => id, "outcome" => 3},
            {"v" => 2, "type" => "result", "id" => id, "outcome" => "sent", "delivered" => "1"},
            {"v" => 2, "type" => "result", "id" => id, "outcome" => "sent", "carbs" => [30]},
            {"v" => 2, "type" => "quote", "id" => id, "units" => 450, "carbs" => 30}];
        var broken = [["readings", "x"], ["readings", [[now, 99], 4]], ["readings", [[now, "99"]]], ["readings", [[now]]],
            ["now", "x"], ["trend", 3], ["iob", "2.4"], ["boluses", [[now, "4"]]], ["pump", "yes"],
            ["bolus", "b2"], ["bolus", {"id" => "b2", "units" => "45", "carbs" => 0, "outcome" => "sent"}],
            ["bolus", {"units" => 450, "carbs" => 0, "outcome" => "sent"}],
            ["bolus", {"id" => "b2", "units" => 450, "carbs" => 0, "outcome" => "sent", "running" => 1}]];
        for (var i = 0; i < broken.size(); i++) {
            var s = state(now + 1, {"id" => "b2", "units" => 450, "carbs" => 0, "outcome" => "sent", "running" => true});
            s.put(broken[i][0], broken[i][1]);
            bad.add(s);
        }
        for (var i = 0; i < bad.size(); i++) { p.deliver(bad[i]); }
        var s = phone().snapshot();
        var ok = check(logger, "the good state stays", s.readings[1][1], 142);
        ok &= check(logger, "no bolus from a broken state", s.bolus != null && (s.bolus as Bolus).id.equals("b2"), false);
        ok &= check(logger, "no answer taken", a.kind, :sending);
        p.deliver(result(id, "sent"));
        ok &= check(logger, "then the good answer is", a.kind, :sent);
        return ok;
    }

    // Answers are matched by id and taken once.
    (:test)
    function answeredOnceById(logger as Logger) as Boolean {
        var p = quiet();
        var a = new Ask(:sending);
        a.hundredths = 450;
        a.start();
        var id = a.bolusId as String;
        p.deliver(result("other", "notSent"));
        var ok = check(logger, "another id: still sending", a.kind, :sending);
        p.deliver(result(id, "sent"));
        ok &= check(logger, "its id: sent", a.kind, :sent);
        p.deliver(result(id, "notSent"));
        ok &= check(logger, "again: ignored", a.kind, :sent);
        return ok;
    }

    (:test)
    function quoteOverLink(logger as Logger) as Boolean {
        var p = quiet();
        var a = new Ask(:quoting);
        a.grams = 45;
        a.start();
        var id = sent(p, 0)["id"] as String;
        p.deliver(result(id, "sent"));
        var ok = check(logger, "a result for a quote id: ignored", a.kind, :quoting);
        p.deliver({"v" => 2, "type" => "quote", "id" => id, "units" => 30, "carbs" => 30});
        ok &= check(logger, "other carbs: ignored", a.kind, :quoting);
        p.deliver({"v" => 2, "type" => "quote", "id" => id, "units" => 450, "carbs" => 45});
        ok &= check(logger, "quoted", a.kind, :quoted);
        ok &= check(logger, "in hundredths", a.hundredths, 450);
        return ok;
    }

    // A late answer, after the 70 s, is not taken.
    (:test)
    function lateAnswerIgnored(logger as Logger) as Boolean {
        var p = quiet();
        var a = new Ask(:sending);
        a.hundredths = 450;
        a.start();
        a.tick(System.getTimer() + 71000);
        var ok = check(logger, "no answer", a.kind, :noAnswer);
        p.deliver(result(a.bolusId as String, "sent"));
        ok &= check(logger, "late answer ignored", a.kind, :noAnswer);
        return ok;
    }

    // Phone not connected, or Garmin Connect not running: the message cannot be sent.
    (:test)
    function unsentRequestsEnd(logger as Logger) as Boolean {
        var p = quiet();
        p.deliver(state(Time.now().value(), null));
        p.fails = true;
        var kinds = [:sending, :quoting, :checking, :canceling, :logging];
        var want = [:noAnswer, :quoteNoAnswer, :noAnswer, :cancelNoAnswer, :logging];
        var ok = true;
        var asks = [] as Array<Ask>;
        for (var i = 0; i < kinds.size(); i++) {
            var a = new Ask(kinds[i] as Symbol);
            a.hundredths = 450;
            a.grams = 45;
            a.bolusId = "b1";
            a.start();
            p.answerNext();
            ok &= check(logger, "unsent " + kinds[i], a.kind, want[i]);
            asks.add(a);
        }
        ok &= check(logger, "an unsent bolus still shows Check again", new Status(phone().snapshot()).bolusState(), :noAnswer);
        var log = asks[4] as Ask;
        log.tick(System.getTimer() + 71000);
        ok &= check(logger, "unsent carbs: Not logged after the 70 s", log.kind, :notLogged);
        return ok;
    }

    // A restart keeps the sent bolus over the link: Check again until the phone names it.
    (:test)
    function savedBolusOverLink(logger as Logger) as Boolean {
        var p = quiet();
        var a = new Ask(:sending);
        a.hundredths = 450;
        a.grams = 30;
        a.start();
        var id = a.bolusId as String;
        var q = new MadeUp();
        app().phone = new Phone(q);
        var now = Time.now().value();
        q.deliver(state(now, null));
        var ok = check(logger, "restarted: Check again", new Status(phone().snapshot()).bolusState(), :noAnswer);
        q.deliver(state(now + 1, {"id" => id, "units" => 450, "carbs" => 30, "outcome" => "sent", "running" => true}));
        ok &= check(logger, "named by the phone: Cancel bolus", new Status(phone().snapshot()).bolusState(), :running);
        return ok;
    }

    // Insulin on board and past boluses are whole thousandths, rounded once, like units
    // delivered.
    (:test)
    function thousandthsRoundedOnce(logger as Logger) as Boolean {
        var s = snap(142, 3 * MIN, 1250, [[NOW - 40 * MIN, 1055]] as Array<[Number, Number]>);
        var ok = check(logger, "1250 on board", new Status(s).iobText(), "1.25 U on board");
        ok &= check(logger, "1055 last bolus", new Status(s).lastBolusText(), "Bolus 1.06 U, 40m ago");
        return ok;
    }

    // A cancel followed to a check that cannot say how it ended: Bolus may still be
    // running, and Try again cancels again.
    (:test)
    function cancelCheckFails(logger as Logger) as Boolean {
        var p = quiet();
        var x = new Ask(:canceling);
        x.bolusId = "b1";
        x.hundredths = 450;
        x.start();
        p.deliver(result(sent(p, 0)["id"] as String, "canceling"));
        p.deliver(state(Time.now().value() + 1, null));
        x.tick(System.getTimer() + 1000);
        var ok = check(logger, "checking", x.kind, :checking);
        p.deliver(result(sent(p, 1)["id"] as String, "noAnswer"));
        ok &= check(logger, "check no answer: may still be running", x.kind, :cancelNoAnswer);
        x.retry();
        ok &= check(logger, "Try again cancels again", sent(p, 2)["type"], "cancel");

        var c = new Ask(:checking);
        c.bolusId = "b2";
        c.start();
        p.deliver(result(sent(p, 3)["id"] as String, "cancelNoAnswer"));
        ok &= check(logger, "a check answered cancelNoAnswer", c.kind, :cancelNoAnswer);

        p = quiet();
        x = new Ask(:canceling);
        x.bolusId = "b1";
        x.start();
        p.deliver(result(sent(p, 0)["id"] as String, "canceling"));
        p.deliver(state(Time.now().value() + 1, null));
        p.fails = true;
        x.tick(System.getTimer() + 1000);
        p.answerNext();   // the cancel's own answer, no longer waited for
        p.answerNext();   // the check, which could not be sent
        ok &= check(logger, "an unsent check during a cancel", x.kind, :cancelNoAnswer);
        return ok;
    }

    // Following a cancel reads the phone's own state, so the bolus the watch saved does
    // not hold back the check.
    (:test)
    function followReadsPhoneState(logger as Logger) as Boolean {
        var p = quiet();
        var a = new Ask(:sending);
        a.hundredths = 450;
        a.start();
        var id = a.bolusId as String;
        p.deliver(result(id, "sent"));
        var x = new Ask(:canceling);
        x.bolusId = id;
        x.start();
        p.deliver(result(sent(p, 1)["id"] as String, "canceling"));
        p.deliver(state(Time.now().value() + 1, null));
        x.tick(System.getTimer() + 1000);
        var ok = check(logger, "a check at once", x.kind, :checking);
        ok &= check(logger, "for that bolus", sent(p, 2)["bolusId"], id);
        return ok;
    }

    // A check that finds the bolus still sending shows Sending, then No answer with Check
    // again if nothing more is heard.
    (:test)
    function checkFindsSending(logger as Logger) as Boolean {
        var p = quiet();
        var c = new Ask(:checking);
        c.bolusId = "b1";
        c.hundredths = 450;
        c.start();
        p.deliver(result(sent(p, 0)["id"] as String, "sending"));
        var ok = check(logger, "Sending", c.kind, :sending);
        ok &= check(logger, "still waiting", c.waiting(), true);
        c.tick(System.getTimer() + 71000);
        ok &= check(logger, "then no answer", c.kind, :noAnswer);
        c.retry();
        ok &= check(logger, "Check again checks", sent(p, 1)["type"], "check");

        c = new Ask(:checking);
        c.bolusId = "b3";
        c.start();
        p.deliver(result(sent(p, 2)["id"] as String, "sending"));
        p.deliver(state(Time.now().value() + 5, {"id" => "b3", "units" => 450, "carbs" => 0, "outcome" => "sent", "running" => true}));
        c.tick(System.getTimer() + 1000);
        ok &= check(logger, "the state shows it sent", c.kind, :sent);
        return ok;
    }

    // A page draws fast enough to swipe, and the keypad to type: after its first draw,
    // each redraw of Glucose, Actions (no-state screen) and the Log carbs keypad takes
    // under 150 ms in the simulator.
    (:test)
    function screensDrawFast(logger as Logger) as Boolean {
        quiet();
        forget();
        app().phone = new Phone(new MadeUp());
        var bdc = (Graphics.createBufferedBitmap({:width => 454, :height => 454}).get() as Graphics.BufferedBitmap).getDc();
        var g = new GlucoseView();
        var a = new ActionsView();
        g.onUpdate(bdc);
        g.onUpdate(bdc);   // the first draw leaves the chart for this one
        a.onUpdate(bdc);
        var t0 = System.getTimer();
        g.onUpdate(bdc);
        var tg = System.getTimer() - t0;
        t0 = System.getTimer();
        a.onUpdate(bdc);
        var ta = System.getTimer() - t0;
        g.onHide();
        a.onHide();
        // A key press on the Log carbs keypad redraws it with the new carbs.
        var pad = new PadView(:log, new Entry());
        pad.onUpdate(bdc);
        pad.entry.press("4");
        t0 = System.getTimer();
        pad.onUpdate(bdc);
        var tp = System.getTimer() - t0;
        logger.debug("Glucose " + tg + " ms, Actions " + ta + " ms, keypad " + tp + " ms");
        var ok = check(logger, "Glucose under 150 ms", tg < 150, true);
        ok &= check(logger, "Actions under 150 ms", ta < 150, true);
        ok &= check(logger, "keypad under 150 ms", tp < 150, true);
        return ok;
    }

    // Glucose with a day of readings redraws fast enough to swipe, at 3 and at 24 hours:
    // after its first draw, each redraw takes under 150 ms in the simulator.
    (:test)
    function chartRedrawsFast(logger as Logger) as Boolean {
        quiet();
        var bdc = (Graphics.createBufferedBitmap({:width => 454, :height => 454}).get() as Graphics.BufferedBitmap).getDc();
        var g = new GlucoseView();
        var ok = check(logger, "a day of readings", phone().snapshot().readings.size() >= 288, true);
        var spans = [3, 24];
        g.onUpdate(bdc);   // the reading alone: the chart comes on the next draw
        for (var i = 0; i < spans.size(); i++) {
            chart().hours = spans[i] as Number;
            g.onUpdate(bdc);
            var t0 = System.getTimer();
            g.onUpdate(bdc);
            var t = System.getTimer() - t0;
            logger.debug("Glucose at " + spans[i] + " hours: " + t + " ms");
            ok &= check(logger, spans[i] + " hours under 150 ms", t < 150, true);
        }
        g.onHide();
        chart().hours = 3;
        return ok;
    }

    // Glucose opens fast (see readingBeforeChart): in the simulator the reading's draw
    // takes under 40 ms and the chart's under 150 ms, and the draw after only copies
    // the chart's picture.
    (:test)
    function glucoseOpensFast(logger as Logger) as Boolean {
        quiet();
        app().phone = new Phone(new MadeUp());
        app().chart = null;
        var bdc = (Graphics.createBufferedBitmap({:width => 454, :height => 454}).get() as Graphics.BufferedBitmap).getDc();
        var g = new GlucoseView();
        var t0 = System.getTimer();
        g.onUpdate(bdc);
        var tReading = System.getTimer() - t0;
        t0 = System.getTimer();
        g.onUpdate(bdc);
        var tChart = System.getTimer() - t0;
        t0 = System.getTimer();
        g.onUpdate(bdc);
        var tAgain = System.getTimer() - t0;
        g.onHide();
        logger.debug("Glucose opening: reading " + tReading + " ms, chart " + tChart + " ms, redraw " + tAgain + " ms");
        var ok = check(logger, "the reading under 40 ms", tReading < 40, true);
        ok &= check(logger, "the chart under 150 ms", tChart < 150, true);
        ok &= check(logger, "the chart is not drawn a second time", tAgain < tChart, true);
        return ok;
    }

    // The glance draws the reading at once and the chart at the next draw. Read again
    // with no new state, it keeps the chart's picture. In the simulator the reading's
    // draw and a redraw take under 30 ms, the chart's under 100 ms.
    (:test)
    function glanceShowsTheReadingFirst(logger as Logger) as Boolean {
        quiet();
        var msg = new Communications.PhoneAppMessage();
        msg.data = new MadeUp().state();
        new Listener().onPhoneAppMessage(msg);
        var bdc = (Graphics.createBufferedBitmap({:width => 318, :height => 150}).get() as Graphics.BufferedBitmap).getDc();
        var g = new Glance();
        g.onShow();
        var t0 = System.getTimer();
        g.onUpdate(bdc);
        var tReading = System.getTimer() - t0;
        t0 = System.getTimer();
        g.onUpdate(bdc);
        var tChart = System.getTimer() - t0;
        g.reread();
        t0 = System.getTimer();
        g.onUpdate(bdc);
        var tAgain = System.getTimer() - t0;
        g.onHide();
        forget();
        logger.debug("Glance: reading " + tReading + " ms, chart " + tChart + " ms, redraw " + tAgain + " ms");
        var ok = check(logger, "the reading under 30 ms", tReading < 30, true);
        ok &= check(logger, "the chart under 100 ms", tChart < 100, true);
        ok &= check(logger, "a redraw with no new state under 30 ms", tAgain < 30, true);
        return ok;
    }

    // The glance shows the state the listener saved, in each of its states, and a
    // new state saved while it shows is read again.
    (:test)
    function glanceDrawsSavedState(logger as Logger) as Boolean {
        quiet();
        var bdc = (Graphics.createBufferedBitmap({:width => 318, :height => 150}).get() as Graphics.BufferedBitmap).getDc();
        var made = new MadeUp();
        var kinds = ["inRange", "low", "high", "old", "none"];
        var ok = true;
        var g = new Glance();
        for (var i = 0; i < kinds.size(); i++) {
            made.reading = kinds[i] as String;
            var msg = new Communications.PhoneAppMessage();
            msg.data = made.state();
            new Listener().onPhoneAppMessage(msg);
            g.onShow();
            g.onUpdate(bdc);
            g.onHide();
            ok &= check(logger, kinds[i] + " saved", savedState("recent") != null, true);
        }
        forget();
        g.onShow();
        g.onUpdate(bdc);
        g.onHide();
        return ok;
    }

    // Pre-bolus (design: Pre-bolus, Finish, the X)

    // Pre-bolus asks the phone for a pre-bolus quote, shows its units with the target,
    // and Deliver sends a pre-bolus with the quote's target and Below target.
    (:test)
    function preBolusQuotesAndSends(logger as Logger) as Boolean {
        var p = quiet();
        var bdc = (Graphics.createBufferedBitmap({:width => 454, :height => 454}).get() as Graphics.BufferedBitmap).getDc();
        var view = new ActionsView();
        new PageDelegate(1, view).tap(332, 252);
        var q = view.opened as Ask;
        var ok = check(logger, "asks a pre-bolus quote", kinds(p), "preBolusQuote ");
        ok &= check(logger, "with no carbs", (p.sent[p.sent.size() - 1] as Dictionary)["carbs"], 0);
        p.answerNext();
        ok &= check(logger, "quoted", q.kind, :quoted);
        ok &= check(logger, "its units", q.hundredths, 308);
        ok &= check(logger, "its target", q.target, 80);
        var uv = new UnitsView(null, new Dose(q.hundredths), q);
        uv.onUpdate(bdc);
        uv.onHide();
        new UnitsDelegate(uv).tap(227, 356);
        var m = p.sent[p.sent.size() - 1] as Dictionary;
        ok &= check(logger, "Deliver sends a bolus", m["type"], "bolus");
        ok &= check(logger, "named a pre-bolus", m["kind"], "preBolus");
        ok &= check(logger, "of the units shown", m["units"], 308);
        ok &= check(logger, "with its target", m["target"], 80);
        ok &= check(logger, "and Below target", m["belowTarget"], 120);
        p.answerNext();
        var w = p.snapshot().preBolus;
        ok &= check(logger, "sent: it waits", w != null && w.hundredths == 308, true);
        return ok;
    }

    // Once its bolus has gone in, Actions' line names the waiting pre-bolus.
    (:test)
    function actionsNamesThePreBolus(logger as Logger) as Boolean {
        var p = quiet();
        p.startPreBolus(308, 12 * 60);
        return check(logger, "the line", new Status(p.snapshot()).bolusLine(), "Pre-bolus 3.08 U, 12m ago");
    }

    // While a pre-bolus waits, Bolus reads Finish and opens the Finish keypad; its quote
    // takes the pre-bolus off, and Deliver names the Finish.
    (:test)
    function finishTakesThePreBolusOff(logger as Logger) as Boolean {
        var p = quiet();
        p.startPreBolus(308, 12 * 60);
        var view = new ActionsView();
        new PageDelegate(1, view).tap(122, 252);
        var ok = check(logger, "Finish opens its keypad", (view.opened as PadView).kind, :finish);
        var pad = new PadDelegate(new PadView(:finish, typed("60")));
        pad.tap(227, 410);
        var r = pad.opened as ResultView;
        ok &= check(logger, "Next asks a quote", kinds(p), "quote ");
        p.answerNext();
        var q = r.ask;
        ok &= check(logger, "the quote is a Finish", q.pre, :finish);
        ok &= check(logger, "taking off the pre-bolus", q.takenOff, 308);
        ok &= check(logger, "its units already less it", q.hundredths, 292);
        var uv = new UnitsView(typed("60"), new Dose(q.hundredths), q);
        var ud = new UnitsDelegate(uv);
        ud.tap(227, 356);
        var m = p.sent[p.sent.size() - 1] as Dictionary;
        ok &= check(logger, "Deliver names the Finish", m["kind"], "finish");
        ok &= check(logger, "and its pre-bolus", m["preBolusId"], (p.preBolus as Array)[0]);
        ok &= check(logger, "and what it took off", m["preBolus"], 308);
        p.answerNext();
        ok &= check(logger, "sent: no pre-bolus waits", p.snapshot().preBolus, null);
        return ok;
    }

    // The X ends a waiting pre-bolus at once; Undo brings it back. Neither waits for the phone.
    (:test)
    function xEndsAndUndoBringsBack(logger as Logger) as Boolean {
        var p = quiet();
        p.startPreBolus(308, 5 * 60);
        var id = (p.preBolus as Array)[0];
        var view = new ActionsView();
        new PageDelegate(1, view).tap(332, 252);
        var e = view.opened as Ask;
        var ok = check(logger, "X sent", kinds(p), "endPreBolus ");
        ok &= check(logger, "for that pre-bolus", (p.asked[0] as Array)[1], id);
        ok &= check(logger, "Pre-bolus ended shows", e.kind, :ended);
        ok &= check(logger, "with Undo", e.hasButton(), true);
        ok &= check(logger, "it no longer shows", phone().snapshot().preBolus, null);
        e.retry();
        ok &= check(logger, "Undo sent", kinds(p), "endPreBolus undoEndPreBolus ");
        ok &= check(logger, "back to Actions", e.kind, :gone);
        ok &= check(logger, "it waits again", p.snapshot().preBolus != null, true);
        return ok;
    }

    // A pre-bolus stops showing 30 minutes after Sent to pump, even in a state that still names it.
    (:test)
    function preBolusLapses(logger as Logger) as Boolean {
        var p = quiet();
        p.startPreBolus(308, 29 * 60);
        var ok = check(logger, "at 29 minutes", p.snapshot().preBolus != null, true);
        p.startPreBolus(308, 30 * 60);
        ok &= check(logger, "at 30 minutes", p.snapshot().preBolus, null);
        return ok;
    }

    // Actions draws each pre-bolus look under 150 ms: waiting, and with the pump not connected.
    (:test)
    function preBolusActionsDraw(logger as Logger) as Boolean {
        var p = quiet();
        var bdc = (Graphics.createBufferedBitmap({:width => 454, :height => 454}).get() as Graphics.BufferedBitmap).getDc();
        var a = new ActionsView();
        p.startPreBolus(308, 12 * 60);
        a.onUpdate(bdc);
        var t0 = System.getTimer();
        a.onUpdate(bdc);
        var t = System.getTimer() - t0;
        p.pumpConnected = false;
        p.push();
        a.onUpdate(bdc);
        a.onHide();
        logger.debug("Actions with a pre-bolus waiting: " + t + " ms");
        return check(logger, "under 150 ms", t < 150, true);
    }
}

// Counts calls, for tests.
(:test)
class Counter {
    var n as Number = 0;
    function initialize() {}
    function add() as Void { n += 1; }
}
