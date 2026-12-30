package com.harmonichq.mictest;

import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ResolveInfo;
import android.media.AudioFormat;
import android.media.MediaCodec;
import android.media.MediaExtractor;
import android.media.MediaFormat;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.ParcelFileDescriptor;
import android.os.SystemClock;
import android.speech.ModelDownloadListener;
import android.speech.RecognitionListener;
import android.speech.RecognitionService;
import android.speech.RecognitionSupport;
import android.speech.RecognitionSupportCallback;
import android.speech.RecognizerIntent;
import android.speech.SpeechRecognizer;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.OutputStream;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.util.ArrayList;
import java.util.List;
import java.util.function.BiConsumer;

/** Hands a recording to Android's speech recognizers, and says what each made of it. */
final class Words {
    private static final int RATE = Sound.RATE;
    private static final Handler main = new Handler(Looper.getMainLooper());

    /** One way to ask: which recognizer (null: Android's own), and how many times the speed of speech (0: all at once). */
    private record Way(String name, ComponentName service, boolean onDevice, int speed) {}

    /**
     * Every recognizer on the phone, first at the speed of speech, then faster. Handed ten seconds all at once, the
     * on-device one answered with one word on his phone (issue 430).
     */
    private static List<Way> ways(Context c) {
        List<Way> ways = new ArrayList<>();
        for (int speed : new int[] {1, 2, 4, 0}) {
            if (SpeechRecognizer.isOnDeviceRecognitionAvailable(c)) ways.add(new Way("on-device" + pace(speed), null, true, speed));
            if (SpeechRecognizer.isRecognitionAvailable(c)) ways.add(new Way("default" + pace(speed), null, false, speed));
        }
        for (int speed : new int[] {1, 0}) {
            for (ResolveInfo r : c.getPackageManager().queryIntentServices(new Intent(RecognitionService.SERVICE_INTERFACE), 0)) {
                ways.add(new Way(r.serviceInfo.packageName + pace(speed),
                    new ComponentName(r.serviceInfo.packageName, r.serviceInfo.name), false, speed));
            }
        }
        return ways;
    }

    private static String pace(int speed) { return speed == 0 ? ", all at once" : speed == 1 ? ", real-time" : ", " + speed + "x"; }

    /** Reads sound that is still arriving: on-device, then the phone's default, both at the speed of speech. */
    static void live(Context c, Sound sound, BiConsumer<String, String> done) {
        List<Way> ways = ways(c);
        ways.removeIf(w -> w.speed != 1 || w.service != null);
        main.post(() -> next(c, sound, ways, 0, true, done));
    }

    static void firstThatWorks(Context c, File audio, BiConsumer<String, String> done) { run(c, audio, true, done); }

    static void everyWay(Context c, File audio) { run(c, audio, false, (by, words) -> Log.say("Every way tried")); }

    private static void run(Context c, File audio, boolean stopAtFirst, BiConsumer<String, String> done) {
        new Thread(() -> {
            try {
                long at = SystemClock.elapsedRealtime();
                byte[] pcm = pcm(audio);
                Log.say("Decoded to " + pcm.length / 2 / (float) RATE + " s of sound in " + (SystemClock.elapsedRealtime() - at) + " ms, loudest "
                    + loudest(pcm) + "%");
                main.post(() -> next(c, Sound.whole(pcm), ways(c), 0, stopAtFirst, done));
            } catch (Exception e) {
                Log.say("Could not decode " + audio.getName() + ": " + e);
                main.post(() -> done.accept("nobody", "(could not decode it)"));
            }
        }).start();
    }

    private static void next(Context c, Sound sound, List<Way> ways, int i, boolean stopAtFirst, BiConsumer<String, String> done) {
        if (i == ways.size()) { done.accept("nobody", "(no recognizer read it)"); return; }
        Way way = ways.get(i);
        ask(c, sound, way, words -> {
            if (words != null && stopAtFirst) done.accept(way.name, words);
            else next(c, sound, ways, i + 1, stopAtFirst, done);
        });
    }

    private static Intent intent() {
        return new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE, "en-US");
    }

    private interface Heard { void words(String orNull); }

    private static void ask(Context c, Sound sound, Way way, Heard heard) {
        ParcelFileDescriptor[] pipe;
        try { pipe = ParcelFileDescriptor.createPipe(); } catch (Exception e) { throw new IllegalStateException(e); }
        SpeechRecognizer r = way.onDevice ? SpeechRecognizer.createOnDeviceSpeechRecognizer(c)
            : way.service == null ? SpeechRecognizer.createSpeechRecognizer(c) : SpeechRecognizer.createSpeechRecognizer(c, way.service);
        long at = SystemClock.elapsedRealtime();
        StringBuilder said = new StringBuilder();
        int[] fed = {0};
        boolean[] over = {false};
        long[] moved = {at}; // when it last took sound, or had none to take
        BiConsumer<String, Boolean> finish = (note, gone) -> {
            if (over[0]) return;
            over[0] = true;
            String words = said.toString().trim();
            Log.say(way.name + ": " + (words.isEmpty() ? note : "\"" + words + "\"") + " after "
                + (SystemClock.elapsedRealtime() - at) / 1000.0 + " s, read " + fed[0] + " of " + sound.length() + " bytes");
            r.destroy();
            try { pipe[0].close(); } catch (Exception ignored) { }
            // A recognizer that left the recording unread listened to the live microphone instead.
            boolean readIt = sound.ended() && fed[0] == sound.length();
            if (!words.isEmpty() && !readIt) Log.say(way.name + " did not read the recording: those words are not from it");
            String kept = words.isEmpty() || !readIt ? null : words;
            // The next recognizer gets a moment for this one to let go; words found go back at once.
            main.postDelayed(() -> heard.words(kept), kept == null ? 500 : 0);
        };
        r.setRecognitionListener(new RecognitionListener() {
            private void take(Bundle b) {
                List<String> all = b.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION);
                if (all != null && !all.isEmpty()) said.append(all.get(0)).append(' ');
            }
            @Override public void onSegmentResults(Bundle b) {
                take(b);
                Log.say(way.name + " so far, at " + (SystemClock.elapsedRealtime() - at) / 1000.0 + " s: " + said);
            }
            @Override public void onEndOfSegmentedSession() { finish.accept("no words", false); }
            @Override public void onResults(Bundle b) { take(b); finish.accept("no words", false); }
            @Override public void onError(int error) { finish.accept("error " + error(error), false); }
            @Override public void onReadyForSpeech(Bundle b) { }
            @Override public void onBeginningOfSpeech() { }
            @Override public void onRmsChanged(float v) { }
            @Override public void onBufferReceived(byte[] b) { }
            @Override public void onEndOfSpeech() { }
            @Override public void onPartialResults(Bundle b) { }
            @Override public void onEvent(int i, Bundle b) { }
        });
        r.startListening(intent()
            .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE, pipe[0])
            .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_CHANNEL_COUNT, 1)
            .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_ENCODING, AudioFormat.ENCODING_PCM_16BIT)
            .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_SAMPLING_RATE, RATE)
            // Without this a pause ends the reading early.
            .putExtra(RecognizerIntent.EXTRA_SEGMENTED_SESSION, RecognizerIntent.EXTRA_AUDIO_SOURCE));
        new Thread(() -> {
            try (OutputStream out = new ParcelFileDescriptor.AutoCloseOutputStream(pipe[1])) {
                long due = SystemClock.elapsedRealtime();
                long starved = 0;
                while (!over[0]) {
                    long asked = SystemClock.elapsedRealtime();
                    byte[] piece = sound.read(fed[0], 3200); // 3,200 bytes: a tenth of a second
                    long got = SystemClock.elapsedRealtime();
                    starved += got - asked;
                    moved[0] = got;
                    if (piece.length == 0) break;
                    out.write(piece);
                    fed[0] += piece.length;
                    if (way.speed > 0) {
                        due = Math.max(due, got) + 100 / way.speed;
                        Thread.sleep(Math.max(0, due - SystemClock.elapsedRealtime()));
                    }
                }
                if (!over[0]) Log.say(way.name + ": all sound handed over at " + (SystemClock.elapsedRealtime() - at) / 1000.0 + " s, waited "
                    + starved / 1000.0 + " s for more to come");
            } catch (Exception e) {
                android.util.Log.i("MicTest", way.name + " stopped reading: " + e);
            }
        }).start();
        main.postDelayed(new Runnable() {
            @Override public void run() {
                if (over[0]) return;
                boolean waiting = !sound.ended() && fed[0] + 3200 > sound.length();
                if (!waiting && SystemClock.elapsedRealtime() - moved[0] > 40000) finish.accept("no answer", true);
                else main.postDelayed(this, 1000);
            }
        }, 1000);
    }

    static void download(Context c) {
        if (!SpeechRecognizer.isOnDeviceRecognitionAvailable(c)) { Log.say("Android has no on-device recognizer here"); return; }
        SpeechRecognizer r = SpeechRecognizer.createOnDeviceSpeechRecognizer(c);
        r.checkRecognitionSupport(intent(), c.getMainExecutor(), new RecognitionSupportCallback() {
            @Override public void onSupportResult(RecognitionSupport s) {
                Log.say("On-device: installed " + s.getInstalledOnDeviceLanguages() + ", pending " + s.getPendingOnDeviceLanguages()
                    + ", " + s.getSupportedOnDeviceLanguages().size() + " can be downloaded");
            }
            @Override public void onError(int error) { Log.say("On-device support check: " + error(error)); }
        });
        if (android.os.Build.VERSION.SDK_INT < 34) { r.triggerModelDownload(intent()); return; }
        r.triggerModelDownload(intent(), c.getMainExecutor(), new ModelDownloadListener() {
            @Override public void onProgress(int percent) { if (percent % 25 == 0) Log.say("Download " + percent + "%"); }
            @Override public void onSuccess() { Log.say("On-device English is ready"); }
            @Override public void onScheduled() { Log.say("Android will download on-device English later"); }
            @Override public void onError(int error) { Log.say("Download failed: " + error(error)); }
        });
    }

    private static String error(int code) {
        return switch (code) {
            case SpeechRecognizer.ERROR_AUDIO -> "3 (audio)";
            case SpeechRecognizer.ERROR_CLIENT -> "5 (client)";
            case SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "9 (permission)";
            case SpeechRecognizer.ERROR_NO_MATCH -> "7 (no match)";
            case SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED -> "12 (language not supported)";
            case SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE -> "13 (language not downloaded)";
            default -> String.valueOf(code);
        };
    }

    // ---- Sound

    /** Any file Android can play, as 16 kHz mono 16-bit sound. */
    static byte[] pcm(File file) throws Exception {
        MediaExtractor in = new MediaExtractor();
        in.setDataSource(file.getPath());
        in.selectTrack(0);
        MediaFormat format = in.getTrackFormat(0);
        Log.say("Recording is " + format.getString(MediaFormat.KEY_MIME) + ", " + format.getInteger(MediaFormat.KEY_SAMPLE_RATE) + " Hz, "
            + format.getInteger(MediaFormat.KEY_CHANNEL_COUNT) + " channel");
        MediaCodec codec = MediaCodec.createDecoderByType(format.getString(MediaFormat.KEY_MIME));
        codec.configure(format, null, null, 0);
        codec.start();
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        MediaCodec.BufferInfo info = new MediaCodec.BufferInfo();
        boolean fed = false;
        while (true) {
            if (!fed) {
                int i = codec.dequeueInputBuffer(10000);
                if (i >= 0) {
                    int n = in.readSampleData(codec.getInputBuffer(i), 0);
                    fed = n < 0;
                    codec.queueInputBuffer(i, 0, Math.max(n, 0), Math.max(in.getSampleTime(), 0), fed ? MediaCodec.BUFFER_FLAG_END_OF_STREAM : 0);
                    in.advance();
                }
            }
            int o = codec.dequeueOutputBuffer(info, 10000);
            if (o < 0) continue;
            byte[] piece = new byte[info.size];
            codec.getOutputBuffer(o).get(piece);
            out.write(piece);
            codec.releaseOutputBuffer(o, false);
            if ((info.flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) break;
        }
        MediaFormat made = codec.getOutputFormat();
        codec.release();
        in.release();
        return resample(out.toByteArray(), made.getInteger(MediaFormat.KEY_SAMPLE_RATE), made.getInteger(MediaFormat.KEY_CHANNEL_COUNT));
    }

    /** Averages (going down) or repeats (going up) samples: good enough for speech in a test. */
    static byte[] resample(byte[] from, int rate, int channels) {
        ByteBuffer in = ByteBuffer.wrap(from).order(ByteOrder.LITTLE_ENDIAN);
        int frames = from.length / 2 / channels;
        int count = (int) ((long) frames * RATE / rate);
        ByteBuffer out = ByteBuffer.allocate(count * 2).order(ByteOrder.LITTLE_ENDIAN);
        for (int i = 0; i < count; i++) {
            int a = (int) ((long) i * rate / RATE);
            int b = Math.min(frames, Math.max(a + 1, (int) ((long) (i + 1) * rate / RATE)));
            long sum = 0;
            for (int f = a; f < b; f++) for (int ch = 0; ch < channels; ch++) sum += in.getShort((f * channels + ch) * 2);
            out.putShort((short) (sum / ((long) (b - a) * channels)));
        }
        return out.array();
    }

    /** When the sound first gets a quarter as loud as it ever does: shows whether the watch lost his first words. */
    static String voiceStarts(byte[] pcm) {
        ByteBuffer in = ByteBuffer.wrap(pcm).order(ByteOrder.LITTLE_ENDIAN);
        int top = loudest(pcm);
        for (int i = 0; i + 1 < pcm.length; i += 2) {
            if (Math.abs(in.getShort(i)) * 100 / 32768 >= Math.max(1, top / 4)) {
                return "The voice starts " + i / 2 * 1000L / RATE / 1000.0 + " s into it, loudest " + top + "%";
            }
        }
        return "It is silent";
    }

    private static int loudest(byte[] pcm) {
        ByteBuffer in = ByteBuffer.wrap(pcm).order(ByteOrder.LITTLE_ENDIAN);
        int top = 0;
        while (in.remaining() >= 2) top = Math.max(top, Math.abs(in.getShort()));
        return top * 100 / 32768;
    }
}
