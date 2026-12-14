#!/bin/bash
# Runs the scripted full trip headless and fails on any script or engine error.
# Usage: tools/trip_test.sh [path to godot]     (uses a throwaway save folder, never your real save)
GODOT="${1:-godot}"
cd "$(dirname "$0")/.."
LOG="$(mktemp)"
XDG_DATA_HOME="$(mktemp -d)" "$GODOT" --headless --fixed-fps 30 --path . -- --trip-test "${@:2}" >"$LOG" 2>&1
CODE=$?
grep -E "^TRIP" "$LOG"
ERRS="$(grep -E "SCRIPT ERROR|^ERROR|Parse Error|Invalid (call|get|set|access)" "$LOG" | grep -v -i -E "alsa|audio|vsync|resources still in use at exit")"
if [ -n "$ERRS" ]; then echo "ERRORS IN LOG:"; echo "$ERRS" | head -20; exit 1; fi
if [ $CODE -ne 0 ]; then echo "exit code $CODE"; tail -5 "$LOG"; exit 1; fi
echo "no errors in the log"
