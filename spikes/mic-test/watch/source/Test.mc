import Toybox.Application;
import Toybox.Audio;
import Toybox.Audio.Capture;
import Toybox.Communications;
import Toybox.Cryptography;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;

// Every step of the test, one at a time: record, send in pieces, hear the words, time food lists.
class Test {
    // What the watch can record in one channel, smallest first.
    var formats as Array<Dictionary> = [];

    private var _view as LogView;
    private var _timer as Timer.Timer = new Timer.Timer();
    private var _step as Symbol = :idle;
    private var _started as Number = 0;

    private var _pieces as Array<ByteArray> = [];
    private var _bytes as Number = 0;
    private var _format as String = "made-up bytes";

    private var _run as Number = 0;
    private var _size as Number = 0;
    private var _part as Number = 0;
    private var _failed as Number = 0;
    private var _hash as Cryptography.Hash or Null = null;
    private var _queue as Array<Number> = [];
    private var _lists as Array<Number> = [];
    private var _dictation as Dictation;
    private var _autoNext as Number = 0;

    function initialize(view as LogView) {
        _view = view;
        _dictation = new Dictation(view, method(:next));
        findFormats();
        Communications.registerForPhoneAppMessages(method(:heard));
        if (Communications has :registerForPhoneAppMessageErrors) {
            Communications.registerForPhoneAppMessageErrors(method(:refused));
        }
        _view.say("Mic test: tap to start");
        if (AUTO) { _timer.start(method(:auto), 2000, false); }
    }

    private function findFormats() as Void {
        var rates = ["8k", "11k", "12k", "16k", "22k", "24k", "32k", "44k"];
        var boxes = ["WAV", "OGG"];
        var codecs = ["PCM", "Opus"];
        for (var c = 1; c >= 0; c--) {
            for (var b = 1; b >= 0; b--) {
                var mono = "";
                var stereo = "";
                for (var f = 0; f < 8; f++) {
                    var mode = {
                        :containerFormat => b as Audio.ContainerFormat, :codec => c as Audio.Codec,
                        :frequency => f as Audio.SamplingFrequency, :channels => Audio.CHANNEL_MONO
                    };
                    if (Capture.isFormatSupported(mode as Audio.AudioFormat)) {
                        mono += " " + rates[f];
                        // Ten seconds of 16k PCM is 320 KB of the app's 768 KB, and speech needs no more.
                        if (f <= 3) { formats.add({:name => codecs[c] + " " + rates[f] + " " + boxes[b], :format => mode, :window => 4096}); }
                    }
                    // A copy: the mode above is the one a recording uses, and changing it made every recording stereo.
                    var two = {
                        :containerFormat => b as Audio.ContainerFormat, :codec => c as Audio.Codec,
                        :frequency => f as Audio.SamplingFrequency, :channels => Audio.CHANNEL_STEREO
                    };
                    if (Capture.isFormatSupported(two as Audio.AudioFormat)) { stereo += " " + rates[f]; }
                }
                if (!mono.equals("") || !stereo.equals("")) {
                    _view.say(codecs[c] + " in " + boxes[b] + ": mono" + mono + "; stereo" + (stereo.equals("") ? " no" : stereo));
                }
            }
        }
        // The Venu 4 restarted a moment into every recording with a 4096-byte window (issue 430): the same format with the
        // watch's own window, and with a large one, come first.
        var first = [] as Array<Dictionary>;
        for (var i = 0; i < formats.size(); i++) {
            if ((formats[i][:name] as String).equals("Opus 16k OGG")) {
                first.add({:name => "Opus 16k MONO", :format => formats[i][:format], :window => 4096});
            }
        }
        first.addAll(formats);
        formats = first;
        if (formats.size() == 0) { _view.say("No recording format is supported"); }
    }

    // A tap while something runs stops a recording early, and is ignored otherwise.
    function tapped() as Boolean {
        if (_dictation.tapped()) { return true; }
        if (_step == :recording) { stopRecording(); }
        return _step != :idle;
    }

    function dictate() as Void { _dictation.start(); }

    // ---- Recording

    function record(which as Number) as Void {
        _pieces = [];
        _bytes = 0;
        _format = formats[which][:name] as String;
        _step = :recording;
        try {
            System.println("record " + _format + ": state " + Capture.getState() + ", free " + System.getSystemStats().freeMemory);
            var options = {
                :format => formats[which][:format] as Audio.AudioFormat,
                :windowFilledBehavior => Capture.WINDOW_FILLED_CONTINUE,
                :filters => []  // As Garmin's own example. The watch restarted with its filters and without them (issue 430).
            };
            if (formats[which][:window] != null) { options[:windowSize] = formats[which][:window] as Number; }
            var settings = Capture.initializeAudioCapture(self, options as Capture.Settings);
            System.println("initialized: " + settings);
            _started = System.getTimer();
            Capture.start();
            System.println("started: state " + Capture.getState());
            _view.say("Recording " + _format + ": speak");
            _timer.start(method(:stopRecording), 10000, false);
        } catch (e) {
            _step = :idle;
            _view.say("Could not record: " + e.getErrorMessage());
            next();
        }
    }

    function stopRecording() as Void {
        _timer.stop();
        if (_step != :recording) { return; }
        _step = :stopping;
        // In case the watch never says the recording ended: go on with what came.
        _timer.start(method(:onComplete), 5000, false);
        System.println("stopping");
        Capture.stop();
    }

    function onData(audioData as ByteArray) as Void {
        System.println("onData " + audioData.size() + " at " + (System.getTimer() - _started) + " ms, free " + System.getSystemStats().freeMemory);
        _pieces.add(audioData);
        _bytes += audioData.size();
    }

    function onError(error as Capture.Error) as Void {
        System.println("onError " + error);
        _timer.stop();
        _step = :idle;
        _view.say("Recording failed: error " + error);
        next();
    }

    function onComplete() as Void {
        if (_step != :recording && _step != :stopping) { return; }
        _timer.stop();
        var ms = System.getTimer() - _started;
        _view.say(_format + ": " + _bytes + " bytes in " + seconds(ms));
        _step = :idle;
        if (_bytes == 0) { next(); return; }
        _queue = [4096];
        sendNext(true);
    }

    // ---- Sending

    // The last recording again, in pieces of each size, then whole.
    function speed() as Void {
        if (_bytes == 0) {
            // No recording yet: 24,000 made-up bytes, about ten seconds of Opus.
            for (var i = 0; i < 6; i++) { _pieces.add(Cryptography.randomBytes(4000)); }
            _bytes = 24000;
        }
        _queue = [1024, 4096, 8192];
        // A message of 16 KB or more ended the simulator's link for good, so only a watch tries those.
        if (!AUTO) {
            _queue.add(16384);
            if (_bytes > 16384 && _bytes < 100000) { _queue.add(_bytes); }
        }
        sendNext(false);
    }

    private function sendNext(wantWords as Boolean) as Void {
        if (_queue.size() == 0) { _step = :idle; next(); return; }
        _size = _queue[0];
        _queue = _queue.slice(1, null);
        _step = wantWords ? :sendForWords : :sendForSpeed;
        _run = System.getTimer();
        _part = 0;
        _failed = 0;
        _hash = new Cryptography.Hash({:algorithm => Cryptography.HASH_MD5});
        _view.say("Sending " + parts() + " x " + _size);
        _started = System.getTimer();
        sendPart(true);
    }

    private function parts() as Number { return (_bytes + _size - 1) / _size; }

    private function sendPart(first as Boolean) as Void {
        var from = _part * _size;
        var data = cut(from, from + _size > _bytes ? _bytes : from + _size);
        if (first) { (_hash as Cryptography.Hash).update(data); }
        var message = {"t" => "part", "r" => _run, "i" => _part, "n" => parts(), "d" => data};
        if (_part == parts() - 1) {
            message["f"] = _format;
            message["w"] = _step == :sendForWords;
            message["h"] = (_hash as Cryptography.Hash).digest();
        }
        wait(60000);
        try {
            Communications.transmit(message, null, new Sent(method(:sent)));
        } catch (e) {
            _view.say("transmit refused: " + e.getErrorMessage());
            sent(false);
        }
    }

    private function cut(from as Number, to as Number) as ByteArray {
        var out = []b;
        var at = 0;
        for (var i = 0; i < _pieces.size() && at < to; i++) {
            var piece = _pieces[i];
            var a = from > at ? from - at : 0;
            var b = to - at < piece.size() ? to - at : piece.size();
            if (a < b) { out.addAll(piece.slice(a, b)); }
            at += piece.size();
        }
        return out;
    }

    function sent(ok as Boolean) as Void {
        if (_step != :sendForWords && _step != :sendForSpeed) { return; }
        if (!ok) {
            _failed++;
            if (_failed > 5) { giveUp(); return; }
            // The hash holds every part but a last one already finished: start this run's part again.
            if (_part == parts() - 1) { rehash(); }
            sendPart(false);
            return;
        }
        _view.amend("Sent " + (_part + 1) + " of " + parts() + " x " + _size);
        if (_part < parts() - 1) {
            _part++;
            sendPart(true);
        } else {
            wait(60000); // for the phone's "got"
        }
    }

    // digest() ends a hash, so a last part sent again needs it made again.
    private function rehash() as Void {
        var hash = new Cryptography.Hash({:algorithm => Cryptography.HASH_MD5});
        for (var i = 0; i < _pieces.size(); i++) { hash.update(_pieces[i]); }
        _hash = hash;
    }

    // ---- The phone's answers

    function heard(m as Communications.PhoneAppMessage) as Void {
        var d = m.data;
        if (!(d instanceof Dictionary)) { return; }
        var t = d["t"];
        if ("liveWords".equals(t)) { _dictation.heard(d); return; }
        var ms = System.getTimer() - _started;
        if ("got".equals(t) && d["r"] == _run && (_step == :sendForWords || _step == :sendForSpeed)) {
            _timer.stop();
            var rate = ms > 0 ? _bytes / 1.024 / ms : 0.0;
            _view.say(_size + "s: " + seconds(ms) + ", " + rate.format("%.1f") + " KB/s, " + _failed + " failed, "
                + (d["ok"] == true ? "intact" : "DAMAGED"));
            if (_step == :sendForWords) {
                _step = :words;
                wait(180000); // up to three minutes, for every recognizer in turn
            } else {
                sendNext(false);
            }
        } else if ("words".equals(t) && d["r"] == _run && _step == :words) {
            _timer.stop();
            _view.say("Words after " + seconds(ms) + " (" + d["by"] + "): " + d["words"]);
            _step = :idle;
            next();
        } else if ("foods".equals(t) && _step == :foods) {
            _timer.stop();
            var foods = d["foods"] as Array;
            _view.say(foods.size() + " foods: " + seconds(ms) + ", memory " + System.getSystemStats().usedMemory / 1024 + " KB");
            if (foods.size() == 10) {
                for (var i = 0; i < 4; i++) {
                    var food = foods[i] as Dictionary;
                    _view.say(food["n"] + " " + food["c"] + " g");
                }
            }
            nextList();
        }
    }

    function refused(error as Communications.PhoneAppMessageError) as Void {
        _view.say("A phone message was refused: " + (error == Communications.PHONE_APP_MESSAGE_ERROR_OUT_OF_MEMORY ? "memory" : "storage"));
    }

    // ---- Food lists

    function foodLists() as Void {
        _lists = [0, 10, 30, 100, 300];
        nextList();
    }

    private function nextList() as Void {
        if (_lists.size() == 0) { _step = :idle; _view.say("Food lists done"); next(); return; }
        _step = :foods;
        var n = _lists[0];
        _lists = _lists.slice(1, null);
        _started = System.getTimer();
        wait(60000);
        Communications.transmit({"t" => "foods", "n" => n}, null, new Sent(method(:asked)));
    }

    function asked(ok as Boolean) as Void {
        if (!ok) { _view.say("Asking for foods failed"); }
    }

    // ---- Waiting

    private function wait(ms as Number) as Void {
        _timer.stop();
        _timer.start(method(:giveUp), ms, false);
    }

    function giveUp() as Void {
        _timer.stop();
        var was = _step;
        _view.say("Gave up after " + seconds(System.getTimer() - _started) + ", " + _failed + " failed");
        _step = :idle;
        if (was == :foods) { nextList(); }
        else if (was == :sendForSpeed) { sendNext(false); }
        else { next(); }
    }

    // The simulator build only: the next step.
    function next() as Void {
        if (AUTO) { _timer.start(method(:auto), 1000, false); }
    }

    function auto() as Void {
        var at = _autoNext;
        _autoNext++;
        if (at == 0) { dictate(); }
        else if (at == 1) { sendMadeUp(); }
        else if (at == 2) { speed(); }
        else if (at == 3) { foodLists(); }
        else { _view.say("AUTO DONE"); }
    }

    private function sendMadeUp() as Void {
        _pieces = madeUpSpeech();
        for (var i = 0; i < _pieces.size(); i++) { _bytes += _pieces[i].size(); }
        _format = "Made-up Opus 16k";
        _view.say(_format + ": " + _bytes + " bytes");
        _queue = [4096];
        sendNext(true);
    }

    private function seconds(ms as Number) as String { return (ms / 1000.0).format("%.1f") + " s"; }
}

class Sent extends Communications.ConnectionListener {
    private var _then as Method(ok as Boolean) as Void;

    function initialize(then as Method(ok as Boolean) as Void) {
        ConnectionListener.initialize();
        _then = then;
    }

    function onComplete() as Void { _then.invoke(true); }
    function onError() as Void { _then.invoke(false); }
}
