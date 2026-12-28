#!/bin/bash
# Runs the scripted full trip headless and fails on any script or engine error.
# Usage: tools/trip_test.sh [path to godot]     (uses a throwaway save folder, never your real save)
GODOT="${1:-godot}"
cd "$(dirname "$0")/.."
LOG="$(mktemp)"
XDG_DATA_HOME="$(mktemp -d)" "$GODOT" --headless --fixed-fps 30 --path . -- --trip-test "${@:2}" >"$LOG" 2>&1 &
PID=$!
# A script error can stop the test in the middle of a step, and then the game would wait for ever (and one in every frame fills the disk). It has failed anyway: a minute later it is over.
BROKE=
while kill -0 $PID 2>/dev/null; do
  sleep 1
  [ -z "$BROKE" ] && grep -q -m1 "SCRIPT ERROR" "$LOG" && BROKE=$SECONDS
  if [ -n "$BROKE" ] && [ $((SECONDS - BROKE)) -ge 60 ]; then kill $PID 2>/dev/null; echo "stopped a minute after the first script error"; break; fi
done
wait $PID 2>/dev/null
CODE=$?
grep -E "^TRIP" "$LOG"
ERRS="$(grep -E "SCRIPT ERROR|^ERROR|Parse Error|Invalid (call|get|set|access)" "$LOG" | grep -v -i -E "alsa|audio|vsync|resources still in use at exit")"
if [ -n "$ERRS" ]; then echo "ERRORS IN LOG:"; echo "$ERRS" | head -20; exit 1; fi
if [ $CODE -ne 0 ]; then echo "exit code $CODE"; tail -5 "$LOG"; exit 1; fi
echo "no errors in the log"
