import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;
import Toybox.Time;
import Toybox.WatchUi;

// Extended boluses (harmonichq/harmonic-diabetes#324): the row on the dose screen, the
// share and the time, and the bar that stops one. Every number is made up.
(:test)
module ExtendedTests {
    function check(logger as Logger, what as String, got as Object or Null, want as Object or Null) as Boolean {
        return Tests.check(logger, what, got, want);
    }

    // The dose screen for 45 g, 4.64 U with its correction.
    function meal(p as MadeUp) as DoseView {
        p.correction = 14;
        p.push();
        return HomeTests.quoted(p, :bolus, "45");
    }

    function running(p as MadeUp) as Void { p.extended = [200, 2320, 1200, Time.now().value() + 3600]; }

    // "50 2.32 2.32 2 h": the share, the parts and the time.
    function split(d as Dose) as String {
        return d.shareNow() + " " + Status.hundredths(d.partNow()) + " " + Status.hundredths(d.partLater()) + " " + d.time();
    }

    // Off each time, on in one tap at 50 % over 2 h, and what he sees is what is sent.
    (:test)
    function halfNowHalfLater(logger as Logger) as Boolean {
        var p = Tests.quiet();
        var v = meal(p);
        var ok = check(logger, "off", v.dose.extended(), false);
        ok &= check(logger, "nothing said", HomeTests.fact(v.dose), null);
        v.onUpdate(HomeTests.canvas());
        var d = new DoseDelegate(v);
        d.tap(227, 290);
        ok &= check(logger, "no line to tap", d.opened, null);
        d.tap(103, 144);
        ok &= check(logger, "on", split(v.dose), "50 2.32 2.32 2 h");
        ok &= check(logger, "both parts said", HomeTests.fact(v.dose), "2.32 now, 2.32 later ›");
        v.onUpdate(HomeTests.canvas());
        d.tap(227, 352);
        var m = HomeTests.last(p);
        ok &= check(logger, "a bolus", m["type"], "bolus");
        ok &= check(logger, "all of it", m["units"], 464);
        ok &= check(logger, "the part later", m["later"], 232);
        ok &= check(logger, "its time", m["minutes"], 120);
        p.answerNext();

        p = Tests.quiet();
        v = meal(p);
        ok &= check(logger, "off again on the next", v.dose.extended(), false);
        d = new DoseDelegate(v);
        d.tap(103, 144);
        d.tap(103, 144);
        d.tap(227, 352);
        m = HomeTests.last(p);
        ok &= check(logger, "off: the bolus as ever", m["units"], 464);
        ok &= check(logger, "with no part later", m.hasKey("later") || m.hasKey("minutes"), false);
        return ok;
    }

    // The line opens the share and the time; Done and Back go back to the same dose.
    (:test)
    function shareAndTime(logger as Logger) as Boolean {
        var p = Tests.quiet();
        var v = meal(p);
        var d = new DoseDelegate(v);
        d.tap(103, 144);
        d.tap(227, 290);
        var w = d.opened as SplitView;
        w.onUpdate(HomeTests.canvas());
        var t = new SplitDelegate(w);
        t.tap(362, 106);
        t.tap(362, 224);
        var ok = check(logger, "a step each", split(w.dose), "60 2.78 1.86 2.5 h");
        for (var i = 0; i < 20; i++) { t.tap(362, 106); t.tap(362, 224); }
        ok &= check(logger, "the most", split(w.dose), "90 4.18 0.46 8 h");
        w.onUpdate(HomeTests.canvas());
        for (var i = 0; i < 20; i++) { t.tap(92, 106); t.tap(92, 224); }
        ok &= check(logger, "the least", split(w.dose), "0 0.00 4.64 30 min");
        t.tap(227, 106);
        ok &= check(logger, "nothing between them", split(w.dose), "0 0.00 4.64 30 min");
        var n = p.sent.size();
        t.tap(227, 352);
        ok &= check(logger, "Done sends nothing", p.sent.size(), n);
        var back = t.opened as DoseView;
        ok &= check(logger, "and is back on the dose", split(back.dose), "0 0.00 4.64 30 min");
        back.onShow();
        new DoseDelegate(back).tap(227, 352);
        ok &= check(logger, "a second tap does not deliver", p.sent.size(), n);
        t = new SplitDelegate(openSplit(back.dose));
        t.onBack();
        ok &= check(logger, "Back too", (t.opened as DoseView).dose == v.dose, true);
        return ok;
    }

    // The pump gives nothing now, or 0.05 U and up: a share between is passed over.
    (:test)
    function sharesThePumpTakes(logger as Logger) as Boolean {
        Tests.quiet();
        var d = Tests.dose("4", 40);
        d.offersLater = true;
        d.toggleExtended();
        d.share = 10;
        var ok = check(logger, "0.04 U now is not", split(d), "20 0.08 0.32 2 h");
        ok &= check(logger, "under it is nothing", d.nextShare(false), 0);
        d.share = 0;
        ok &= check(logger, "and over nothing 20 %", d.nextShare(true), 20);
        ok &= check(logger, "none under", d.nextShare(false), null);
        d.minus();
        ok &= check(logger, "under 0.40 U it is off", d.extended() || d.canExtend(), false);
        ok &= check(logger, "and sent whole", d.request().more.hasKey("later"), false);
        return ok;
    }

    // One that starts while he chooses does not change the dose under his finger, through
    // the keypad and the share screen too. The next dose has the row dark.
    (:test)
    function oneThatStartsMeanwhile(logger as Logger) as Boolean {
        var p = Tests.quiet();
        var v = meal(p);
        new DoseDelegate(v).tap(103, 144);
        running(p);
        p.push();
        var t = new SplitDelegate(openSplit(v.dose));
        t.tap(227, 352);
        var pad = new PadDelegate(new PadView(:units, null, (t.opened as DoseView).dose));
        pad.tap(227, 410);
        new DoseDelegate(pad.opened as DoseView).tap(227, 352);
        var ok = check(logger, "still split", HomeTests.last(p)["later"], 232);

        p = Tests.quiet();
        running(p);
        v = meal(p);
        new DoseDelegate(v).tap(103, 144);
        ok &= check(logger, "not beside one that runs", v.dose.extended(), false);
        v.onUpdate(HomeTests.canvas());
        p.extended = null;
        p.push();
        new DoseDelegate(v).tap(103, 144);
        ok &= check(logger, "nor once that ended", v.dose.extended(), false);
        return ok;
    }

    // The split shows whenever Deliver can be tapped, over a warning he has seen; what
    // keeps Deliver dark comes first.
    (:test)
    function theSplitIsAlwaysSeen(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.reading = "low";
        var v = meal(p);
        var ok = check(logger, "first the warning", HomeTests.fact(v.dose), "Below 70");
        new DoseDelegate(v).tap(103, 144);
        ok &= check(logger, "then the split", HomeTests.fact(v.dose), "2.32 now, 2.32 later ›");
        p.pumpConnected = false;
        p.push();
        ok &= check(logger, "no pump", HomeTests.fact(v.dose), "Pump not connected");
        ok &= check(logger, "Deliver is dark", v.dose.ready(phone().snapshot()), false);
        var d = new DoseDelegate(v);
        d.tap(227, 290);
        ok &= check(logger, "the line still opens it", d.opened instanceof SplitView, true);
        return ok;
    }

    // Only a plain bolus, and only with a phone that takes one: an older one would give all
    // of it at once.
    (:test)
    function whereItIsOffered(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.takesLater = false;
        var v = meal(p);
        var ok = check(logger, "older phone: two rows", v.rows().size(), 2);
        new DoseDelegate(v).tap(103, 144);
        ok &= check(logger, "nothing to turn on", v.dose.extended(), false);
        p = Tests.quiet();
        p.startPreBolus(308, 60);
        v = meal(p);
        ok &= check(logger, "a Finish", v.dose.job, :finish);
        ok &= check(logger, "has none", v.dose.offersLater, false);
        ok &= check(logger, "nor a pre-bolus", HomeTests.quoted(Tests.quiet(), :bolus, "45").dose.offersLater && !Dose.quoted(:preBolus, new Entry(), new Answer("q", "")).offersLater, true);
        return ok;
    }

    // Try again after Not sent sends the same split as a new bolus.
    (:test)
    function triedAgain(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.deliverOutcome = "notSent";
        var v = meal(p);
        v.dose.toggleExtended();
        var a = v.dose.request();
        a.start();
        var first = HomeTests.last(p)["id"];
        p.answerNext();
        a.retry();
        var m = HomeTests.last(p);
        var ok = check(logger, "the same split", [m["units"], m["later"], m["minutes"]].toString(), [464, 232, 120].toString());
        ok &= check(logger, "a new bolus", first.equals(m["id"]), false);
        return ok;
    }

    // With nothing now the phone's state never names it once it is sent, so Sent ends it here.
    (:test)
    function nothingNow(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.namesBolus = false;
        var v = meal(p);
        v.dose.toggleExtended();
        v.dose.share = 0;
        var a = v.dose.request();
        a.start();
        var ok = check(logger, "on its way", bolusOffered(), false);
        p.answerNext();
        ok &= check(logger, "Sent", a.kind, :sent);
        ok &= check(logger, "home has nothing to check", phone().snapshot().bolus, null);
        ok &= check(logger, "Bolus is offered", bolusOffered(), true);
        return ok;
    }

    // The bar says what is to come, its X stops it in one tap, and nothing else on it acts.
    (:test)
    function xStopsIt(logger as Logger) as Boolean {
        var p = Tests.quiet();
        running(p);
        p.push();
        var v = new HomeView();
        v.onUpdate(HomeTests.canvas());
        v.onUpdate(HomeTests.canvas());
        var n = p.sent.size();
        new HomeDelegate(v).tap(200, 303);
        var ok = check(logger, "its words do nothing", v.opened == null && p.sent.size() == n, true);
        ok &= check(logger, "Bolus is offered", bolusOffered(), true);
        HomeTests.cross(v);
        var m = HomeTests.last(p);
        ok &= check(logger, "stopped", m["type"], "stopExtended");
        ok &= check(logger, "by the pump's number", [m["bolus"], m["atOnce"]].toString(), [200, 2320].toString());
        var a = v.opened as Ask;
        var r = new ResultView(a);
        ok &= check(logger, "Canceling", a.waiting() && r.amount().equals("1.20 U"), true);
        r.onUpdate(HomeTests.canvas());
        a.tick(System.getTimer() + 30000);
        ok &= check(logger, "it asks nothing meanwhile", HomeTests.last(p)["type"], "stopExtended");
        p.answerNext();
        ok &= check(logger, "Stopped", a.kind, :stopped);
        ok &= check(logger, "what it gave", a.delivered, 3440);
        ok &= check(logger, "closes by itself", a.closes() && !a.hasButton(), true);
        ok &= check(logger, "its bar is gone", HomeView.bar(phone().snapshot()), null);
        r.onUpdate(HomeTests.canvas());
        return ok;
    }

    // The X of a bar over it never stops it: not a second tap, before or after home is drawn
    // again, and not one tap whose bar goes while its X shows held.
    (:test)
    function xOfTheBarBefore(logger as Logger) as Boolean {
        var p = Tests.quiet();
        running(p);
        p.suggest("s1", "r1", 30);
        p.push();
        var v = new HomeView();
        HomeTests.seen(v);
        var d = new HomeDelegate(v);
        d.touch(363, 303);
        d.touch(363, 303);
        d.flash.done();
        var ok = check(logger, "twice at once, it is put away", HomeTests.last(p)["type"], "dismiss");
        ok &= check(logger, "and nothing opens", v.opened, null);
        HomeTests.seen(v);
        ok &= check(logger, "the bar is the extended one's", v.shown instanceof Extended, true);
        d.touch(363, 303);
        d.flash.done();
        ok &= check(logger, "again as it comes up", HomeTests.last(p)["type"], "dismiss");
        v.since -= 1000;
        d.touch(363, 303);
        d.flash.done();
        ok &= check(logger, "a tap on its own X stops it", HomeTests.last(p)["type"], "stopExtended");

        p = Tests.quiet();
        running(p);
        p.need("c1", "r1", 5, 22);
        p.push();
        v = new HomeView();
        HomeTests.seen(v);
        d = new HomeDelegate(v);
        var n = p.sent.size();
        d.touch(363, 303);
        p.carbsNeeded = null;
        p.push();
        HomeTests.seen(v);
        v.since -= 1000;   // whatever the held look took
        d.flash.done();
        ok &= check(logger, "gone while held, the tap does nothing", v.opened == null && p.sent.size() == n, true);
        return ok;
    }

    // No answer never says Stopped. Try again sends the same stop anew, though the state no
    // longer has it, and never a bolus.
    (:test)
    function stopNotAnswered(logger as Logger) as Boolean {
        var p = Tests.quiet();
        running(p);
        p.push();
        var v = new HomeView();
        HomeTests.cross(v);
        var a = v.opened as Ask;
        var first = HomeTests.last(p)["id"];
        a.tick(System.getTimer() + WAIT_MS + 1000);
        var ok = check(logger, "may still be running", a.kind, :cancelNoAnswer);
        new ResultView(a).onUpdate(HomeTests.canvas());
        p.extended = null;
        p.push();
        a.retry();
        var m = HomeTests.last(p);
        ok &= check(logger, "a stop again", m["type"], "stopExtended");
        ok &= check(logger, "of the same one", m["bolus"], 200);
        ok &= check(logger, "as a new request", first.equals(m["id"]), false);
        ok &= check(logger, "Canceling", a.kind, :stopping);
        p.answerNext();   // the first one's, too late
        ok &= check(logger, "not the late answer", a.kind, :stopping);
        p.stopGives = null;
        p.answerNext();
        ok &= check(logger, "Stopped", a.kind == :stopped && a.delivered == null, true);
        new ResultView(a).onUpdate(HomeTests.canvas());

        p = Tests.quiet();
        running(p);
        p.push();
        p.fails = true;
        v = new HomeView();
        HomeTests.cross(v);
        p.answerNext();
        ok &= check(logger, "phone not reached", (v.opened as Ask).kind, :cancelNoAnswer);
        return ok;
    }

    // What else asks for the bar comes first, and there is none that could not be stopped
    // or that the watch only remembers.
    (:test)
    function whenTheBarShows(logger as Logger) as Boolean {
        var p = Tests.quiet();
        running(p);
        var s = p.snapshot();
        var ok = check(logger, "it runs", HomeView.bar(s) instanceof Extended, true);
        p.startPreBolus(308, 60);
        ok &= check(logger, "a pre-bolus first", HomeView.bar(p.snapshot()) instanceof PreBolus, true);
        p.preBolus = null;
        p.suggest("s1", "r1", 30);
        ok &= check(logger, "a suggested bolus first", HomeView.bar(p.snapshot()) instanceof Suggestion, true);
        p.suggestion = null;
        p.pumpConnected = false;
        ok &= check(logger, "no pump", HomeView.bar(p.snapshot()), null);
        p.pumpConnected = true;
        p.extended = [200, 2320, 1200, Time.now().value() - 16 * 60];
        ok &= check(logger, "long over", HomeView.bar(p.snapshot()), null);
        running(p);
        p.push();
        var again = new Phone(new MadeUp()).snapshot();
        ok &= check(logger, "a saved state's", again.extended == null && !again.takesLater, true);
        var m = p.state();
        m["now"] = (m["now"] as Number) + 1;
        m["extended"] = {"bolus" => "200"};
        p.deliver(m);
        s = phone().snapshot();
        ok &= check(logger, "malformed, it is dropped alone", s.extended == null && s.readings.size() > 0, true);
        return ok;
    }
}
