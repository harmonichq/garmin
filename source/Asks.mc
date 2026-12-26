import Toybox.Lang;

// The two things Harmonic asks of him, by the names the phone's state gives them. The
// phone's own notification tells him, copied here by Garmin Connect, and its Open opens
// this app (system spec: Notifications).
module Asks {
    const BOLUS = "suggestion";
    const CARBS = "carbsNeeded";

    function what(a as Asked) as String { return a instanceof Suggestion ? BOLUS : CARBS; }

    function title(a as Asked) as String {
        return a instanceof Suggestion ? "Suggested " + Status.hundredths(a.amount) + " U" : "Carbs needed " + a.amount + " g";
    }
}
