import Toybox.Application;
import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;

// While the app is closed, the watch wakes this for each message from the phone. A state
// is saved as it came, so the app opens on a reading minutes old; the app checks it when
// it reads it (Phone).
(:background)
class Listener extends System.ServiceDelegate {
    function initialize() {
        ServiceDelegate.initialize();
    }

    function onPhoneAppMessage(msg as Communications.PhoneAppMessage) as Void {
        keepState(msg.data);
        Background.exit(null);
    }
}

// Saves a message from the phone if it is a state, and publishes its reading for watch
// faces (Face). With the watch's storage full it is not saved, and the app opens on the
// last one that was.
(:background)
function keepState(m as Object or Null) as Void {
    if (!(m instanceof Dictionary) || !"state".equals(m["type"])) { return; }
    Face.publish(m);
    try {
        Application.Storage.setValue("state", m as Application.PropertyValueType);
        System.println("Harmonic: state saved while closed");
    } catch (e) {
        System.println("Harmonic: state not saved: " + e.getErrorMessage());
    }
}
