# Mic test

A throwaway test for [harmonic-diabetes#430](https://github.com/harmonichq/harmonic-diabetes/issues/430):
the watch records him, sends the sound to a phone app in pieces, Android turns it into words, and the
words come back. **Dictate** sends while he talks; the older **Record 10 s** items send afterwards. It is not Harmonic: its own watch app (id in `watch/manifest.xml`) and its own phone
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

## Test Dictate

1. Open Mic test on the phone. Wait for "Listening to" and the watch's name.
2. Open Mic test on the watch, tap, and pick **Dictate** (the first item).
3. As soon as it says "Listening: talk now", say a meal, without waiting for the "no sound yet" line to change.
4. Tap to end it (60 s at most). The words come first; swipe up for the times.
5. Compare the first words with what was said. "Listened" and "phone got" on the watch, and "The voice starts"
   on the phone, show whether the watch kept the sound from before its first block (about 3 s).
6. On the phone, **Read the last recording every way** reads the same dictation at 1, 2 and 4 times the speed
   of speech and all at once.

Phone app: `Dictation` takes the pieces, `OpusStream` decodes them as they come, `Sound` holds the result, and
`Words` feeds it to the recognizer at the speed of speech: on-device first, then the default from the beginning.
If a piece cannot be decoded as it comes, the phone log says so and the whole is decoded at the end.

To try the phone side alone in an emulator, put an Opus OGG in the app's `files` folder and start the activity
with `--ez sim true --es live NAME`: it arrives in 4096-byte blocks at the watch's pace.

## In the simulator

`watch/sim.jungle` builds a copy that runs by itself and sends made-up speech (`watch/simresources`). Run it
only with the phone app already listening in an emulator (`--ez sim true`) and **adb Connection > Start**
picked, in the order of `docs/simulator.md`; otherwise the simulator shows its ADB dialogs. Recording in the
simulator makes macOS ask for the Mac's microphone and holds the simulator until it is answered.
