package com.harmonichq.mictest;

import android.os.Handler;
import android.os.Looper;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/** The results, newest last: on the screen, and in logcat under "MicTest". */
final class Log {
    static final StringBuilder text = new StringBuilder();
    static Runnable changed = () -> {};
    private static final Handler main = new Handler(Looper.getMainLooper());

    static void say(String line) {
        android.util.Log.i("MicTest", line);
        main.post(() -> {
            text.append(new SimpleDateFormat("HH:mm:ss ", Locale.US).format(new Date())).append(line).append("\n");
            changed.run();
        });
    }
}
