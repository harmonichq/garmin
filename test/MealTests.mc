import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;
import Toybox.WatchUi;

// A meal said into the watch: the recording, the meal, and its Bolus and Log carbs
// (system spec: Speak a meal). Every food and figure here is made up.
(:test)
module MealTests {
    function check(logger as Logger, what as String, got as Object or Null, want as Object or Null) as Boolean {
        return Tests.check(logger, what, got, want);
    }

    function last(p as MadeUp) as Dictionary { return HomeTests.last(p); }

    // How many messages of this type the watch sent.
    function count(p as MadeUp, type as String) as Number {
        var n = 0;
        for (var i = 0; i < p.sent.size(); i++) {
            if (type.equals(p.sent[i]["type"])) { n++; }
        }
        return n;
    }

    function ready() as MadeUp {
        var p = Tests.quiet();
        p.speak = "ready";
        p.push();
        return p;
    }

    // What a tap on the microphone opens.
    function listen() as ListenView {
        var home = new HomeView();
        new HomeDelegate(home).tap(227, 424);
        var v = home.opened as ListenView;
        v.onShow();
        return v;
    }

    function ear(v as ListenView) as MadeUpMic { return v.speech.mic as MadeUpMic; }

    // A sentence said and sent whole: the phone has the end marker.
    function said(p as MadeUp) as ListenView {
        var v = listen();
        ear(v).hears(10, 1);
        new ListenDelegate(v).tap(227, 352);
        ear(v).ends();
        p.pass(true);
        p.pass(true);
        return v;
    }

    // The id of the recording last sent.
    function recording(p as MadeUp) as String { return last(p)["meal"] as String; }

    function hearWords(p as MadeUp, id as String, words as String) as Void {
        p.deliver({"v" => 2, "type" => "words", "meal" => id, "words" => words});
    }

    function food(name as String, under as String, carbs as Number or Null) as Dictionary {
        var f = {"name" => name, "under" => under} as Dictionary;
        if (carbs != null) { f.put("carbs", carbs); }
        return f;
    }

    const RICE = "Brown rice";

    function hearMeal(p as MadeUp, id as String, foods as Array<Dictionary>, total as Number or Null) as Void {
        var m = {"v" => 2, "type" => "meal", "meal" => id, "foods" => foods, "leftOut" => ["cherry tomatoes"]} as Dictionary;
        if (total != null) { m.put("total", total); }
        p.deliver(m);
    }

    // The meal's screen, for 30 g.
    function lunch(p as MadeUp) as MealView {
        var v = said(p);
        var id = recording(p);
        hearWords(p, id, "rice and turkey no tomatoes");
        hearMeal(p, id, [food(RICE, "1/2 cup, as yesterday", 28), food("Turkey breast", "4 oz, as yesterday", 2)], 30);
        return v.next as MealView;
    }

    // The screen after a tap on Bolus (143) or Log carbs (310).
    function tapped(v as MealView, x as Number) as ResultView {
        var d = new MealDelegate(v);
        d.tap(x, 364);
        d.tap(x, 364);
        var r = d.opened as ResultView;
        r.onShow();
        return r;
    }

    // Blocks that wait for the link go together, in order. One that failed goes again with
    // the same number.
    (:test)
    function soundGoesInOrder(logger as Logger) as Boolean {
        var p = ready();
        var v = listen();
        var mic = ear(v);
        mic.hears(2, 1);
        var first = last(p);
        var ok = check(logger, "sent while he talks", [first["type"], first["n"]].toString(), "[sound, 0]");
        var n = p.sent.size();
        mic.hears(2, 2);
        mic.hears(1, 3);
        mic.hears(2, 4);
        ok &= check(logger, "one at a time", p.sent.size(), n);
        p.pass(true);
        ok &= check(logger, "the three together", last(p)["sound"].toString(), "[2, 2, 3, 4, 4]");
        ok &= check(logger, "the next number", last(p)["n"], 1);
        ok &= check(logger, "of the same recording", last(p)["meal"], first["meal"]);
        p.pass(false);
        ok &= check(logger, "sent again", p.sent.size(), n + 2);
        ok &= check(logger, "the same number", last(p)["n"], 1);
        ok &= check(logger, "the same sound", last(p)["sound"].toString(), "[2, 2, 3, 4, 4]");
        for (var i = 0; i < 5; i++) { mic.hears(4096, 5); }
        p.pass(true);
        ok &= check(logger, "at most 16384 bytes", (last(p)["sound"] as ByteArray).size(), 16384);
        new ListenDelegate(v).tap(227, 352);
        mic.hears(1, 6);
        mic.ends();
        p.pass(true);
        ok &= check(logger, "then the rest", (last(p)["sound"] as ByteArray).size(), 4097);
        p.pass(true);
        ok &= check(logger, "then the end", last(p)["type"], "soundEnd");
        ok &= check(logger, "with how many", last(p)["pieces"], 4);
        v.speech.leave();
        return ok;
    }

    // A piece goes again five times, and then the phone is not there.
    (:test)
    function soundGivesUp(logger as Logger) as Boolean {
        var p = ready();
        var v = listen();
        ear(v).hears(2, 1);
        for (var i = 0; i < 5; i++) { p.pass(false); }
        var ok = check(logger, "sent six times", count(p, "sound"), 6);
        ok &= check(logger, "still listening", v.speech.step, :talking);
        p.pass(false);
        ok &= check(logger, "no more", count(p, "sound"), 6);
        ok &= check(logger, "No answer from phone", v.speech.step, :noAnswer);
        ok &= check(logger, "and it stops listening", ear(v).on, false);
        return ok;
    }

    // Talk now shows once sound has come, with one buzz. At 60 seconds it ends by itself.
    (:test)
    function talkNowOnceItHears(logger as Logger) as Boolean {
        var p = ready();
        var v = listen();
        var s = v.speech;
        var mic = ear(v);
        var ok = check(logger, "Starting", s.step, :starting);
        ok &= check(logger, "listening", mic.on, true);
        s.tick(System.getTimer());
        ok &= check(logger, "the screen kept lit", mic.lights, 1);
        ok &= check(logger, "no buzz yet", mic.buzzes, 0);
        mic.hears(2, 1);
        mic.hears(2, 1);
        p.pass(true);
        p.pass(true);
        ok &= check(logger, "Talk now", s.step, :talking);
        ok &= check(logger, "one buzz", mic.buzzes, 1);
        s.tick(s.since + 59000);
        ok &= check(logger, "59 seconds", s.step, :talking);
        s.tick(s.since + 60000);
        ok &= check(logger, "60 seconds", s.step, :working);
        ok &= check(logger, "it stops listening", mic.on, false);
        ok &= check(logger, "and buzzes", mic.buzzes, 2);
        s.leave();
        return ok;
    }

    // The watch may not say that the recording is over: after 5 seconds it goes on.
    (:test)
    function recordingNeverSaidOver(logger as Logger) as Boolean {
        var p = ready();
        var v = listen();
        ear(v).hears(2, 1);
        p.pass(true);
        new ListenDelegate(v).tap(227, 352);
        var s = v.speech;
        s.tick(s.since + 4000);
        var ok = check(logger, "not yet", count(p, "soundEnd"), 0);
        s.tick(s.since + 5000);
        ok &= check(logger, "the end marker", count(p, "soundEnd"), 1);
        ear(v).ends();
        p.pass(true);
        ok &= check(logger, "once", count(p, "soundEnd"), 1);
        s.leave();
        return ok;
    }

    // Back while listening drops the recording. Back while working leaves it to the phone,
    // and the meal then opens nothing here.
    (:test)
    function backFromListening(logger as Logger) as Boolean {
        var p = ready();
        var v = listen();
        var ok = check(logger, "Back from Starting goes home", new ListenDelegate(v).onBack(), false);
        ok &= check(logger, "stopped", ear(v).on, false);
        ok &= check(logger, "dropped", last(p)["type"], "soundDrop");

        v = listen();
        ear(v).hears(2, 1);
        var id = recording(p);
        ok &= check(logger, "Back from Talk now goes home", new ListenDelegate(v).onBack(), false);
        ok &= check(logger, "stopped too", ear(v).on, false);
        ok &= check(logger, "dropped too", [last(p)["type"], last(p)["meal"]].toString(), ["soundDrop", id].toString());
        var n = p.sent.size();
        ear(v).hears(2, 1);
        ear(v).ends();
        p.pass(true);
        ok &= check(logger, "nothing more is sent", p.sent.size(), n);

        v = listen();
        ear(v).hears(2, 1);
        id = recording(p);
        new ListenDelegate(v).tap(227, 352);
        ok &= check(logger, "Back from Working goes home", new ListenDelegate(v).onBack(), false);
        v.onHide();
        ear(v).ends();
        p.pass(true);
        ok &= check(logger, "the phone still gets it", [last(p)["type"], last(p)["meal"]].toString(), ["soundEnd", id].toString());
        hearWords(p, id, "rice");
        hearMeal(p, id, [food(RICE, "1 cup, estimated", 45)], 45);
        ok &= check(logger, "a late meal opens nothing", v.next, null);
        return ok;
    }

    // Only three timers may run at once, and the app's always does. Back from Working, the
    // home screen's own and a tap's are the others: the app's sends the end marker for a
    // recording the watch never said was over.
    (:test)
    function backBeforeTheRecordingEnds(logger as Logger) as Boolean {
        var p = ready();
        var v = listen();
        ear(v).hears(2, 1);
        var id = recording(p);
        p.pass(true);
        new ListenDelegate(v).tap(227, 352);
        new ListenDelegate(v).onBack();
        v.onHide();
        var home = new HomeView();
        var d = new HomeDelegate(home);
        home.onUpdate(HomeTests.canvas());
        d.touch(310, 364);
        var ok = check(logger, "not yet", count(p, "soundEnd"), 0);
        app().stillOpen();
        ok &= check(logger, "the end marker", [last(p)["type"], last(p)["meal"]].toString(), ["soundEnd", id].toString());
        ear(v).ends();
        app().stillOpen();
        ok &= check(logger, "once", count(p, "soundEnd"), 1);
        d.flash.done();
        home.onHide();
        return ok;
    }

    // The end of a recording he left goes while the next one's sound is on its way, and
    // both reach the phone whole.
    (:test)
    function leftRecordingAndTheNext(logger as Logger) as Boolean {
        var p = ready();
        var a = listen();
        ear(a).hears(2, 1);
        var first = recording(p);
        p.pass(true);
        new ListenDelegate(a).tap(227, 352);
        new ListenDelegate(a).onBack();
        var b = listen();
        ear(b).hears(2, 2);
        app().stillOpen();
        var ok = check(logger, "the first one's end", [last(p)["type"], last(p)["meal"]].toString(), ["soundEnd", first].toString());
        ear(b).hears(2, 3);
        p.pass(true);
        ok &= check(logger, "the next one goes on", [last(p)["type"], last(p)["n"]].toString(), "[sound, 1]");
        p.pass(false);
        ok &= check(logger, "the first one's end again", [last(p)["type"], last(p)["meal"]].toString(), ["soundEnd", first].toString());
        p.pass(true);
        p.pass(true);
        new ListenDelegate(b).tap(227, 352);
        ear(b).ends();
        ok &= check(logger, "and ends", [last(p)["type"], last(p)["pieces"]].toString(), "[soundEnd, 2]");
        b.speech.leave();
        return ok;
    }

    // Back from Open Harmonic on phone leaves no recording: the one he left before it
    // still ends.
    (:test)
    function backFromNoRecording(logger as Logger) as Boolean {
        var p = ready();
        var a = listen();
        ear(a).hears(2, 1);
        var id = recording(p);
        p.pass(true);
        new ListenDelegate(a).tap(227, 352);
        new ListenDelegate(a).onBack();
        p.speak = "open";
        p.push();
        var b = listen();
        new ListenDelegate(b).onBack();
        app().stillOpen();
        var ok = check(logger, "the end marker", [last(p)["type"], last(p)["meal"]].toString(), ["soundEnd", id].toString());
        ok &= check(logger, "nothing else ended", b.speech.step, :open);
        return ok;
    }

    // The link may never say what became of a message: 30 seconds, and the phone is not there.
    (:test)
    function deliveryNeverReported(logger as Logger) as Boolean {
        var p = ready();
        var v = listen();
        ear(v).hears(2, 1);
        var now = System.getTimer();
        v.speech.tick(now + 29000);
        var ok = check(logger, "29 seconds", v.speech.step, :talking);
        v.speech.tick(now + 30100);
        ok &= check(logger, "30 seconds", v.speech.step, :noAnswer);
        ok &= check(logger, "it stops listening", ear(v).on, false);

        // The phone's words say that the end marker arrived.
        v = listen();
        ear(v).hears(2, 1);
        new ListenDelegate(v).tap(227, 352);
        ear(v).ends();
        p.pass(true);   // the first recording's piece, reported late
        p.pass(true);
        hearWords(p, recording(p), "soup");
        v.speech.tick(System.getTimer() + 31000);
        ok &= check(logger, "words, and no report", v.speech.step, :working);
        v.speech.leave();
        return ok;
    }

    // A second tap on the microphone while the first still shows it held: one recording,
    // and no timer more for the tap.
    (:test)
    function microphoneTappedTwice(logger as Logger) as Boolean {
        var p = ready();
        var home = new HomeView();
        var d = new HomeDelegate(home);
        home.onUpdate(HomeTests.canvas());
        d.touch(227, 424);
        d.touch(227, 424);
        var v = home.opened as ListenView;
        var ok = check(logger, "it listens", ear(v).on, true);
        ok &= check(logger, "nothing shows held", home.held, null);
        d.flash.done();
        ok &= check(logger, "to one recording", home.opened == v, true);
        home.onHide();
        v.speech.leave();
        ok &= check(logger, "dropped once", count(p, "soundDrop"), 1);
        return ok;
    }

    // The sound that waits for the link is let go once the recording is dropped or given up.
    (:test)
    function unsentSoundLetGo(logger as Logger) as Boolean {
        var ok = true;
        for (var i = 0; i < 2; i++) {
            var p = ready();
            var v = listen();
            for (var k = 0; k < 10; k++) { ear(v).hears(4096, 1); }
            var used = System.getSystemStats().usedMemory;
            if (i == 0) { v.speech.leave(); }
            else { for (var k = 0; k < 6; k++) { p.pass(false); } }
            ok &= check(logger, "most of its 36 KB is back", used - System.getSystemStats().usedMemory > 30000, true);
        }
        return ok;
    }

    // It waits 90 seconds for the words and then 150 for the meal. Try again listens again,
    // and an answer for the recording before is ignored.
    (:test)
    function phoneDoesNotAnswer(logger as Logger) as Boolean {
        var p = ready();
        var v = said(p);
        var id = recording(p);
        var s = v.speech;
        s.tick(s.since + 89000);
        var ok = check(logger, "89 seconds", s.step, :working);
        s.tick(s.since + 90000);
        ok &= check(logger, "no words", s.step, :noAnswer);
        new ListenDelegate(v).tap(227, 352);
        ok &= check(logger, "Try again listens", v.speech.step, :starting);
        ok &= check(logger, "with the microphone", ear(v).on, true);
        ear(v).hears(2, 1);
        new ListenDelegate(v).tap(227, 352);
        ear(v).ends();
        p.pass(true);
        p.pass(true);
        ok &= check(logger, "another recording", recording(p).equals(id), false);
        hearWords(p, id, "rice");
        ok &= check(logger, "words for the one before", v.speech.words, null);
        hearWords(p, recording(p), "soup");
        ok &= check(logger, "its own", v.speech.words, "soup");
        s = v.speech;
        s.tick(s.since + 149000);
        ok &= check(logger, "149 seconds", s.step, :working);
        s.tick(s.since + 150000);
        ok &= check(logger, "no meal", s.step, :noAnswer);
        p.speak = null;
        p.push();
        new ListenDelegate(v).tap(227, 352);
        ok &= check(logger, "Try again, no longer set up", v.speech.step, :noAnswer);
        ok &= check(logger, "records nothing", ear(v).on, false);
        return ok;
    }

    // Nothing was heard, by the phone or by the watch, or no food was in it.
    (:test)
    function nothingHeard(logger as Logger) as Boolean {
        var p = ready();
        var v = said(p);
        hearWords(p, recording(p), "");
        var ok = check(logger, "no words", v.speech.step, :nothing);
        v = said(p);
        hearWords(p, recording(p), "good morning");
        hearMeal(p, recording(p), [], null);
        ok &= check(logger, "no food", v.speech.step, :noFood);
        ok &= check(logger, "opens no meal", v.next, null);
        v = listen();
        var n = count(p, "soundEnd");
        ear(v).ends();
        ok &= check(logger, "no sound at all", v.speech.step, :nothing);
        ok &= check(logger, "nothing to send", count(p, "soundEnd"), n);
        v = listen();
        ear(v).hears(2, 1);
        v.speech.onError(Toybox.Audio.Capture.CAPTURE_ERR_INTERNAL);
        ok &= check(logger, "the microphone failed", v.speech.step, :nothing);
        ok &= check(logger, "dropped", last(p)["type"], "soundDrop");
        return ok;
    }

    // The phone cannot listen: it says which, and nothing is recorded. With its microphone
    // off, the tap has the phone ask him for it, once.
    (:test)
    function phoneCannotListen(logger as Logger) as Boolean {
        var p = ready();
        var ok = true;
        var why = ["open", "mic"];
        var want = [:open, :mic];
        for (var i = 0; i < 2; i++) {
            p.speak = why[i];
            p.push();
            var n = p.sent.size();
            var v = listen();
            ok &= check(logger, why[i], v.speech.step, want[i]);
            ok &= check(logger, "no recording", ear(v).on, false);
            ok &= check(logger, "asks for the microphone", count(p, "askMic"), i);
            new ListenDelegate(v).tap(227, 352);
            ok &= check(logger, "Try again too soon", v.speech.step, want[i]);
            ok &= check(logger, "nothing else sent", p.sent.size(), n + i);
            p.speak = "ready";
            p.push();
            new ListenDelegate(v).tap(227, 352);
            ok &= check(logger, "Try again listens once it can", ear(v).on, true);
            v.speech.leave();
        }
        return ok;
    }

    // A food with no figures: no total, even if the phone sends one, and nothing to dose or log.
    (:test)
    function foodWithoutFigures(logger as Logger) as Boolean {
        var p = ready();
        var v = said(p);
        var id = recording(p);
        hearMeal(p, id, [food("The soup I had on Monday", "Not found", null), food("Toast", "1 slice, estimated", 19)], 19);
        var m = v.next as MealView;
        var ok = check(logger, "no total", m.meal.total, null);
        ok &= check(logger, "nor 0 g for the food", m.meal.foods[0].carbs, null);
        var n = p.sent.size();
        var d = new MealDelegate(m);
        d.tap(143, 364);
        d.tap(310, 364);
        ok &= check(logger, "Bolus and Log carbs are dark", d.opened, null);
        ok &= check(logger, "nothing sent", p.sent.size(), n);
        return ok;
    }

    // Bolus and Log carbs go dark as on the home screen and the keypad.
    (:test)
    function darkButtons(logger as Logger) as Boolean {
        var p = ready();
        var v = lunch(p);
        p.pumpConnected = false;
        p.push();
        var d = new MealDelegate(v);
        d.tap(143, 364);
        var ok = check(logger, "pump away: Bolus is dark", d.opened, null);
        d.tap(310, 364);
        ok &= check(logger, "Log carbs is not", d.opened != null, true);
        p = ready();
        var l = said(p);
        hearMeal(p, recording(p), [food("Water", "1 cup, estimated", 0)], 0);
        d = new MealDelegate(l.next as MealView);
        d.tap(310, 364);
        ok &= check(logger, "0 g: Log carbs is dark", d.opened, null);
        d.tap(143, 364);
        ok &= check(logger, "Bolus is not", d.opened != null, true);
        return ok;
    }

    // Log carbs takes no tap in the meal's first half second: it logs with no other tap.
    (:test)
    function mealJustShown(logger as Logger) as Boolean {
        var p = ready();
        var v = lunch(p);
        v.onShow();
        var n = p.sent.size();
        new MealDelegate(v).tap(310, 364);
        return check(logger, "nothing sent", p.sent.size(), n);
    }

    // Bolus saves the meal, then asks for the dose. Only Deliver sends it, with the meal.
    (:test)
    function mealBolused(logger as Logger) as Boolean {
        var p = ready();
        var r = tapped(lunch(p), 143);
        var id = last(p)["meal"];
        var ok = check(logger, "a double tap saves once", count(p, "mealSave"), 1);
        ok &= check(logger, "no quote before it is saved", count(p, "quote"), 0);
        ok &= check(logger, "Back waits", new ResultDelegate(r).onBack(), true);
        p.answerNext();
        ok &= check(logger, "then the quote", last(p)["carbs"], 30);
        p.answerNext();
        var dose = r.next as DoseView;
        ok &= check(logger, "the dose", dose.dose.amount(), 300);
        ok &= check(logger, "no bolus without Deliver", count(p, "bolus"), 0);
        new DoseDelegate(dose).tap(227, 352);
        var b = last(p);
        ok &= check(logger, "Deliver", b["type"], "bolus");
        ok &= check(logger, "with the meal", b["meal"], id);
        ok &= check(logger, "and its carbs", b["carbs"], 30);
        return ok;
    }

    // While a pre-bolus waits, the meal's Bolus is its Finish.
    (:test)
    function mealFinishes(logger as Logger) as Boolean {
        var p = ready();
        p.startPreBolus(100, 600);
        var r = tapped(lunch(p), 143);
        var id = last(p)["meal"];
        p.answerNext();
        p.answerNext();
        var dose = r.next as DoseView;
        var ok = check(logger, "Finish", dose.dose.job, :finish);
        new DoseDelegate(dose).tap(227, 352);
        ok &= check(logger, "as a Finish", last(p)["kind"], "finish");
        ok &= check(logger, "with the meal", last(p)["meal"], id);
        return ok;
    }

    // Its carbs, tried again when no answer came: the same request, with the meal.
    (:test)
    function mealLostAnswer(logger as Logger) as Boolean {
        var p = ready();
        var r = tapped(lunch(p), 310);
        var meal = last(p)["meal"];
        p.answerNext();
        var first = last(p)["id"];
        r.ask.tick(System.getTimer() + 71000);
        r.ask.retry();
        var m = last(p);
        var ok = check(logger, "the same request", [m["type"], m["id"], m["meal"], m["grams"]].toString(), ["carbs", first, meal, 30].toString());
        r.onHide();
        return ok;
    }

    // Log carbs saves the meal, then logs its carbs once, with the meal.
    (:test)
    function mealLogged(logger as Logger) as Boolean {
        var p = ready();
        var r = tapped(lunch(p), 310);
        var id = last(p)["meal"];
        var ok = check(logger, "a double tap saves once", count(p, "mealSave"), 1);
        ok &= check(logger, "nothing logged yet", count(p, "carbs"), 0);
        p.answerNext();
        ok &= check(logger, "then logged", [last(p)["type"], last(p)["grams"], last(p)["meal"]].toString(), ["carbs", 30, id].toString());
        p.answerNext();
        ok &= check(logger, "Logged", r.ask.kind, :logged);
        ok &= check(logger, "once", count(p, "carbs"), 1);
        ok &= check(logger, "no dose asked for", count(p, "quote"), 0);
        r.onHide();
        return ok;
    }

    // With no dose from the phone, and on Back from the dose, the meal is back and works
    // again. Back from the dose of typed carbs still goes to the keypad.
    (:test)
    function backToTheMeal(logger as Logger) as Boolean {
        var p = ready();
        var r = tapped(lunch(p), 143);
        var id = last(p)["meal"];
        p.answerNext();
        r.ask.timeout();
        var ok = check(logger, "no quote: the meal", r.next instanceof MealView, true);
        r = tapped(r.next as MealView, 143);
        ok &= check(logger, "saved by the same id", last(p)["meal"], id);
        p.answerNext();   // the quote that came too late
        p.answerNext();
        p.answerNext();
        ok &= check(logger, "the dose", r.next instanceof DoseView, true);
        var d = new DoseDelegate(r.next as DoseView);
        ok &= check(logger, "Back is taken", d.onBack(), true);
        ok &= check(logger, "to the meal", (d.opened as MealView).meal.id, id);
        d = new DoseDelegate(HomeTests.quoted(p, :bolus, "45"));
        d.onBack();
        ok &= check(logger, "typed carbs: the keypad", d.opened instanceof PadView, true);
        return ok;
    }

    // Not saved, or no answer: no carbs are used. Try again repeats the button he tapped.
    (:test)
    function mealNotSaved(logger as Logger) as Boolean {
        var ok = true;
        var x = [143, 310];
        for (var i = 0; i < 4; i++) {
            var p = ready();
            p.saveOutcome = "notSaved";
            var r = tapped(lunch(p), x[i % 2]);
            if (i < 2) { p.answerNext(); } else { r.ask.tick(System.getTimer() + 70000); }
            ok &= check(logger, "not saved", r.ask.kind, :notSaved);
            ok &= check(logger, "why", r.ask.why, i < 2 ? "Can't reach SparkyFitness" : "No answer from phone");
            ok &= check(logger, "no quote", count(p, "quote"), 0);
            ok &= check(logger, "no bolus", count(p, "bolus"), 0);
            ok &= check(logger, "no carbs", count(p, "carbs"), 0);
            p.saveOutcome = "saved";
            if (i >= 2) { p.answerNext(); }
            ok &= check(logger, "an answer too late changes nothing", r.ask.kind, :notSaved);
            new ResultDelegate(r).tap(227, 352);
            ok &= check(logger, "Try again saves", last(p)["type"], "mealSave");
            p.answerNext();
            ok &= check(logger, "then as he tapped", last(p)["type"], i % 2 == 0 ? "quote" : "carbs");
            p.answerNext();
            if (i % 2 == 0) { ok &= check(logger, "the dose", r.next instanceof DoseView, true); }
            else { ok &= check(logger, "Logged", r.ask.kind, :logged); }
            r.onHide();
        }
        return ok;
    }

    // He changed the meal on the phone: nothing is used, and it closes by itself.
    (:test)
    function mealChangedOnPhone(logger as Logger) as Boolean {
        var ok = true;
        var x = [143, 310];
        for (var i = 0; i < 2; i++) {
            var p = ready();
            p.saveOutcome = "changed";
            var r = tapped(lunch(p), x[i]);
            var n = p.sent.size();
            p.answerNext();
            ok &= check(logger, "Changed on phone", r.ask.kind, :changedOnPhone);
            ok &= check(logger, "nothing sent", p.sent.size(), n);
            ok &= check(logger, "it closes", r.ask.closes(), true);
            ok &= check(logger, "with no button", r.ask.hasButton(), false);
            r.onHide();
        }
        return ok;
    }

    // 25 foods with long names scroll to the words and back, and stop at whole lines.
    (:test)
    function longMealScrolls(logger as Logger) as Boolean {
        var p = ready();
        var l = said(p);
        var foods = [] as Array<Dictionary>;
        for (var i = 0; i < 25; i++) { foods.add(food("Peanut butter, crunchy, unsalted, number " + i, "2 tbsp, estimated", 7)); }
        hearWords(p, recording(p), "peanut butter twenty five times over and nothing else at all");
        hearMeal(p, recording(p), foods, 175);
        var v = l.next as MealView;
        v.onUpdate(HomeTests.canvas());
        var d = new MealDelegate(v);
        var ok = check(logger, "at the top", v.at, 0);
        d.drag(WatchUi.DRAG_TYPE_START, 300);
        d.drag(WatchUi.DRAG_TYPE_CONTINUE, 200);
        ok &= check(logger, "follows his finger", v.at, 100);
        d.drag(WatchUi.DRAG_TYPE_STOP, 200);
        ok &= check(logger, "stops at a food", v.at, 84);
        for (var i = 0; i < 20; i++) {
            d.drag(WatchUi.DRAG_TYPE_START, 310);
            d.drag(WatchUi.DRAG_TYPE_STOP, 110);
            ok &= check(logger, "a whole line", v.stops.indexOf(v.at) >= 0, true);
        }
        ok &= check(logger, "to the end", v.at, v.last);
        ok &= check(logger, "past every food", v.at > 24 * 84, true);
        var t0 = System.getTimer();
        v.onUpdate(HomeTests.canvas());
        ok &= check(logger, "a redraw under 150 ms", System.getTimer() - t0 < 150, true);
        for (var i = 0; i < 20; i++) {
            d.drag(WatchUi.DRAG_TYPE_START, 110);
            d.drag(WatchUi.DRAG_TYPE_STOP, 310);
        }
        ok &= check(logger, "and back", v.at, 0);
        return ok;
    }

    // Without `speak`, or with a word the watch does not know, the home screen has no
    // microphone, and what it sends is as it was.
    (:test)
    function noMicrophone(logger as Logger) as Boolean {
        var p = Tests.quiet();
        var ok = true;
        var speaks = [null, "later"];
        for (var i = 0; i < 2; i++) {
            p.speak = speaks[i] as String or Null;
            p.push();
            var home = new HomeView();
            new HomeDelegate(home).tap(227, 424);
            ok &= check(logger, "a tap there opens nothing", home.opened, null);
        }
        p.speak = "ready";
        p.push();
        var home = new HomeView();
        new HomeDelegate(home).tap(310, 400);
        ok &= check(logger, "Log carbs keeps its taps", home.opened instanceof PadView, true);
        var v = HomeTests.quoted(p, :bolus, "45");
        ok &= check(logger, "a quote as it was", last(p).keys().size(), 5);
        new DoseDelegate(v).tap(227, 352);
        ok &= check(logger, "a bolus as it was", last(p).hasKey("meal"), false);
        ok &= check(logger, "with no field more", last(p).keys().size(), 6);
        return ok;
    }

    // A message from the phone that is malformed is ignored, and a meal without its words
    // still shows.
    (:test)
    function malformedMealIgnored(logger as Logger) as Boolean {
        var p = ready();
        var v = said(p);
        var id = recording(p);
        p.deliver({"v" => 2, "type" => "words", "meal" => id, "words" => 5});
        p.deliver({"v" => 2, "type" => "meal", "meal" => id, "foods" => "rice"});
        p.deliver({"v" => 2, "type" => "meal", "meal" => id, "foods" => [{"name" => 5}], "leftOut" => []});
        var ok = check(logger, "still working", v.speech.step, :working);
        hearMeal(p, id, [food(RICE, "1 cup, estimated", 45)], 45);
        ok &= check(logger, "the meal", (v.next as MealView).meal.total, 45);
        (v.next as MealView).onUpdate(HomeTests.canvas());
        return ok;
    }

    // Every look of the new screens draws, and a redraw takes under 150 ms.
    (:test)
    function mealLooksDraw(logger as Logger) as Boolean {
        ready();
        var ok = true;
        var dc = HomeTests.canvas();
        var steps = [:starting, :talking, :working, :nothing, :noFood, :noAnswer, :open, :mic];
        for (var i = 0; i < steps.size(); i++) {
            var v = new ListenView();
            v.speech.step = steps[i];
            v.speech.since = System.getTimer() - 9000;
            if (i == 2) { v.speech.words = "two scrambled eggs a slice of sourdough toast with peanut butter half a cup of blueberries and a hash brown"; }
            v.onUpdate(dc);
            var t0 = System.getTimer();
            v.onUpdate(dc);
            ok &= check(logger, steps[i] + " under 150 ms", System.getTimer() - t0 < 150, true);
        }
        var kinds = [:saving, :notSaved, :changedOnPhone];
        for (var i = 0; i < kinds.size(); i++) {
            var a = new Ask(kinds[i]);
            a.why = "Can't reach SparkyFitness";
            new ResultView(a).onUpdate(dc);
        }
        return ok;
    }
}
