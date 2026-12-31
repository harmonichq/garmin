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
    var older as Boolean = false;            // a phone from before the one-screen watch app
    var correction as Number = 0;            // a quote's Correction, in hundredths
    var needsGone as Boolean = false;        // what it asked is over by the time he answers
    var forecast as Dictionary or Null = null;      // the state's own fields, as sent
    var suggestion as Dictionary or Null = null;
    // What Open on the phone's notification asked for: the next state pushed names it, once.
    var open as String or Null = null;
    var carbsNeeded as Dictionary or Null = null;
    var candies as Array or Null = null;            // each [id, name, thousandths of a gram in one]
    var speak as String or Null = null;             // whether it can listen: ready, open or mic
    var saveOutcome as String = "saved";            // saved, notSaved, changed
    // The pre-bolus waiting, [id, sent at, hundredths], or null. A pre-bolus quote is
    // 3.08 U to a target of 80 with 1.20 U below target; a Finish takes off 3.08 U.
    var preBolus as Array or Null = null;
    const PRE_UNITS = 308;

    // Every request the made-up phone was sent, oldest first: [kind, id or bolus id, ...].
    var asked as Array<Array> = [];
    // Every message the watch sent, as sent.
    var sent as Array<Dictionary> = [];

    private var _heard as Method(message as Object or Null) as Void or Null = null;

    private var _start as Number;
    private var _bolus as Bolus or Null = null;
    private var _last as Bolus or Null = null;   // the bolus last dropped from the state
    private var _endsAt as Number = 0;
    private var _given as Array<[Number, Number]> = [];   // [time, thousandths]
    var extended as Array<Number> or Null = null;   // the extended bolus that runs: [pump's number, at once, to come, until]
    var takesLater as Boolean = true;               // false: a phone from before extended boluses
    var stopGives as Number or Null = 3440;         // what a stopped one gave, in thousandths, if the pump says
    private var _ids as Number = 0;
    private var _timer as Timer.Timer or Null = null;
    private var _queue as Array<Array> = [];   // [id, what, told, carbs, bolus id], answered oldest first
    private var _cached as Array<[Number, Number]> = [];
    private var _cachedAt as Number = 0;
    private var _cachedFor as String = "";
    private var _ended as Array or Null = null;   // the pre-bolus the X ended
    private var _passing as Array<Array> = [];   // [id, told] of each sound message still on its way
    private var _kinds as Dictionary<String, String> = {};   // a bolus's id: "preBolus" or "finish"

    function initialize() {
        _start = Time.now().value();
    }

    function listen(heard as Method(message as Object or Null) as Void) as Void {
        _heard = heard;
    }

    function close() as Void {}

    // A message to the watch, as it arrives there.
    function deliver(message as Object or Null) as Void {
        (_heard as Method(message as Object or Null) as Void).invoke(message);
    }

    // Sends the made-up phone's state to the watch.
    function push() as Void {
        var m = state();
        if (open != null) { m.put("open", open); }
        open = null;
        deliver(m);
    }

    // Sends the state, then gives what the watch now shows.
    function snapshot() as Snapshot {
        push();
        return phone().snapshot();
    }

    function current() as Bolus or Null {
        return _bolus;
    }

    function setOutcome(outcome as String) as Void {
        (_bolus as Bolus).outcome = outcome;
    }

    // Puts a bolus in progress, as if the phone had reported one.
    function startBolus(hundredths as Number, carbs as Number, outcome as String) as Void {
        _bolus = new Bolus(newId(), hundredths, carbs, outcome);
        _endsAt = Time.now().value() + deliverySeconds(hundredths);
        if (_heard != null) { push(); }
    }

    // Puts a pre-bolus waiting, sent ago seconds ago.
    function startPreBolus(hundredths as Number, ago as Number) as Void {
        preBolus = [newId(), Time.now().value() - ago, hundredths];
        if (_heard != null) { push(); }
    }

    // Suggests 0.30 U of 0.64 U needed, from the last reading. suggest() again with the
    // same run is the next reading's.
    function suggest(id as String, run as String, units as Number) as Void {
        suggestion = {"id" => id, "run" => run, "units" => units, "needed" => 64, "lowest" => 164, "target" => 110, "at" => lastAt(), "quiet" => false};
    }

    // Asks for carbs: low in lowIn minutes, or now at 0.
    function need(id as String, run as String, grams as Number, lowIn as Number) as Void {
        carbsNeeded = {"id" => id, "run" => run, "grams" => grams, "lowIn" => lowIn, "lowest" => lowIn == 0 ? 54 : 53, "at" => lastAt()};
    }

    // A forecast to 2 hours, as in the design's pictures: down to `low` at 75 minutes.
    function forecasts(low as Number) as Void {
        var readings = state()["readings"] as Array<[Number, Number]>;
        var v = readings[readings.size() - 1][1];
        var line = new Array<Number>[24];
        for (var i = 0; i < 24; i++) {
            var k = i < 15 ? (i + 1) / 15.0 : 1 - (i - 14) / 26.0;
            line[i] = (v + (low - v) * k * (2 - k)).toNumber();
        }
        line[14] = low;
        forecast = {"at" => lastAt(), "line" => line, "lowest" => low, "lowestAt" => lastAt() + 75 * 60};
    }

    private function lastAt() as Number {
        var readings = state()["readings"] as Array<[Number, Number]>;
        return readings[readings.size() - 1][0];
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
        if (last != _cachedAt || !reading.equals(_cachedFor)) {
            _cached = readings(last);
            _cachedAt = last;
            _cachedFor = reading;
        }
        s.readings = _cached;
        s.trend = reading.equals("inRange") || reading.equals("high") ? "fortyFiveUp" : "fortyFiveDown";
        var iob = 2400;
        for (var i = 0; i < _given.size(); i++) { iob += _given[i][1]; }
        s.iob = iob;
        s.boluses = [[s.now - 1280 * 60, 4000], [s.now - 900 * 60, 6500], [s.now - 340 * 60, 5000],
                     [s.now - 135 * 60, 2000], [s.now - 40 * 60, 3200]] as Array<[Number, Number]>;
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
        var out = {"v" => 2, "type" => "state", "now" => s.now, "readings" => s.readings, "trend" => s.trend,
                   "iob" => s.iob, "boluses" => s.boluses, "pump" => s.pump};
        if (_bolus != null) {
            var b = _bolus as Bolus;
            var d = {"id" => b.id, "units" => b.hundredths, "carbs" => b.carbs, "outcome" => b.outcome, "running" => b.running};
            if (b.delivered != null) { d.put("delivered", b.delivered); }
            out.put("bolus", d);
        }
        var pb = preBolus;
        if (pb != null) { out.put("preBolus", {"id" => pb[0], "sentAt" => pb[1], "units" => pb[2]}); }
        if (!older) {
            out.put("features", takesLater ? 2 : 1);
            var x = extended;
            if (x != null) { out.put("extended", {"bolus" => x[0], "units" => (x[1] + x[2]) / 10, "atOnce" => x[1], "toCome" => x[2], "until" => x[3]}); }
            out.put("carbsOnBoard", {"grams" => 12, "at" => last});
            if (forecast != null) { out.put("forecast", forecast); }
            if (suggestion != null) { out.put("suggestion", suggestion); }
            if (carbsNeeded != null) { out.put("carbsNeeded", carbsNeeded); }
            if (candies != null) { out.put("candies", candies); }
            if (speak != null) { out.put("speak", speak); }
        }
        return out;
    }

    // A message from the watch.
    function send(message as Dictionary, told as Method(id as String, ok as Boolean) as Void) as Void {
        sent.add(message);
        var type = message["type"] as String;
        var id = message["id"] as String;
        if (type.equals("quote")) {
            var pre = "preBolus".equals(message["kind"]);
            asked.add([pre ? "preBolusQuote" : "quote", id, message["carbs"]]);
            later(id, pre ? :preQuote : :quote, told, message["carbs"] as Number, null);
        } else if (type.equals("endPreBolus") || type.equals("undoEndPreBolus")) {
            asked.add([type, message["preBolusId"]]);
            // As the phone does: the X ends it, Undo brings it back.
            if (type.equals("endPreBolus")) {
                _ended = preBolus;
                preBolus = null;
            } else {
                preBolus = _ended;
            }
        } else if (type.equals("bolus") || type.equals("deliver")) {
            var hundredths = message["units"] as Number;
            var carbs = type.equals("bolus") ? message["carbs"] as Number : 0;
            asked.add([type, id, hundredths, carbs]);
            if (type.equals("deliver") && (needsGone || !live(suggestion, message["suggestionId"]))) {
                later(id, :goneBolus, told, 0, null);
                return;
            }
            var kind = message["kind"];
            if (kind instanceof String) { _kinds.put(id, kind); }
            if (!fails) { _bolus = new Bolus(id, hundredths, carbs, "sending"); }
            later(id, :bolus, told, 0, id);
        } else if (type.equals("check")) {
            asked.add(["check", message["bolusId"]]);
            later(id, :check, told, 0, message["bolusId"] as String);
        } else if (type.equals("cancel")) {
            var bolusId = message["bolusId"] as String;
            asked.add(["cancel", bolusId]);
            var b = _bolus;
            if (!fails && b != null && b.id.equals(bolusId)) { b.outcome = "canceling"; }
            later(id, :cancel, told, 0, bolusId);
        } else if (type.equals("stopExtended")) {
            asked.add([type, message["bolus"], message["atOnce"]]);
            later(id, :stop, told, 0, null);
        } else if (type.equals("carbs")) {
            asked.add(["carbs", message["grams"]]);
            later(id, :carbs, told, 0, null);
        } else if (type.equals("logNeeded")) {
            asked.add(["logNeeded", message["grams"]]);
            later(id, needsGone || !live(carbsNeeded, message["carbsNeededId"]) ? :goneCarbs : :carbs, told, 0, null);
        } else if (type.equals("dismiss")) {
            asked.add([type, message["run"]]);
        } else if (type.equals("sound") || type.equals("soundEnd")) {
            _passing.add([id, told]);
        } else if (type.equals("mealSave")) {
            asked.add([type, message["meal"]]);
            later(id, :save, told, 0, message["meal"] as String);
        }
    }

    // The oldest sound message still on its way has arrived, or was lost.
    function pass(ok as Boolean) as Void {
        var m = _passing[0];
        _passing = _passing.slice(1, null);
        (m[1] as Method(id as String, ok as Boolean) as Void).invoke(m[0] as String, ok);
    }

    private function live(asks as Dictionary or Null, id as Object or Null) as Boolean {
        return asks != null && asks["id"].equals(id);
    }

    private function later(id as String, what as Symbol, told as Method, carbs as Number, bolusId as String or Null) as Void {
        _queue.add([id, fails ? :unsent : what, told, carbs, bolusId]);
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
            (q[2] as Method(id as String, ok as Boolean) as Void).invoke(q[0] as String, false);
            if (answerMs > 0 && _queue.size() > 0) { wait(); }
            return;
        }
        var a = new Answer(q[0] as String, "");
        var b = _bolus;
        if (b == null && q[4] != null && _last != null && (_last as Bolus).id.equals(q[4])) { b = _last; }
        if (what == :stop) {
            var r = {"v" => 2, "type" => "result", "id" => a.id, "outcome" => cancelOutcome};
            if (cancelOutcome.equals("canceled")) {
                if (stopGives != null) { r.put("delivered", stopGives); }
                extended = null;
            }
            deliver(r);
            push();
            if (answerMs > 0 && _queue.size() > 0) { wait(); }
            return;
        } else if (what == :preQuote) {
            var pre = {"v" => 2, "type" => "quote", "id" => a.id, "units" => PRE_UNITS, "carbs" => 0, "kind" => "preBolus",
                       "target" => 80, "belowTarget" => 120};
            if (!older) {
                // All correction, so there is no dose with it off.
                var rs = state()["readings"] as Array<[Number, Number]>;
                pre.put("forCarbs", 0);
                pre.put("correction", PRE_UNITS - 120);
                pre.put("reading", rs[rs.size() - 1][1]);
                pre.put("readingAt", rs[rs.size() - 1][0]);
            }
            deliver(pre);
            if (answerMs > 0 && _queue.size() > 0) { wait(); }
            return;
        } else if (what == :quote) {
            var carbs = q[3] as Number;
            var plain = carbs * 10;
            var r = reading.equals("none") ? 0 : correction;
            var whole = plain + r;
            var m = {"v" => 2, "type" => "quote", "id" => a.id, "carbs" => carbs};
            var pb = preBolus;
            var parts = {} as Dictionary;
            if (pb != null) {
                var off = plain < (pb[2] as Number) ? plain : pb[2] as Number;
                whole -= off;
                plain -= off;
                m.put("kind", "finish");
                m.put("preBolusId", pb[0]);
                m.put("preBolus", off);
                parts.put("preBolus", off);
            }
            m.put("units", whole < 0 ? 0 : whole > 2500 ? 2500 : whole);
            if (!older) {
                m.put("forCarbs", carbs * 10);
                if (!reading.equals("none")) {
                    var rs = state()["readings"] as Array<[Number, Number]>;
                    var last = rs[rs.size() - 1];
                    m.put("correction", r);
                    m.put("reading", last[1]);
                    m.put("readingAt", last[0]);
                    parts.put("units", plain > 2500 ? 2500 : plain);
                    if (last[1] < 70 && r < 0) { parts.put("notTakenOff", -r); }
                    m.put("off", parts);
                }
            }
            deliver(m);
            if (answerMs > 0 && _queue.size() > 0) { wait(); }
            return;
        } else if (what == :save) {
            var saved = {"v" => 2, "type" => "mealSaved", "id" => a.id, "meal" => q[4], "outcome" => saveOutcome};
            if (saveOutcome.equals("notSaved")) { saved.put("why", "Can't reach SparkyFitness"); }
            deliver(saved);
            if (answerMs > 0 && _queue.size() > 0) { wait(); }
            return;
        } else if (what == :carbs) {
            a.outcome = logOutcome;
        } else if (what == :goneBolus || what == :goneCarbs) {
            a.outcome = what == :goneBolus ? "notSent" : "notLogged";
            a.gone = true;
        } else if (b == null) {
            // A bolus the phone never heard of can no longer be sent: a check finds it Not sent.
            a.outcome = what == :check ? "notSent" : "noAnswer";
        } else if (what == :cancel) {
            a.outcome = cancelOutcome;
            b.outcome = cancelOutcome;
            if (cancelOutcome.equals("canceled")) {
                a.delivered = b.hundredths * 27 / 10;   // made up: about a quarter went in
                b.delivered = a.delivered;
                var n = _given.size();
                if (n > 0) { _given[n - 1] = [_given[n - 1][0], a.delivered as Number]; }
            }
        } else {
            var outcome = what == :bolus ? deliverOutcome : checkOutcome;
            if (b.outcome.equals("sending") || b.outcome.equals("noAnswer")) {
                b.outcome = outcome;
                if (outcome.equals("sent")) {
                    var kind = _kinds[b.id];
                    if ("preBolus".equals(kind)) { preBolus = [b.id, Time.now().value(), b.hundredths]; }
                    if ("finish".equals(kind)) { preBolus = null; }
                    _given.add([Time.now().value(), b.hundredths * 10]);
                    _endsAt = Time.now().value() + deliverySeconds(b.hundredths);
                }
            }
            a.outcome = b.outcome;
            a.delivered = b.delivered;
        }
        var r = {"v" => 2, "type" => "result", "id" => a.id, "outcome" => a.outcome};
        if (a.delivered != null) { r.put("delivered", a.delivered); }
        if (a.gone) { r.put("gone", true); }
        if (b != null) { r.put("carbs", b.carbs); }
        deliver(r);
        push();
        if (answerMs > 0 && _queue.size() > 0) { wait(); }
    }

    // Made up: the pump takes 40 seconds a unit.
    private function deliverySeconds(hundredths as Number) as Number {
        return hundredths * 2 / 5;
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
