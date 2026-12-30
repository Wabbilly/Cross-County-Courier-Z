#!/bin/bash
# The game as an iPhone draws it, on a computer without one (note N50). Every chat that changes what a run or the garage looks like runs this before it pushes.
#   tools/playtest/phone_view.sh <path to godot> [--only=rockies,garage] [--out=/tmp/phone_view] [--drive=pickup] [--ride]
# It takes the same set of pictures twice, once with what an iPhone's graphics chip cannot do switched off and once as a computer draws them, lays them side by
# side in <out>/sheet.jpg and FAILS (exit code 1) on
#   - any error of the engine or the scripts, and any "not supported by hardware" (the phone would quietly turn something into something else)
#   - missing ground: it is measured, by drawing each moment with the land and without it
#   - a black shape made by smoke or dust, measured the same way
#   - haze that makes something far off brighter than it is itself and than the haze is
#   - a picture that is not the computer's, and a road whose surface runs in jerks
#   - a map whose glow goes to the graphics chip in thousands of pieces (it took a fifth of a second to open)
# --ride plays the test app's whole ride under the phone's limits as well and fails on the same messages (about ten minutes more).
# Needs xvfb-run and python3 with Pillow and numpy. What it cannot show: the phone's speed, and faults of Apple's own driver. For those: the test app (docs/ios-release.md).
GODOT="${1:?path to godot}"; shift
cd "$(dirname "$0")/../.." || exit 1
OUT=/tmp/phone_view; ONLY=""; DRIVE=""; RIDE=no
for a in "$@"; do case "$a" in --out=*) OUT="${a#--out=}" ;; --only=*) ONLY="$a" ;; --drive=*) DRIVE="$a" ;; --ride) RIDE=yes ;; *) echo "what is $a?"; exit 2 ;; esac; done
rm -rf "$OUT/phone" "$OUT/computer"; mkdir -p "$OUT/phone" "$OUT/computer"
# What an iPhone's driver does not have and Godot asks for (drivers/gles3/storage/config.cpp). 32-bit pictures become 16-bit there, 16-bit whole numbers too.
LIMITS="-GL_OES_texture_float_linear -GL_EXT_texture_norm16 -GL_EXT_color_buffer_float"
play() {      # who, driver, then what to play
  who="$1"; driver="$2"; shift 2
  home="$(mktemp -d)"
  if [ "$who" = phone ]; then      # and what Godot itself sets differently on a phone (coarser shadows, for one)
    mkdir -p "$home/CrossCountryCourierZ"
    XDG_DATA_HOME="$(mktemp -d)" "$GODOT" --headless --path . -s tools/playtest/phone_settings.gd -- --out="$home/CrossCountryCourierZ/display.cfg" | grep "ON A PHONE" > "$OUT/settings.txt"
    [ -s "$home/CrossCountryCourierZ/display.cfg" ] || { echo "the phone's own settings could not be written down"; return 1; }
  fi
  [ "$who" = phone ] && export MESA_EXTENSION_OVERRIDE="$LIMITS" || unset MESA_EXTENSION_OVERRIDE
  XDG_DATA_HOME="$home" xvfb-run -a -s "-screen 0 800x1000x24" "$GODOT" --path . --audio-driver Dummy --rendering-driver "$driver" --fixed-fps 60 --resolution 390x844 "$@" > "$OUT/$who.log" 2>&1
  code=$?
  unset MESA_EXTENSION_OVERRIDE
  [ $code -eq 0 ] || { echo "the game stopped with code $code ($who):"; tail -5 "$OUT/$who.log"; return 1; }
}
play phone opengl3_es res://tools/playtest/phone_view.tscn -- --out="$OUT/phone" $ONLY $DRIVE || exit 1
play computer opengl3 res://tools/playtest/phone_view.tscn -- --out="$OUT/computer" $ONLY $DRIVE || exit 1
python3 tools/playtest/phone_view.py "$OUT"
bad=$?
if [ $RIDE = yes ]; then
  mv "$OUT/phone.log" "$OUT/pictures.log"
  play phone opengl3_es -- --phone-test --ride --ride-secs=0.12 --ride-quit || exit 1
  python3 tools/playtest/phone_view.py --log "$OUT/phone.log" || bad=1
  mv "$OUT/phone.log" "$OUT/ride.log"; mv "$OUT/pictures.log" "$OUT/phone.log"
fi
[ $bad -eq 0 ] && echo "PHONE VIEW PASS" || echo "PHONE VIEW FAIL"
exit $bad
