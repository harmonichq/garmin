import Toybox.Lang;

// The phone's state message (system spec: `state`), as the watch app and the data field
// both read it.

// The message version (system spec, Phone and watch messages). Version 1 carried tenths.
(:background :glance)
const PROTOCOL = 2;

// What the screens and the watch face agree on about a reading: mg/dL and seconds.
(:background :glance)
module Reading {
    // In range from 70 to 180.
    const LOW_BELOW = 70;
    const HIGH_ABOVE = 180;
    // A reading turns old after two missed Dexcom readings, and counts as no reading
    // after 30 minutes (design: "old reading [...] up to 30 minutes").
    const OLD_AFTER = 10 * 60;
    const NONE_AFTER = 30 * 60;
    // Dexcom's trend names, double up first.
    const TRENDS = ["doubleUp", "singleUp", "fortyFiveUp", "flat", "fortyFiveDown", "singleDown", "doubleDown"];
}

// The glance's chart and the one Glucose opens on show this long: 3 hours.
(:background :glance)
const RECENT_S = 3 * 3600;

// How often a watch left open asks the phone for its state, well inside the 15 minutes
// the phone keeps sending to a watch after hearing from it.
const ASK_AGAIN_S = 300;

// The bolus the phone is working on (system spec: `state.bolus`). Units are in hundredths.
(:glance)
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

// A pre-bolus the pump took and that is not yet finished, ended or lapsed (system spec:
// `state.preBolus`). Units are in hundredths; sentAt is Unix seconds.
(:glance)
class PreBolus {
    // It lapses this long after Sent to pump (design: Pre-bolus waiting).
    static const LAPSES_AFTER = 30 * 60;

    var id as String;
    var sentAt as Number;
    var hundredths as Number;

    function initialize(id as String, sentAt as Number, hundredths as Number) {
        self.id = id;
        self.sentAt = sentAt;
        self.hundredths = hundredths;
    }
}

// What the phone last sent (system spec: `state`). Times are Unix seconds.
(:glance)
class Snapshot {
    var now as Number = 0;
    var readings as Array<[Number, Number]> = [];   // [time, mg/dL], oldest first
    var trend as String = "flat";                   // Dexcom's trend name
    var iob as Number or Null = null;               // thousandths of a unit on board
    var boluses as Array<[Number, Number]> = [];    // [time, thousandths of a unit], oldest first
    var pump as Boolean = true;                     // pump connected
    var bolus as Bolus or Null = null;              // the current bolus, or none
    var preBolus as PreBolus or Null = null;        // the pre-bolus waiting, or none
}

(:glance)
module State {
    // The phone's state, or null if any part of it is malformed. Insulin on board and
    // past boluses come in thousandths of a unit, and stay so.
    function read(m as Dictionary) as Snapshot or Null {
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
        var p = m["preBolus"];
        if (p != null) {
            if (!(p instanceof Dictionary)) { return null; }
            var id = p["id"];
            var sentAt = number(p["sentAt"]);
            var units = number(p["units"]);
            if (!(id instanceof String) || sentAt == null || units == null) { return null; }
            s.preBolus = new PreBolus(id, sentAt, units);
        }
        return s;
    }

    // A list of [time, number] pairs, or null if it is not one.
    function pairs(x as Object or Null) as Array<[Number, Number]> or Null {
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

    function number(x as Object or Null) as Number or Null {
        if (x instanceof Number) { return x; }
        if (x instanceof Long) { return x.toNumber(); }
        return null;
    }
}
