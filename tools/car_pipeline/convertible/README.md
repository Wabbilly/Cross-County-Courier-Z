# The convertible: from its Dev Tool page to the game's model

The car is designed as a web page (Dev Tool, Car tab, Convertible). This folder turns that page into what the game loads.

| File | What it does |
|---|---|
| `page/` | The page's own files, as they are in the Dev Tool. Change the design there first, then copy the changed files here |
| `page/convertible/crew.json` | The two people at full size, with their gloves and sunglasses. The Dev Tool's copy has no gear in it, everything else is the same |
| `bake_full.py` | Makes that file. Goes beside `bake_crew.py` in a copy of `tools/crew_pipeline`, after its `extract.py` |
| `build.sh` | All of what follows in one go: `build.sh /tmp/car <godot>`, with `--tables` behind it after a change to the car's shape, its upgrades or how his partner moves |
| `export.py` | Opens the page, puts the car in its bare state, gives every part the name the game knows, writes `raw.glb` |
| `optimize.py` | Thins it out, puts plain colours into the corners, gives his partner's legs their bones back, writes the model and `car_rig.json`. With `--report` it prints how much is on the screen for each full build |
| `cockpit.py` | Gives the driver what only he sees: the first car's dials, mirror, broken glass, shutters and the leather on the wheel, at the size this dash needs, and trim, vents and a seam of its own. The windshield's bits are laid onto the curved glass |
| `partner_tables.py` | Works out on the page how low he can aim over every part (`partner.json`), and records poses to compare with |
| `check_car.tscn` | Holds the car's file against the model, with the trip test's own questions |
| `check_partner.gd` | Holds `scripts/partner_rig.gd` against those poses, then lets him do as he likes for seven minutes and looks for jumps |
| `view.gd` | Pictures of the model with him in it, without the rest of the game |
| `ride.tscn` | A film strip of him in a real run, from beside the car: `--do=left`, `bike`, `reload`, `turn`, `board` (a raider on the trunk), `round` (with `--gun`: once all the way round) and more. `--eyes` takes the game's own picture instead. Works for any car: `--drive=<id>` |
| `seat.tscn` | What the driver sees in every state of the glass and the car, one picture each. Works for any car: `--drive=<id>` |
| `part_pictures.tscn` | The parts on the garage's board that look different on this car: `assets/cars/convertible/parts/`. Run it again when a part or the paint changes |

Needs `pip install numpy pillow scipy meshoptimizer playwright trimesh networkx opencv-python-headless embreex`, and Chrome. (`embreex` is what looks for triangles nobody can ever see, `../hidden.py`.)

```
tools/car_pipeline/convertible/build.sh /tmp/car <godot> --tables
godot --headless --path . res://tools/car_pipeline/convertible/check_car.tscn
godot --headless --path . -s tools/car_pipeline/convertible/check_partner.gd -- /tmp/car/poses.json
```

## What the names mean to the game
- `X_Pop` is the pop-up headlights' version of a part, `X` the fixed headlights' one. Only one of the two shows.
- `Nose` is the front of the car itself and stays under every front end. `Front_T1` to `Front_T4` are bolted on in front of it, `Front_Stock` are the two driving lamps that make room for them.
- `Plate_Stock_DoorFL/FR` are the door handles: plating brings its own.
- `Cage_`, `Wing_` one a tier. `EngineTop_T3`, `EngineTop_T4`: what stands up through the hood, seen with the hood shut as well.
- `Gun_T1` to `Gun_T4` are his rifles, `Mag_T1` to `Mag_T4` their magazines.
- `Hood_Dark` is the sheet under the hood while it is shut. `EngineBay`, `Engine_T1` to `T4`, `Trunk` and every `Under_` part are hidden until a panel is open or gone.
- The dark sheets behind the panels lie 10.5 cm deep, below the deepest dent there is, so nothing has to give way. The lid's inner side is part of its skin and goes along.
- `Crew_Gunner_Legs` has a skin with eight joints. Every joint's rest is where it stands: its pose says how that part has moved since he stood straight.

- `Headlamp_L`, `Headlamp_R` are the pop-up headlights with their flaps. They stand up on the paint page and on the title, and lie flat on the road: it is day.
- Everything called `Cabin_` is drawn from the driver's seat only. `Cabin_Glass_ws` has no colour: its four corners say where blood lands and where the wipers go.

## His checks in the trip test
`--trip-test --only=convertible`, or one of them: `convertible_aim` (twelve zombies all the way round), `_reach` (nothing is shot through the car), `_yours`, `_magazine`, `_wing`, `_noses`, `_light` (what it weighs), `_garage`, `_drive`. The whole test in this car: `tools/trip_test.sh <godot> --drive=convertible`.

## Sizes (Dec 28, 2026)
133 pieces and 40,414 triangles bare, at most 207 and 54,779 with the heaviest of everything on it, every bullet hole and the worst load (`--only=convertible_light`, limits 210 and 55,000). The muscle car: 146 and 46,688, at most 279 and 67,669. The pickup: 111 and 37,170, at most 177 and 54,396.
The file is 6.0 MB.
