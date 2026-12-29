# Car pipeline: Dev Tool garage to the game's car

Most of this is the muscle car. A car with a page of its own in the Dev Tool (the pickup) goes another, shorter way: "A car with a page of its own" at the end.
The convertible has an exporter of its own, for a body that is one curved surface and for a man on legs with bones: `convertible/README.md`. Start from that one for a car like it.
Every car has a folder of its own in `assets/cars` and a file of its own in `scripts/cars`: claude/new-car-playbook.md, "How a car's file works".

The car is built from code in the Dev Tool's Garage tab (`garage.html`, three.js r128). These three scripts turn
that page into `assets/cars/muscle/road_runner_z.glb` plus `assets/cars/muscle/car_rig.json`.

```
npm i three@0.128.0                                   # three.js and its GLTFExporter, loaded from disk
python3 mkpage.py path/to/garage.html                 # local copy of the page that exposes its internals
python3 export_car.py                                 # headless Chrome (Playwright) -> raw_car.glb, raw_meta.json
python3 optimize_car.py raw_car.glb raw_meta.json ../../assets/cars/muscle/road_runner_z.glb ../../assets/cars/muscle/car_rig.json --report
```

Needs: Python 3 with `numpy`, `pillow`, `meshoptimizer`, `embreex` (for a car with a profile) and `playwright` (with Chrome), and Node for the `three` package.

The crew: `garage.html` loads the two leads' seated look from `data/crew_seated.json` (made by `tools/crew_pipeline`) before it
builds anything. Put that file in a `data/` folder beside `page.html` before `export_car.py`, and check that
`window.__rrz.crewBaked` is true in the page; without the file the export quietly contains the simple stand-in crew.
`tools/crew_pipeline/README.md` lists what `scripts/crew_rig.gd` needs before a car with the baked crew goes into the game.

The scripts follow the garage page as it changes: `mkpage.py` exposes the page's own tables and helpers by name, so if the
page renames one (the crew solver went from `poseCrew` to `solveAll`), add the new name there.

Matte, Gloss and High gloss on the pages (`finish.js`, note N54) only change how the page draws. The materials keep their values, so the export is the same whatever is picked there, and also
without that file. The game puts its own paint on the car: `scripts/car_paint.gd`, numbers in `CFG.finishes`.

## What the export step does (`export_car.py`)
- Resets the garage to a stock, undamaged car with the gun stowed.
- Names everything the game shows, hides or moves: window guards (`Win_T2_5`), stripe sets, livery door panels,
  muzzle flashes, glass and crack panes, each person's `_Upper`, `_Head` and six arm segments.
- Moves parts bolted to a fender or quarter panel under that panel (`Plate_T3_FenderFL`), so they ride with it.
- Wheels: one tyre per corner plus three rim styles to swap (`Rim0_FL` steelies, `Rim1_FL` mags, `Rim2_FL` beadlocks).
- Instanced rivets, bolts and weld beads become plain low-poly meshes; bullet holes merge to one mesh per panel
  and wear level (`Holes_L1`, `Holes_L2`).
- Drops what the game rebuilds itself: soot layers, smoke sprites, the muzzle light.

## What the optimize step does (`optimize_car.py`)
- Keeps every named node and its place in the tree; merges every unnamed mesh into the nearest named node.
- Outside panels keep their authored normals and paint UVs and are simplified to about 3 mm, with a triangle
  floor so they can still show dents. Bolt-on parts and the interior are welded by position, simplified harder,
  then given fresh creased normals (and box-projected UVs for noise textures like rust and wood).
- Untextured materials share a handful of vertex-coloured materials, so each node draws in far fewer calls.
- Textures are halved, duplicates removed, and the four wheels share their meshes.
- Error budgets per part are the `RULES` table at the top of the script.
- The two leads (`Crew_Driver`, `Crew_Gunner` and everything under them; see `tools/crew_pipeline`) have their own rules:
  error budgets in `crew_rule`, and every texture except the face, shirt, shoulder pad and bandana (`CREW_KEEP_TEX`) is
  folded into vertex colours on one material, `crew_flat`. `--crew-textures` keeps all their textures. The crew's vertex
  colours are stored sRGB-encoded, because the game's renderer (Compatibility) shows vertex colours as they are stored and
  a hand in vertex colour has to match a face in a texture; `scripts/car_rig.gd` marks `crew_flat` as sRGB for the other
  renderers. The rest of the car's vertex-coloured materials (`flat_m..`) still store the linear material colours, which
  the Compatibility renderer shows darker and stronger than the Dev Tool does.

Godot builds its own LODs and shadow meshes for every surface when it imports the file.

Headlight guns: `HeadlightGun_L` and `_R` each hold `_Cover` (the door, hinge along its lower edge, open = -0.97 x PI about z) and `_Slide`
(exported shut; out is 0.31 further along x), and under the slide the barrels of each tier, `HeadlightGun_T1_L` to `HeadlightGun_T4_R`, and
`Flash_HeadlightGun_L`. Nothing in `Front_T1` to `Front_T4` may stand ahead of z 0.34 to 0.47, y 0.67 to 0.80 (both sides): the trip test checks it.
The pegboard pictures of these guns and of the front ends come from `tools/menu_art/part_pictures.gd`.

Machine guns: one model a tier, `Gun_T1` to `Gun_T4` on `Gun_Pitch` and their covers `Gun_T1_Cover` to `Gun_T4_Cover` on `Gun_FeedCover`. `Gun_Pitch` itself has only what they share:
the two grips, the bar between them and the cradle. Ammo boxes hang ahead of x 0.035 and above y -0.034, or they sink into the rail and the door when the gun swings round; tops stay under y 0.09,
out of the gunner's eyes' way. Each muzzle (`MGTIP` in the page) is also `gun.tip` in the car's file (`scripts/cars`). The trip test (`--only=car_guns`, `--only=fight_views`) checks all of it. Their paint (`mgTan`, `mgBand`,
`mgDark`, `mgRed`) is stored the way it should look, like the crew's. Pegboard pictures: `tools/menu_art/part_pictures.gd`.

The cockpit (`Cabin_*`) is exported hidden and switched on by `scripts/car_rig.gd` on the driver's render layer. The gauge faces are one
picture on the material `cabFace`; materials listed in `AUTHORED` in `optimize_car.py` keep the texture layout they were built with, and a
new textured part that is not a plain surface has to be added there. The mirror glass gets its picture in the game.

## A car with a page of its own (the pickup)

```
tools/car_pipeline/build_car.sh pickup /tmp/car /path/to/godot      # page -> model, rig and the little picture on the dash, then the import. A minute
```

`tools/car_pipeline/pickup/` has everything about this one car, and the four scripts are the same for the next one:

- `page/`: the page and its scripts exactly as they are in the Dev Tool (`pickup.html`, `pickup/*.js`). Change them there and here together.
- `prep.js` runs in the page before the export (`export_page.py`). It puts the car into its plainest state, gives parts the names the game knows (list below), takes out what the game draws
  itself (soot, smoke, flashes), builds the panels that dent anew at the density they shall have in the game, and hides what is not on a new car.
- `profile.py`: the error budget of every part (`RULES`), which materials keep a picture (everything else ends up in ONE vertex-coloured material, so a part costs one draw call), and what
  `graft.py` takes over from the first car.
- `optimize_car.py --profile=`: the same script as for the muscle car. Meshes with `exact` in their userData are left as they are.
- `hidden.py` (switched on by `HIDDEN` in the profile): after the corners are taken out it also takes out every triangle that nobody can ever see, because the part itself lies on it: the back of a
  rivet, the end of a bar that stands on a plate. On the pickup that is 6 in 100, and 54 pictures with and without them are the same.
- A part's budget decides how it looks from close up. What sits a few millimetres in front of a surface (a lamp's glass, a stud) sinks into it when the budget is larger than that: look at the
  bumpers, the rims and the antenna after every change of a budget. Only the heaviest tier of a slot counts for the limit, so the others can be finer.
- `graft.py` copies from the muscle car's model what is the same on every car: the two leads with all their tiers of gear, the four machine guns, the headlight guns, the handguns. So those four
  things have to be right in ONE model only. After a change to them run it again for every other car.
- `hud.args`: how the car is cut up for the little picture on the dash (`tools/hud/make_hud_car.py`).
- `pictures.json`: the parts that look different on this car, for the garage's pegboard: `tools/menu_art/car_parts.gd` draws them from the model, `car_parts.py` trims them into
  `assets/cars/<id>/parts`. Run both again after a change to the look of a part. What is not in there is the common picture in `assets/ui/parts`.

The cockpit is a file of the page as well (`page/pickup/cabin.js`, seen there with the Driver view). Everything in it is called `Cabin_*`, is exported hidden and is drawn from the driver's seat only.
What `scripts/run_cabin.gd` looks for is listed at the end of that file. Things that cost time: a needle must hang on its dial with no turn of its own but about z, the windshield's pane has to be a
plain sheet with four corners, and the two mirrors plain sheets that look along their own z.

Names the game goes by, beyond the muscle car's: `Ring_T1` to `_T4` (stand still) and `Ring_T1_Turn` (turn with the gun, under `Gun_Yaw`), `RingBase`, `RingFloor`, `EngineTop_T3` (what comes through
the hood, a part of its own, so it stays when the hood is gone), `DoorHole_FL` (the dark sheet behind a door), `Window_FL` (the glass that goes down, with its crack and its guards), `Under_*` (seen once
the panel in front is gone, `parts.under` in the car's file), `Axle_F`, `Holes_L1` and `_L2` on every panel. Outside panels are one mesh with the paint of the upper half, the lower half and the
stripes as three materials (`paint`, `paint2`, `band`): a stripe that is switched off is painted like what is round it, so a dent never tears the stripe off the panel.

To see how heavy a build of it is: pieces and triangles at once are in claude/pickup-concept.md, "In the game".
