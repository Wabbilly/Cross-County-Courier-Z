#!/bin/bash
# What does a first run show that the graphics chip has never drawn before? Counted by the driver's own calls, under an iPhone's limits (P5, batch B14).
#   tools/playtest/first_run/first_run.sh <path to godot> [--out=/tmp/first_run] [--menus=2] [--play=once|drive|new|shop|garage] [--beaten] [--trip=PHX:TUS] [--cfg=...] [--list] [--most=0]
# It opens the game as a player does, goes through the title, the garage and the map, and plays a run. first_draws.c sits between Godot and the driver and writes down
# everything a draw call uses for the first time: a shader for one kind of picture (that is what stops an iPhone), a picture, a mesh. first_run.py counts what of it came
# after the road was on the screen, and on the page after it. --list names each. FAILS if there is more than --most shaders or pictures.
# Needs gcc, xvfb-run and python3.
GODOT="${1:?path to godot}"; shift
HERE="$(cd "$(dirname "$0")" && pwd)"; cd "$HERE/../../.." || exit 1
# (a computer without a graphics chip takes a quarter of a second for one shader. So nothing counts as late here, or the stage of scripts/draw_ahead.gd would hold back all the time)
OUT=/tmp/first_run; PASS=("--cfg=warm.draw.logo:[600.0,1000.0]" "--cfg=warm.draw.longest:100000.0" "--cfg=warm.draw.hold:600.0"); READ=()
for a in "$@"; do case "$a" in --out=*) OUT="${a#--out=}" ;; --list|--most=*) READ+=("$a") ;; *) PASS+=("$a") ;; esac; done
rm -rf "$OUT"; mkdir -p "$OUT/home/CrossCountryCourierZ"
gcc -O2 -shared -fPIC -w -o "$OUT/first_draws.so" "$HERE/first_draws.c" -ldl || { echo "first_draws.c does not build"; exit 1; }
XDG_DATA_HOME="$(mktemp -d)" "$GODOT" --headless --path . -s tools/playtest/phone_settings.gd -- --out="$OUT/home/CrossCountryCourierZ/display.cfg" > "$OUT/settings.txt" 2>&1
# (Godot leaves this pass out on an iPhone by itself: rendering/driver/depth_prepass/disable_for_vendors)
printf '\n[rendering]\n\ndriver/depth_prepass/enable=false\n' >> "$OUT/home/CrossCountryCourierZ/display.cfg"
LIMITS="-GL_OES_texture_float_linear -GL_EXT_texture_norm16 -GL_EXT_color_buffer_float"
XDG_DATA_HOME="$OUT/home" xvfb-run -a -s "-screen 0 800x1000x24" env FIRST_DRAWS="$OUT/draws.log" FIRST_DRAWS_MARK="$OUT/mark" MESA_EXTENSION_OVERRIDE="$LIMITS" LD_PRELOAD="$OUT/first_draws.so" \
  timeout -k 5 1500 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3_es --fixed-fps 30 --resolution 195x422 -s tools/playtest/first_run/first_run.gd -- --intro --names="$OUT/names.json" "${PASS[@]}" > "$OUT/game.log" 2>&1
code=$?
[ $code -eq 0 ] || { echo "the game stopped with code $code:"; grep -v "cpu-note" "$OUT/game.log" | tail -8; exit 1; }
grep -E "SCRIPT ERROR|^ERROR|Parse Error" "$OUT/game.log" | grep -v -i "alsa\|audio\|resources still in use" | sort | uniq -c | head -8
python3 "$HERE/first_run.py" "$OUT" "${READ[@]}"
