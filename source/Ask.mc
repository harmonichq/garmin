import Toybox.Lang;
import Toybox.System;

// How long the watch waits for any answer before it shows No answer (Not logged for
// carbs). The phone does not act on a bolus or cancel more than 60 seconds after it was
// sent (system spec, rule 2), so after 70 seconds a lost request can no longer start.
const WAIT_MS = 70000;

// One request from a result screen and what came of it: Sending, Checking, Canceling or
// Logging, then the result. It waits for one answer at a time, takes only the answer
// whose id it is waiting for, and gives up after WAIT_MS: its screen's spinner calls
// tick() while it waits.
class Ask {
    var kind as Symbol;
    var tenths as Number = 0;           // the bolus, in tenths of a unit
    var grams as Number = 0;            // the carbs: logged, or the bolus's
    var bolusId as String or Null = null;
    var delivered as Number or Null = null;
    var onChange as Method() as Void or Null = null;

    private var _waiting as String or Null = null;
    private var _since as Number = 0;   // System.getTimer() when it was sent

    function initialize(kind as Symbol) {
        self.kind = kind;
    }

    // Sends this request, once: a second call while it waits does nothing.
    function start() as Void {
        if (_waiting != null) { return; }
        var phone = app().phone;
        if (kind == :sending) {
            _waiting = phone.bolus(tenths, grams, method(:onBolus));
            bolusId = _waiting;
        } else if (kind == :checking) {
            _waiting = phone.check(bolusId as String, method(:onBolus));
        } else if (kind == :canceling) {
            _waiting = phone.cancel(bolusId as String, method(:onCancel));
        } else if (kind == :logging) {
            _waiting = phone.logCarbs(grams, method(:onLog));
        } else {
            return;
        }
        _since = System.getTimer();
    }

    // Try again and Check again. Not sent sends a new bolus; the others repeat.
    function retry() as Void {
        if (_waiting != null || !hasButton()) { return; }
        kind = kind == :notSent ? :sending : kind == :noAnswer ? :checking
             : kind == :cancelNoAnswer ? :canceling : :logging;
        start();
        changed();
    }

    function waiting() as Boolean {
        return kind == :sending || kind == :checking || kind == :canceling || kind == :logging;
    }

    function hasButton() as Boolean {
        return kind == :notSent || kind == :noAnswer || kind == :cancelNoAnswer || kind == :notLogged;
    }

    // A result that closes by itself.
    function closes() as Boolean {
        return kind == :sent || kind == :logged || kind == :canceled;
    }

    function onBolus(a as Answer) as Void {
        if (!settle(a)) { return; }
        kind = a.outcome.equals("sent") ? :sent : a.outcome.equals("notSent") ? :notSent : :noAnswer;
        changed();
    }

    function onCancel(a as Answer) as Void {
        if (!settle(a)) { return; }
        kind = a.outcome.equals("canceled") ? :canceled : :cancelNoAnswer;
        delivered = a.delivered;
        changed();
    }

    function onLog(a as Answer) as Void {
        if (!settle(a)) { return; }
        kind = a.outcome.equals("logged") ? :logged : :notLogged;
        changed();
    }

    function tick() as Void {
        if (_waiting != null && System.getTimer() - _since >= WAIT_MS) { timeout(); }
    }

    // No answer in time.
    function timeout() as Void {
        if (_waiting == null) { return; }
        _waiting = null;
        kind = kind == :logging ? :notLogged : kind == :canceling ? :cancelNoAnswer : :noAnswer;
        changed();
    }

    // Takes the answer if it is the one waited for.
    private function settle(a as Answer) as Boolean {
        if (_waiting == null || !a.id.equals(_waiting)) { return false; }
        _waiting = null;
        return true;
    }

    private function changed() as Void {
        if (onChange != null) { (onChange as Method() as Void).invoke(); }
    }
}
