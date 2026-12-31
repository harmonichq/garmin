import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;

// The phone's answer to one request (system spec: `result`). `id` is the request's.
class Answer {
    var id as String;
    var outcome as String;
    var delivered as Number or Null = null;   // thousandths, when the pump reports it
    var carbs as Number = 0;
    var hundredths as Number = 0;                 // a quote's units
    // A pre-bolus quote's target (mg/dL) and Below target (hundredths); a Finish quote's
    // pre-bolus and the hundredths taken off for it (system spec: `quote`).
    var kind as String or Null = null;
    var target as Number or Null = null;
    var belowTarget as Number or Null = null;
    var preBolusId as String or Null = null;
    var preBolus as Number or Null = null;
    // What a quote is made of, in hundredths, as the phone sends it: none from an older
    // phone, and no correction or reading when the phone has no reading.
    var forCarbs as Number or Null = null;
    var correction as Number or Null = null;
    var reading as Number or Null = null;
    var readingAt as Number or Null = null;
    // The dose with Correction off, what it takes off for a Finish's pre-bolus and, below
    // 70, how much is then not taken off.
    var offUnits as Number or Null = null;
    var offPreBolus as Number or Null = null;
    var notTakenOff as Number or Null = null;
    // Not sent or Not logged because what was asked is over: replaced, dismissed or old.
    var gone as Boolean = false;
    var why as String or Null = null;   // why a meal was not saved, in the phone's words

    function initialize(id as String, outcome as String) {
        self.id = id;
        self.outcome = outcome;
    }
}

var seeded as Boolean = false;   // random ids are seeded once a run

// Everything the watch shows comes from here, and every request goes through here, as
// the messages in the system spec over a Link. Each request returns its id, and its
// answer comes back to `done` carrying that id, once, and only while it is waited for.
// Malformed messages, and states older than the one shown, are ignored.
// The last state is kept in the watch's storage too, so the app opens on it at once
// (see restore()).
// A bolus the watch sent is kept in the watch's storage until the phone's state names
// it or WAIT_MS has passed, so a restart still shows Check again for it. It is stored
// under "sent", in hundredths; a version 1 watch stored it under "bolus", in tenths.
class Phone {
    var onChange as Method() as Void or Null = null;
    // Counts the changes: a picture of a screen drawn at one count is out of date at the next.
    var version as Number = 0;

    private var _link as Link;
    private var _state as Snapshot;
    private var _stateAt as Number or Null = null;     // the phone's `now` in the state shown
    private var _recent as Boolean = false;   // the state shown is a saved one's last 3 hours
    private var _waiting as Dictionary<String, Array> = {};   // id: [type, done, about, sent at]
    private var _sent as Array or Null;   // [id, hundredths, carbs, sent at] of the bolus sent
    private var _allLater as Boolean = false;   // that bolus gives nothing at once
    private var _count as Number = 0;
    private var _askedAt as Number = 0;   // when the watch last sent the phone anything
    private var _heard as Boolean = false;   // the phone has answered since the app opened
    private var _openedAt as Number = Time.now().value();
    private var _asking as String or Null = null;   // the refresh sent as the app opened
    private var _hidden as Array<String> = [];   // the runs dismissed or logged here
    private var _ended as String or Null = null;   // the pre-bolus the X ended, hidden until Undo
    private var _speech as [String, Method(m as Dictionary) as Void] or Null = null;   // [meal, heard] of the last recording
    private var _sound as Dictionary<String, Method> = {};   // id: sent, for each sound message on its way

    function initialize(link as Link) {
        _link = link;
        _state = new Snapshot();
        _state.pump = false;   // until the phone says, the watch cannot tell whether a bolus is running
        _sent = Application.Storage.getValue("sent") as Array or Null;
        upgradeSent();
        restore();
        if (!$.seeded) {
            Math.srand(System.getTimer() + Time.now().value());
            $.seeded = true;
        }
        link.listen(method(:heard));
    }

    // The app is closing (see Link.close).
    function close() as Void {
        _link.close();
    }

    // How long the app opens on a saved state before it says the pump is not connected.
    const OPENING_S = 20;

    // Asks the phone for its state; the app does this when it starts. posts: the app posts
    // no notification, so the phone lets its own be copied here.
    function refresh() as Void {
        var id = send(newId(), "refresh", {"posts" => false}, null, null);
        if (!_heard) { _asking = id; }
    }

    // While the app is open: asks for the state again once ASK_AGAIN_S have passed since
    // the watch last sent anything. The phone sends its state only to a watch it has heard
    // from lately, so a watch left open keeps getting what the phone knows. now: Unix seconds.
    function stillOpen(now as Number) as Void {
        if (now - _askedAt >= ASK_AGAIN_S) { refresh(); }
    }

    // The bolus the phone's own state names, without the one the watch saved.
    function reported() as Bolus or Null {
        return _state.bolus;
    }

    function snapshot() as Snapshot {
        var t = _state;
        var s = new Snapshot();
        s.now = Time.now().value();
        s.readings = t.readings;
        s.trend = t.trend;
        s.iob = t.iob;
        s.boluses = t.boluses;
        s.pump = t.pump;
        s.bolus = t.bolus;
        var p = t.preBolus;
        // One ended here, or past its lapse, is not shown, so an old state cannot show one.
        if (p != null && !p.id.equals(_ended) && s.now < p.sentAt + PreBolus.LAPSES_AFTER) { s.preBolus = p; }
        keepSent(s);
        s.takesLater = t.takesLater;
        var x = t.extended;
        if (x != null && s.now < x.until + Extended.OVERDUE) { s.extended = x; }
        s.heard = _heard;
        s.opening = !_heard && _stateAt != null && _asking != null && s.now - _openedAt < OPENING_S;
        s.carbs = t.carbs;
        s.candies = t.candies;
        s.speak = t.speak;
        // The phone pauses its forecast and suggests no bolus while a bolus runs or a
        // pre-bolus waits. The watch knows of one it just sent before the phone says so.
        var idle = Status.allows(s.bolus) && s.preBolus == null;
        var f = t.forecast;
        if (idle && f != null && s.now - f.at <= Reading.OLD_AFTER) { s.forecast = f; }
        var u = t.suggestion;
        if (idle && (s.pump || s.opening) && u != null && stands(u, s.now)) { s.suggestion = u; }
        var c = t.carbsNeeded;
        if (c != null && stands(c, s.now)) { s.carbsNeeded = c; }
        return s;
    }

    private function stands(a as Asked, now as Number) as Boolean {
        return now - a.at <= Reading.OLD_AFTER && _hidden.indexOf(a.run) < 0;
    }

    // Shows the bolus the watch sent until the phone's state names it.
    private function keepSent(s as Snapshot) as Void {
        var p = _sent;
        if (p == null) { return; }
        var b = s.bolus;
        if ((b != null && b.id.equals(p[0])) || s.now - (p[3] as Number) >= WAIT_MS / 1000) {
            forget();
        } else if (Status.allows(b)) {
            var saved = new Bolus(p[0] as String, p[1] as Number, p[2] as Number, "sending");
            saved.until = (p[3] as Number) + WAIT_MS / 1000;
            s.bolus = saved;
        }
    }

    // Sending and this both change what the home screen shows, so both count as a change (see changed()).
    private function forget() as Void {
        _sent = null;
        Application.Storage.deleteValue("sent");
        changed();
    }

    // The last state saved, by the app or by Listener while it was closed, shown until
    // the phone answers: its readings with their real age, the trend, the last bolus, what
    // was asked and, while its last reading is not yet old, insulin on board. Whether the
    // pump is connected, the bolus it was working on and an extended one are not taken from it, so
    // Bolus stays dark until the phone answers, as before any state.
    private function restore() as Void {
        var s = savedState("recent");
        if (s == null) { return; }
        _recent = true;
        s.pump = false;
        s.bolus = null;
        s.takesLater = false;
        s.extended = null;
        _state = s;
        _stateAt = s.now;
        var level = new Status(snapshot()).level();
        if (level == Status.OLD || level == Status.NONE) { s.iob = null; }
    }

    // The app opens on a saved state's last 3 hours (restore). Before the chart shows
    // more hours, the rest of that state's day is read, unless the phone has answered.
    function whole() as Void {
        if (!_recent) { return; }
        _recent = false;
        var s = savedState("state");
        if (s == null || s.now != _stateAt) { return; }
        _state.readings = s.readings;
        _state.boluses = s.boluses;
    }

    // A bolus a version 1 watch saved, in tenths, is kept as ten times as many
    // hundredths: exact, and it still shows Check again until its time is up.
    private function upgradeSent() as Void {
        var old = Application.Storage.getValue("bolus") as Array or Null;
        if (old == null) { return; }
        Application.Storage.deleteValue("bolus");
        if (_sent != null || old.size() != 4 || !(old[1] instanceof Number)) { return; }
        _sent = [old[0], (old[1] as Number) * 10, old[2], old[3]];
        Application.Storage.setValue("sent", _sent);
    }

    // The units, in hundredths, the phone works out for these carbs.
    function quote(carbs as Number, done as Method(answer as Answer) as Void) as String {
        return send(newId(), "quote", {"carbs" => carbs}, done, carbs);
    }

    // The units, in hundredths, the phone works out for a pre-bolus to its target.
    function quotePreBolus(done as Method(answer as Answer) as Void) as String {
        return send(newId(), "quote", {"carbs" => 0, "kind" => "preBolus"}, done, 0);
    }

    // more: a pre-bolus's, a Finish's or an extended one's own fields (system spec: `bolus`), or empty.
    function bolus(hundredths as Number, carbs as Number, more as Dictionary, done as Method(answer as Answer) as Void) as String {
        var m = {"units" => hundredths, "carbs" => carbs};
        var keys = more.keys();
        for (var i = 0; i < keys.size(); i++) { m.put(keys[i], more[keys[i]]); }
        _allLater = hundredths.equals(more["later"]);
        return sendBolus("bolus", m, hundredths, carbs, done);
    }

    // A suggested bolus, as suggested or adjusted. The phone sends it only while the
    // suggestion still stands.
    function deliver(s as Suggestion, hundredths as Number, done as Method(answer as Answer) as Void) as String {
        return sendBolus("deliver", {"suggestionId" => liveId(s, _state.suggestion), "units" => hundredths}, hundredths, 0, done);
    }

    // The id to answer with: the latest reading's, while the same run still asks for the
    // same amount. When that has changed, the one he saw, which the phone refuses.
    private function liveId(seen as Asked, now as Asked or Null) as String {
        return now != null && now.run.equals(seen.run) && now.amount == seen.amount ? now.id : seen.id;
    }

    // Saved before it is sent, so a restart cannot lose it.
    private function sendBolus(type as String, m as Dictionary, hundredths as Number, carbs as Number, done as Method(answer as Answer) as Void) as String {
        if (type.equals("deliver")) { _allLater = false; }
        var id = newId();
        _sent = [id, hundredths, carbs, Time.now().value()];
        Application.Storage.setValue("sent", _sent);
        changed();
        return send(id, type, m, done, id);
    }

    // The X: ends the pre-bolus at once. It has no answer; the next state shows it.
    function endPreBolus(id as String) as Void {
        _ended = id;
        send(newId(), "endPreBolus", {"preBolusId" => id}, null, null);
        changed();
    }

    // Undo after the X: the pre-bolus waits again.
    function undoEndPreBolus(id as String) as Void {
        _ended = null;
        send(newId(), "undoEndPreBolus", {"preBolusId" => id}, null, null);
        changed();
    }

    // Asks what happened to a bolus. It only reads: it never sends one.
    function check(bolusId as String, done as Method(answer as Answer) as Void) as String {
        return send(newId(), "check", {"bolusId" => bolusId}, done, bolusId);
    }

    function cancel(bolusId as String, done as Method(answer as Answer) as Void) as String {
        return send(newId(), "cancel", {"bolusId" => bolusId}, done, bolusId);
    }

    // Stops what is still to come of an extended bolus, by the numbers the phone gave.
    function stopExtended(e as Extended, done as Method(answer as Answer) as Void) as String {
        return send(newId(), "stopExtended", {"bolus" => e.bolus, "atOnce" => e.atOnce}, done, e.bolus);
    }

    // It has stopped, before the phone's next state says so.
    function stopped(e as Extended) as Void {
        var x = _state.extended;
        if (x != null && x.bolus == e.bolus) { _state.extended = null; }
        changed();
    }

    // Starts a recording, and returns the id of the meal it will be. The phone's words and
    // meal for it go to `heard`, until the next recording starts.
    function startMeal(heard as Method(m as Dictionary) as Void) as String {
        var meal = newId();
        _speech = [meal, heard];
        return meal;
    }

    // Piece n, from 0, of a recording. `sent` hears whether it reached the phone.
    function sendSound(meal as String, n as Number, sound as ByteArray, sent as Method(ok as Boolean) as Void) as Void {
        passSound("sound", {"meal" => meal, "n" => n, "sound" => sound}, sent);
    }

    // He is done, after this many pieces.
    function endSound(meal as String, pieces as Number, sent as Method(ok as Boolean) as Void) as Void {
        passSound("soundEnd", {"meal" => meal, "pieces" => pieces}, sent);
    }

    private function passSound(type as String, m as Dictionary, sent as Method(ok as Boolean) as Void) as Void {
        var id = newId();
        _sound.put(id, sent);
        send(id, type, m, null, null);
    }

    // He swiped back while talking. It has no answer.
    function dropSound(meal as String) as Void {
        send(newId(), "soundDrop", {"meal" => meal}, null, null);
    }

    // Has the phone ask him for its microphone. It has no answer.
    function askMic() as Void {
        send(newId(), "askMic", {}, null, null);
    }

    // Saves a meal in SparkyFitness. The phone saves one meal once, however often it is asked.
    function saveMeal(meal as String, done as Method(answer as Answer) as Void) as String {
        return send(newId(), "mealSave", {"meal" => meal}, done, null);
    }

    // had: which candy and how many of it those grams are, or null for plain grams.
    // meal: the saved meal they are, or null.
    // again: the id of the same request, when no answer came to it, or null. The phone
    // logs one id once (rule 1), so it is answered and not logged twice.
    function logCarbs(grams as Number, had as [Candy, Number] or Null, meal as Meal or Null, again as String or Null, done as Method(answer as Answer) as Void) as String {
        var m = {"grams" => grams};
        if (had != null) {
            m.put("candy", had[0].id);
            m.put("count", had[1]);
        }
        if (meal != null) { m.put("meal", meal.id); }
        return send(again == null ? newId() : again, "carbs", m, done, null);
    }

    // Logs Carbs needed, as asked or adjusted, only while the phone still asks for it.
    // again: as logCarbs has it.
    function logNeeded(c as CarbsNeeded, grams as Number, again as String or Null, done as Method(answer as Answer) as Void) as String {
        return send(again == null ? newId() : again, "logNeeded", {"carbsNeededId" => liveId(c, _state.carbsNeeded), "grams" => grams}, done, null);
    }

    // The X on what is asked. It has no answer. what: Asks.BOLUS or Asks.CARBS.
    function dismiss(what as String, id as String, run as String) as Void {
        hide(run);
        send(newId(), "dismiss", {(what.equals(Asks.BOLUS) ? "suggestionId" : "carbsNeededId") => id, "run" => run}, null, null);
    }

    // Shows this run no more, whatever the phone still sends of it.
    function hide(run as String) as Void {
        _hidden.add(run);
        changed();
    }

    private function send(id as String, type as String, m as Dictionary, done as Method or Null, about) as String {
        var now = Time.now().value();
        _askedAt = now;
        m.put("v", PROTOCOL);
        m.put("type", type);
        m.put("id", id);
        m.put("sentAt", now);
        // Answers after WAIT_MS are no longer taken, so their requests are dropped.
        var ids = _waiting.keys();
        for (var i = 0; i < ids.size(); i++) {
            if (now - ((_waiting[ids[i]] as Array)[3] as Number) > WAIT_MS / 1000) { _waiting.remove(ids[i]); }
        }
        if (done != null) { _waiting.put(id, [type, done, about, now]); }
        _link.send(m, method(:told));
        return id;
    }

    // What the link says of a message.
    function told(id as String, ok as Boolean) as Void {
        var sent = _sound[id];
        if (sent != null) {
            _sound.remove(id);
            sent.invoke(ok);
        } else if (!ok) {
            unsent(id);
        }
    }

    // The link could not deliver a request: the phone is not connected, or Garmin Connect
    // is not running. It ends at once in its no-answer screen, except carbs, which waits
    // out WAIT_MS before Not logged: the phone may have them all the same (rule 12).
    function unsent(id as String) as Void {
        if (id.equals(_asking)) {
            _asking = null;   // no answer is coming to the refresh the app opened with
            changed();
        }
        var r = _waiting[id];
        if (r == null || r[0].equals("carbs") || r[0].equals("logNeeded")) { return; }
        _waiting.remove(id);
        var a = new Answer(id, r[0].equals("cancel") ? "cancelNoAnswer" : "noAnswer");
        if (r[0].equals("quote")) { a.carbs = r[2] as Number; }
        (r[1] as Method(answer as Answer) as Void).invoke(a);
        changed();
    }

    // A message from the phone.
    function heard(m as Object or Null) as Void {
        if (!(m instanceof Dictionary) || State.number(m["v"]) != PROTOCOL) { return; }
        var type = m["type"];
        if (!(type instanceof String)) { return; }
        if (type.equals("state")) {
            var s = State.read(m);
            if (s == null) {
                System.println("Harmonic: state ignored: malformed");
                return;
            }
            if (_stateAt != null && s.now < (_stateAt as Number)) {
                System.println("Harmonic: state ignored: older than the one shown");
                return;
            }
            // Never a glucose value: how many readings, and how old the newest is.
            var n = s.readings.size();
            System.println("Harmonic: state shown: " + n + " readings" + (n == 0 ? "" : ", newest " + ((Time.now().value() - s.readings[n - 1][0]) / 60) + " min old"));
            _stateAt = s.now;
            _state = s;
            _recent = false;
            _heard = true;
            keepState(m);
            var open = m["open"];
            if (Asks.BOLUS.equals(open) || Asks.CARBS.equals(open)) { app().wanted = open as String; }
            changed();
        } else if (type.equals("quote") || type.equals("result") || type.equals("mealSaved")) {
            answer(m, type);
        } else if (type.equals("words") || type.equals("meal")) {
            var s = _speech;
            if (s != null && s[0].equals(m["meal"])) { s[1].invoke(m); }
        }
    }

    // A quote, result or mealSaved, for the request still waiting with its id.
    private function answer(m as Dictionary, type as String) as Void {
        var id = m["id"];
        if (!(id instanceof String)) { return; }
        var r = _waiting[id];
        if (r == null || !type.equals(r[0].equals("quote") ? "quote" : r[0].equals("mealSave") ? "mealSaved" : "result")) { return; }
        var a = new Answer(id, "");
        if (type.equals("quote")) {
            var units = State.number(m["units"]);
            var carbs = State.number(m["carbs"]);
            // Only a quote for the carbs asked about ends the wait.
            if (units == null || carbs == null || carbs != r[2]) { return; }
            a.hundredths = units;
            a.carbs = carbs;
            var kind = m["kind"];
            var pid = m["preBolusId"];
            a.kind = kind instanceof String ? kind : null;
            a.target = State.number(m["target"]);
            a.belowTarget = State.number(m["belowTarget"]);
            a.preBolusId = pid instanceof String ? pid : null;
            a.preBolus = State.number(m["preBolus"]);
            a.forCarbs = State.number(m["forCarbs"]);
            a.correction = State.number(m["correction"]);
            a.reading = State.number(m["reading"]);
            a.readingAt = State.number(m["readingAt"]);
            var off = m["off"];
            if (off instanceof Dictionary) {
                a.offUnits = State.number(off["units"]);
                a.offPreBolus = State.number(off["preBolus"]);
                a.notTakenOff = State.number(off["notTakenOff"]);
            }
        } else {
            var outcome = m["outcome"];
            var delivered = State.number(m["delivered"]);
            var carbs = State.number(m["carbs"]);
            if (!(outcome instanceof String) || (m["delivered"] != null && delivered == null)
                || (m["carbs"] != null && carbs == null)) { return; }
            a.outcome = outcome;
            a.gone = m["gone"] == true;
            var why = m["why"];
            if (why instanceof String) { a.why = why; }
            a.delivered = delivered;
            if (carbs != null) { a.carbs = carbs; }
            // A definite Not sent for the saved bolus ends it at once. So does Sent for one with
            // nothing now: the phone's state has nothing of it running to name.
            var p = _sent;
            if (p != null && (outcome.equals("notSent") || (_allLater && outcome.equals("sent"))) && p[0].equals(r[2])) { forget(); }
        }
        _waiting.remove(id);
        (r[1] as Method(answer as Answer) as Void).invoke(a);
        changed();
    }

    // A new id the phone has never seen: the time, a count, and a random part, so a
    // restarted watch never repeats one (rule 1).
    private function newId() as String {
        _count += 1;
        return Time.now().value().format("%x") + "-" + _count.format("%x") + "-" + (Math.rand() & 0xFFFFFF).format("%06x");
    }

    private function changed() as Void {
        version += 1;
        if (onChange != null) { (onChange as Method() as Void).invoke(); }
    }
}

// Whether the home screen offers Bolus right now, from the phone's latest state.
function bolusOffered() as Boolean {
    return new Status(phone().snapshot()).bolusState() == :none;
}
