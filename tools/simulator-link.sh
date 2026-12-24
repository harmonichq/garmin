#!/bin/bash
# Joins the Connect IQ simulator to Harmonic in an Android emulator, or runs the watch's
# tests in the simulator. Runbook: docs/simulator.md.
#
#   tools/simulator-link.sh test    Build the test program and run it in the simulator.
#   tools/simulator-link.sh test field   The same for the data field (field/).
#   tools/simulator-link.sh up      Emulator + Harmonic's simulator link + simulator + the app.
#   tools/simulator-link.sh down    Quit everything this script started.
#   tools/simulator-link.sh status  What is running.
#
# Needs HARMONIC_KEY (the developer key's path). HARMONIC_ANDROID is the android repo
# (default ~/Code/ConnorGriffin/controlX2) and must hold a built debug APK, or pass
# --build to `up`. Starts one simulator and one emulator at most, and quits only what it
# started, by pid. Never touches a real phone: every adb command names the emulator.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
SDK="${SDK%/}"
ADB="$HOME/Library/Android/sdk/platform-tools/adb"
EMULATOR="$HOME/Library/Android/sdk/emulator/emulator"
AVD="${HARMONIC_AVD:-Medium_Phone_API_37.0}"
EMU_PORT="${HARMONIC_EMU_PORT:-5620}"
SERIAL="emulator-$EMU_PORT"
ANDROID_REPO="${HARMONIC_ANDROID:-$HOME/Code/ConnorGriffin/controlX2}"
APK="$ANDROID_REPO/mobile/build/outputs/apk/debug/mobile-debug.apk"
APP_ID="com.harmonichq.android"
LINK_ACTIVITY="$APP_ID/com.harmonichq.watch.simulator.WatchSimulatorActivity"
LOCK=/tmp/harmonic-emulator.lock
STATE=/tmp/harmonic-simulator-link
DEVICE=venu445mm

mkdir -p "$STATE"
adb_emu() { "$ADB" -s "$SERIAL" "$@"; }
say() { echo "simulator-link: $*"; }
die() { say "$*" >&2; exit 1; }

sim_pids() { pgrep -f "ConnectIQ.app/Contents/MacOS/simulator" || true; }

key() {
    [ -n "${HARMONIC_KEY:-}" ] && [ -f "$HARMONIC_KEY" ] || die "set HARMONIC_KEY to the developer key's path"
    echo "$HARMONIC_KEY"
}

JUNGLE="$ROOT/monkey.jungle"
build_watch() { # $1: output, $2...: extra monkeyc flags
    local out="$1"; shift
    "$SDK/bin/monkeyc" -f "$JUNGLE" -d "$DEVICE" -o "$out" -y "$(key)" "$@" >"$STATE/monkeyc.log" 2>&1 \
        || { cat "$STATE/monkeyc.log"; die "watch build failed"; }
    if grep -qi "warning" "$STATE/monkeyc.log"; then cat "$STATE/monkeyc.log"; die "watch build has warnings"; fi
}

# Starts the simulator, unless this script's own copy is already up. Refuses when
# another copy runs: one simulator at a time, and never quit someone else's.
start_simulator() {
    local mine="" running
    [ -f "$STATE/simulator.pid" ] && mine="$(cat "$STATE/simulator.pid")"
    running="$(sim_pids)"
    if [ -n "$running" ]; then
        [ -n "$mine" ] && [ "$running" = "$mine" ] && { say "simulator already up (pid $mine)"; return; }
        die "a simulator this script did not start is running (pid $running); quit it first"
    fi
    if lsof -nP -iTCP:1234 -sTCP:LISTEN >/dev/null 2>&1; then
        die "port 1234 (the simulator's) is held: $(lsof -nP -iTCP:1234 -sTCP:LISTEN | tail -1)"
    fi
    open -a "$SDK/bin/ConnectIQ.app"
    for _ in $(seq 1 30); do
        running="$(sim_pids)"
        [ -n "$running" ] && lsof -nP -a -p "$running" -iTCP:1234 -sTCP:LISTEN >/dev/null 2>&1 && break
        sleep 1
    done
    [ -n "$running" ] || die "the simulator did not start"
    echo "$running" >"$STATE/simulator.pid"
    say "simulator up (pid $running)"
}

# Runs a program in the simulator in the background; its console goes to $2.
run_in_simulator() { # $1: prg, $2: log, $3...: monkeydo flags
    local prg="$1" log="$2"; shift 2
    "$SDK/bin/monkeydo" "$prg" "$DEVICE" "$@" >"$log" 2>&1 &
    echo $! >"$STATE/monkeydo.pid"
}

stop_monkeydo() {
    if [ -f "$STATE/monkeydo.pid" ]; then
        local p; p="$(cat "$STATE/monkeydo.pid")"
        pkill -P "$p" 2>/dev/null || true
        kill "$p" 2>/dev/null || true
        rm -f "$STATE/monkeydo.pid"
    fi
}

cmd_test() { # $1: "field" for the data field
    local prg="$ROOT/bin/harmonic-test.prg"
    if [ "${1:-}" = field ]; then JUNGLE="$ROOT/field/monkey.jungle"; prg="$ROOT/bin/harmonic-field-test.prg"; fi
    build_watch "$prg" -t
    start_simulator
    stop_monkeydo
    local log="$STATE/tests.log"
    run_in_simulator "$prg" "$log" -t
    for _ in $(seq 1 120); do
        grep -qE "^(PASSED|FAILED)" "$log" && break
        sleep 2
    done
    stop_monkeydo
    sed -n '/^RESULTS/,$p' "$log"
    grep -q "^PASSED" "$log" || { grep -B2 "^FAIL$\|^ERROR" "$log" | grep -v "^--$" || true; exit 1; }
}

start_emulator() {
    if adb_emu get-state >/dev/null 2>&1; then
        [ -f "$STATE/emulator.pid" ] || die "$SERIAL is running but this script did not start it"
        say "emulator already up ($SERIAL)"; return
    fi
    local others
    others="$("$ADB" devices | awk '/^emulator-/{print $1}' | tr '\n' ' ')"
    [ -z "$others" ] || die "another emulator is running ($others); one emulator at a time"
    mkdir "$LOCK" 2>/dev/null || die "another session holds the emulator ($LOCK: $(cat "$LOCK"/* 2>/dev/null))"
    echo "simulator-link $SERIAL pid $$" >"$LOCK/owner"
    touch "$STATE/lock-mine"
    "$EMULATOR" -avd "$AVD" -read-only -port "$EMU_PORT" -no-audio -no-boot-anim >"$STATE/emulator.log" 2>&1 &
    echo $! >"$STATE/emulator.pid"
    adb_emu wait-for-device
    until [ "$(adb_emu shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do sleep 2; done
    say "emulator up ($SERIAL, pid $(cat "$STATE/emulator.pid"))"
}

cmd_up() {
    if [ "${1:-}" = "--build" ]; then
        (cd "$ANDROID_REPO" && JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home" ./gradlew :mobile:assembleDebug -q)
    fi
    [ -f "$APK" ] || die "no debug APK at $APK; pass --build"
    build_watch "$ROOT/bin/harmonic.prg"
    start_emulator
    adb_emu install -r "$APK" >/dev/null
    # Cleared, so Harmonic's own watch link, from an earlier install in this emulator's image,
    # does not start beside the simulator's and stop it. The emulator keeps nothing (-read-only).
    adb_emu shell pm clear "$APP_ID" >/dev/null
    adb_emu logcat -c
    adb_emu shell am start -n "$LINK_ACTIVITY" >/dev/null
    # The phone must listen before the simulator connects (Garmin's order).
    for _ in $(seq 1 20); do
        adb_emu logcat -d -s ConnectIQ-AdbConnection | grep -q "Waiting for simulator connection" && break
        sleep 1
    done
    adb_emu forward tcp:7381 tcp:7381 >/dev/null
    start_simulator
    say "pick adb Connection > Start in the simulator's menu bar; waiting up to 2 minutes"
    for _ in $(seq 1 60); do
        adb_emu logcat -d -s ConnectIQ-AdbConnection | grep -q "Simulator connected" && break
        sleep 2
    done
    adb_emu logcat -d -s ConnectIQ-AdbConnection | grep -q "Simulator connected" \
        || die "Harmonic has not seen the simulator connect; pick adb Connection > Start, then run up again"
    say "simulator connected to Harmonic"
    stop_monkeydo
    run_in_simulator "$ROOT/bin/harmonic.prg" "$STATE/app.log"
    say "watch app running; phone log: $ADB -s $SERIAL logcat -s WatchSimulator ConnectIqWatch WatchLink BolusRequests"
}

cmd_down() {
    stop_monkeydo
    if [ -f "$STATE/simulator.pid" ]; then
        local p; p="$(cat "$STATE/simulator.pid")"
        kill "$p" 2>/dev/null || true
        sleep 2; kill -0 "$p" 2>/dev/null && kill -9 "$p" 2>/dev/null || true
        rm -f "$STATE/simulator.pid"
        say "simulator quit (pid $p)"
    fi
    if [ -f "$STATE/emulator.pid" ]; then
        local p; p="$(cat "$STATE/emulator.pid")"
        adb_emu forward --remove tcp:7381 2>/dev/null || true
        adb_emu emu kill >/dev/null 2>&1 || true
        sleep 3; kill -0 "$p" 2>/dev/null && kill "$p" 2>/dev/null || true
        rm -f "$STATE/emulator.pid"
        say "emulator quit ($SERIAL, pid $p)"
    fi
    if [ -f "$STATE/lock-mine" ]; then
        rm -rf "$LOCK" "$STATE/lock-mine"
        say "emulator lock released"
    fi
}

cmd_status() {
    echo "simulator: $(sim_pids | tr '\n' ' ')(started here: $(cat "$STATE/simulator.pid" 2>/dev/null || echo none))"
    echo "emulator:  $(adb_emu get-state 2>/dev/null || echo off) (started here: $(cat "$STATE/emulator.pid" 2>/dev/null || echo none))"
    echo "lock:      $( [ -d "$LOCK" ] && cat "$LOCK"/* 2>/dev/null || echo free)"
    echo "port 1234: $(lsof -nP -iTCP:1234 -sTCP:LISTEN 2>/dev/null | tail -n +2 | awk '{print $1" "$2}' || true)"
    echo "port 7381: $(lsof -nP -iTCP:7381 2>/dev/null | tail -n +2 | awk '{print $1" "$2" "$NF}' | tr '\n' ';' || true)"
}

case "${1:-}" in
    test) shift; cmd_test "$@" ;;
    up) shift; cmd_up "$@" ;;
    down) cmd_down ;;
    status) cmd_status ;;
    *) sed -n '2,15p' "$0"; exit 2 ;;
esac
