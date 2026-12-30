import Toybox.Attention;
import Toybox.Audio;
import Toybox.Audio.Capture;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;

// What listening needs of the watch: its microphone, a buzz, and its screen kept lit.
typedef Mic as interface {
    // Hands `to` each block of sound, and says once the recording is over.
    function listen(to as Speech) as Void;
    function stop() as Void;
    function buzz() as Void;
    function light() as Void;
};

// One sentence he says, from the tap on the microphone to the meal the phone makes of it
// (system spec: Speak a meal). The sound goes to the phone while he talks, one message at
// a time, then the end marker, and then it waits for the words and the meal. The rest of
// the sound still goes once he has left its screen.
class Speech {
    static const LONGEST_MS = 60000;   // he may talk this long
    static const ENDS_MS = 5000;       // the watch says the recording is over within this, or it goes on
    static const WORDS_MS = 90000;     // the phone's words come within this of the end marker
    static const MEAL_MS = 150000;     // and the meal within this of the words
    static const PIECE = 16384;        // the most sound in one message, in bytes
    static const REPORT_MS = 30000;    // the link says what became of a message within this
    static const RESENDS = 5;          // how often a message that failed goes again
    static const TICK_MS = 80;

    // :starting, :talking, :working, then :ready with the meal, or what went wrong:
    // :nothing heard, :noFood, :noAnswer, or a phone that cannot listen, :open or :mic.
    // :dropped after Back.
    var step as Symbol = :starting;
    var since as Number = 0;              // System.getTimer() when what it waits for began
    var words as String or Null = null;   // what the phone heard
    var meal as Meal or Null = null;
    var mic as Mic;
    var onChange as Method() as Void or Null = null;

    private var _id as String = "";
    private var _over as Boolean = false;             // the recording is over
    private var _blocks as Array<ByteArray> = [];     // sound that waits for the link
    private var _piece as ByteArray or Null = null;   // the sound on its way, kept until it arrives
    private var _pieces as Number = 0;                // how many have arrived
    private var _sending as Boolean = false;          // a message is on its way
    private var _sentAt as Number = 0;                // System.getTimer() when it went
    private var _failed as Number = 0;                // how often this one has failed
    private var _timer as Timer.Timer = new Timer.Timer();

    function initialize() { mic = $.mic(); }

    // Listens, if the phone can.
    function start() as Void {
        var speak = phone().snapshot().speak;
        if (!"ready".equals(speak)) {
            step = "open".equals(speak) ? :open : "mic".equals(speak) ? :mic : :noAnswer;
            return;
        }
        _id = phone().startMeal(method(:heard));
        since = System.getTimer();
        _timer.start(method(:turn), TICK_MS, true);
        try {
            mic.listen(self);
        } catch (e) {
            System.println("Harmonic: could not listen: " + e.getErrorMessage());
            _over = true;
            finish(:nothing);
        }
    }

    // Done, or his time is up.
    function done() as Void {
        step = :working;
        since = System.getTimer();
        mic.stop();
        changed();
    }

    // He left its screen: while he may talk, that drops the recording. Later it still goes.
    function leave() as Void {
        if (listening()) {
            finish(:dropped);
            phone().dropSound(_id);
        }
        _timer.stop();
        if (step == :working && !_over) { app().endLater(self); }
    }

    private function listening() as Boolean { return step == :starting || step == :talking; }

    // A block of sound. The first one says that the watch hears him.
    function onData(block as ByteArray) as Void {
        if (_over) { return; }
        if (step == :starting) {
            step = :talking;
            since = System.getTimer();
            mic.buzz();
            changed();
        }
        _blocks.add(block);
        send();
    }

    function onError(error as Capture.Error) as Void {
        if (_over) { return; }
        System.println("Harmonic: listening failed: " + error);
        finish(:nothing);
        phone().dropSound(_id);
    }

    function onComplete() as Void {
        if (_over) { return; }
        _over = true;
        step = :working;
        since = System.getTimer();
        changed();
        if (_pieces == 0 && !_sending) { finish(:nothing); }
        else { send(); }
    }

    // Sends all that waits, up to PIECE, or the end marker after the last, unless a
    // message is on its way.
    private function send() as Void {
        if (_sending) { return; }
        if (_piece == null && _blocks.size() > 0) {
            var data = []b;
            while (_blocks.size() > 0 && data.size() + _blocks[0].size() <= PIECE) {
                data.addAll(_blocks[0]);
                _blocks = _blocks.slice(1, null);
            }
            _piece = data;
        }
        if (_piece == null && !_over) { return; }
        _sending = true;
        _sentAt = System.getTimer();
        if (_over) { since = _sentAt; }
        if (_piece != null) { phone().sendSound(_id, _pieces, _piece as ByteArray, method(:sent)); }
        else { phone().endSound(_id, _pieces, method(:sent)); }
    }

    // Whether the message on its way arrived.
    function sent(ok as Boolean) as Void {
        _sending = false;
        if (step != :working && !listening()) { return; }
        if (!ok) {
            _failed++;
            if (_failed > RESENDS) { finish(:noAnswer); }
            else { send(); }
            return;
        }
        _failed = 0;
        if (_piece != null) {
            _piece = null;
            _pieces++;
            send();
        }
    }

    // The phone's `words` or `meal` for this recording.
    function heard(m as Dictionary) as Void {
        if (step != :working) { return; }
        if ("words".equals(m["type"])) {
            var w = m["words"];
            if (!(w instanceof String)) { return; }
            if (w.length() == 0) { finish(:nothing); return; }
            words = w;
            _sending = false;   // it has the end marker, whatever the link says
            since = System.getTimer();
            changed();
            return;
        }
        var got = Meal.read(m);
        if (got == null) { return; }
        got.words = words;
        meal = got;
        finish(got.foods.size() == 0 ? :noFood : :ready);
    }

    function turn() as Void {
        tick(System.getTimer());
        changed();
    }

    // now: System.getTimer().
    function tick(now as Number) as Void {
        if (_sending && now - _sentAt >= REPORT_MS) {
            finish(:noAnswer);
            return;
        }
        var waited = now - since;
        if (listening()) {
            mic.light();
            if (waited >= LONGEST_MS) {
                mic.buzz();
                done();
            }
        } else if (step == :working) {
            if (!_over) {
                if (waited >= ENDS_MS) { onComplete(); }
            } else if (waited >= (words == null ? WORDS_MS : MEAL_MS)) {
                finish(:noAnswer);
            }
        }
    }

    private function finish(how as Symbol) as Void {
        step = how;
        _timer.stop();
        _blocks = [];
        _piece = null;
        if (!_over) {
            _over = true;
            mic.stop();
        }
        changed();
    }

    private function changed() as Void {
        if (onChange != null) { (onChange as Method() as Void).invoke(); }
    }
}

// The watch's own microphone.
class WatchMic {
    private var _lit as Number = 0;   // System.getTimer() when the screen was last asked to stay lit

    function initialize() {}

    function listen(to as Speech) as Void {
        Capture.initializeAudioCapture(to, {
            // One channel only: two restart the watch.
            :format => {
                :containerFormat => Audio.CONTAINER_OGG, :codec => Audio.CODEC_OPUS,
                :frequency => Audio.FREQ_16_KHZ, :channels => Audio.CHANNEL_MONO
            } as Audio.AudioFormat,
            :windowFilledBehavior => Capture.WINDOW_FILLED_CONTINUE,
            :windowSize => 4096,
            :filters => []
        } as Capture.Settings);
        Capture.start();
    }

    function stop() as Void { Capture.stop(); }

    function buzz() as Void { Attention.vibrate([new Attention.VibeProfile(75, 200)]); }

    // Once a second is enough. The watch may refuse after a minute; then it dims as usual.
    function light() as Void {
        var now = System.getTimer();
        if (now - _lit < 1000) { return; }
        _lit = now;
        try {
            Attention.backlight(true);
        } catch (e) {
            System.println("Harmonic: the screen was not kept lit: " + e.getErrorMessage());
        }
    }
}

// A test build has the made-up microphone, so it never records (as Start.link).
function mic() as Mic {
    if ($ has :MadeUpMic) { return new $.MadeUpMic() as Mic; }
    return new WatchMic();
}
