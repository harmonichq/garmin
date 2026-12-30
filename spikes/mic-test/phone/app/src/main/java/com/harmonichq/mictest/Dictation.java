package com.harmonichq.mictest;

import android.content.Context;
import android.os.SystemClock;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.nio.file.Files;
import java.util.Map;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.function.Consumer;

/** One dictation from the watch: its pieces are decoded and read into words while he still talks. */
final class Dictation {
    private static final ExecutorService worker = Executors.newSingleThreadExecutor();
    private static Dictation now;

    private final Context context;
    private final Object run;
    private final Consumer<Map<String, Object>> answer;
    private final long firstAt;
    private final ByteArrayOutputStream file = new ByteArrayOutputStream();
    private final Sound sound = new Sound();
    private final OpusStream opus = new OpusStream(sound);
    private int pieces;
    private boolean asked;
    private Exception broken;
    private volatile long endAt;

    private Dictation(Context c, Object run, long at, Consumer<Map<String, Object>> answer) {
        context = c;
        this.run = run;
        firstAt = at;
        this.answer = answer;
    }

    /** A "live" piece or the "liveEnd" marker, in order. {@code answer} sends the words to the watch. */
    static void heard(Context c, Map<?, ?> m, long at, Consumer<Map<String, Object>> answer) {
        worker.execute(() -> {
            Object run = m.get("r");
            if (now == null || !now.run.equals(run)) {
                if (now != null && !now.sound.ended()) now.sound.end();
                now = new Dictation(c, run, at, answer);
                Log.say("Dictation: first piece");
            }
            if ("live".equals(m.get("t"))) now.piece(((Number) m.get("i")).intValue(), Link.bytes(m.get("d")), at);
            else now.end(((Number) m.get("b")).intValue(), ((Number) m.get("ms")).longValue(), at);
        });
    }

    private void piece(int i, byte[] data, long at) {
        if (i < pieces) { Log.say("Piece " + i + " came twice"); return; }
        pieces++;
        file.writeBytes(data);
        if (broken == null) {
            try { opus.add(data); } catch (Exception e) {
                broken = e;
                opus.close();
                Log.say("COULD NOT DECODE AS IT CAME, waiting for the end instead: " + e);
            }
        }
        Log.say("Piece " + i + ": " + data.length + " bytes at " + (at - firstAt) / 1000.0 + " s; " + sound.ms() / 1000.0
            + " s of sound from " + opus.packets + " packets, " + opus.pages + " pages");
        if (sound.length() > 0) ask();
    }

    private void end(int bytes, long talkedMs, long at) {
        if (sound.ended()) return;
        try {
            Files.write(Link.recording(context).toPath(), file.toByteArray());
            if (broken == null) opus.end();
            else {
                byte[] all = Words.pcm(Link.recording(context));
                sound.add(java.util.Arrays.copyOfRange(all, Math.min(sound.length(), all.length), all.length));
            }
        } catch (Exception e) { Log.say("Could not finish the sound: " + e); }
        sound.end();
        Log.say("He ended it. End marker at " + (at - firstAt) / 1000.0 + " s: " + file.size() + " bytes of " + bytes + " in " + pieces
            + " pieces" + (broken == null ? ", decoded as they came" : ", DECODED AT THE END"));
        Log.say("The watch listened " + talkedMs / 1000.0 + " s, and that made " + sound.ms() / 1000.0 + " s of sound. "
            + Words.voiceStarts(sound.bytes()));
        endAt = at;
        ask();
    }

    private void ask() {
        if (asked) return;
        asked = true;
        Words.live(context, sound, (by, words) -> {
            Log.say("Words " + (SystemClock.elapsedRealtime() - endAt) / 1000.0 + " s after the end marker");
            answer.accept(Map.of("t", "liveWords", "r", run, "by", by, "words", words, "s", (int) sound.ms()));
        });
    }

    /** For the emulator: a recording from this app's files, in 4096-byte blocks at the pace the watch made them (issue 430). */
    static void pretend(Context c, File from) {
        new Thread(() -> {
            try {
                byte[] all = Files.readAllBytes(from.toPath());
                long talked = Words.pcm(from).length * 1000L / 2 / Sound.RATE;
                int run = (int) SystemClock.elapsedRealtime();
                long start = SystemClock.elapsedRealtime();
                Consumer<Map<String, Object>> words = a -> Log.say("To the watch: " + a);
                int n = 0;
                for (int at = 0; at < all.length; at += 4096, n++) {
                    int to = Math.min(all.length, at + 4096);
                    // A block is due once its sound was spoken, the first no sooner than 3 s; the last ones at his tap.
                    long due = Math.min(talked, Math.max(3000, talked * to / all.length)) + 500;
                    Thread.sleep(Math.max(0, start + due - SystemClock.elapsedRealtime()));
                    heard(c, Map.of("t", "live", "r", run, "i", n, "d", java.util.Arrays.copyOfRange(all, at, to)),
                        SystemClock.elapsedRealtime(), words);
                }
                heard(c, Map.of("t", "liveEnd", "r", run, "n", n, "b", all.length, "ms", (int) talked), SystemClock.elapsedRealtime(), words);
            } catch (Exception e) { Log.say("Could not pretend: " + e); }
        }).start();
    }
}
