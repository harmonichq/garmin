import Toybox.Communications;
import Toybox.Lang;

// Carries the system spec's messages between the watch and Harmonic's phone app.
typedef Link as interface {
    // Hands every message from the phone to `heard`, as it arrives.
    function listen(heard as Method(message as Object or Null) as Void) as Void;
    // Sends one message. If it cannot be delivered, `unsent` gets its id.
    function send(message as Dictionary, unsent as Method(id as String) as Void) as Void;
};

// Garmin's phone messaging: Garmin Connect, on the phone, passes messages to and from
// Harmonic's phone app.
class GarminLink {
    private var _heard as Method(message as Object or Null) as Void or Null = null;
    private var _listening as Boolean = false;

    function initialize() {}

    // Registers with Garmin Connect on the first send, which is the refresh at start, so
    // nothing reaches for the phone until the app runs.
    function listen(heard as Method(message as Object or Null) as Void) as Void {
        _heard = heard;
    }

    function received(m as Communications.PhoneAppMessage) as Void {
        if (_heard != null) { (_heard as Method(message as Object or Null) as Void).invoke(m.data); }
    }

    function send(message as Dictionary, unsent as Method(id as String) as Void) as Void {
        if (!_listening) {
            Communications.registerForPhoneAppMessages(method(:received));
            _listening = true;
        }
        Communications.transmit(message, null, new Delivery(message["id"] as String, unsent));
    }
}

// Hears whether one message reached the phone.
class Delivery extends Communications.ConnectionListener {
    private var _id as String;
    private var _unsent as Method(id as String) as Void;

    function initialize(id as String, unsent as Method(id as String) as Void) {
        ConnectionListener.initialize();
        _id = id;
        _unsent = unsent;
    }

    function onComplete() as Void {}

    function onError() as Void {
        _unsent.invoke(_id);
    }
}
