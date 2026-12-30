package com.harmonichq.mictest;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.Service;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.os.IBinder;

/** Keeps the app running with the screen off, as the phone is in a pocket. */
public class HoldService extends Service {
    @Override public int onStartCommand(Intent intent, int flags, int id) {
        getSystemService(NotificationManager.class).createNotificationChannel(
            new NotificationChannel("hold", "Mic test", NotificationManager.IMPORTANCE_LOW));
        boolean mic = intent == null || intent.getBooleanExtra("mic", true);
        int type = ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE;
        if (mic) type |= ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE;
        startForeground(1, new Notification.Builder(this, "hold").setContentTitle("Mic test is listening for the watch")
            .setSmallIcon(android.R.drawable.ic_btn_speak_now).build(), type);
        return START_NOT_STICKY;
    }

    @Override public IBinder onBind(Intent intent) { return null; }
}
