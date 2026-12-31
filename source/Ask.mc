import Toybox.Lang;
import Toybox.System;

// How long the watch waits for any answer before it shows No answer (Not logged for
// carbs). The phone does not act on a bolus or cancel more than 60 seconds after it was
// sent (system spec, rule 2), so after 70 seconds a lost request can no longer start.
const WAIT_MS = 70000;

// When a cancel's answer counts as late. The phone answers a cancel once the pump has
// stopped the bolus and reported it, normally well within this; then the watch asks for
// itself with checks rather than wait for an answer that may have been lost.
const CANCEL_LATE_MS = 20000;

const NO_PHONE = "No answer from phone";

// One request and what came of it: a quote after Next, or Sending, Checking, Canceling or
// Logging, then the result. For a meal he said, Saving comes before the quote or Logging. It waits for one answer at a time, takes only the answer
// whose id it is waiting for, and gives up after WAIT_MS: its screen's spinner calls
// tick() while it waits. A cancel, with the checks and follows after it, ends within
// WAIT_MS of its start.
class Ask {
    var kind as Symbol;
    var hundredths as Number = 0;       // the bolus, in hundredths of a unit
    var grams as Number = 0;            // the carbs: logged, or the bolus's
    var had as [Candy, Number] or Null = null;   // which candy, and how many, those carbs are
    var bolusId as String or Null = null;
    var delivered as Number or Null = null;   // thousandths, as the pump reports them
    // :preBolus or :finish for a quote of a pre-bolus or its Finish; null for a plain bolus.
    var pre as Symbol or Null = null;
    var quote as Answer or Null = null;       // the quote, once it is in
    var more as Dictionary = {};              // a pre-bolus's, a Finish's or an extended one's own fields, sent with it
    var asked as Asked or Null = null;        // the suggestion delivered, or the Carbs needed logged
    var over as Boolean = false;              // it no longer stood, so Try again could not send it
    // False for a bolus opened from the home screen, which knows its units and not what it
    // was: a suggested bolus, a Finish or a pre-bolus tried again as a plain bolus would
    // skip the phone's checks for it.
    var canResend as Boolean = true;
    var preBolusId as String or Null = null;  // the pre-bolus the X ended
    var extended as Extended or Null = null;  // the extended bolus the X stops
    var meal as Meal or Null = null;          // the spoken meal the carbs are
    var saveFor as Symbol = :quoting;         // what follows once it is saved: :quoting, or :logging
    var why as String or Null = null;         // why it was not saved
    var onChange as Method() as Void or Null = null;

    private var _waiting as String or Null = null;
    private var _lost as String or Null = null;   // the log request no answer came to: Try again sends it again
    private var _since as Number = 0;   // System.getTimer() when it was sent
    private var _follow as Boolean = false;   // Canceling: watch the phone's state
    private var _canceling as Boolean = false;   // the phone has shown this cancel under way
    private var _cancelId as String or Null = null;   // the cancel's own request, answered until it ends
    private var _looked as Number = 0;
    private var _cancelFrom as Number or Null = null;   // when this cancel's clock started
    private var _checked as Number or Null = null;      // when following last sent a check

    function initialize(kind as Symbol) {
        self.kind = kind;
    }

    // Sends this request, once: a second call while it waits does nothing.
    function start() as Void {
        if (_waiting != null) { return; }
        var phone = $.phone();
        if (kind == :quoting) {
            _waiting = pre == :preBolus ? phone.quotePreBolus(method(:onQuote)) : phone.quote(grams, method(:onQuote));
        } else if (kind == :sending) {
            _waiting = asked != null ? phone.deliver(asked as Suggestion, hundredths, method(:onBolus))
                     : phone.bolus(hundredths, grams, more, method(:onBolus));
            bolusId = _waiting;
        } else if (kind == :checking) {
            _waiting = phone.check(bolusId as String, method(:onBolus));
        } else if (kind == :canceling) {
            _waiting = phone.cancel(bolusId as String, method(:onCancel));
            _cancelId = _waiting;
        } else if (kind == :stopping) {
            _waiting = phone.stopExtended(extended as Extended, method(:onStop));
        } else if (kind == :saving) {
            _waiting = phone.saveMeal((meal as Meal).id, method(:onSaved));
        } else if (kind == :logging) {
            _waiting = asked != null ? phone.logNeeded(asked as CarbsNeeded, grams, _lost, method(:onLog)) : phone.logCarbs(grams, had, meal, _lost, method(:onLog));
        } else {
            return;
        }
        _since = System.getTimer();
        if (kind == :canceling && _cancelFrom == null) {
            // A cancel follows the phone's state from the start, so its own answer is not
            // the only way to learn how it ended.
            _cancelFrom = _since;
            _follow = true;
            _canceling = false;
        }
        if (_cancelFrom != null) { _since = _cancelFrom as Number; }
    }

    // Try again and Check again. Not sent sends a new bolus, if the home screen would
    // still offer one; otherwise it goes back there. The others repeat. Undo, after the X,
    // makes the pre-bolus wait again and goes back there.
    function retry() as Void {
        if (_waiting != null || !hasButton()) { return; }
        if (kind == :ended) {
            phone().undoEndPreBolus(preBolusId as String);
            kind = :gone;
            changed();
            return;
        }
        if (kind == :notSent && !bolusOffered()) {
            kind = :gone;
            changed();
            return;
        }
        kind = kind == :notSent ? :sending : kind == :noAnswer ? :checking
             : kind == :cancelNoAnswer ? (extended == null ? :canceling : :stopping) : kind == :notSaved ? :saving : :logging;
        start();
        changed();
    }

    function waiting() as Boolean {
        return kind == :quoting || kind == :sending || kind == :checking || kind == :canceling || kind == :stopping || kind == :logging || kind == :saving;
    }

    function hasButton() as Boolean {
        return !over && ((kind == :notSent && canResend) || kind == :noAnswer || kind == :cancelNoAnswer || kind == :notLogged || kind == :notSaved || kind == :ended);
    }

    // A result that closes by itself.
    function closes() as Boolean {
        return kind == :sent || kind == :logged || kind == :canceled || kind == :stopped || kind == :changedOnPhone;
    }

    // The meal's carbs are used only once it is saved, and not once he changed it on the phone.
    function onSaved(a as Answer) as Void {
        if (!settle(a)) { return; }
        if (a.outcome.equals("saved")) {
            kind = saveFor;
            start();
        } else if (a.outcome.equals("changed")) {
            kind = :changedOnPhone;
        } else {
            kind = :notSaved;
            why = a.why == null ? NO_PHONE : a.why;
        }
        changed();
    }

    // A quote counts only for the carbs it was asked for.
    function onQuote(a as Answer) as Void {
        if (a.carbs != grams || !settle(a)) { return; }
        quote = a;
        if ("finish".equals(a.kind) && a.preBolusId != null) { pre = :finish; }
        kind = a.outcome.equals("noAnswer") ? :quoteNoAnswer : :quoted;
        changed();
    }

    // The answer to a bolus or a check. A check can find the bolus canceled, or still
    // being canceled; then Canceling follows the phone's state. It can find it still
    // sending; then Sending follows the phone's state until the check's wait ends.
    // During a cancel, a check that cannot say how it ended is Bolus may still be
    // running, as when the cancel's wait ends.
    function onBolus(a as Answer) as Void {
        if (!settle(a)) { return; }
        var o = a.outcome;
        if (o.equals("canceled")) {
            kind = :canceled;
            delivered = a.delivered;
        } else if (o.equals("canceling")) {
            follow();
        } else if (o.equals("sending") && _cancelFrom == null) {
            kind = :sending;
            _follow = true;
        } else if (o.equals("sent") || o.equals("notSent")) {
            kind = o.equals("sent") ? :sent : :notSent;
            over = a.gone && kind == :notSent;
        } else {
            kind = o.equals("cancelNoAnswer") || _cancelFrom != null ? :cancelNoAnswer : :noAnswer;
        }
        if (kind != :canceling && kind != :sending) { endCancel(); }
        changed();
    }

    // Keeps Canceling and watches the phone's state, on the clock the cancel started.
    private function follow() as Void {
        if (_cancelFrom == null) { _cancelFrom = _since; }
        kind = :canceling;
        _follow = true;
        _canceling = true;
        _since = _cancelFrom as Number;
    }

    private function endCancel() as Void {
        _follow = false;
        _canceling = false;
        _cancelId = null;
        _cancelFrom = null;
        _checked = null;
    }

    // Canceling ends when the phone's state shows how the cancel ended: Canceled at any
    // time, Cancel no answer only once the state or an answer has shown this cancel
    // canceling, since an earlier cancel's may still be there. A bolus that leaves the
    // state is no longer running, so the watch checks it to learn which. It also checks
    // once the cancel has gone CANCEL_LATE_MS without an answer, even with the bolus
    // still in the state, since the answer and the states after it may all have been
    // lost. Checks go at most once every 10 seconds, so one whose answer was lost is
    // sent again. Sending ends when the state shows it sent or not. Both read the
    // phone's own state, not the bolus the watch saved.
    private function look(now as Number) as Void {
        var b = phone().reported();
        if (kind == :sending) {
            if (b != null && b.id.equals(bolusId) && (b.outcome.equals("sent") || b.outcome.equals("notSent"))) {
                kind = b.outcome.equals("sent") ? :sent : :notSent;
                endCancel();
                changed();
            }
            return;
        }
        var named = b != null && b.id.equals(bolusId);
        if (named) {
            var o = (b as Bolus).outcome;
            if (o.equals("canceling")) {
                _canceling = true;
            } else if (o.equals("canceled") || (o.equals("cancelNoAnswer") && _canceling)) {
                kind = o.equals("canceled") ? :canceled : :cancelNoAnswer;
                delivered = (b as Bolus).delivered;
                endCancel();
                changed();
                return;
            }
            if (now - (_cancelFrom as Number) < CANCEL_LATE_MS) { return; }
        }
        if (_checked != null && now - (_checked as Number) < 10000) { return; }
        _checked = now;
        _waiting = null;   // the cancel's or an earlier check's answer: the check answers instead
        kind = :checking;
        start();
        changed();
    }

    // Taken while the cancel lasts, even after a check took over the wait.
    function onCancel(a as Answer) as Void {
        if (_cancelId == null || !a.id.equals(_cancelId)) { return; }
        _waiting = null;
        if (a.outcome.equals("canceling")) {
            follow();
        } else {
            kind = a.outcome.equals("canceled") ? :canceled : :cancelNoAnswer;
            delivered = a.delivered;
            endCancel();
        }
        changed();
    }

    // The answer to the X on an extended bolus. Unlike a cancel it follows no bolus in the
    // phone's state, which names one with a later part only if Harmonic sent it: only this answer ends it.
    function onStop(a as Answer) as Void {
        if (!settle(a)) { return; }
        kind = a.outcome.equals("canceled") ? :stopped : :cancelNoAnswer;
        delivered = a.delivered;
        if (kind == :stopped) { phone().stopped(extended as Extended); }
        changed();
    }

    function onLog(a as Answer) as Void {
        if (!settle(a)) { return; }
        _lost = null;   // the phone gives this id the same answer from now on
        kind = a.outcome.equals("logged") ? :logged : :notLogged;
        over = a.gone && kind == :notLogged;
        // Logged, it asks no more, before the phone's next state says so.
        if (kind == :logged && asked != null) { phone().hide((asked as Asked).run); }
        changed();
    }

    // now: System.getTimer().
    function tick(now as Number) as Void {
        if (_follow && now - _looked >= 1000) {
            _looked = now;
            look(now);
        }
        if ((_waiting != null || _follow) && now - _since >= WAIT_MS) { timeout(); }
    }

    // No answer in time.
    function timeout() as Void {
        if (_waiting == null && !_follow) { return; }
        if (kind == :logging) { _lost = _waiting; }
        _waiting = null;
        if (kind == :saving) { why = NO_PHONE; }
        kind = kind == :quoting ? :quoteNoAnswer : kind == :logging ? :notLogged : kind == :saving ? :notSaved
             : kind == :canceling || kind == :stopping || _cancelFrom != null ? :cancelNoAnswer : :noAnswer;
        endCancel();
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
