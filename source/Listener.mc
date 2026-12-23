import Toybox.Application;
import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;

// While the app is closed, the watch wakes this for each message from the phone. A state
// is saved as it came, so the app opens on a reading minutes old; the app checks it when
// it reads it (Phone). What Harmonic newly asks is posted as a notification (Tell), and
// the phone is told so.
(:background)
class Listener extends System.ServiceDelegate {
    function initialize() {
        ServiceDelegate.initialize();
    }

    function onPhoneAppMessage(msg as Communications.PhoneAppMessage) as Void {
        var m = msg.data;
        keepState(m);
        var runs = Tell.post(m);
        if (runs.size() == 0) {
            Background.exit(null);
            return;
        }
        var told = new Told(runs.size());
        for (var i = 0; i < runs.size(); i++) {
            var now = Time.now().value();
            Communications.transmit({"v" => PROTOCOL, "type" => "posted", "id" => now.format("%x") + "-c" + i + "-" + System.getTimer().format("%x"),
                                     "sentAt" => now, "run" => runs[i]}, null, told);
        }
    }
}

// Ends the background once each message has gone, or could not go: ended before, it would
// take them with it.
(:background)
class Told extends Communications.ConnectionListener {
    private var _left as Number;

    function initialize(count as Number) {
        ConnectionListener.initialize();
        _left = count;
    }

    function onComplete() as Void { one(); }

    function onError() as Void { one(); }

    private function one() as Void {
        _left -= 1;
        if (_left == 0) { Background.exit(null); }
    }
}

// Saves a message from the phone if it is a state, and publishes its reading for watch
// faces (Face). With the watch's storage full it is not saved, and the app opens on the
// last one that was. Its last 3 hours are saved again on their own ("recent"): they are
// all the glance shows and all the app opens on, and they read back several times as
// fast as the day.
(:background)
function keepState(m as Object or Null) as Void {
    if (!(m instanceof Dictionary) || !"state".equals(m["type"])) { return; }
    Face.publish(m);
    try {
        Application.Storage.setValue("state", m as Application.PropertyValueType);
        var r = {};
        var keys = m.keys();
        for (var i = 0; i < keys.size(); i++) { r[keys[i]] = m[keys[i]]; }
        r["readings"] = tail(m["readings"]);
        r["boluses"] = tail(m["boluses"]);
        Application.Storage.setValue("recent", r as Application.PropertyValueType);
        System.println("Harmonic: state saved while closed");
    } catch (e) {
        System.println("Harmonic: state not saved: " + e.getErrorMessage());
    }
}

// The end of a list of [time, value] pairs: those within 3 hours of its last. A list
// that is not one is kept as it came, for whoever reads it to refuse.
(:background)
function tail(x as Object or Null) as Object or Null {
    if (!(x instanceof Array) || x.size() == 0) { return x; }
    var i = x.size() - 1;
    var from = null;
    while (i >= 0) {
        var p = x[i];
        if (!(p instanceof Array) || p.size() != 2 || !(p[0] instanceof Number)) { return x; }
        if (from == null) { from = (p[0] as Number) - RECENT_S; }
        if ((p[0] as Number) < from) { break; }
        i--;
    }
    return x.slice(i + 1, null);
}

// The last state saved, by the app or by the listener, as the phone sent it: its `now`
// is the phone's. key: "state" for all of it, "recent" for its last 3 hours. Null with
// nothing saved, another message version, or a broken one.
(:glance)
function savedState(key as String) as Snapshot or Null {
    var m = Application.Storage.getValue(key);
    if (!(m instanceof Dictionary) || State.number(m["v"]) != PROTOCOL) { return null; }
    return State.read(m);
}
