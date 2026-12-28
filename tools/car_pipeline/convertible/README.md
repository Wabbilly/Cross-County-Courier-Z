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
| `partner_tables.py` | Works out on the page how low he can aim over every part (`partner.json`), and records poses to compare with |
| `check_car.tscn` | Holds the car's file against the model, with the trip test's own questions |
| `check_partner.gd` | Holds `scripts/partner_rig.gd` against those poses, then lets him do as he likes for seven minutes and looks for jumps |
| `view.gd` | Pictures of the model with him in it, without the rest of the game |

Needs `pip install numpy pillow scipy meshoptimizer playwright trimesh networkx opencv-python-headless`, and Chrome.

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

## Sizes (Dec 28, 2026)
131 things to draw and 49,000 triangles bare, 151 to 167 and 55,000 to 60,000 with everything on. The first car: 150 to 210 and 47,000 to 55,000.
