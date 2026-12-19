#!/bin/bash
# The whole way from the Dev Tool page to the game: build.sh <enemies.html> <godot> [id ...]
# (needs three@0.128.0: set THREE=<its folder>, or npm i it next to this script)
set -e
PAGE="$(realpath "$1")"; GODOT="$2"; shift 2
cd "$(dirname "$0")"; OUT=../../assets/enemies; RAW="${RAW:-$(mktemp -d)}"
node export_enemies.js "$PAGE" "$RAW" "$@"
python3 optimize_enemies.py "$RAW" $OUT "$@"
python3 mkreadme.py $OUT/enemies_rig.json $OUT/README.md
"$GODOT" --headless --path ../.. --import >/dev/null 2>&1 || true      # writes the .import files of anything new
python3 finish_import.py $OUT
for f in $OUT/*.glb $OUT/*.png; do rm -f ../../.godot/imported/$(basename $f)-*; done      # Godot does not look again when only the settings changed
"$GODOT" --headless --path ../.. --import 2>&1 | grep -E "ERROR|Error" || true
