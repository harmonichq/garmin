package com.harmonichq.mictest;

import android.Manifest;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.media.MediaPlayer;
import android.os.Bundle;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import java.io.File;

/**
 * Shows what arrived from the watch and what it was read as. Over adb, for the emulator:
 * --ez sim true          talk to the Connect IQ simulator instead of a watch
 * --es file NAME         read a recording in this app's files folder, with every way there is
 * --es live NAME         the same recording, as if the watch were sending it while he talks
 * --ei delay SECONDS     wait first, to turn the screen off
 * --ez mic false         hold the app open without the microphone service type
 * --ez download true     fetch the on-device English model
 */
public class MainActivity extends Activity {
    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        TextView text = new TextView(this);
        text.setTextIsSelectable(true);
        text.setTextSize(15);
        text.setTextColor(0xFFFFFFFF);
        ScrollView scroll = new ScrollView(this);
        scroll.addView(text);
        LinearLayout page = new LinearLayout(this);
        page.setOrientation(LinearLayout.VERTICAL);
        page.setPadding(32, 170, 32, 96);
        page.addView(button("Play the last recording", this::play));
        page.addView(button("Read the last recording every way", () -> Words.everyWay(this, Link.recording(this))));
        page.addView(button("Download on-device English", () -> Words.download(this)));
        page.addView(scroll);
        setContentView(page);
        Log.changed = () -> {
            text.setText(Log.text);
            scroll.post(() -> scroll.fullScroll(ScrollView.FOCUS_DOWN));
        };
        Log.changed.run();
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(new String[] {Manifest.permission.RECORD_AUDIO, Manifest.permission.POST_NOTIFICATIONS}, 1);
        } else if (state == null) {
            begin();
        }
    }

    @Override public void onRequestPermissionsResult(int code, String[] names, int[] answers) {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) begin();
        else Log.say("Android will not read a recording unless this app may use the microphone. Allow it in Settings.");
    }

    @Override protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        begin();
    }

    private void begin() {
        Intent asked = getIntent();
        startForegroundService(new Intent(this, HoldService.class).putExtra("mic", asked.getBooleanExtra("mic", true)));
        Link.start(getApplicationContext(), asked.getBooleanExtra("sim", false));
        if (asked.getBooleanExtra("download", false)) Words.download(getApplicationContext());
        String live = asked.getStringExtra("live");
        if (live != null) Dictation.pretend(getApplicationContext(), new File(getFilesDir(), live));
        String file = asked.getStringExtra("file");
        if (file != null) {
            new android.os.Handler(getMainLooper()).postDelayed(
                () -> Words.everyWay(getApplicationContext(), new File(getFilesDir(), file)),
                asked.getIntExtra("delay", 0) * 1000L);
        }
    }

    private void play() {
        try {
            MediaPlayer player = new MediaPlayer();
            player.setDataSource(Link.recording(this).getPath());
            player.setOnCompletionListener(MediaPlayer::release);
            player.prepare();
            player.start();
        } catch (Exception e) {
            Log.say("Could not play it: " + e);
        }
    }

    private Button button(String name, Runnable then) {
        Button b = new Button(this);
        b.setText(name);
        b.setOnClickListener(v -> then.run());
        return b;
    }
}
