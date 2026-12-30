# Mic test

A throwaway test for [harmonic-diabetes#430](https://github.com/harmonichq/harmonic-diabetes/issues/430):
the watch records ten seconds, sends them to a phone app in pieces, Android turns them into words, and
the words come back. It is not Harmonic: its own watch app (id in `watch/manifest.xml`) and its own phone
app (`com.harmonichq.mictest`). It uses made-up foods only. Findings are on the issue.

## Build

```bash
SDK="$(cat ~/Library/Application\ Support/Garmin/ConnectIQ/current-sdk.cfg)"
"$SDK/bin/monkeyc" -f spikes/mic-test/watch/monkey.jungle -d venu445mm -r -o bin/mic-test.prg -y <developer key>
cd spikes/mic-test/phone && ANDROID_HOME=~/Library/Android/sdk gradle --no-daemon --max-workers=2 :app:assembleDebug   # Gradle 9.5, JDK 17 or later
```

## Install

Use `spikes/mic-test/sideload.py --prg bin/mic-test.prg` for the watch. Do not use
`tools/sideload.py`: it saves any build as `harmonic.prg` and deletes the one already there.

To remove the test: delete Mic test from the watch in Garmin Connect, and uninstall Mic test on the phone.

## In the simulator

`watch/sim.jungle` builds a copy that runs by itself and sends made-up speech (`watch/simresources`). Run it
only with the phone app already listening in an emulator (`--ez sim true`) and **adb Connection > Start**
picked, in the order of `docs/simulator.md`; otherwise the simulator shows its ADB dialogs. Recording in the
simulator makes macOS ask for the Mac's microphone and holds the simulator until it is answered.
