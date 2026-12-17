import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;
import Toybox.Timer;

// One bolus request as the phone describes it (system spec: `state.bolus` and `result`).
class Request {
    var id as String;
    var units as Float;
    var outcome as String;
    var delivered as Float or Null = null;

    function initialize(id as String, units as Float, outcome as String) {
        self.id = id;
        self.units = units;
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
    var bolus as Request or Null = null;            // the current request, or none
}

// Everything the watch shows comes from here, and every request goes through here.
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

    var onChange as Method() as Void or Null = null;

    private var _start as Number;
    private var _bolus as Request or Null = null;
    private var _given as Array<[Number, Float]> = [];
    private var _ids as Number = 0;
    private var _timer as Timer.Timer or Null = null;
    private var _answer as Method() as Void or Null = null;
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
        if (bolus == 1) { startBolus(5.0, "sent"); }
        if (bolus == 2) { startBolus(4.5, "noAnswer"); }
        deliverOutcome = pick("deliver", ["sent", "notSent", "noAnswer"]);
        checkOutcome = pick("check", ["sent", "notSent", "noAnswer"]);
        cancelOutcome = pick("cancel", ["canceled", "cancelNoAnswer"]);
        logOutcome = pick("log", ["logged", "notLogged"]);
    }

    // Puts a bolus in progress, as if the phone had reported one.
    function startBolus(units as Float, outcome as String) as Void {
        _bolus = new Request(newId(), units, outcome);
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
        s.bolus = _bolus;
        return s;
    }

    // The units the phone works out for these carbs. Made-up ratio: 1 U per 10 g.
    function quote(carbs as Number, done as Method(units as Float) as Void) as Void {
        done.invoke(carbs / 10.0);
    }

    function bolus(units as Float, carbs as Number, done as Method(result as Request) as Void) as Void {
        var r = new Request(newId(), units, "sending");
        _bolus = r;
        later(method(:answerBolus), done);
    }

    // Asks what happened to the bolus that had no answer. Never sends it again.
    function check(done as Method(result as Request) as Void) as Void {
        later(method(:answerCheck), done);
    }

    function cancel(done as Method(result as Request) as Void) as Void {
        later(method(:answerCancel), done);
    }

    function logCarbs(grams as Number, done as Method(outcome as String) as Void) as Void {
        later(method(:answerLog), done);
    }

    private var _done as Method or Null = null;

    private function later(answer as Method() as Void, done as Method) as Void {
        _done = done;
        _answer = answer;
        if (answerMs <= 0) { return; }
        if (_timer == null) { _timer = new Timer.Timer(); }
        (_timer as Timer.Timer).start(method(:answerNow), answerMs, false);
    }

    function answerNow() as Void {
        if (_answer != null) { (_answer as Method() as Void).invoke(); }
        if (onChange != null) { (onChange as Method() as Void).invoke(); }
    }

    function answerBolus() as Void { settle(deliverOutcome); }

    function answerCheck() as Void { settle(checkOutcome); }

    private function settle(outcome as String) as Void {
        var r = _bolus;
        if (r == null) { return; }
        r.outcome = outcome;
        if (outcome.equals("sent")) {
            _given.add([Time.now().value(), r.units]);
        } else if (outcome.equals("notSent")) {
            _bolus = null;
        }
        (_done as Method(result as Request) as Void).invoke(r);
    }

    function answerCancel() as Void {
        var r = _bolus;
        if (r == null) { return; }
        r.outcome = cancelOutcome;
        if (cancelOutcome.equals("canceled")) {
            r.delivered = Math.round(r.units * 2.7) / 10.0;   // made up: about a quarter went in
            var n = _given.size();
            if (n > 0) { _given[n - 1] = [_given[n - 1][0], r.delivered as Float]; }
            _bolus = null;
        }
        (_done as Method(result as Request) as Void).invoke(r);
    }

    function answerLog() as Void {
        (_done as Method(outcome as String) as Void).invoke(logOutcome);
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
