#!/bin/bash
# Does a car still look and stand the same after a change to the code (note N58)?
#   tools/playtest/same_car.sh <godot> <a checkout of the older build> [--numbers] [--only=garage,parts,run,tow] [--drive=<id of another car>]
# Takes the same moments on both builds (same_car.gd), compares them (same_car.py) and says what differs; pictures that differ go into /tmp/same_car/sheet.jpg, old beside new.
# --numbers: no pictures, only where every part stands, which cameras draw it and what colour it is: a minute, and it needs no screen. With pictures it takes about half an hour,
# and the older build is taken twice: smoke and sparks never look the same twice, and what already differs there does not count.
here="$(cd "$(dirname "$0")/../.." && pwd)"
godot="$1"; old="$(cd "$2" && pwd)" || exit 2
shift 2
out=/tmp/same_car
rm -rf "$out"; mkdir -p "$out"
shoot() {      # <checkout> <folder>
    cd "$1" || exit 2
    [ -d .godot/imported ] || "$godot" --headless --path . --import > /dev/null 2>&1
    if [[ " ${rest[*]} " == *" --numbers "* ]]; then
        XDG_DATA_HOME="$(mktemp -d)" "$godot" --headless --path . --audio-driver Dummy --fixed-fps 30 res://tools/playtest/same_car.tscn -- --out="$2" "${rest[@]}" > "$2.log" 2>&1
    else
        XDG_DATA_HOME="$(mktemp -d)" xvfb-run -a -s "-screen 0 800x1000x24" "$godot" --path . --audio-driver Dummy --rendering-driver opengl3 --fixed-fps 30 --resolution 390x844 \
            res://tools/playtest/same_car.tscn -- --out="$2" "${rest[@]}" > "$2.log" 2>&1
    fi
    grep -E "SCRIPT ERROR|^ERROR" "$2.log" | sort | uniq -c | head -5
}
rest=("$@")
if [ ! -f "$old/tools/playtest/same_car.gd" ]; then cp "$here"/tools/playtest/same_car.gd "$here"/tools/playtest/same_car.tscn "$old/tools/playtest/"; fi      # (a build from before this tool)
shoot "$old" "$out/old"
shoot "$here" "$out/new"
again=()
if [[ " ${rest[*]} " != *" --numbers "* ]]; then shoot "$old" "$out/again"; again=(--again="$out/again" --sheet="$out/sheet.jpg"); fi
python3 "$here/tools/playtest/same_car.py" "$out/old" "$out/new" "${again[@]}"
