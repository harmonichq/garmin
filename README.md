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
"$SDK/bin/monkeyc" -f monkey.jungle -d venu445mm -o bin/garmin-pump.prg -y <developer_key.der>
```

Or open this folder in VS Code (Monkey C extension) and run *Monkey C: Build for Device*.
