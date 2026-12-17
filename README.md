# Harmonic for Garmin

Connect IQ watch app (Venu 4 45mm) for t:slim X2 pump actions. The watch talks to
[Harmonic for Android](https://github.com/harmonichq/android) on the phone over Connect IQ phone
messaging; that app, built on ControlX2, holds the pump connection through pumpX2.

## Workspace

* `~/Code/ConnorGriffin/garmin-pump`: this app.
* `~/Code/ConnorGriffin/controlX2`: fork of jwoglom/controlX2 (`upstream` = jwoglom). The phone
  side of the watch bridge goes here.
* `~/Code/ConnorGriffin/pumpX2`: fork of jwoglom/pumpX2 (`upstream` = jwoglom). Publish it to
  `~/.m2` and set `use_local_pumpx2=true` in controlX2's `local.properties` to build against it.

## Build

```bash
SDK="$(cat ~/Library/Application\ Support/Garmin/ConnectIQ/current-sdk.cfg)"
"$SDK/bin/monkeyc" -f monkey.jungle -d venu445mm -o bin/harmonic.prg -y <developer_key.der>
```

Or open this folder in VS Code (Monkey C extension) and run *Monkey C: Build for Device*.

## Run in the simulator

Do not run `bin/harmonic.prg` in the simulator. The app asks the phone for its state as it starts. Garmin's
phone messaging in the simulator then looks for an Android phone over ADB, and shows an error when it
finds none. To see the screens, use the tests or the screen pictures below: both run on the made-up
phone, which never reaches for a phone.

## Test

```bash
"$SDK/bin/monkeyc" -f monkey.jungle -d venu445mm -t -o bin/harmonic-test.prg -y <developer_key.der>
"$SDK/bin/monkeydo" bin/harmonic-test.prg venu445mm -t
```

## Sideload on the Venu 4 45mm

For when Harmonic's phone app (A6) exists. The watch app's id, `0e4c31d8-1388-4543-941f-87c46f1ca7c0`
in `manifest.xml`, is the one the phone app must name to reach it.

1. Build the app for the watch, signed with your own Connect IQ developer key (the `.der` file
   Connect IQ made for you; keep it out of this repo):

   ```bash
   SDK="$(cat ~/Library/Application\ Support/Garmin/ConnectIQ/current-sdk.cfg)"
   "$SDK/bin/monkeyc" -f monkey.jungle -d venu445mm -r -o bin/harmonic.prg -y <path to your developer_key.der>
   ```

2. Plug the watch into the Mac with its USB cable. macOS shows it only through an MTP app, such as
   OpenMTP or Android File Transfer.
3. Copy `bin/harmonic.prg` into the watch's `GARMIN/APPS` folder.
4. Unplug the watch. Harmonic appears in its list of apps.
5. On the phone, keep Garmin Connect running and paired with the watch, and install Harmonic's
   phone app.
6. Open Harmonic on the watch. It asks the phone for its state, and the reading appears within a
   few seconds.

To remove it, delete `harmonic.prg` from `GARMIN/APPS` the same way.

## Screen pictures

With the simulator open, this captures every screen state beside its design picture into
`docs/evidence/w1/` (about 20 seconds a state; name states to capture only those):

```bash
python3 tools/evidence.py <developer_key.der> [state ...]
```
