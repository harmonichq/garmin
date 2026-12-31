# Harmonic for Garmin

Connect IQ watch app (Venu 4 45mm) for t:slim X2 pump actions. The watch talks to
[Harmonic for Android](https://github.com/harmonichq/harmonic-diabetes) on the phone over Connect IQ phone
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

Run `bin/harmonic.prg` in the simulator only when it is linked to Harmonic's phone app in an Android
emulator. On its own, the app asks for a phone over ADB as it starts, and the simulator shows an error.
`docs/simulator.md` is the runbook, and `tools/simulator-link.sh up` sets up the link.

## Test

A test build talks only to the made-up phone, so it runs in the simulator with no phone and no error.

```bash
HARMONIC_KEY=<developer_key.der> tools/simulator-link.sh test
```

## Sideload on the Venu 4 45mm

The watch app's id, `0e4c31d8-1388-4543-941f-87c46f1ca7c0`
in `manifest.xml`, is the one the phone app must name to reach it.

1. Build the app for the watch, signed with your own Connect IQ developer key (the `.der` file
   Connect IQ made for you; keep it out of this repo):

   ```bash
   SDK="$(cat ~/Library/Application\ Support/Garmin/ConnectIQ/current-sdk.cfg)"
   "$SDK/bin/monkeyc" -f monkey.jungle -d venu445mm -r -o bin/harmonic.prg -y <path to your developer_key.der>
   ```

   Steps 1 to 3 in one command, with libmtp installed (`brew install libmtp`) and OpenMTP closed:
   `HARMONIC_KEY=<path to your developer_key.der> tools/sideload.py`. It opens only a Garmin device.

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

With the simulator open, and its **Settings > Glance Launch Mode** on **Launch in Normal Mode**, this
takes a picture of every screen into `docs/evidence/w10/` in one run (about 2 seconds a screen; name
screens to take only those):

```bash
python3 tools/evidence.py <developer_key.der> [screen ...]
```
