# Seated crew pipeline (Dev Tool Car tab -> Godot car)

Turns the two leads from the Dev Tool's People tab (`people.html`) into the seated crew that the Car tab (`garage.html`)
shows and `tools/car_pipeline` exports into the game's car. Output: `data/crew_seated.json` in the Dev Tool artifact.

First written Dec 14, 2026; reworked the same day for gripping hands, crew gear, hip gear and jeans wear, then for open hands,
lift-off between holds and the game port.

## When to run it
- After any change to how the greaser or the 70s partner look in `people.html` (including their gloves and sunglasses).
- After changing the fit numbers at the top of `bake_crew.py` (`CFG`, `HAND`, `WHO`).
- `clip_arms.py` after changing how a hand reaches, turns, opens or closes in `garage.html`.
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
python3 clip_arms.py path/to/garage.html path/to/crew_anims.json crew_anims.json --data crew_seated.json   # only if the hand code in garage.html changed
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

Each hand is baked in two shapes. The closed one is the grip above. The open one (`open_hand()`, `open_R` in `HAND`) keeps the
same palm and lays the fingers on a much wider curve with the thumb out flat beside the palm, for a hand on a thigh, in the
air or reaching. Both shapes come bare and gloved, so a hand node holds four meshes and one shows at a time.

`garage.html` picks the shape from a hold flag on each hand target (`grip(it, kind)`): 0 open, 1 holding something (closed,
and the hand lifts 0.04 m off along the back of the hand over the first and last 18% of a move, so it leaves and meets a rim
or grip from outside instead of sliding through it), 2 a fist with no lift-off (the boost button, the charge handle).
A hand is closed while it holds, while it moves between two fists, and always on a pistol; open otherwise, and open whenever
its target is more than 0.06 m out of reach. The driver's torso turns and leans a little when a hand on the wheel would be out
of reach (the far side of the rim in a hard turn), so that hand stays on the rim.

### Pieces per person (node names after `tools/car_pipeline`)
`Crew_X` (pelvis, legs, boots, plus the driver's wrench and the gunner's canteen at the hip), `Crew_X_Upper`, `Crew_X_Head`,
`Crew_X_Sunglasses` (under the head, hidden), `Crew_X_ArmL_Up`, `Crew_X_ArmL_Lo`, and `Crew_X_ArmL_Hand`: a node with no mesh
of its own holding `Crew_X_ArmL_Hand_Bare`, `..._Hand_Bare_Open`, `..._Hand_Gloved` and `..._Hand_Gloved_Open` (one shows at a
time, the rest are hidden). Same for R.

Materials are named in the bake (`face`, `denim`, the People tab's material name when it has a texture, `plain` otherwise) and
reach the export as `crew_<name>`. The car pipeline's optimizer reads those names (see below).

Not carried over: the People tab's wear grime and rim light (shader effects).

## Checking
`clipcheck.py` plays every Car tab clip at its default settings and reports, per crew piece, the deepest overlap with the
seats, steering wheel and column, dash, shifter and gun parts, plus the highest and lowest point of heads, torsos and legs
(roof 1.342, floor 0.676, door inner faces at z = +-0.716). `compare.py before.json after.json` puts two reports side by side.
Overlap with a seat is expected (bodies sink into the cushion); judge by comparing runs. `reports/` holds the Dec 14 runs:
the stand-in crew the game shipped until Dec 14, the first bake (curled hands, no gear), the second (closed hands only), the
current bake, and the current bake with gloves and sunglasses on.

Known and left as they are (Dec 14): the gunner's hands pass through the gun while it stows and comes out (`deploy`) and when
he pulls them off a hot gun (`heat`); at the far end of `sweep` and in `reload` his hands cannot reach the grips, so they open
and hang short of them; the driver's fist brushes the dash by 9 mm on the boost punch in `shift`; hands still touch the rim by
4 to 9 mm where they close on it (a hand round a rim always overlaps it a little at this voxel size).

## The Godot export
`garage.html` loads `data/crew_seated.json` before it builds anything, so put that file in a `data/` folder beside `page.html`
before running `tools/car_pipeline/export_car.py`. `window.__rrz.crewBaked` is true when the baked crew was used; if it is
false the export contains the old stand-in crew. Keep the raw export out of the Godot project folder, or Godot imports it.

`tools/car_pipeline/optimize_car.py` treats anything under `Crew_Driver` and `Crew_Gunner` by its own rules (`crew_rule`,
`crew_flatten`): pieces are thinned harder than in the Dev Tool, and every crew texture except the face, shirt, shoulder pad
and bandana is folded into vertex colours, which leaves each person at about 11 to 13 draw calls. `--crew-textures` keeps
all the crew's textures instead.

The game side is `scripts/crew_rig.gd`, a port of the Dev Tool's arm code: `palm()`, `grip()`, `_palm_of()`, `_palm_def()`,
`_solve_arm()` (lift-off, the pistol rule, the open or closed decision), `_hand_shape()` and the driver's torso assist in
`_solve()`. Gloves and sunglasses follow `Game.look()` (`gloves`, `shades`) through `CarRig`. Change the Dev Tool and the
game together: `data/crew_anims.json` has the Dev Tool's result per frame (`<person>.L|R.palm`, `.grip`) to check against.

`tools/view_crew.gd` renders six pictures of the crew in the game's car to one PNG, for a look after a re-export:
```
xvfb-run -a -s "-screen 0 800x600x24" godot --path . --rendering-driver opengl3 --resolution 720x480 -s tools/view_crew.gd -- /tmp/crew.png
```
`tools/trip_test.sh` checks that each hand shows exactly one shape, closed on the wheel and on the grips, bare and gloved,
and that the sunglasses show when fitted.
