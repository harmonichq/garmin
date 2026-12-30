import Toybox.Attention;
import Toybox.Audio;
import Toybox.Audio.Capture;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;

// Sends the sound while he talks: each block goes to the phone as it arrives, one message at a time.
// He taps to end it, and the phone answers with the words.
class Dictation {
    private const CAP = 60000;
    // Blocks that wait for the link go together, up to this: 16 KB crossed the real link at 12 KB/s (issue 430).
    private const LARGEST = 16384;

    private var _view as LogView;
    private var _done as Method() as Void;
    private var _timer as Timer.Timer = new Timer.Timer();
    // :idle, :listening, :stopping (waiting for the last blocks), :sending (waiting for the link), :words
    private var _step as Symbol = :idle;

    private var _run as Number = 0;
    private var _started as Number = 0;
    private var _stopped as Number = 0;
    private var _firstBlock as Number = -1;
    private var _lastAcked as Number = 0;
    private var _endAcked as Number = 0;
    private var _bytes as Number = 0;
    private var _blocks as Number = 0;

    private var _waiting as Array<ByteArray> = [];
    private var _message as Dictionary or Null = null; // on its way now
    private var _sentAt as Number = 0;
    private var _pieces as Number = 0;
    private var _failed as Number = 0;

    private var _madeUp as Array<ByteArray> = []; // the simulator build only

    function initialize(view as LogView, done as Method() as Void) {
        _view = view;
        _done = done;
    }

    function start() as Void {
        var tapped = System.getTimer();
        _run = tapped;
        _firstBlock = -1;
        _bytes = 0;
        _blocks = 0;
        _waiting = [];
        _message = null;
        _pieces = 0;
        _failed = 0;
        try {
            if (AUTO) {
                _madeUp = madeUpSpeech();
            } else {
                Capture.initializeAudioCapture(self, {
                    // One channel only: two restarts the watch (issue 430).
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
        } catch (e) {
            _view.say("Could not listen: " + e.getErrorMessage());
            finish();
            return;
        }
        _started = System.getTimer();
        System.println("dictation " + _run + ": listening " + (_started - tapped) + " ms after the tap");
        _step = :listening;
        _view.say("Listening: talk now");
        _view.say("Tap to end");
        _view.say("0 s");
        _timer.start(method(:tick), 1000, true);
    }

    // A tap ends the talking. True while a dictation runs, whatever the tap did.
    function tapped() as Boolean {
        if (_step == :listening) { stop(); }
        return _step != :idle;
    }

    private function stop() as Void {
        _step = :stopping;
        _stopped = System.getTimer();
        System.println("stop at " + (_stopped - _started) + " ms, " + _bytes + " bytes so far, " + _waiting.size() + " blocks waiting");
        _view.amend("Ended. Sending the rest");
        if (AUTO) {
            while (_madeUp.size() > 0) { nextMadeUp(); }
            onComplete();
        } else {
            Capture.stop();
        }
    }

    private function nextMadeUp() as Void {
        var block = _madeUp[0];
        _madeUp = _madeUp.slice(1, null);
        onData(block);
    }

    function onData(block as ByteArray) as Void {
        var now = System.getTimer();
        System.println("block " + _blocks + ": " + block.size() + " at " + (now - _started) + " ms");
        if (_step != :listening && _step != :stopping) { return; }
        if (_firstBlock < 0) { _firstBlock = now - _started; }
        _blocks++;
        _bytes += block.size();
        _waiting.add(block);
        send();
    }

    function onError(error as Capture.Error) as Void {
        _view.say("Listening failed: error " + error);
        finish();
    }

    function onComplete() as Void {
        System.println("recording complete at " + (System.getTimer() - _started) + " ms");
        if (_step == :listening) { _stopped = System.getTimer(); } // the watch ended it by itself
        else if (_step != :stopping) { return; }
        if (_bytes == 0) { _view.say("The watch recorded nothing"); finish(); return; }
        _step = :sending;
        send();
    }

    // ---- The link

    // Sends all that waits, up to LARGEST, unless a message is on its way. After the last block, the end marker.
    private function send() as Void {
        if (_message != null) { return; }
        if (_waiting.size() > 0) {
            var data = []b;
            while (_waiting.size() > 0 && (data.size() == 0 || data.size() + _waiting[0].size() <= LARGEST)) {
                data.addAll(_waiting[0]);
                _waiting = _waiting.slice(1, null);
            }
            _message = {"t" => "live", "r" => _run, "i" => _pieces, "d" => data};
            _pieces++;
        } else if (_step == :sending) {
            _message = {"t" => "liveEnd", "r" => _run, "n" => _pieces, "b" => _bytes, "ms" => _stopped - _started};
        } else {
            return;
        }
        transmit();
    }

    private function transmit() as Void {
        _sentAt = System.getTimer();
        try {
            Communications.transmit(_message as Dictionary, null, new Sent(method(:sent)));
        } catch (e) {
            System.println("transmit refused: " + e.getErrorMessage());
            _failed++;
            _view.say("Could not send: " + e.getErrorMessage());
            giveUp();
        }
    }

    function sent(ok as Boolean) as Void {
        var message = _message;
        if (message == null) { return; }
        var now = System.getTimer();
        var end = "liveEnd".equals(message["t"]);
        System.println((end ? "end" : "piece " + message["i"] + ", " + (message["d"] as ByteArray).size() + " bytes")
            + (ok ? " acknowledged" : " FAILED") + " after " + (now - _sentAt) + " ms, at " + (now - _started) + " ms");
        if (!ok) {
            _failed++;
            if (_failed > 5) { giveUp(); } else { transmit(); }
            return;
        }
        _message = null;
        if (end) {
            _endAcked = now;
            // The words may be here before the watch hears that the end marker arrived.
            if (_step == :sending) { _step = :words; _view.amend("Waiting for the words"); }
            return;
        }
        _lastAcked = now;
        send();
    }

    // The phone's answer: the words, who read them, and how much sound ("s", ms) it made of the pieces.
    function heard(d as Dictionary) as Void {
        if (d["r"] != _run || (_step != :words && _step != :sending)) { return; }
        var now = System.getTimer();
        _view.amend("Words " + seconds(now - _stopped) + " after end:");
        var top = _view.mark();
        _view.say("" + d["words"]);
        _view.say("by " + d["by"]);
        _view.say("First block " + seconds(_firstBlock) + " after start");
        _view.say("Last piece in " + seconds(_lastAcked - _stopped) + " after end");
        _view.say(_bytes + " bytes, " + _pieces + " pieces, " + _failed + " failed");
        _view.say("Listened " + seconds(_stopped - _started) + ", phone got " + seconds(d["s"] as Number) + " of sound");
        System.println("words at " + (now - _started) + " ms, " + (now - _stopped) + " ms after end, end marker acknowledged at " + (_endAcked - _started) + " ms, "
            + _blocks + " blocks, free " + System.getSystemStats().freeMemory);
        _view.showFrom(top);
        finish();
    }

    // ---- Time

    function tick() as Void {
        var now = System.getTimer();
        if (_step == :listening) {
            _view.amend((now - _started) / 1000 + " s, " + (_firstBlock < 0 ? "no sound yet" : _bytes / 1024 + " KB"));
            // A dark screen would take his tap to end it as a tap to wake it.
            try { Attention.backlight(true); } catch (e) { System.println("backlight: " + e.getErrorMessage()); }
            if (AUTO && now - _started >= 3000) {
                if (_madeUp.size() > 2) { nextMadeUp(); } else { stop(); }
                return;
            }
            if (now - _started >= CAP) { stop(); }
        } else if (_step == :stopping && now - _stopped > 5000) {
            System.println("the watch never said the recording ended");
            onComplete();
        } else if (_message != null && now - _sentAt > 30000) {
            _view.say("No answer from the link");
            giveUp();
        } else if (now - _stopped > 180000) {
            giveUp();
        }
    }

    private function giveUp() as Void {
        _view.say("Gave up: " + _pieces + " pieces, " + _failed + " failed");
        if (_step == :listening && !AUTO) { Capture.stop(); }
        finish();
    }

    private function finish() as Void {
        _timer.stop();
        _step = :idle;
        _message = null;
        _done.invoke();
    }

    private function seconds(ms as Number) as String { return (ms / 1000.0).format("%.1f") + " s"; }
}
