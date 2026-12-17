import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;

// The bolus the phone is working on (system spec: `state.bolus`). Units are in hundredths.
class Bolus {
    var id as String;
    var hundredths as Number;
    var carbs as Number;
    var outcome as String;
    var running as Boolean = false;   // the pump is still delivering it
    var delivered as Number or Null = null;   // thousandths, when the pump reports them
    var until as Number or Null = null;   // a bolus the watch saved: when it stops showing it

    function initialize(id as String, hundredths as Number, carbs as Number, outcome as String) {
        self.id = id;
        self.hundredths = hundredths;
        self.carbs = carbs;
        self.outcome = outcome;
    }
}

// The phone's answer to one request (system spec: `result`). `id` is the request's.
class Answer {
    var id as String;
    var outcome as String;
    var delivered as Number or Null = null;   // thousandths, when the pump reports it
    var carbs as Number = 0;
    var hundredths as Number = 0;                 // a quote's units

    function initialize(id as String, outcome as String) {
        self.id = id;
        self.outcome = outcome;
    }
}

// What the phone last sent (system spec: `state`). Times are Unix seconds.
class Snapshot {
    var now as Number = 0;
    var readings as Array<[Number, Number]> = [];   // [time, mg/dL], oldest first
    var trend as String = "flat";                   // Dexcom's trend name
    var iob as Number or Null = null;               // thousandths of a unit on board
    var boluses as Array<[Number, Number]> = [];    // [time, thousandths of a unit], oldest first
    var pump as Boolean = true;                     // pump connected
    var bolus as Bolus or Null = null;              // the current bolus, or none
}

// How often a watch left open asks the phone for its state, well inside the 15 minutes
// the phone keeps sending to a watch after hearing from it.
const ASK_AGAIN_S = 300;

var seeded as Boolean = false;   // random ids are seeded once a run

// The message version (system spec, Phone and watch messages). Version 1 carried tenths.
(:background)
const PROTOCOL = 2;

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
    private var _waiting as Dictionary<String, Array> = {};   // id: [type, done, about, sent at]
    private var _sent as Array or Null;   // [id, hundredths, carbs, sent at] of the bolus sent
    private var _count as Number = 0;
    private var _askedAt as Number = 0;   // when the watch last sent the phone anything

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
        var m = Application.Storage.getValue("state");
        if (!(m instanceof Dictionary) || number(m["v"]) != PROTOCOL) { return; }
        var s = readState(m);
        if (s == null) { return; }
        s.pump = false;
        s.bolus = null;
        _state = s;
        _stateAt = s.now;
        var level = new Status(snapshot()).level();
        if (level == Status.OLD || level == Status.NONE) { s.iob = null; }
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

    // Saved before it is sent, so a restart cannot lose it.
    function bolus(hundredths as Number, carbs as Number, done as Method(answer as Answer) as Void) as String {
        var id = newId();
        _sent = [id, hundredths, carbs, Time.now().value()];
        Application.Storage.setValue("sent", _sent);
        changed();
        return send(id, "bolus", {"units" => hundredths, "carbs" => carbs}, done, id);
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
        if (!(m instanceof Dictionary) || number(m["v"]) != PROTOCOL) { return; }
        var type = m["type"];
        if (!(type instanceof String)) { return; }
        if (type.equals("state")) {
            var s = readState(m);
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
            var units = number(m["units"]);
            var carbs = number(m["carbs"]);
            // Only a quote for the carbs asked about ends the wait.
            if (units == null || carbs == null || carbs != r[2]) { return; }
            a.hundredths = units;
            a.carbs = carbs;
        } else {
            var outcome = m["outcome"];
            var delivered = number(m["delivered"]);
            var carbs = number(m["carbs"]);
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

    // The phone's state, or null if any part of it is malformed. Insulin on board and
    // past boluses come in thousandths of a unit, and stay so.
    private function readState(m as Dictionary) as Snapshot or Null {
        var s = new Snapshot();
        var now = number(m["now"]);
        var trend = m["trend"];
        var pump = m["pump"];
        var iob = number(m["iob"]);
        var readings = pairs(m["readings"]);
        var boluses = pairs(m["boluses"]);
        if (now == null || !(trend instanceof String) || !(pump instanceof Boolean) || readings == null
            || boluses == null || (m["iob"] != null && iob == null)) { return null; }
        s.now = now;
        s.trend = trend;
        s.pump = pump;
        s.iob = iob;
        s.readings = readings as Array<[Number, Number]>;
        s.boluses = boluses as Array<[Number, Number]>;
        var b = m["bolus"];
        if (b != null) {
            if (!(b instanceof Dictionary)) { return null; }
            var id = b["id"];
            var units = number(b["units"]);
            var carbs = number(b["carbs"]);
            var outcome = b["outcome"];
            var running = b["running"];
            var delivered = number(b["delivered"]);
            if (!(id instanceof String) || units == null || carbs == null || !(outcome instanceof String)
                || (running != null && !(running instanceof Boolean))
                || (b["delivered"] != null && delivered == null)) { return null; }
            var bolus = new Bolus(id, units, carbs, outcome);
            bolus.running = running == true;
            bolus.delivered = delivered;
            s.bolus = bolus;
        }
        return s;
    }

    // A list of [time, number] pairs, or null if it is not one.
    private function pairs(x as Object or Null) as Array<[Number, Number]> or Null {
        if (!(x instanceof Array)) { return null; }
        var out = new Array<[Number, Number]>[x.size()];
        for (var i = 0; i < x.size(); i++) {
            var p = x[i];
            if (!(p instanceof Array) || p.size() != 2) { return null; }
            var t = number(p[0]);
            var v = number(p[1]);
            if (t == null || v == null) { return null; }
            out[i] = [t, v];
        }
        return out;
    }

    private function number(x as Object or Null) as Number or Null {
        if (x instanceof Number) { return x; }
        if (x instanceof Long) { return x.toNumber(); }
        return null;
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
