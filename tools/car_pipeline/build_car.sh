#!/bin/bash
# A car's page in the Dev Tool -> its model in the game, in one go (README.md, "A car with a page of its own"):
#   tools/car_pipeline/build_car.sh pickup /tmp/car [path to godot]
# The second one is a folder for what lies in between (made if it is not there; three.js is fetched into it once). With a path to godot the model is imported as well.
# It reads tools/car_pipeline/<id>/ (page/, prep.js, profile.py, hud.args) and writes assets/cars/<id>/ (<id>.glb, car_rig.json, hud_car.json).
ID="${1:?which car, e.g. pickup}"; WORK="${2:?a folder for what lies in between}"; GODOT="$3"
here="$(cd "$(dirname "$0")" && pwd)"; repo="$(cd "$here/../.." && pwd)"; its="$here/$ID"; out="$repo/assets/cars/$ID"
mkdir -p "$WORK" "$out"; WORK="$(cd "$WORK" && pwd)"
[ -d "$WORK/node_modules/three" ] || (cd "$WORK" && npm i --silent three@0.128.0) || exit 1
page="$(ls "$its"/page/*.html | head -1)"
cd "$WORK" || exit 1
THREE="$WORK/node_modules/three" python3 "$here/export_page.py" "$page" "$its/prep.js" "$WORK/raw" || exit 1
cd "$here" || exit 1
python3 optimize_car.py "$WORK/raw/raw_car.glb" "$WORK/raw/raw_meta.json" "$WORK/opt.glb" "$WORK/opt_rig.json" "--profile=$ID/profile.py" --report > "$WORK/optimize.log" || { tail -5 "$WORK/optimize.log"; exit 1; }
tail -3 "$WORK/optimize.log" | head -1
python3 graft.py "$WORK/opt.glb" "$WORK/opt_rig.json" "$repo/assets/cars/muscle/road_runner_z.glb" "$out/$ID.glb" "$out/car_rig.json" "--profile=$ID/profile.py" --report || exit 1
cd "$repo" || exit 1
xargs -a "$its/hud.args" python3 tools/hud/make_hud_car.py "$ID" || exit 1
[ -z "$GODOT" ] || "$GODOT" --headless --path . --import 2>&1 | grep -i "error" | head -5
