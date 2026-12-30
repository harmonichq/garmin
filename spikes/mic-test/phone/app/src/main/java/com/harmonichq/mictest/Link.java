package com.harmonichq.mictest;

import android.content.Context;
import android.os.SystemClock;
import com.garmin.android.connectiq.ConnectIQ;
import com.garmin.android.connectiq.IQApp;
import com.garmin.android.connectiq.IQDevice;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.nio.file.Files;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** The phone's end: puts a recording's parts together, answers the watch, and sends food lists. */
final class Link {
    private static final String WATCH_APP = "d7b4d5bf-c7bd-4d26-a24f-c13cef455ad8";
    private static ConnectIQ ciq;
    private static Context context;
    private static final IQApp app = new IQApp(WATCH_APP);

    private static Object run;
    private static final Map<Integer, byte[]> parts = new HashMap<>();
    private static long firstAt;
    private static int again;

    static File recording(Context c) { return new File(c.getFilesDir(), "last.audio"); }

    /** Called on the main thread, as Garmin's SDK needs. */
    static void start(Context c, boolean simulator) {
        if (ciq != null) return;
        context = c;
        ciq = ConnectIQ.getInstance(c, simulator ? ConnectIQ.IQConnectType.TETHERED : ConnectIQ.IQConnectType.WIRELESS);
        // The tethered SDK labels the simulator's messages with an empty app id.
        IQApp from = simulator ? new IQApp("") : app;
        ciq.initialize(c, false, new ConnectIQ.ConnectIQListener() {
            @Override public void onSdkReady() {
                try {
                    List<IQDevice> known = ciq.getKnownDevices();
                    if (known == null || known.isEmpty()) { Log.say("Garmin Connect knows no watch"); return; }
                    for (IQDevice d : known) {
                        ciq.registerForAppEvents(d, from, (device, a, messages, status) -> {
                            long at = SystemClock.elapsedRealtime();
                            if (status != ConnectIQ.IQMessageStatus.SUCCESS) { Log.say("A message failed: " + status); return; }
                            for (Object m : messages) if (m instanceof Map<?, ?> map) heard(device, map, at);
                        });
                        Log.say("Listening to " + d.getFriendlyName() + " (" + ciq.getDeviceStatus(d) + ")");
                    }
                } catch (Exception e) {
                    Log.say("Garmin Connect: " + e);
                }
            }
            @Override public void onInitializeError(ConnectIQ.IQSdkErrorStatus status) {
                Log.say("Garmin Connect is not available: " + status);
                ciq = null;
            }
            @Override public void onSdkShutDown() {
                Log.say("Garmin Connect stopped");
                ciq = null;
            }
        });
    }

    private static void heard(IQDevice device, Map<?, ?> m, long at) {
        if ("foods".equals(m.get("t"))) { sendFoods(device, ((Number) m.get("n")).intValue()); return; }
        if ("live".equals(m.get("t")) || "liveEnd".equals(m.get("t"))) {
            Dictation.heard(context, m, at, words -> send(device, words));
            return;
        }
        if (!"part".equals(m.get("t"))) return;
        int i = ((Number) m.get("i")).intValue();
        int n = ((Number) m.get("n")).intValue();
        if (!m.get("r").equals(run)) { run = m.get("r"); parts.clear(); firstAt = at; again = 0; }
        byte[] data = bytes(m.get("d"));
        if (parts.put(i, data) != null) again++;
        android.util.Log.i("MicTest", "part " + (i + 1) + "/" + n + " " + data.length + " bytes at " + (at - firstAt) + " ms");
        if (!m.containsKey("h")) return;

        ByteArrayOutputStream whole = new ByteArrayOutputStream();
        for (int p = 0; p < n; p++) if (parts.containsKey(p)) whole.writeBytes(parts.get(p));
        byte[] audio = whole.toByteArray();
        boolean ok;
        try {
            ok = parts.size() == n && Arrays.equals(MessageDigest.getInstance("MD5").digest(audio), bytes(m.get("h")));
        } catch (Exception e) { throw new IllegalStateException(e); }
        Object id = run;
        send(device, Map.of("t", "got", "r", id, "ok", ok));
        Log.say(m.get("f") + ": " + audio.length + " bytes in " + n + " parts; first to last part "
            + (at - firstAt) / 1000.0 + " s, " + again + " sent twice, " + (ok ? "intact" : "DAMAGED"));
        if (!Boolean.TRUE.equals(m.get("w"))) return;
        try {
            Files.write(recording(context).toPath(), audio);
            // Each recording is also kept under its format's name, to pull off an emulator.
            Files.write(new File(context.getFilesDir(), String.valueOf(m.get("f")).replace(' ', '-')).toPath(), audio);
        } catch (Exception e) { Log.say("Could not keep it: " + e); }
        Words.firstThatWorks(context, recording(context), (by, words) ->
            send(device, Map.of("t", "words", "r", id, "by", by, "words", words)));
    }

    private static final String[] NAMES = {"Chicken thigh, skin on", "White rice, cooked", "Black beans", "Corn tortilla",
        "Greek yogurt, plain", "Blueberries", "Peanut butter", "Whole wheat bread", "Orange juice", "Cheddar cheese"};

    private static void sendFoods(IQDevice device, int n) {
        List<Object> foods = new ArrayList<>();
        for (int i = 0; i < n; i++) foods.add(Map.of("n", NAMES[i % NAMES.length], "g", 50 + i, "c", 5 + i % 60));
        send(device, Map.of("t", "foods", "foods", foods));
    }

    // Off the main thread: with the simulator, Garmin's SDK writes to a socket and sleeps there.
    private static final ExecutorService sender = Executors.newSingleThreadExecutor();

    private static void send(IQDevice device, Map<String, Object> message) {
        sender.execute(() -> {
            long at = SystemClock.elapsedRealtime();
            try {
                ciq.sendMessage(device, app, message, (d, a, status) -> Log.say("Sent " + message.get("t") + ": " + status
                    + " after " + (SystemClock.elapsedRealtime() - at) / 1000.0 + " s"));
            } catch (Exception e) {
                Log.say("Could not send " + message.get("t") + ": " + e);
            }
        });
    }

    /** Garmin's SDK hands a watch ByteArray over as a list of Byte. */
    static byte[] bytes(Object from) {
        if (from instanceof byte[] b) return b;
        List<?> list = (List<?>) from;
        byte[] out = new byte[list.size()];
        for (int i = 0; i < out.length; i++) out[i] = ((Number) list.get(i)).byteValue();
        return out;
    }
}
