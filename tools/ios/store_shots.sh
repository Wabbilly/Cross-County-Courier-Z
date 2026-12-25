#!/bin/bash
# Takes the App Store pictures from the real game, with nothing drawn on top: tools/ios/store_shots.sh <godot> <folder>
# Sizes from App Store Connect's list (Dec 2026): iPhone 1320x2868 (large) and 1206x2622 (medium, required), iPad 2064x2752 (required). PNG without transparency.
# Needs a display: on a server it runs under xvfb-run. Look at every picture before it goes up: a scene may play out a little differently after a change to the game.
GODOT="${1:?path to godot}"; OUT="${2:?folder for the pictures}"
cd "$(dirname "$0")/../.."
FIT="--fit=front:3,plate:3,win:2,roof:3,gun:3,engine:3,headgun:2,wheels:2,boost:3,handgun:1,sight:3,belt:3"
TMP="$(mktemp -d)"
play() {      # size, notch, scene file, then its switches
  XDG_DATA_HOME="$(mktemp -d)" xvfb-run -a -s "-screen 0 2100x2900x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 --resolution "$1" "res://tools/playtest/$3.tscn" -- "--notch=$2" "${@:4}" >"$TMP/log" 2>&1
  grep -E "SCRIPT ERROR|Parse Error" "$TMP/log" && exit 1
}
road() { play "$1" "$2" film --quiet --out="$TMP/$3" "--keep=$4" "$FIT" "${@:5}"; mv "$TMP/$3"/*.png "$OUT/$DEV/$3.png"; }
for DEV in iphone-6.9 ipad-13; do
  [ $DEV = ipad-13 ] && { S=2064x2752; N=24,20; } || { S=1320x2868; N=59,34; }
  mkdir -p "$OUT/$DEV"
  road $S $N 1-zombies 84 --scene=crowd "--paint=Taxi yellow" --livery=Bumblebee --view=1 --road=GJT:DEN --frames=130
  road $S $N 2-bikes 180 --scene=pack_pincer "--paint=Sunset orange" --livery=Stripes --view=1 --road=FLG:GAL --at=60
  road $S $N 3-gunner 84 --scene=pack --gun --track "--paint=Oxidized red" --road=FLG:GAL --at=60
  road $S $N 6-boss 199 --scene=boss_crash "--paint=Surf blue" --livery=Stripes --region=south
  road $S $N 7-trailer 108 --scene=trailer_grab "--paint=Seafoam" --view=0 --road=DEN:SLC
  play $S $N menus --out="$TMP/m" --only=80_store_garage,83_store_map
  mv "$TMP/m/80_store_garage.png" "$OUT/$DEV/4-garage.png"; mv "$TMP/m/83_store_map.png" "$OUT/$DEV/5-map.png"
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
