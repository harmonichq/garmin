# The Connect IQ simulator, alone and linked to the phone

Sessions test the watch app in Garmin's Connect IQ simulator in two ways:

* **Tests alone.** A test build (`monkeyc -t`) talks only to the made-up phone (`test/MadeUp.mc`), never to Garmin Connect. A test run can never show "There is no data connection… adb forward tcp:7381".
* **Linked to Harmonic.** The normal build runs in the simulator and talks to Harmonic's phone app in an Android emulator over adb. Harmonic there uses a simulated pump and made-up readings: no real pump, Dexcom account or Tandem server.

`tools/simulator-link.sh` does both. Evidence of a full run is in `docs/evidence/simulator-link/`.

## Rules

* Run one simulator and one emulator at a time. The script refuses to start either when another copy runs.
* Quit only what you started, by pid. `tools/simulator-link.sh down` quits what the script started.
* Quit both when you finish.
* Take `/tmp/harmonic-emulator.lock` (a `mkdir` lock) before starting an emulator, and remove it after. A failed `mkdir` means another session has the emulator: wait.
* Name the emulator in every adb command (`adb -s emulator-5620`). Connor's S22 is often attached over USB.
* Never install on Connor's phone or watch, and never pair with his pump.
* Never copy, print or commit the developer key.

## Tests alone

```bash
HARMONIC_KEY=<developer key> tools/simulator-link.sh test
```

The script builds the test program, starts the simulator if none runs, runs every test, and prints the results. It leaves the simulator open for the next run; `down` quits it.

The data field (`field/`) is a separate program with its own tests:

```bash
HARMONIC_KEY=<developer key> tools/simulator-link.sh test field
```

`tools/field_evidence.py` takes the field's pictures for its design page, one cell and state at a time.

Timings slow by about five times on a second test run in the same simulator, for screens the change did not touch too. Quit the simulator (`down`) before every run whose times you compare.

## Linked to Harmonic

1. Build Harmonic's debug APK in the android repo (`./gradlew :mobile:assembleDebug`), or pass `--build`.
2. Run the link:

   ```bash
   HARMONIC_KEY=<developer key> HARMONIC_ANDROID=<android checkout> tools/simulator-link.sh up
   ```

   The script starts the emulator (`emulator-5620`), installs Harmonic, and opens its watch simulator screen. It forwards port 7381 to the emulator and starts the simulator.
3. Pick **adb Connection > Start** in the simulator's menu bar when the script asks. Garmin's docs call the menu "Connection"; SDK 9.3.1 calls it "adb Connection". The script waits for Harmonic to log `Simulator connected`, then runs the watch app.
4. Drive the watch in the simulator: Bolus, type carbs, Next, Deliver, Cancel.

   To have Harmonic suggest a bolus or ask for carbs, from a reading taken at once (`bolus`, `carbs` or `nothing`):

   ```bash
   adb -s emulator-5620 shell am start -f 0x10008000 -n com.harmonichq.android/com.harmonichq.watch.simulator.WatchSimulatorActivity --es asks bolus
   ```

   Without `-f 0x10008000` nothing happens: the screen is already open, and Harmonic reads `asks` only when it opens.
   To see what a silent phone does, pause Harmonic with `adb -s emulator-5620 shell run-as com.harmonichq.android kill -STOP <its pid>`, and resume it with `-CONT`. Messages sent while it is paused arrive together, and only the first was read (2026-12-23).

5. Read the phone's side:

   ```bash
   adb -s emulator-5620 logcat -s WatchSimulator WatchLink BolusRequests ConnectIqWatch ConnectIQ-AdbConnection
   ```

   `WatchSimulator` lines are the simulated pump's: carbs, bolus started, canceled or delivered. The emulator's screen shows the same, with the made-up reading and insulin on board.
6. Quit everything: `tools/simulator-link.sh down`.

## How the link works

* Harmonic's debug build has a screen that only adb can open: `com.harmonichq.watch.simulator.WatchSimulatorActivity`. The screen runs Harmonic's own watch link, bolus layer and calculator, with Garmin's SDK in its tethered mode. It uses a simulated pump and made-up Dexcom readings. It stops the app's normal watch link first, because Garmin's SDK is one per process.
* In tethered mode Harmonic listens on port 7381 inside the emulator. `adb forward tcp:7381 tcp:7381` joins it to the Mac, and **adb Connection > Start** makes the simulator connect to it.
* The tethered SDK labels every message from the simulator with an empty app id. Harmonic listens under that id in simulator mode. Under the watch app's own id it heard nothing.
* The tethered SDK holds each message about 7 seconds ("Simulating BLE"), so every answer on the watch takes 7 to 15 seconds.
* The simulated pump delivers 0.05 U a second, so a 1.30 U bolus runs 26 seconds. Tap Cancel as soon as it shows.

## When the simulator goes quiet

**Symptom.** `monkeydo` connects (the simulator's port 1234 shows the connection) but the simulator neither loads the app nor prints anything.

**Seen on 2026-12-17.** It happened after Harmonic was reinstalled while the simulator was connected to it. The reinstall killed the app holding the simulator's adb connection. A new **adb Connection > Start** reconnected, but the simulator still loaded nothing. Its main thread was idle (a `sample` of the process showed no block), and its window showed no dialog.

**Fix.** Quit the simulator by pid and start again in Garmin's order: Harmonic first, then the port forward, then the simulator, then **adb Connection > Start**, then `monkeydo`. `up` always goes in that order and restarts Harmonic itself. Never reinstall or stop Harmonic while the simulator is connected; run `down` first.

**Check first.** Run `tools/simulator-link.sh status`. It shows every simulator process, who holds port 1234 (the simulator's) and port 7381 (the adb forward), and the emulator lock. A port held by a process that should be gone (a leftover `simulator` or `adb`) is the next cause to rule out: quit it by pid if you started it.

**Also seen on 2026-12-23.** After a test program crashed, the simulator showed only Garmin's "IQ!" and ran nothing more until it was restarted.

**The picture freezes while the phone's log goes on.** Seen three times on 2026-12-23, always linked: twice as a tap changed the screen, once as the app opened. A `sample` of the simulator showed its main thread and two others each waiting for a lock, the same way every time. The app's own code had finished drawing. Theory: a race inside the simulator between a phone message and a screen change; the made-up phone never froze it, and the same tap worked once it fell about two seconds after a message. Run `down` and `up` again.

**The closed app cannot hear the phone here.** The simulator unloads an app when it closes. To run the closed app's part, build a throwaway copy that keeps the background listener registered while it is open.

**The glance shows instead of the app.** Set **Settings > Glance Launch Mode > Launch in Normal Mode** in the simulator's menu bar.

## Why the dialogs came before

Before this change, the test program built the real Garmin link whenever a test reached the phone without installing the made-up one. The app's start also registered the background for phone messages. Theory: each of those asked the simulator for a phone, and with no adb forward it showed "There is no data connection… adb forward tcp:7381" for each one. A test build now has only the made-up phone, and the full suite ran with no dialog (2026-12-17).
