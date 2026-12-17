import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;
import Toybox.Timer;

// The bolus the phone is working on (system spec: `state.bolus`). Units are in tenths.
class Bolus {
    var id as String;
    var tenths as Number;
    var carbs as Number;
    var outcome as String;
    var running as Boolean = false;   // the pump is still delivering it

    function initialize(id as String, tenths as Number, carbs as Number, outcome as String) {
        self.id = id;
        self.tenths = tenths;
        self.carbs = carbs;
        self.outcome = outcome;
    }
}

// The phone's answer to one request (system spec: `result`). `id` is the request's.
class Answer {
    var id as String;
    var outcome as String;
    var delivered as Number or Null = null;   // tenths, when the pump reports it
    var carbs as Number = 0;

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
    var iob as Float or Null = null;                // units on board
    var boluses as Array<[Number, Float]> = [];     // [time, units], oldest first
    var pump as Boolean = true;                     // pump connected
    var bolus as Bolus or Null = null;              // the current bolus, or none
}

// Everything the watch shows comes from here, and every request goes through here.
// Each request returns its id, and its answer comes back to `done` carrying that id.
// This one is made up: it invents readings and answers requests itself, after a short
// wait, with the outcomes its settings name. W3 replaces the inside with phone messages.
class Phone {
    // The made-up phone's settings, read from the app's settings at start.
    var reading as String = "inRange";       // inRange, low, high, old, none
    var pumpConnected as Boolean = true;
    var deliverOutcome as String = "sent";   // sent, notSent, noAnswer
    var checkOutcome as String = "sent";     // sent, notSent, noAnswer
    var cancelOutcome as String = "canceled";  // canceled, cancelNoAnswer
    var logOutcome as String = "logged";     // logged, notLogged
    var answerMs as Number = 1500;           // how long the made-up phone takes; 0 never answers

    // Every request the made-up phone was sent, oldest first: [kind, id or bolus id, ...].
    var asked as Array<Array> = [];

    var onChange as Method() as Void or Null = null;

    private var _start as Number;
    private var _bolus as Bolus or Null = null;
    private var _endsAt as Number = 0;
    private var _given as Array<[Number, Float]> = [];
    private var _ids as Number = 0;
    private var _timer as Timer.Timer or Null = null;
    private var _queue as Array<Array> = [];   // [id, what, done], answered oldest first
    private var _cached as Array<[Number, Number]> = [];
    private var _cachedAt as Number = 0;

    function initialize() {
        _start = Time.now().value();
    }

    // Reads the made-up phone's settings from the app's settings.
    function useSettings() as Void {
        reading = pick("reading", ["inRange", "low", "high", "old", "none"]);
        pumpConnected = Application.Properties.getValue("pumpConnected") as Boolean;
        var bolus = Application.Properties.getValue("bolus") as Number;
        if (bolus == 1) { startBolus(50, 50, "sent"); }
        if (bolus == 2) { startBolus(45, 45, "noAnswer"); }
        deliverOutcome = pick("deliver", ["sent", "notSent", "noAnswer"]);
        checkOutcome = pick("check", ["sent", "notSent", "noAnswer"]);
        cancelOutcome = pick("cancel", ["canceled", "cancelNoAnswer"]);
        logOutcome = pick("log", ["logged", "notLogged"]);
    }

    // Puts a bolus in progress, as if the phone had reported one.
    function startBolus(tenths as Number, carbs as Number, outcome as String) as Void {
        _bolus = new Bolus(newId(), tenths, carbs, outcome);
        _endsAt = Time.now().value() + deliverySeconds(tenths);
    }

    function snapshot() as Snapshot {
        var s = new Snapshot();
        s.now = Time.now().value();
        var last;
        if (reading.equals("old")) {
            last = _start - 25 * 60;
        } else if (reading.equals("none")) {
            last = _start - 40 * 60;
        } else {
            // A new reading every five minutes, the last one 3 to 8 minutes old.
            last = s.now - 180 - (s.now - _start) % 300;
        }
        if (last != _cachedAt) {
            _cached = readings(last);
            _cachedAt = last;
        }
        s.readings = _cached;
        s.trend = reading.equals("inRange") || reading.equals("high") ? "fortyFiveUp" : "fortyFiveDown";
        var iob = 2.4;
        for (var i = 0; i < _given.size(); i++) { iob += _given[i][1]; }
        s.iob = iob;
        s.boluses = [[s.now - 1280 * 60, 4.0], [s.now - 900 * 60, 6.5], [s.now - 340 * 60, 5.0],
                     [s.now - 135 * 60, 2.0], [s.now - 40 * 60, 3.2]] as Array<[Number, Float]>;
        s.boluses.addAll(_given);
        s.pump = pumpConnected;
        if (_bolus != null) {
            var b = _bolus as Bolus;
            b.running = b.outcome.equals("sent") && s.now < _endsAt;
        }
        s.bolus = _bolus;
        return s;
    }

    // The units, in tenths, the phone works out for these carbs. Made-up ratio: 1 U per
    // 10 g. A quote is answered at once here.
    function quote(carbs as Number, done as Method(tenths as Number) as Void) as Void {
        asked.add(["quote", carbs]);
        done.invoke(carbs);
    }

    function bolus(tenths as Number, carbs as Number, done as Method(answer as Answer) as Void) as String {
        var id = newId();
        asked.add(["bolus", id, tenths, carbs]);
        _bolus = new Bolus(id, tenths, carbs, "sending");
        return later(id, :bolus, done);
    }

    // Asks what happened to a bolus that had no answer. Never sends it again.
    function check(bolusId as String, done as Method(answer as Answer) as Void) as String {
        asked.add(["check", bolusId]);
        return later(newId(), :check, done);
    }

    function cancel(bolusId as String, done as Method(answer as Answer) as Void) as String {
        asked.add(["cancel", bolusId]);
        var b = _bolus;
        if (b != null && b.id.equals(bolusId)) { b.outcome = "canceling"; }
        return later(newId(), :cancel, done);
    }

    function logCarbs(grams as Number, done as Method(answer as Answer) as Void) as String {
        asked.add(["carbs", grams]);
        return later(newId(), :carbs, done);
    }

    private function later(id as String, what as Symbol, done as Method) as String {
        _queue.add([id, what, done]);
        if (answerMs > 0 && _queue.size() == 1) { wait(); }
        return id;
    }

    private function wait() as Void {
        if (_timer == null) { _timer = new Timer.Timer(); }
        (_timer as Timer.Timer).start(method(:answerNext), answerMs, false);
    }

    // Plays the phone's answer to its oldest unanswered request.
    function answerNext() as Void {
        if (_queue.size() == 0) { return; }
        var q = _queue[0];
        _queue = _queue.slice(1, null);
        var what = q[1] as Symbol;
        var a = new Answer(q[0] as String, "");
        var b = _bolus;
        if (what == :carbs) {
            a.outcome = logOutcome;
        } else if (b == null) {
            a.outcome = "noAnswer";
        } else if (what == :cancel) {
            a.outcome = cancelOutcome;
            b.outcome = cancelOutcome;
            if (cancelOutcome.equals("canceled")) {
                a.delivered = (b.tenths * 27 + 50) / 100;   // made up: about a quarter went in
                var n = _given.size();
                if (n > 0) { _given[n - 1] = [_given[n - 1][0], (a.delivered as Number) / 10.0]; }
            }
        } else {
            var outcome = what == :bolus ? deliverOutcome : checkOutcome;
            if (!b.outcome.equals("sent")) {
                b.outcome = outcome;
                if (outcome.equals("sent")) {
                    _given.add([Time.now().value(), b.tenths / 10.0]);
                    _endsAt = Time.now().value() + deliverySeconds(b.tenths);
                }
            }
            a.outcome = b.outcome;
        }
        if (b != null) { a.carbs = b.carbs; }
        (q[2] as Method(answer as Answer) as Void).invoke(a);
        if (onChange != null) { (onChange as Method() as Void).invoke(); }
        if (answerMs > 0 && _queue.size() > 0) { wait(); }
    }

    // Made up: the pump takes 40 seconds a unit.
    private function deliverySeconds(tenths as Number) as Number {
        return tenths * 4;
    }

    private function newId() as String {
        _ids += 1;
        return _start.toString() + "-" + _ids.toString();
    }

    private function pick(key as String, names as Array<String>) as String {
        return names[Application.Properties.getValue(key) as Number];
    }

    // 24 hours of made-up readings, every five minutes, ending at `last`. The last
    // three hours are the ones drawn in the design's pictures.
    private function readings(last as Number) as Array<[Number, Number]> {
        var out = new Array<[Number, Number]>[289];
        for (var i = 0; i <= 288; i++) {
            var v;
            var k = i - 252;
            if (k < 0) {
                v = 122 + 62 * bump(i, 40, 11) + 92 * bump(i, 118, 13) - 62 * bump(i, 160, 10)
                    + 58 * bump(i, 228, 12) + 4 * Math.sin(i / 7.0);
            } else if (k == 36) {
                v = reading.equals("inRange") ? 142 : reading.equals("high") ? 206 : 64;
            } else if (reading.equals("inRange")) {
                var rise = k > 28 ? Math.pow(0.9 * (k - 28), 1.55) : 0;
                v = 118 + 84 * bump(k, 13, 7) - 16 * bump(k, 28, 4) + rise;
            } else if (reading.equals("high")) {
                v = 112 + 4 * Math.sin(k / 3.0) + 93 / (1 + Math.pow(Math.E, -(k - 22) / 4.2));
            } else {
                v = 156 - 2.5 * k + 5 * Math.sin(k / 3.0);
            }
            out[i] = [last - (288 - i) * 300, Math.round(v).toNumber()];
        }
        return out;
    }

    private function bump(i as Number, at as Number, width as Number) as Float {
        var z = (i - at) / width.toFloat();
        return Math.pow(Math.E, -z * z).toFloat();
    }
}
