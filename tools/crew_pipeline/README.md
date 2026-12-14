# Seated crew pipeline (Dev Tool Car tab -> Godot car)

Turns the two leads from the Dev Tool's People tab (`people.html`) into the seated crew that the Car tab (`garage.html`)
shows and `tools/car_pipeline` exports into the game's car. Output: `data/crew_seated.json` in the Dev Tool artifact.

First written Dec 14, 2026; reworked the same day for gripping hands, crew gear, hip gear and jeans wear.

## When to run it
- After any change to how the greaser or the 70s partner look in `people.html` (including their gloves and sunglasses).
- After changing the fit numbers at the top of `bake_crew.py` (`CFG`, `HAND`, `WHO`).
- `clip_palms.py` after changing how a hand is turned in `garage.html`.
The seated rig itself (joint points, arm lengths, node names) must not change here: the clips, `data/crew_anims.json` and
the game's `scripts/crew_rig.gd` depend on it.

## Steps
```
npm i three@0.128.0                                       # once, in this folder
pip install numpy pillow scipy meshoptimizer playwright   # Chrome must be installed
python3 extract.py path/to/people.html                    # builds both leads headless -> raw/ (whole, gloved hands, sunglasses)
python3 bake_crew.py raw crew_seated.json --report bake_report.json
python3 clipcheck.py path/to/garage.html --data crew_seated.json --out clip_report.json           # add --gear for gloves and sunglasses on
python3 compare.py reports/clip_report_2026-12-14.json clip_report.json
python3 clip_palms.py path/to/garage.html path/to/crew_anims.json crew_anims.json --data crew_seated.json   # only if hand turning changed
```
Then publish `crew_seated.json` (and `crew_anims.json` if rebuilt) to the artifact under `data/` (publish_files, patch mode).
Save `people.html`, `garage.html` and `data/crew_anims.json` from the artifact first (read_file), so the bake matches what is live.

`extract.py` needs three things from people.html: a `seg` attribute on each character's geometry (the body part every vertex
was built on), `makeKind` on `window.__ccz`, and its `only` option with gear pieces tagged `Hands` and `Sunglasses`.

## What the bake does
The cabin has 0.55 m from seat cushion to roof and the rig was built for that, so the look is fitted to the rig:
- everything scaled to about 0.82
- torso shortened between the jacket hem and the shoulders; shoulders set 0.34 m apart to meet the rig's arm joints
- arms stretched along their length to the rig's bones (0.30 and 0.28 m); a skin lid closes each sleeve opening
- legs bent into the seat and laid forward under the dash (static)
- the gunner's afro pressed into a low dome under the headliner and against the seat back
- vertex-colour paint (faces, jeans wear) folded into small textures, because the game's car pipeline keeps textures only
- every piece thinned (meshoptimizer), with the eyes left alone

### Hands
Whatever a hand holds (wheel rim, spade grip, pistol grip) sits 0.047 m along the hand from the rig's wrist point and is about
0.016 m thick. Each hand is shaped as a grip round a bar there (`HAND` in `bake_crew.py`): the palm runs from a heel 0.02 m
behind the wrist point to the bar, the fingers wrap on round it, the thumb comes out of the palm and closes from the other
side, beside the index finger. The heel is thickened into a wrist and rounded off inside the sleeve.
Hand piece space: Y along the hand, X out of the palm, Z toward the thumb on a left hand (away from it on a right hand).
The bar is the Z axis through (0, 0.047 - 0.0375, 0). `garage.html` lays the piece with Y along the hand direction and X along
a palm direction (`palm()` on a hand target; `onWheel` faces it at the hub, `onGrip` across the grips, a held pistol sets
it from the gun). With no palm direction a hand turns the old way: the shortest turn from pointing straight up.

### Pieces per person (node names after `tools/car_pipeline`)
`Crew_X` (pelvis, legs, boots, plus the driver's wrench and the gunner's canteen at the hip), `Crew_X_Upper`, `Crew_X_Head`,
`Crew_X_Sunglasses` (under the head, hidden), `Crew_X_ArmL_Up`, `Crew_X_ArmL_Lo`, and `Crew_X_ArmL_Hand`: a node with no mesh
of its own holding `Crew_X_ArmL_Hand_Bare` and `Crew_X_ArmL_Hand_Gloved` (hidden). Same for R.

Not carried over: the People tab's wear grime and rim light (shader effects).

## Checking
`clipcheck.py` plays every Car tab clip at its default settings and reports, per crew piece, the deepest overlap with the
seats, steering wheel and column, dash, shifter and gun parts, plus the highest and lowest point of heads, torsos and legs
(roof 1.342, floor 0.676, door inner faces at z = +-0.716). `compare.py before.json after.json` puts two reports side by side.
Overlap with a seat is expected (bodies sink into the cushion); judge by comparing runs. `reports/` holds the Dec 14 runs:
the stand-in crew the game ships today, the first bake (curled hands, no gear), the current bake, and the current bake with
gloves and sunglasses on.

## The Godot export
`tools/car_pipeline` needs no code change. `garage.html` loads `data/crew_seated.json` before it builds anything, so put
that file in a `data/` folder beside `page.html` before running `export_car.py`. `window.__rrz.crewBaked` is true when the
baked crew was used; if it is false the export contains the old stand-in crew.

`scripts/crew_rig.gd` does need two things before a car with this crew goes into the game:
1. Hand turning. Today it lays a hand like any arm piece, by the shortest turn from pointing up. The baked hands only close
   on the wheel, grips and pistols if they are turned as the Dev Tool turns them. Port from `garage.html`: `palm()`, `palmOf()`,
   `palmDef()`, the palm lines in `solveArm()` (including the pistol rule) and the basis in `reach()`:
   X = palm made square to the hand direction, Y = hand direction, Z = X cross Y. `data/crew_anims.json` has the result per
   frame as `<person>.L|R.palm` to check against.
2. Gear. Show `Crew_X_ArmL/R_Hand_Gloved` and hide `..._Hand_Bare` when driving gloves are fitted; show `Crew_X_Sunglasses`
   when sunglasses are fitted. Both are in the rig file's `hidden` list, so they start hidden.
