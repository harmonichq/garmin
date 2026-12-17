import Toybox.Complications;
import Toybox.Lang;

// What the screens and the watch face agree on about a reading: mg/dL and seconds.
(:background)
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

// The reading for watch faces: Harmonic's complication, published from each state the
// phone sends, by the open app and by the listener while it is closed. It has the shape
// CGM+ GB published, so a face that showed CGM+ GB's reading shows Harmonic's:
//
// * value: the last reading in mg/dL, or null with none;
// * unit: "mg/dL";
// * ranges: [0, trend, low, high, very low, very high, reading time, old from, no reading
//   from]. The trend is CGM+ GB's number, 1 double up to 7 double down, 0 none. The limits
//   are in mg/dL and the times in Unix seconds, so a face ages the reading itself.
//
// Touch and hold on it opens the app, which always opens on Glucose.
(:background)
module Face {
    // The complication's id in resources/complications.xml. Faces keep it: never change it.
    const ID = 0;
    const UNIT = "mg/dL";
    // Below 54 and above 250, which a face may show more urgently than low and high.
    const VERY_LOW = 54;
    const VERY_HIGH = 250;

    // Publishes the reading in a state message. Anything else, or a malformed state,
    // leaves the last one published.
    function publish(m as Object or Null) as Void {
        var d = data(m);
        if (d != null) { Complications.updateComplication(ID, d); }
    }

    // What publish() publishes for a message, or null for none.
    function data(m as Object or Null) as Complications.Data or Null {
        if (!(m instanceof Dictionary) || m["v"] != PROTOCOL || !"state".equals(m["type"])) { return null; }
        var readings = m["readings"];
        if (!(readings instanceof Array)) { return null; }
        var n = readings.size();
        if (n == 0) { return {:value => null, :unit => UNIT} as Complications.Data; }
        var last = readings[n - 1];
        if (!(last instanceof Array) || last.size() != 2 || !(last[0] instanceof Number) || !(last[1] instanceof Number)) { return null; }
        var at = last[0] as Number;
        var trend = 0;
        for (var i = 0; i < Reading.TRENDS.size(); i++) {
            if (Reading.TRENDS[i].equals(m["trend"])) { trend = i + 1; }
        }
        return {
            :value => last[1] as Number,
            :unit => UNIT,
            :ranges => [0, trend, Reading.LOW_BELOW, Reading.HIGH_ABOVE, VERY_LOW, VERY_HIGH,
                        at, at + Reading.OLD_AFTER + 1, at + Reading.NONE_AFTER + 1]
        } as Complications.Data;
    }
}
