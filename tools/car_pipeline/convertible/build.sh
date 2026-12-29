#!/bin/bash
# The convertible's page -> its model, its little car on the dash and, with --tables, how low his partner can aim:  build.sh <a folder for what lies in between> [path to godot] [--tables]
WORK="${1:?a folder for what lies in between}"; GODOT="$2"; mkdir -p "$WORK"; WORK="$(cd "$WORK" && pwd)"
here="$(cd "$(dirname "$0")" && pwd)"; repo="$(cd "$here/../../.." && pwd)"; out="$repo/assets/cars/convertible"
[ -d "$WORK/node_modules/three" ] || (cd "$WORK" && npm i --silent three@0.128.0) || exit 1
three="$WORK/node_modules/three"; cd "$here" || exit 1
python3 export.py page "$three" "$WORK" || exit 1
python3 optimize.py "$WORK/raw.glb" "$WORK/raw_meta.json" page/convertible/crew.json "$out/convertible.glb" "$out/car_rig.json" || exit 1
python3 cockpit.py "$out/convertible.glb" "$out/car_rig.json" "$WORK/raw_meta.json" "$repo/assets/cars/muscle/road_runner_z.glb" || exit 1
if [ "$3" = --tables ]; then python3 partner_tables.py page "$three" "$out/partner.json" "$WORK/poses.json" || exit 1; fi
cd "$repo" || exit 1
python3 tools/hud/make_hud_car.py convertible --cuts=-0.72,0.66 --glass= || exit 1
python3 -c "import json,sys; p=sys.argv[1]; j=json.load(open(p)); j['gun']=[]; json.dump(j,open(p,'w'),separators=(',',':'))" "$out/hud_car.json"      # (his rifle would hang in the air over the little car)
[ -z "$GODOT" ] || "$GODOT" --headless --path . --import 2>&1 | grep -i "error" | head -5
