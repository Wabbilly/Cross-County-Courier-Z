#!/bin/bash
# Takes the App Store pictures from the real game, with nothing drawn on top: tools/ios/store_shots.sh <godot> <folder>
# Sizes from App Store Connect's list (Dec 2026): iPhone 1320x2868 (large) and 1206x2622 (medium, required), iPad 2064x2752 (required). PNG without transparency.
# Needs a display: on a server it runs under xvfb-run. Look at every picture before it goes up: a scene may play out a little differently after a change to the game.
GODOT="${1:?path to godot}"; OUT="$2"
cd "$(dirname "$0")/../.."
FIT="--fit=front:3,plate:3,win:2,roof:3,gun:3,engine:3,headgun:2,wheels:2,boost:3,handgun:1,sight:3,belt:3"
TMP="$(mktemp -d)"
play() {      # size, notch, scene file, then its switches
  XDG_DATA_HOME="$(mktemp -d)" xvfb-run -a -s "-screen 0 2100x2900x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 --resolution "$1" "res://tools/playtest/$3.tscn" -- "--notch=$2" "${@:4}" >"$TMP/log" 2>&1
  grep -A3 -E "SCRIPT ERROR|Parse Error" "$TMP/log" && exit 1
}
road() { play "$1" "$2" film --quiet --finish=high --out="$TMP/$3" "--keep=$4" "${@:5}"; mv "$TMP/$3"/*.png "$OUT/$DEV/$3.png"; }
for DEV in ${DEVS:-iphone-6.9 ipad-13}; do
  [ $DEV = ipad-13 ] && { S=2064x2752; N=24,20; R=165; A=30; } || { S=1320x2868; N=59,34; R=180; A=60; }
  mkdir -p "$OUT/$DEV"
  road $S $N 1-zombies 84 --no-ring --drive=pickup --car=0.8 --scene=crowd "--paint=Tractor green" "--livery=Side stripes" --view=1 --road=GJT:DEN --at=170 --frames=90
  # Apple, 2.3.8: store pictures have to suit 4+, so no gun aimed at anybody and no blood. 178: the fireball, before the wrecks are in the air (they look like floating bits in a still)
  road $S $N 2-race $R --drive=convertible --car=0.8 --scene=race "--paint=Turquoise" --view=1 --road=FLG:GAL --at=60
  road $S $N 3-gunner 178 "$FIT" --scene=roadblock_gun --near=27 --gun "--paint=Oxidized red" --road=FLG:GAL --at=60
  road $S $N 9-atlantic-city $A --drive=convertible --car=0.8 --scene=drive "--paint=Turquoise" --view=1 --road=PHL:ACY --at=51
  road $S $N 7-boss 193 "$FIT" --scene=boss_crash "--paint=Surf blue" --livery=Stripes --region=south
  road $S $N 8-trailer 144 "$FIT" --scene=trailer_grab "--paint=Seafoam" --view=0 --road=DEN:SLC
  play $S $N menus --out="$TMP/m" --only=94_cars_convertible,80b_store_pickup,83_store_map
  mv "$TMP/m/94_cars_convertible.png" "$OUT/$DEV/4-cars.png"; mv "$TMP/m/80b_store_pickup.png" "$OUT/$DEV/5-garage.png"; mv "$TMP/m/83_store_map.png" "$OUT/$DEV/6-map.png"
done
mkdir -p "$OUT/iphone-6.3"
python3 - "$OUT" <<'PY'
import glob, os, sys
from PIL import Image
for f in sorted(glob.glob(sys.argv[1] + "/i*/*.png")):
    im = Image.open(f).convert("RGB"); im.save(f)
    if "iphone-6.9" in f: im.resize((1206, 2622), Image.LANCZOS).save(f.replace("iphone-6.9", "iphone-6.3"))
    print(os.path.relpath(f, sys.argv[1]), im.size)
PY
