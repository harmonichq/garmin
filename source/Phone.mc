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
    private var _count as Number = 0;
    private var _askedAt as Number = 0;   // when the watch last sent the phone anything
    private var _ended as String or Null = null;   // the pre-bolus the X ended, hidden until Undo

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

    // Asks the phone for its state; the app does this when it starts.
    function refresh() as Void {
        send(newId(), "refresh", {}, null, null);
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
        return s;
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

    // Both change what Actions shows, so both count as a change (see changed()).
    private function forget() as Void {
        _sent = null;
        Application.Storage.deleteValue("sent");
        changed();
    }

    // The last state saved, by the app or by Listener while it was closed, shown until
    // the phone answers: its readings with their real age, the trend, the last bolus and,
    // while its last reading is not yet old, insulin on board. Whether
    // the pump is connected and the bolus it was working on are not taken from it, so
    // Bolus stays dark until the phone answers, as before any state.
    private function restore() as Void {
        var s = savedState("recent");
        if (s == null) { return; }
        _recent = true;
        s.pump = false;
        s.bolus = null;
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

    // Saved before it is sent, so a restart cannot lose it. more: a pre-bolus's or a
    // Finish's own fields (system spec: `bolus`), or empty.
    function bolus(hundredths as Number, carbs as Number, more as Dictionary, done as Method(answer as Answer) as Void) as String {
        var id = newId();
        _sent = [id, hundredths, carbs, Time.now().value()];
        Application.Storage.setValue("sent", _sent);
        changed();
        var m = {"units" => hundredths, "carbs" => carbs};
        var keys = more.keys();
        for (var i = 0; i < keys.size(); i++) { m.put(keys[i], more[keys[i]]); }
        return send(id, "bolus", m, done, id);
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

    function logCarbs(grams as Number, done as Method(answer as Answer) as Void) as String {
        return send(newId(), "carbs", {"grams" => grams}, done, null);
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
        _link.send(m, method(:unsent));
        return id;
    }

    // The link could not deliver a request: the phone is not connected, or Garmin Connect
    // is not running. It ends at once in its no-answer screen, except carbs, which waits
    // out WAIT_MS before Not logged, so that Try again cannot log twice (rule 2).
    function unsent(id as String) as Void {
        var r = _waiting[id];
        if (r == null || r[0].equals("carbs")) { return; }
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
            keepState(m);
            changed();
        } else if (type.equals("quote") || type.equals("result")) {
            answer(m, type.equals("quote"));
        }
    }

    // A quote or result, for the request still waiting with its id.
    private function answer(m as Dictionary, isQuote as Boolean) as Void {
        var id = m["id"];
        if (!(id instanceof String)) { return; }
        var r = _waiting[id];
        if (r == null || r[0].equals("quote") != isQuote) { return; }
        var a = new Answer(id, "");
        if (isQuote) {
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
        } else {
            var outcome = m["outcome"];
            var delivered = State.number(m["delivered"]);
            var carbs = State.number(m["carbs"]);
            if (!(outcome instanceof String) || (m["delivered"] != null && delivered == null)
                || (m["carbs"] != null && carbs == null)) { return; }
            a.outcome = outcome;
            a.delivered = delivered;
            if (carbs != null) { a.carbs = carbs; }
            // A definite Not sent for the saved bolus ends it at once.
            var p = _sent;
            if (p != null && outcome.equals("notSent") && p[0].equals(r[2])) { forget(); }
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

// Whether Actions offers Bolus right now, from the phone's latest state.
function bolusOffered() as Boolean {
    return new Status(phone().snapshot()).bolusState() == :none;
}
