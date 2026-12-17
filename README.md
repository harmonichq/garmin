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

```bash
open "$SDK/bin/ConnectIQ.app"
"$SDK/bin/monkeydo" bin/harmonic.prg venu445mm
```

The app runs on a made-up phone until the phone messages land (W3). Its settings choose what the
made-up phone shows and answers: the reading (in range, low, high, old, none), whether the pump is
connected, and how a bolus, a check, a cancel and a carbs log turn out. Change them in the simulator
under *File > Edit Persistent Storage > Edit Application.Properties data*, then restart the app.

## Test

```bash
"$SDK/bin/monkeyc" -f monkey.jungle -d venu445mm -t -o bin/harmonic-test.prg -y <developer_key.der>
"$SDK/bin/monkeydo" bin/harmonic-test.prg venu445mm -t
```

## Screen pictures

With the simulator open, this captures every screen state beside its design picture into
`docs/evidence/w1/` (about 20 seconds a state; name states to capture only those):

```bash
python3 tools/evidence.py <developer_key.der> [state ...]
```
