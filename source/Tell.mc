import Toybox.Application;
import Toybox.Lang;
import Toybox.Notifications;
import Toybox.System;
import Toybox.Time;

// Telling him of what Harmonic asks, once for each run (system spec: Notifications): the
// closed app posts a notification, the open one buzzes (Phone.tell). A quiet one is told
// once it is no longer quiet.
(:background)
module Tell {
    const BOLUS = "bolus";
    const CARBS = "carbs";
    const DISMISS = "dismiss";

    // Whether this watch may post notifications.
    function can() as Boolean { return Toybox has :Notifications; }

    // What stands now and he has not been told of.
    function news(s as Suggestion or Null, c as CarbsNeeded or Null) as Array<Asked> {
        var out = [] as Array<Asked>;
        var both = [s, c];
        var old = Time.now().value() - Reading.OLD_AFTER;
        for (var i = 0; i < 2; i++) {
            var a = both[i] as Asked or Null;
            if (a != null && !a.quiet && a.at >= old && !a.run.equals(Application.Storage.getValue(key(a)))) { out.add(a); }
        }
        return out;
    }

    function told(a as Asked) as Void { Application.Storage.setValue(key(a), a.run); }

    function what(a as Asked) as String { return a instanceof Suggestion ? BOLUS : CARBS; }

    // Where the last run he was told of is kept, one for each kind.
    function key(a as Asked) as String { return "told-" + what(a); }

    // Posts what is new in a message from the phone. Gives the runs posted.
    function post(m as Object or Null) as Array<String> {
        var out = [] as Array<String>;
        if (!can() || !(m instanceof Dictionary) || State.number(m["v"]) != PROTOCOL || !"state".equals(m["type"])) { return out; }
        var news = news(State.suggestion(m), State.carbsNeeded(m));
        for (var i = 0; i < news.size(); i++) {
            var a = news[i];
            try {
                Notifications.showNotification(title(a), "", {
                    :body => why(a, last(m["readings"])),
                    :data => {"what" => what(a), "id" => a.id, "run" => a.run} as Dictionary<Notifications.NotificationDataKeyType, Notifications.NotificationDataType>,
                    :actions => [{:label => "Open", :data => "open"}, {:label => "Dismiss", :data => DISMISS}] as Array<Notifications.Action>
                });
                told(a);
                out.add(a.run);
            } catch (e) {
                // Not told, so the phone's own notification reaches him instead.
                System.println("Harmonic: notification not posted: " + e.getErrorMessage());
            }
        }
        return out;
    }

    function title(a as Asked) as String {
        return a instanceof Suggestion ? "Suggested " + Status.hundredths(a.amount) + " U" : "Carbs needed " + a.amount + " g";
    }

    // Its reasons, in the phone's words. now: the last reading, in mg/dL.
    function why(a as Asked, now as Number or Null) as String {
        var lowest = "Lowest " + Status.glucose(a.lowest) + " mg/dL";
        if (a instanceof Suggestion) { return lowest + "\nStill needed " + Status.hundredths(a.needed) + " U"; }
        var c = a as CarbsNeeded;
        if (c.lowIn > 0) { return "Low in " + c.lowIn + " min\n" + lowest; }
        return (now == null ? "" : "Now " + Status.glucose(now) + " mg/dL\n") + lowest;
    }

    function last(readings as Object or Null) as Number or Null {
        if (!(readings instanceof Array) || readings.size() == 0) { return null; }
        var r = readings[readings.size() - 1];
        return r instanceof Array && r.size() == 2 ? State.number(r[1]) : null;
    }
}
