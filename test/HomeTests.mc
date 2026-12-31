import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;
import Toybox.Time;
import Toybox.WatchUi;

// The one-screen watch app: the forecast, what Harmonic asks, Correction and telling him
// (system spec: One screen). Every reading here is made up.
(:test)
module HomeTests {
    function check(logger as Logger, what as String, got as Object or Null, want as Object or Null) as Boolean {
        return Tests.check(logger, what, got, want);
    }

    function canvas() as Graphics.Dc {
        return (Graphics.createBufferedBitmap({:width => 454, :height => 454}).get() as Graphics.BufferedBitmap).getDc();
    }

    // One tap on the X of the bar, which has been on screen for a while.
    function cross(v as HomeView) as Void {
        seen(v);
        v.since -= 1000;
        var d = new HomeDelegate(v);
        d.touch(363, 303);
        d.flash.done();
    }

    // Draws home whole: the chart comes at the second draw.
    function seen(v as HomeView) as Void {
        v.onUpdate(canvas());
        v.onUpdate(canvas());
        v.onHide();
    }

    function last(p as MadeUp) as Dictionary { return p.sent[p.sent.size() - 1] as Dictionary; }

    // What the line under a dose says.
    function fact(d as Dose) as String or Null {
        var f = d.fact(phone().snapshot());
        return f == null ? null : f[0];
    }

    // The dose screen a tap on the bar opens.
    function openBar() as DoseView {
        var v = new HomeView();
        new HomeDelegate(v).tap(200, 303);
        return v.opened as DoseView;
    }

    // The dose screen Next opens for these carbs.
    function quoted(p as MadeUp, kind as Symbol, keys as String) as DoseView {
        var pad = new PadDelegate(new PadView(kind, Tests.typed(keys), null));
        pad.tap(227, 410);
        var r = pad.opened as ResultView;
        r.onShow();
        p.answerNext();
        return r.next as DoseView;
    }

    // What the phone forecasts and asks shows, and each goes 10 minutes after its reading.
    (:test)
    function asksShowTenMinutes(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.forecasts(121);
        p.suggest("s1", "r1", 30);
        p.need("c1", "r2", 5, 25);
        var s = p.snapshot();
        var ok = check(logger, "forecast", (s.forecast as Forecast).lowest, 121);
        ok &= check(logger, "suggestion", (s.suggestion as Suggestion).needed, 64);
        ok &= check(logger, "carbs needed", (s.carbsNeeded as CarbsNeeded).lowIn, 25);
        ok &= check(logger, "carbs on board", new Status(s).carbsText(), "12");
        ok &= check(logger, "carbs needed stands first", HomeView.bar(s) == s.carbsNeeded, true);
        var old = Time.now().value() - 601;
        (p.forecast as Dictionary).put("at", old);
        (p.suggestion as Dictionary).put("at", old);
        (p.carbsNeeded as Dictionary).put("at", old);
        s = p.snapshot();
        ok &= check(logger, "no old forecast", s.forecast, null);
        ok &= check(logger, "nor suggestion", s.suggestion, null);
        ok &= check(logger, "nor carbs needed", s.carbsNeeded, null);
        return ok;
    }

    // A new field that is malformed is dropped alone; the reading beside it still shows.
    (:test)
    function malformedAskDroppedAlone(logger as Logger) as Boolean {
        var p = Tests.quiet();
        var ok = true;
        var names = ["forecast", "suggestion", "carbsNeeded", "carbsOnBoard"];
        for (var i = 0; i < names.size(); i++) {
            p.forecasts(121);
            p.suggest("s1", "r1", 30);
            p.need("c1", "r2", 5, 25);
            var m = p.state();
            m["now"] = (m["now"] as Number) + 1 + i;
            m[names[i]] = {"id" => 5, "line" => ["x"], "at" => "now"};
            p.deliver(m);
            var s = phone().snapshot();
            var got = [s.forecast, s.suggestion, s.carbsNeeded, s.carbs];
            for (var k = 0; k < 4; k++) { ok &= check(logger, names[i] + " broken: " + names[k], got[k] != null, k != i); }
            ok &= check(logger, "the reading", new Status(s).value(), 142);
        }
        return ok;
    }

    // With an older phone the app shows glucose, boluses and logs carbs, and offers no
    // Correction.
    (:test)
    function olderPhone(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.older = true;
        var s = p.snapshot();
        var ok = check(logger, "no carbs on board", new Status(s).carbsText(), "–");
        ok &= check(logger, "nothing asked", HomeView.bar(s), null);
        ok &= check(logger, "Bolus", bolusOffered(), true);
        var v = quoted(p, :bolus, "45");
        ok &= check(logger, "the dose", v.dose.amount(), 450);
        new DoseDelegate(v).tap(227, 129);
        ok &= check(logger, "no Correction to turn off", v.dose.correction, false);
        ok &= check(logger, "nothing wrong with it", fact(v.dose), null);
        v.onUpdate(canvas());
        new DoseDelegate(v).tap(227, 352);
        ok &= check(logger, "delivered", last(p)["type"], "bolus");
        return ok;
    }

    // Suggested: its bar opens the dose, Deliver sends it by its id, as adjusted.
    (:test)
    function suggestedBolus(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.suggest("s1", "r1", 30);
        p.push();
        var v = openBar();
        var ok = check(logger, "as suggested", v.dose.amount(), 30);
        ok &= check(logger, "its reason", fact(v.dose), "of 0.64 U needed");
        v.onUpdate(canvas());
        var d = new DoseDelegate(v);
        d.tap(382, 222);
        ok &= check(logger, "adjusted", fact(v.dose), "+0.10, of 0.64 U needed");
        d.tap(227, 352);
        var m = last(p);
        ok &= check(logger, "sent as its own type", m["type"], "deliver");
        ok &= check(logger, "by its id", m["suggestionId"], "s1");
        ok &= check(logger, "as adjusted", m["units"], 40);
        ok &= check(logger, "gone from home while it goes out", phone().snapshot().suggestion, null);
        ok &= check(logger, "which can check it", (phone().snapshot().bolus as Bolus).id, m["id"]);
        return ok;
    }

    // A new reading's id is used only for the same run and the same amount. When the
    // amount has changed, the phone refuses it: Not sent, with no Try again.
    (:test)
    function replacedSuggestionNotSent(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.suggest("s1", "r1", 30);
        p.push();
        var v = openBar();
        p.suggest("s2", "r1", 30);
        p.push();
        var a = v.dose.request();
        a.start();
        var ok = check(logger, "the same amount: the new id", last(p)["suggestionId"], "s2");

        p = Tests.quiet();
        p.suggest("s1", "r1", 30);
        p.push();
        v = openBar();
        p.suggest("s2", "r1", 45);
        p.push();
        ok &= check(logger, "the screen keeps what it showed", v.dose.amount(), 30);
        a = v.dose.request();
        a.start();
        ok &= check(logger, "another amount: the id he saw", last(p)["suggestionId"], "s1");
        p.answerNext();
        ok &= check(logger, "Not sent", a.kind, :notSent);
        ok &= check(logger, "without Try again", a.hasButton(), false);
        ok &= check(logger, "and it stays", a.closes(), false);
        var n = p.sent.size();
        a.retry();
        ok &= check(logger, "a tap sends nothing", p.sent.size(), n);
        ok &= check(logger, "Bolus is offered again", bolusOffered(), true);
        return ok;
    }

    // Not sent for any other reason: Try again sends the same suggestion as a new request.
    (:test)
    function suggestionTriedAgain(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.deliverOutcome = "notSent";
        p.suggest("s1", "r1", 30);
        p.push();
        var a = openBar().dose.request();
        a.start();
        var first = last(p)["id"];
        p.answerNext();
        var ok = check(logger, "Try again", a.kind == :notSent && a.hasButton(), true);
        a.retry();
        ok &= check(logger, "the suggestion again", last(p)["suggestionId"], "s1");
        ok &= check(logger, "a new request", first.equals(last(p)["id"]), false);
        return ok;
    }

    // Nothing is suggested while a bolus runs, a pre-bolus waits or the pump is away.
    // Carbs needed is never held back.
    (:test)
    function whatHoldsAsksBack(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.forecasts(121);
        p.suggest("s1", "r1", 30);
        p.need("c1", "r2", 5, 25);
        p.startBolus(450, 45, "sent");
        var s = p.snapshot();
        var ok = check(logger, "bolus running: no suggestion", s.suggestion, null);
        ok &= check(logger, "no forecast", s.forecast, null);
        ok &= check(logger, "carbs needed", s.carbsNeeded != null, true);
        p.setOutcome("canceled");
        p.startPreBolus(308, 60);
        s = p.snapshot();
        ok &= check(logger, "pre-bolus waiting: no suggestion", s.suggestion, null);
        ok &= check(logger, "no forecast either", s.forecast, null);
        p.preBolus = null;
        p.pumpConnected = false;
        s = p.snapshot();
        ok &= check(logger, "pump away: no suggestion", s.suggestion, null);
        ok &= check(logger, "carbs needed still", s.carbsNeeded != null, true);
        return ok;
    }

    // Carbs needed: adjusted by a gram or typed, logged by its id, and then it asks no more.
    (:test)
    function carbsNeededLogged(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.need("c1", "r2", 5, 25);
        p.push();
        var v = openBar();
        v.onUpdate(canvas());
        var ok = check(logger, "nothing said until adjusted", fact(v.dose), null);
        var d = new DoseDelegate(v);
        d.tap(382, 222);
        ok &= check(logger, "a gram more", fact(v.dose), "Adjusted +1 g");
        d.tap(227, 222);
        var pv = new PadView(:needed, null, v.dose);
        ok &= check(logger, "the keypad has the grams", pv.entry.text(), "6 g");
        var pad = new PadDelegate(pv);
        pad.tap(115, 135);
        pad.tap(227, 205);
        ok &= check(logger, "typed over", pv.entry.text(), "15 g");
        pv.onUpdate(canvas());
        pad.tap(227, 410);
        var m = last(p);
        ok &= check(logger, "logged as its own type", m["type"], "logNeeded");
        ok &= check(logger, "by its id", m["carbsNeededId"], "c1");
        ok &= check(logger, "as typed", m["grams"], 15);
        p.answerNext();
        ok &= check(logger, "Logged", (pad.opened as ResultView).ask.kind, :logged);
        ok &= check(logger, "it asks no more", phone().snapshot().carbsNeeded, null);

        p = Tests.quiet();
        p.need("c1", "r3", 5, 25);
        p.push();
        pv = new PadView(:needed, null, openBar().dose);
        var keys = "999+999".toCharArray();
        for (var i = 0; i < keys.size(); i++) { pv.entry.press(keys[i].toString()); }
        pad = new PadDelegate(pv);
        pad.tap(227, 410);
        ok &= check(logger, "what is typed is what is logged", last(p)["grams"], 1998);

        p = Tests.quiet();
        p.need("c1", "r3", 5, 0);
        p.push();
        v = openBar();
        p.needsGone = true;
        var a = v.dose.request();
        a.start();
        p.answerNext();
        ok &= check(logger, "over by then: Not logged", a.kind, :notLogged);
        ok &= check(logger, "without Try again", a.hasButton(), false);
        return ok;
    }

    // The X puts a run away at once, and a new run asks again.
    (:test)
    function xDismisses(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.suggest("s1", "r1", 30);
        p.push();
        var v = new HomeView();
        cross(v);
        var m = last(p);
        var ok = check(logger, "dismissed", m["type"], "dismiss");
        ok &= check(logger, "by id", m["suggestionId"], "s1");
        ok &= check(logger, "and run", m["run"], "r1");
        ok &= check(logger, "nothing opens", v.opened, null);
        p.suggest("s2", "r1", 30);
        ok &= check(logger, "gone at the next reading too", p.snapshot().suggestion, null);
        p.suggest("s3", "r9", 30);
        ok &= check(logger, "a new run asks", p.snapshot().suggestion != null, true);
        return ok;
    }

    // Correction is on as the screen opens. Off takes the phone's other dose; a dose he
    // made his own stays his.
    (:test)
    function correctionOff(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.correction = 14;
        p.push();
        var v = quoted(p, :bolus, "45");
        var d = new DoseDelegate(v);
        var ok = check(logger, "on", v.dose.correction && v.dose.amount() == 464, true);
        v.onUpdate(canvas());
        d.tap(227, 106);
        ok &= check(logger, "off", !v.dose.correction && v.dose.amount() == 450, true);
        v.onUpdate(canvas());
        d.tap(227, 106);
        d.tap(382, 222);
        ok &= check(logger, "adjusted", fact(v.dose), "Adjusted +0.10 U");
        d.tap(227, 106);
        ok &= check(logger, "his dose stays", v.dose.amount(), 474);
        return ok;
    }

    // A dose he typed stays his, even one that is the same as the phone's.
    (:test)
    function typedDoseStays(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.correction = 14;
        p.push();
        var d = quoted(p, :bolus, "45").dose;
        d.type(450);
        d.toggle();
        d.toggle();
        var ok = check(logger, "typed", d.amount(), 450);
        d = quoted(p, :bolus, "45").dose;
        var pad = new PadDelegate(new PadView(:units, null, d));
        pad.tap(227, 410);
        d.toggle();
        ok &= check(logger, "Done with nothing typed is still the phone's", d.amount(), 450);
        return ok;
    }

    // A bolus checked from the home screen may have been a suggested one that is over:
    // Not sent there has no Try again, so it cannot go out as a plain bolus.
    (:test)
    function checkedFromHomeNotResent(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.checkOutcome = "notSent";
        p.suggest("s1", "r1", 30);
        p.push();
        var a = openBar().dose.request();
        p.fails = true;
        a.start();
        p.answerNext();
        p.fails = false;
        var ok = check(logger, "no answer", a.kind, :noAnswer);
        var v = new HomeView();
        new HomeDelegate(v).tap(143, 364);
        var c = v.opened as Ask;
        c.start();
        ok &= check(logger, "Check", last(p)["type"], "check");
        p.answerNext();
        ok &= check(logger, "Not sent", c.kind, :notSent);
        ok &= check(logger, "without Try again", c.hasButton(), false);
        var n = p.sent.size();
        c.retry();
        ok &= check(logger, "nothing sent", p.sent.size(), n);
        return ok;
    }

    // Log carbs on Carbs needed takes no tap in its first half second, nor does Try again
    // after Not sent.
    (:test)
    function otherButtonsWaitToo(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.need("c1", "r2", 5, 25);
        p.push();
        var v = openBar();
        v.onShow();
        var n = p.sent.size();
        new DoseDelegate(v).tap(227, 352);
        var ok = check(logger, "Log carbs", p.sent.size(), n);
        p.deliverOutcome = "notSent";
        var a = Tests.dose("45", 450).request();
        var r = new ResultView(a);
        a.start();
        r.onShow();
        p.answerNext();
        ok &= check(logger, "Not sent", a.kind, :notSent);
        n = p.sent.size();
        new ResultDelegate(r).tap(227, 352);
        ok &= check(logger, "Try again", p.sent.size(), n);
        r.onHide();
        return ok;
    }

    // Below 70 with Correction off, the red line says how much was not taken off.
    (:test)
    function lowWithCorrectionOff(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.reading = "low";
        p.correction = -221;
        p.push();
        var v = quoted(p, :bolus, "45");
        var ok = check(logger, "on", fact(v.dose), "Below 70");
        ok &= check(logger, "less", v.dose.amount(), 229);
        new DoseDelegate(v).tap(227, 106);
        ok &= check(logger, "off", fact(v.dose), "Below 70, 2.21 U not taken off");
        ok &= check(logger, "whole", v.dose.amount(), 450);
        return ok;
    }

    // With no reading Correction is off and takes no tap, and there is no pre-bolus.
    (:test)
    function noReadingNoCorrection(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.reading = "none";
        p.correction = 14;
        p.push();
        var v = quoted(p, :bolus, "45");
        new DoseDelegate(v).tap(227, 106);
        var ok = check(logger, "off", v.dose.correction, false);
        ok &= check(logger, "carbs alone", v.dose.amount(), 450);
        ok &= check(logger, "said", fact(v.dose), "No reading");
        ok &= check(logger, "he may still deliver", v.dose.ready(phone().snapshot()), true);
        var pad = new PadDelegate(new PadView(:bolus, new Entry(), null));
        pad.tap(227, 72);
        ok &= check(logger, "Pre-bolus takes no tap", pad.opened, null);
        return ok;
    }

    // A Finish sends what its pre-bolus took off with Correction as he left it.
    (:test)
    function finishWithCorrectionOff(logger as Logger) as Boolean {
        Tests.quiet();
        var q = new Answer("q", "");
        q.hundredths = 362;
        q.forCarbs = 450;
        q.correction = 0;
        q.preBolusId = "p1";
        q.preBolus = 88;
        q.offUnits = 142;
        q.offPreBolus = 308;
        var d = Dose.quoted(:finish, Tests.typed("45"), q);
        var ok = check(logger, "on", d.request().more["preBolus"], 88);
        d.toggle();
        ok &= check(logger, "off", d.request().more["preBolus"], 308);
        ok &= check(logger, "its dose", d.request().hundredths, 142);
        return ok;
    }

    // The dose typed: the decimal point where + is, and nothing over 25 U.
    (:test)
    function unitsTyped(logger as Logger) as Boolean {
        Tests.quiet();
        var d = Tests.dose("45", 450);
        var v = new PadView(:units, null, d);
        var pad = new PadDelegate(v);
        var ok = check(logger, "the dose on screen", v.entry.text(), "4.50 U");
        pad.tap(339, 205);
        pad.tap(115, 340);
        pad.tap(227, 135);
        pad.tap(227, 205);
        pad.tap(227, 205);
        ok &= check(logger, "two decimals", v.entry.text(), "6.25 U");
        v.onUpdate(canvas());
        pad.tap(227, 410);
        ok &= check(logger, "Done", d.amount(), 625);
        ok &= check(logger, "back on the dose", pad.opened instanceof DoseView, true);

        v = new PadView(:units, null, d);
        pad = new PadDelegate(v);
        pad.tap(339, 205);
        pad.tap(227, 135);
        v.onUpdate(canvas());
        pad.tap(227, 410);
        ok &= check(logger, "62 U is not taken", pad.opened, null);
        ok &= check(logger, "Back leaves the dose", pad.onBack() && d.amount() == 625, true);
        return ok;
    }

    // Opened on a saved state, the app does not say the pump is away before the phone has
    // had time to answer. What was asked can be opened, and its button is dark until then.
    (:test)
    function opensOnWhatWasAsked(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.suggest("s1", "r1", 30);
        p.push();
        var q = new MadeUp();
        q.suggest("s1", "r1", 30);
        app().phone = new Phone(q);
        phone().refresh();
        var s = phone().snapshot();
        var ok = check(logger, "the last bolus", (HomeView.bolusLine(s) as Array)[0], "Bolus 3.20 U, 40m ago");
        ok &= check(logger, "Bolus dark", bolusOffered(), false);
        var v = openBar();
        ok &= check(logger, "it opens", v.dose.amount(), 30);
        ok &= check(logger, "its button dark", v.dose.ready(s), false);
        new DoseDelegate(v).tap(227, 352);
        ok &= check(logger, "nothing sent", last(q)["type"], "refresh");
        q.push();
        ok &= check(logger, "lit once the phone answers", v.dose.ready(phone().snapshot()), true);
        // The phone cannot be reached: now it says so.
        app().phone = new Phone(q);
        q.fails = true;
        phone().refresh();
        phone().unsent(last(q)["id"] as String);
        ok &= check(logger, "no phone", (HomeView.bolusLine(phone().snapshot()) as Array)[0], "Pump not connected");
        return ok;
    }

    // Deliver takes no tap in its screen's first half second.
    (:test)
    function doubleTapDoesNotDeliver(logger as Logger) as Boolean {
        var p = Tests.quiet();
        var v = quoted(p, :bolus, "45");
        v.onShow();
        var n = p.sent.size();
        new DoseDelegate(v).tap(227, 352);
        return check(logger, "nothing sent", p.sent.size(), n);
    }

    // The phone's notification tells him, so the app says it posts none, and sends
    // nothing about a new one.
    (:test)
    function phoneTellsHim(logger as Logger) as Boolean {
        var p = Tests.quiet();
        phone().refresh();
        var ok = check(logger, "the phone's is copied", last(p)["posts"], false);
        var n = p.sent.size();
        p.suggest("s1", "r1", 30);
        p.need("c1", "r2", 5, 25);
        p.push();
        ok &= check(logger, "nothing sent", p.sent.size(), n);
        return ok;
    }

    // The words of what is asked.
    (:test)
    function askedWords(logger as Logger) as Boolean {
        var ok = check(logger, "suggested", Asks.title(new Suggestion("s", "r", 0, 30, 164, 64, 110)), "Suggested 0.30 U");
        ok &= check(logger, "carbs", Asks.title(new CarbsNeeded("c", "r", 0, 5, 38, 25)), "Carbs needed 5 g");
        return ok;
    }

    // Open on the phone's notification shows what stands now; with nothing standing, home.
    // It sends or logs nothing, and a saved state does not open it again.
    (:test)
    function opensWhatIsAsked(logger as Logger) as Boolean {
        var p = Tests.quiet();
        app().wanted = null;
        p.suggest("s2", "r1", 45);
        p.push();
        var ok = check(logger, "a state alone opens nothing", app().wanted, null);
        var n = p.sent.size();
        p.open = "suggestion";
        p.push();
        var v = new HomeView();
        v.openWanted();
        ok &= check(logger, "Open shows today's amount", (v.opened as DoseView).dose.amount(), 45);
        ok &= check(logger, "and sends nothing", p.sent.size(), n);
        app().phone = new Phone(p);
        ok &= check(logger, "once, not from the saved state", app().wanted, null);
        p.open = "carbsNeeded";
        p.push();
        v = new HomeView();
        v.openWanted();
        ok &= check(logger, "nothing standing: home", v.opened, null);
        p.need("c1", "r2", 5, 25);
        p.open = "carbsNeeded";
        p.push();
        v = new HomeView();
        v.openWanted();
        ok &= check(logger, "Open shows the carbs", (v.opened as DoseView).dose.amount(), 5);
        p.open = "carbsNeeded";
        p.push();
        ok &= check(logger, "asked with a screen open: kept", (v.opened as DoseView).dose.amount(), 5);
        v.onShow();
        ok &= check(logger, "and not opened again after Back", app().wanted, null);
        p.open = "carbsNeeded";
        p.push();
        v.onShow();
        ok &= check(logger, "asked before home shows: opened", app().wanted, "carbsNeeded");
        app().wanted = null;
        p.open = "other";
        p.push();
        ok &= check(logger, "a word it does not know opens nothing", app().wanted, null);
        return ok;
    }

    // Every look of the home screen draws, and a redraw takes under 150 ms.
    (:test)
    function homeLooksDraw(logger as Logger) as Boolean {
        var ok = true;
        var dc = canvas();
        var looks = ["plain", "suggested", "needed", "low", "running", "waiting", "away", "old", "none"];
        for (var i = 0; i < looks.size(); i++) {
            var p = Tests.quiet();
            var l = looks[i];
            if (l.equals("low") || l.equals("old") || l.equals("none")) { p.reading = l; }
            p.forecasts(l.equals("low") ? 38 : l.equals("needed") ? 53 : 121);
            if (l.equals("suggested")) { p.suggest("s", "r", 30); }
            if (l.equals("needed") || l.equals("low")) { p.need("c", "r", 5, l.equals("low") ? 0 : 25); }
            if (l.equals("running")) { p.startBolus(450, 45, "sent"); }
            if (l.equals("waiting")) { p.startPreBolus(308, 60); }
            if (l.equals("away")) { p.pumpConnected = false; }
            p.push();
            var v = new HomeView();
            v.onUpdate(dc);
            v.onUpdate(dc);
            var t0 = Toybox.System.getTimer();
            v.onUpdate(dc);
            var t = Toybox.System.getTimer() - t0;
            v.onHide();
            logger.debug("Home, " + l + ": " + t + " ms");
            ok &= check(logger, l + " under 150 ms", t < 150, true);
        }
        return ok;
    }

    var shown as PadView or Null = null;   // the keypad logPad opened

    // Log carbs opened with these candies on the phone, or none for null.
    function logPad(p as MadeUp, candies as Array or Null) as PadDelegate {
        p.candies = candies;
        p.push();
        var v = new PadView(:log, new Entry(), null);
        v.onUpdate(canvas());
        shown = v;
        return new PadDelegate(v);
    }

    function press(d as PadDelegate, keys as String) as Void {
        var chars = keys.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            var k = KEYS.find(chars[i].toString()) as Number;
            d.tap(KEY_CX[k % 3] as Number, keyTop(k / 3) + 30);
        }
    }

    const CANDIES = [["sk", "Skittles", 900], ["st", "Starburst", 4000]];

    // A count is logged as the grams on the bar, with which candy and how many.
    (:test)
    function candyCounted(logger as Logger) as Boolean {
        var ok = true;
        var typed = ["12", "8+4"];
        for (var i = 0; i < 2; i++) {
            var p = Tests.quiet();
            var d = logPad(p, CANDIES);
            d.tap(227, 410);
            ok &= check(logger, "nothing typed: Log is dark", d.opened, null);
            press(d, typed[i]);
            d.tap(227, 410);
            var m = last(p);
            ok &= check(logger, "grams", m["grams"], 11);
            ok &= check(logger, "candy", m["candy"], "sk");
            ok &= check(logger, "count", m["count"], 12);
            p.answerNext();
            var pv = d.opened as ResultView;
            pv.onUpdate(canvas());
            ok &= check(logger, "Logged", pv.ask.kind, :logged);
        }
        return ok;
    }

    // Try again after Not logged sends the same candy again, under a new id.
    (:test)
    function candyTriedAgain(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.logOutcome = "notLogged";
        var d = logPad(p, CANDIES);
        press(d, "12");
        d.tap(227, 410);
        var first = last(p);
        p.answerNext();
        (d.opened as ResultView).ask.retry();
        var again = last(p);
        var ok = check(logger, "a new id", again["id"].equals(first["id"]), false);
        ok &= check(logger, "the same", [again["grams"], again["candy"], again["count"]].toString(), [11, "sk", 12].toString());
        return ok;
    }

    // No answer in time: Try again is the same request, which the phone logs once.
    (:test)
    function lostAnswerTriedAgain(logger as Logger) as Boolean {
        var p = Tests.quiet();
        var d = logPad(p, CANDIES);
        press(d, "12");
        d.tap(227, 410);
        var a = (d.opened as ResultView).ask;
        var first = last(p);
        first.put("sentAt", 1);   // each message is its own, so this one's time stays
        a.tick(System.getTimer() + 71000);
        var ok = check(logger, "Not logged", a.kind, :notLogged);
        a.retry();
        var again = last(p);
        ok &= check(logger, "the same id", again["id"], first["id"]);
        ok &= check(logger, "sent now", (again["sentAt"] as Number) > 1, true);
        ok &= check(logger, "the same", [again["type"], again["grams"], again["candy"], again["count"]].toString(), ["carbs", 11, "sk", 12].toString());
        a.tick(System.getTimer() + 71000);
        a.retry();
        ok &= check(logger, "lost twice", last(p)["id"], first["id"]);
        p.answerNext();   // the first one's answer, late
        ok &= check(logger, "Logged", a.kind, :logged);
        return ok;
    }

    // The phone's own Not logged is what it says for that id from then on, so the next has a new one.
    (:test)
    function refusedAfterLostAnswer(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.logOutcome = "notLogged";
        var a = new Ask(:logging);
        a.grams = 15;
        a.start();
        var first = last(p)["id"];
        a.tick(System.getTimer() + 71000);
        a.retry();
        p.answerNext();
        var ok = check(logger, "Not logged", a.kind, :notLogged);
        a.retry();
        ok &= check(logger, "a new id", last(p)["id"].equals(first), false);
        return ok;
    }

    (:test)
    function neededLostAnswer(logger as Logger) as Boolean {
        var p = Tests.quiet();
        p.need("c1", "r2", 5, 25);
        p.push();
        var a = openBar().dose.request();
        a.start();
        var first = last(p)["id"];
        a.tick(System.getTimer() + 71000);
        a.retry();
        var m = last(p);
        var ok = check(logger, "the same request", [m["type"], m["id"], m["carbsNeededId"], m["grams"]].toString(), ["logNeeded", first, "c1", 5].toString());
        p.answerNext();
        ok &= check(logger, "Logged", a.kind, :logged);
        return ok;
    }

    // Another choice is for this entry and clears what is typed; the same one does not.
    (:test)
    function candyChosen(logger as Logger) as Boolean {
        var p = Tests.quiet();
        var d = logPad(p, CANDIES);
        press(d, "123");
        var v = shown as PadView;
        var ok = check(logger, "two digits", v.entry.text(), "12");
        v.choose(v.candies[0]);
        ok &= check(logger, "the same one keeps it", v.entry.text(), "12");
        v.choose(v.candies[1]);
        ok &= check(logger, "another clears it", v.entry.text(), "0");
        var menu = candyMenu(v);
        ok &= check(logger, "the list has his candies", (menu.getItem(0) as WatchUi.MenuItem).getLabel(), "Skittles");
        ok &= check(logger, "a tick on the one chosen", menu.getItem(1) instanceof WatchUi.IconMenuItem, true);
        ok &= check(logger, "and Grams", (menu.getItem(2) as WatchUi.MenuItem).getLabel(), "Grams");
        ok &= check(logger, "dark again", v.ready(), false);
        v.choose(null);
        press(d, "150");
        ok &= check(logger, "Grams takes three", v.entry.text(), "150 g");
        d.tap(227, 410);
        ok &= check(logger, "Grams sends its grams", last(p)["grams"], 150);
        ok &= check(logger, "and no candy", last(p).hasKey("candy") || last(p).hasKey("count"), false);
        ok &= check(logger, "the next is the default again", (new PadView(:log, new Entry(), null).candy as Candy).id, "sk");
        return ok;
    }

    // Without candies from the phone, Log carbs and its message are as they were.
    (:test)
    function noCandies(logger as Logger) as Boolean {
        var p = Tests.quiet();
        var d = logPad(p, null);
        d.tap(227, 60);
        press(d, "120");
        d.tap(227, 410);
        var ok = check(logger, "grams", last(p)["grams"], 120);
        ok &= check(logger, "nothing new in it", last(p).size(), 5);
        return ok;
    }

    // A malformed candy is left out alone, and a count that comes to 0 g is not logged.
    (:test)
    function candiesRead(logger as Logger) as Boolean {
        var p = Tests.quiet();
        var d = logPad(p, [["a", "No carbs", 0], ["b", "Words", "4"], ["c", 5, 900], ["d", "Short"], "e", ["t", "Tic Tac", 400]]);
        var v = shown as PadView;
        var ok = check(logger, "one is left", v.candies.size(), 1);
        press(d, "1");
        ok &= check(logger, "0.4 g is dark", v.ready(), false);
        press(d, "<2");
        ok &= check(logger, "0.8 g is 1 g", v.grams(), 1);
        var b = new PadView(:bolus, new Entry(), null);
        ok &= check(logger, "Bolus takes grams", b.candy, null);

        d = logPad(p, [["f", "Fruit rolls", 17000]]);
        press(d, "58");
        ok &= check(logger, "986 g is taken", (shown as PadView).ready(), true);
        press(d, "<9");
        ok &= check(logger, "1003 g is dark", (shown as PadView).ready(), false);
        return ok;
    }

    // The bar takes no tap that lands as the list opens, and does again once it is closed.
    (:test)
    function listTakesTheTaps(logger as Logger) as Boolean {
        var p = Tests.quiet();
        var d = logPad(p, CANDIES);
        press(d, "12");
        var n = p.sent.size();
        d.tap(227, 60);
        d.tap(227, 410);
        var ok = check(logger, "nothing logged under the list", p.sent.size(), n);
        (shown as PadView).onShow();
        d.tap(227, 410);
        ok &= check(logger, "logged after it", p.sent.size(), n + 1);
        return ok;
    }
}
