import Toybox.Communications;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;

// The phone's state for the data field: the same `state` messages the watch app takes
// (system spec, Phone and watch messages), sent to the field's own app id. The field asks
// with `refresh` when it starts and again whenever it has sent nothing for ASK_AGAIN_S,
// since the phone sends its state only to a watch it has heard from lately.
// Malformed messages, other types and versions, and states older than the one shown are
// ignored.
class Feed {
    private var _send as Method(message as Dictionary) as Void;
    private var _state as Snapshot or Null = null;
    private var _askedAt as Number or Null = null;
    private var _count as Number = 0;

    // send: delivers one message to the phone.
    function initialize(send as Method(message as Dictionary) as Void) {
        _send = send;
        Math.srand(System.getTimer() + Time.now().value());
    }

    // The field ran another second: asks for the state at start, then every ASK_AGAIN_S.
    // now: Unix seconds.
    function tick(now as Number) as Void {
        if (_askedAt == null || now - (_askedAt as Number) >= ASK_AGAIN_S) {
            _askedAt = now;
            _count += 1;
            _send.invoke({"v" => PROTOCOL, "type" => "refresh", "sentAt" => now,
                          "id" => now.format("%x") + "-f" + _count.format("%x") + "-" + (Math.rand() & 0xFFFFFF).format("%06x")});
        }
    }

    // A message from the phone.
    function heard(m as Object or Null) as Void {
        if (!(m instanceof Dictionary) || State.number(m["v"]) != PROTOCOL || !"state".equals(m["type"])) { return; }
        var s = State.read(m);
        if (s == null || (_state != null && s.now < (_state as Snapshot).now)) { return; }
        _state = s;
    }

    // What the field shows now: the last state, with its readings aged to this moment.
    // With none yet, no readings at all, which shows as no reading.
    function snapshot() as Snapshot {
        var s = new Snapshot();
        var t = _state;
        if (t != null) {
            s.readings = t.readings;
            s.trend = t.trend;
            s.iob = t.iob;
        }
        s.now = Time.now().value();
        return s;
    }
}

// Garmin's phone messaging, for the field: Garmin Connect on the phone passes Harmonic's
// messages to and from the field's own app id.
class FieldLink {
    private var _heard as Method(message as Object or Null) as Void or Null = null;

    function initialize() {}

    // Hands every message from the phone to `heard`, as it arrives.
    function listen(heard as Method(message as Object or Null) as Void) as Void {
        _heard = heard;
        Communications.registerForPhoneAppMessages(method(:received));
    }

    function received(m as Communications.PhoneAppMessage) as Void {
        if (_heard != null) { (_heard as Method(message as Object or Null) as Void).invoke(m.data); }
    }

    // A refresh that does not arrive is asked again at the next ASK_AGAIN_S.
    function send(message as Dictionary) as Void {
        Communications.transmit(message, null, new Quiet());
    }
}

class Quiet extends Communications.ConnectionListener {
    function initialize() { ConnectionListener.initialize(); }
    function onComplete() as Void {}
    function onError() as Void {}
}
