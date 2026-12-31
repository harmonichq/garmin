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

// An extended bolus whose later part runs (system spec: `state.extended`), by the pump's
// number for it. atOnce and toCome are thousandths of a unit; until is Unix seconds.
(:glance)
class Extended {
    // With no word of its end, it is taken to have ended this long after `until`.
    static const OVERDUE = 15 * 60;

    var bolus as Number;
    var atOnce as Number;
    var toCome as Number;
    var until as Number;

    function initialize(bolus as Number, atOnce as Number, toCome as Number, until as Number) {
        self.bolus = bolus;
        self.atOnce = atOnce;
        self.toCome = toCome;
        self.until = until;
    }
}

// Where the reading is forecast to go (system spec: `state.forecast`): mg/dL, 5 minutes
// apart, the first 5 minutes after the reading at `at`. The first PUMPS are the pump's
// forecast, the rest Harmonic's.
(:glance)
class Forecast {
    static const STEP = 300;
    static const PUMPS = 6;
    static const MOST = 24;

    var at as Number;
    var line as Array<Number>;
    var lowest as Number;
    var lowestAt as Number;

    function initialize(at as Number, line as Array<Number>, lowest as Number, lowestAt as Number) {
        self.at = at;
        self.line = line;
        self.lowest = lowest;
        self.lowestAt = lowestAt;
    }
}

// What Harmonic asks of him (system spec: `state.suggestion` and `state.carbsNeeded`): a
// new id at every reading, one run for as long as it goes on. at is its reading's time.
(:glance)
class Asked {
    var id as String;
    var run as String;
    var at as Number;
    var amount as Number;   // hundredths of a unit suggested, or grams needed
    var lowest as Number;   // mg/dL

    function initialize(id as String, run as String, at as Number, amount as Number, lowest as Number) {
        self.id = id;
        self.run = run;
        self.at = at;
        self.amount = amount;
        self.lowest = lowest;
    }
}

(:glance)
class Suggestion extends Asked {
    var needed as Number;   // hundredths
    var target as Number;   // mg/dL

    function initialize(id as String, run as String, at as Number, units as Number, lowest as Number, needed as Number, target as Number) {
        Asked.initialize(id, run, at, units, lowest);
        self.needed = needed;
        self.target = target;
    }
}

(:glance)
class CarbsNeeded extends Asked {
    var lowIn as Number;   // minutes from at; 0 is low now

    function initialize(id as String, run as String, at as Number, grams as Number, lowest as Number, lowIn as Number) {
        Asked.initialize(id, run, at, grams, lowest);
        self.lowIn = lowIn;
    }

    // Minutes from now until he is forecast low, at least 1.
    function minutesLeft(now as Number) as Number {
        var left = lowIn - (now - at) / 60;
        return left < 1 ? 1 : left;
    }
}

// One of his candies (system spec: `state.candies`), and the carbs in one of it.
(:glance)
class Candy {
    var id as String;
    var name as String;
    var thousandths as Number;   // of a gram

    function initialize(id as String, name as String, thousandths as Number) {
        self.id = id;
        self.name = name;
        self.thousandths = thousandths;
    }

    // The carbs in this many, to the nearest gram.
    function grams(count as Number) as Number { return (count * thousandths + 500) / 1000; }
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
    var takesLater as Boolean = false;              // the phone takes an extended bolus
    var extended as Extended or Null = null;        // the one whose later part runs, or none
    var carbs as [Number, Number] or Null = null;   // carbs on board: [the reading's time, grams]
    var forecast as Forecast or Null = null;
    var suggestion as Suggestion or Null = null;
    var carbsNeeded as CarbsNeeded or Null = null;
    var candies as Array<Candy> = [];   // the default first
    var speak as String or Null = null;   // whether the phone can listen: ready, open or mic; null without it
    var heard as Boolean = true;      // false until the phone's first answer: a saved state
    // Still waiting for that answer, so nothing is said about the pump yet (Phone.restore).
    var opening as Boolean = false;
}

(:background :glance)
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
        // One of these that is malformed is dropped alone.
        var c = m["carbsOnBoard"];
        if (c instanceof Dictionary) {
            var at = number(c["at"]);
            var grams = number(c["grams"]);
            if (at != null && grams != null) { s.carbs = [at, grams]; }
        }
        var features = number(m["features"]);
        s.takesLater = features != null && features >= 2;
        s.extended = extended(m["extended"]);
        s.forecast = forecast(m["forecast"]);
        s.suggestion = suggestion(m);
        s.carbsNeeded = carbsNeeded(m);
        s.candies = candies(m["candies"]);
        var speak = m["speak"];
        if ("ready".equals(speak) || "open".equals(speak) || "mic".equals(speak)) { s.speak = speak as String; }
        return s;
    }

    function extended(x as Object or Null) as Extended or Null {
        if (!(x instanceof Dictionary)) { return null; }
        var bolus = number(x["bolus"]);
        var atOnce = number(x["atOnce"]);
        var toCome = number(x["toCome"]);
        var until = number(x["until"]);
        return bolus == null || atOnce == null || toCome == null || until == null ? null : new Extended(bolus, atOnce, toCome, until);
    }

    function forecast(x as Object or Null) as Forecast or Null {
        if (!(x instanceof Dictionary)) { return null; }
        var at = number(x["at"]);
        var lowest = number(x["lowest"]);
        var lowestAt = number(x["lowestAt"]);
        var line = x["line"];
        if (at == null || lowest == null || lowestAt == null || !(line instanceof Array)) { return null; }
        var n = line.size();
        if (n == 0 || n > Forecast.MOST) { return null; }
        var out = new Array<Number>[n];
        for (var i = 0; i < n; i++) {
            var v = number(line[i]);
            if (v == null) { return null; }
            out[i] = v;
        }
        return new Forecast(at, out, lowest, lowestAt);
    }

    // A state message's suggested bolus, from a phone that takes one back (`features`).
    function suggestion(m as Dictionary) as Suggestion or Null {
        var x = m["suggestion"];
        if (number(m["features"]) == null || !(x instanceof Dictionary)) { return null; }
        var id = x["id"];
        var run = x["run"];
        var at = number(x["at"]);
        var units = number(x["units"]);
        var needed = number(x["needed"]);
        var lowest = number(x["lowest"]);
        var target = number(x["target"]);
        if (!(id instanceof String) || !(run instanceof String) || at == null || units == null
            || needed == null || lowest == null || target == null) { return null; }
        return new Suggestion(id, run, at, units, lowest, needed, target);
    }

    // A state message's Carbs needed, likewise.
    function carbsNeeded(m as Dictionary) as CarbsNeeded or Null {
        var x = m["carbsNeeded"];
        if (number(m["features"]) == null || !(x instanceof Dictionary)) { return null; }
        var id = x["id"];
        var run = x["run"];
        var at = number(x["at"]);
        var grams = number(x["grams"]);
        var lowest = number(x["lowest"]);
        var lowIn = number(x["lowIn"]);
        if (!(id instanceof String) || !(run instanceof String) || at == null || grams == null
            || lowest == null || lowIn == null) { return null; }
        return new CarbsNeeded(id, run, at, grams, lowest, lowIn);
    }

    // His candies, each [id, name, thousandths], without any that is malformed.
    function candies(x as Object or Null) as Array<Candy> {
        var out = [] as Array<Candy>;
        if (!(x instanceof Array)) { return out; }
        for (var i = 0; i < x.size(); i++) {
            var c = x[i];
            if (!(c instanceof Array) || c.size() != 3) { continue; }
            var id = c[0];
            var name = c[1];
            var each = number(c[2]);
            if (id instanceof String && name instanceof String && each != null && each > 0) { out.add(new Candy(id, name, each)); }
        }
        return out;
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
