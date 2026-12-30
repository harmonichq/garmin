# Harmonic for Garmin

Harmonic's watch app for the Garmin Venu 4 45mm. The design page is
`docs/design/watch-app.md`. `CLAUDE.md` is a symlink to this file.

## Building and testing

- The Connect IQ simulator is allowed, by these rules. `docs/simulator.md` is the
  runbook, and `tools/simulator-link.sh` runs it.
  - Run one simulator and one Android emulator at a time, and take
    `/tmp/harmonic-emulator.lock` before starting an emulator.
  - Test builds (`-t`) talk only to the made-up phone. Run the tests in the
    simulator with `tools/simulator-link.sh test`; they never ask for a phone, and
    never record: they have a made-up microphone too.
  - Run the normal build in the simulator only when it is linked to Harmonic in an
    emulator (`tools/simulator-link.sh up`). On its own it asks for a phone over
    ADB, and the simulator puts error dialogs on Connor's screen. Do not tap its
    microphone there: macOS would ask for the Mac's.
  - Quit what you start, by pid, and quit the simulator and the emulator when you
    finish (`tools/simulator-link.sh down`). Never quit a copy you did not start.
  - Never install on Connor's phone or watch, and name the emulator in every adb
    command: his phone is often attached.
- Build the app and the test program with no warnings:

  ```bash
  SDK="$(cat ~/Library/Application\ Support/Garmin/ConnectIQ/current-sdk.cfg)"
  "$SDK/bin/monkeyc" -f monkey.jungle -d venu445mm -o bin/harmonic.prg -y <developer key>
  "$SDK/bin/monkeyc" -f monkey.jungle -d venu445mm -t -o bin/harmonic-test.prg -y <developer key>
  ```

## Watch design rules

These add to ui-craft, and win where the two disagree. They apply to the app,
its glance, and any watch face or data field built for this watch.

### What Garmin does on this watch

- Screen: 454 x 454 px, round, 326 ppi.
- Smallest text is 31 px. That is Garmin's smallest system font (6.95 pt at
  326 ppi, from `simulator.json`). Nothing goes below it.
- When text does not fit at 31 px, cut a line. Do not shrink it.
- Touch targets: Garmin's own calculator keys are roughly 50 px tall, measured
  from a photo. That size is acceptable here. Do not push for phone-sized targets.
- Fonts are Garmin's, at regular weight: Yantramanav for numbers, Roboto for words.
- Buttons have depth: a lit gradient, a bright top edge and a shadow. Flat looks wrong.
- Each platform gets its own design language: Garmin's here, Android's on the phone.
  Harmonic's colours, icons and words are what tie them together.
- Garmin's built-in apps are a reference for what is acceptable, not designs to copy.

### What Connor has settled

- A screen that closes by itself has no buttons. Never back him out of a control.
- The second screen does not repeat the reading's age.
- No key or button with a long empty stretch.
- The chart's scale beats an old bolus dot. Drop a dot that would cover a number.
- The top light follows the reading on the home screen: blue in range, red low, yellow high, grey old. In the one-screen design every other screen is blue.
- No murky green on black, no faces, no microcopy, no invented terms.
- Colours come from Harmonic's `frontend/ui/tokens.css`.

### How to review designs with him

- One picture and one short question at a time, as an A/B when there is a choice.
- Say which you would pick and what it costs.
- What he approved stays as it is. To change it, show an A/B and ask first.
- Use made-up readings in every picture.
