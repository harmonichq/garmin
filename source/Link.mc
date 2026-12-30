import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;

// Carries the system spec's messages between the watch and Harmonic's phone app.
typedef Link as interface {
    // Hands every message from the phone to `heard`, as it arrives.
    function listen(heard as Method(message as Object or Null) as Void) as Void;
    // Sends one message. `told` gets its id, and whether it was delivered.
    function send(message as Dictionary, told as Method(id as String, ok as Boolean) as Void) as Void;
    // The app is closing: what the phone sends from now on waits for it, if it can.
    function close() as Void;
};

// Garmin's phone messaging: Garmin Connect, on the phone, passes messages to and from
// Harmonic's phone app.
class GarminLink {
    private var _heard as Method(message as Object or Null) as Void or Null = null;
    private var _listening as Boolean = false;

    function initialize() {}

    // Registers with Garmin Connect on the first send, which is the refresh at start, so
    // nothing reaches for the phone until the app runs. While the app is open it hears the
    // phone itself: with the background listener registered, the watch hands that every
    // phone message, open or not, and the open app hears none.
    function listen(heard as Method(message as Object or Null) as Void) as Void {
        _heard = heard;
        Background.deletePhoneAppMessageEvent();
    }

    // Closed, the background listener keeps each state the phone sends (Listener).
    function close() as Void {
        Background.registerForPhoneAppMessageEvent();
    }

    function received(m as Communications.PhoneAppMessage) as Void {
        var d = m.data;
        System.println("Harmonic: heard " + (d instanceof Dictionary ? d["type"] : "a message that is not a dictionary"));
        if (_heard != null) { (_heard as Method(message as Object or Null) as Void).invoke(m.data); }
    }

    // The watch could not take in a message from the phone, though Garmin Connect counted
    // it delivered. Logged only: the phone sends its state again.
    function refused(err as Communications.PhoneAppMessageError) as Void {
        System.println("Harmonic: a phone message was refused: " + (err == Communications.PHONE_APP_MESSAGE_ERROR_OUT_OF_MEMORY ? "out of memory" : "out of storage"));
    }

    function send(message as Dictionary, told as Method(id as String, ok as Boolean) as Void) as Void {
        if (!_listening) {
            Communications.registerForPhoneAppMessages(method(:received));
            if (Communications has :registerForPhoneAppMessageErrors) {
                Communications.registerForPhoneAppMessageErrors(method(:refused));
            }
            _listening = true;
        }
        Communications.transmit(message, null, new Delivery(message["id"] as String, told));
    }
}

// Hears whether one message reached the phone.
class Delivery extends Communications.ConnectionListener {
    private var _id as String;
    private var _told as Method(id as String, ok as Boolean) as Void;

    function initialize(id as String, told as Method(id as String, ok as Boolean) as Void) {
        ConnectionListener.initialize();
        _id = id;
        _told = told;
    }

    function onComplete() as Void { _told.invoke(_id, true); }

    function onError() as Void {
        System.println("Harmonic: " + _id + " did not reach the phone");
        _told.invoke(_id, false);
    }
}
