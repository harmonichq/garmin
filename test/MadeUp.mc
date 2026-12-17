import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;
import Toybox.Timer;

// The made-up phone: the far end of the watch's link, for tests and the design's
// pictures only. It invents readings and answers the watch's requests itself, after a
// short wait, with the outcomes its settings name, in the system spec's messages.
(:test)
class MadeUp {
    // How the made-up phone answers.
    var reading as String = "inRange";       // inRange, low, high, old, none
    var pumpConnected as Boolean = true;
    var deliverOutcome as String = "sent";   // sent, notSent, noAnswer
    var checkOutcome as String = "sent";     // sent, notSent, noAnswer
    var cancelOutcome as String = "canceled";  // canceled, cancelNoAnswer
    var logOutcome as String = "logged";     // logged, notLogged
    var answerMs as Number = 1500;           // how long the made-up phone takes; 0 never answers
    var namesBolus as Boolean = true;        // false: the state leaves the bolus out, checks still answer

    var fails as Boolean = false;            // no send is delivered: phone not connected, or Garmin Connect not running

    // Every request the made-up phone was sent, oldest first: [kind, id or bolus id, ...].
    var asked as Array<Array> = [];
    // Every message the watch sent, as sent.
    var sent as Array<Dictionary> = [];

    private var _heard as Method(message as Object or Null) as Void or Null = null;

    private var _start as Number;
    private var _bolus as Bolus or Null = null;
    private var _last as Bolus or Null = null;   // the bolus last dropped from the state
    private var _endsAt as Number = 0;
    private var _given as Array<[Number, Float]> = [];
    private var _ids as Number = 0;
    private var _timer as Timer.Timer or Null = null;
    private var _queue as Array<Array> = [];   // [id, what, unsent, carbs, bolus id], answered oldest first
    private var _cached as Array<[Number, Number]> = [];
    private var _cachedAt as Number = 0;

    function initialize() {
        _start = Time.now().value();
    }

    function listen(heard as Method(message as Object or Null) as Void) as Void {
        _heard = heard;
    }

    // A message to the watch, as it arrives there.
    function deliver(message as Object or Null) as Void {
        (_heard as Method(message as Object or Null) as Void).invoke(message);
    }

    // Sends the made-up phone's state to the watch.
    function push() as Void {
        deliver(state());
    }

    // Sends the state, then gives what the watch now shows.
    function snapshot() as Snapshot {
        push();
        return app().phone.snapshot();
    }

    function current() as Bolus or Null {
        return _bolus;
    }

    function setOutcome(outcome as String) as Void {
        (_bolus as Bolus).outcome = outcome;
    }

    // Puts a bolus in progress, as if the phone had reported one.
    function startBolus(tenths as Number, carbs as Number, outcome as String) as Void {
        _bolus = new Bolus(newId(), tenths, carbs, outcome);
        _endsAt = Time.now().value() + deliverySeconds(tenths);
        if (_heard != null) { push(); }
    }

    // The made-up phone's state, as the spec shapes it.
    function state() as Dictionary {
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
            // The phone stops naming a bolus once the pump reports none running.
            var b = _bolus as Bolus;
            b.running = b.outcome.equals("sent") && s.now < _endsAt;
            if (!namesBolus || b.outcome.equals("notSent") || b.outcome.equals("canceled") || (b.outcome.equals("sent") && !b.running)) {
                _last = b;
                _bolus = null;
            }
        }
        var given = [];
        for (var i = 0; i < s.boluses.size(); i++) { given.add([s.boluses[i][0], Math.round(s.boluses[i][1] * 1000).toNumber()]); }
        var out = {"v" => 1, "type" => "state", "now" => s.now, "readings" => s.readings, "trend" => s.trend,
                   "iob" => Math.round((s.iob as Float) * 1000).toNumber(), "boluses" => given, "pump" => s.pump};
        if (_bolus != null) {
            var b = _bolus as Bolus;
            var d = {"id" => b.id, "units" => b.tenths, "carbs" => b.carbs, "outcome" => b.outcome, "running" => b.running};
            if (b.delivered != null) { d.put("delivered", b.delivered); }
            out.put("bolus", d);
        }
        return out;
    }

    // A message from the watch.
    function send(message as Dictionary, unsent as Method(id as String) as Void) as Void {
        sent.add(message);
        var type = message["type"] as String;
        var id = message["id"] as String;
        if (type.equals("quote")) {
            asked.add(["quote", id, message["carbs"]]);
            later(id, :quote, unsent, message["carbs"] as Number, null);
        } else if (type.equals("bolus")) {
            var tenths = message["units"] as Number;
            var carbs = message["carbs"] as Number;
            asked.add(["bolus", id, tenths, carbs]);
            if (!fails) { _bolus = new Bolus(id, tenths, carbs, "sending"); }
            later(id, :bolus, unsent, 0, id);
        } else if (type.equals("check")) {
            asked.add(["check", message["bolusId"]]);
            later(id, :check, unsent, 0, message["bolusId"] as String);
        } else if (type.equals("cancel")) {
            var bolusId = message["bolusId"] as String;
            asked.add(["cancel", bolusId]);
            var b = _bolus;
            if (!fails && b != null && b.id.equals(bolusId)) { b.outcome = "canceling"; }
            later(id, :cancel, unsent, 0, bolusId);
        } else if (type.equals("carbs")) {
            asked.add(["carbs", message["grams"]]);
            later(id, :carbs, unsent, 0, null);
        }
    }

    private function later(id as String, what as Symbol, unsent as Method, carbs as Number, bolusId as String or Null) as Void {
        _queue.add([id, fails ? :unsent : what, unsent, carbs, bolusId]);
        if (answerMs > 0 && _queue.size() == 1) { wait(); }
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
        if (what == :unsent) {
            (q[2] as Method(id as String) as Void).invoke(q[0] as String);
            if (answerMs > 0 && _queue.size() > 0) { wait(); }
            return;
        }
        var a = new Answer(q[0] as String, "");
        var b = _bolus;
        if (b == null && q[4] != null && _last != null && (_last as Bolus).id.equals(q[4])) { b = _last; }
        if (what == :quote) {
            var carbs = q[3] as Number;
            deliver({"v" => 1, "type" => "quote", "id" => a.id, "units" => carbs, "carbs" => carbs});
            if (answerMs > 0 && _queue.size() > 0) { wait(); }
            return;
        } else if (what == :carbs) {
            a.outcome = logOutcome;
        } else if (b == null) {
            a.outcome = "noAnswer";
        } else if (what == :cancel) {
            a.outcome = cancelOutcome;
            b.outcome = cancelOutcome;
            if (cancelOutcome.equals("canceled")) {
                a.delivered = b.tenths * 27;   // made up: about a quarter went in
                b.delivered = a.delivered;
                var n = _given.size();
                if (n > 0) { _given[n - 1] = [_given[n - 1][0], (a.delivered as Number) / 1000.0]; }
            }
        } else {
            var outcome = what == :bolus ? deliverOutcome : checkOutcome;
            if (b.outcome.equals("sending") || b.outcome.equals("noAnswer")) {
                b.outcome = outcome;
                if (outcome.equals("sent")) {
                    _given.add([Time.now().value(), b.tenths / 10.0]);
                    _endsAt = Time.now().value() + deliverySeconds(b.tenths);
                }
            }
            a.outcome = b.outcome;
            a.delivered = b.delivered;
        }
        var r = {"v" => 1, "type" => "result", "id" => a.id, "outcome" => a.outcome};
        if (a.delivered != null) { r.put("delivered", a.delivered); }
        if (b != null) { r.put("carbs", b.carbs); }
        deliver(r);
        push();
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
