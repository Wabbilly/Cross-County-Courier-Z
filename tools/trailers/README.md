# How the towed trailers are made

The flatbed, the box, the tanker and the car hauler, their wheels and lamps, and everything on them are built by code in this folder and packed into `assets/cargo`. Nothing here goes into the phone build.

| Step | What it does |
|---|---|
| `python3 fetch.py <source folder>` | downloads the CC0 pictures and models. What was used is listed in `assets/cargo/CREDITS.md`. Only needed for new pictures or props |
| `python3 sheet.py <source folder> <repo>` | makes the two picture sheets, `rig_color.webp` and `rig_shape.webp`, 24 squares each. `layers.json` says which square is which. Run `godot --headless --path . --import` afterwards |
| `python3 props.py <source folder> <repo>` | makes the found things light enough for a phone (jerrycans, barrels, crates, tires, the hulks, the animals) and puts them into `props.npz` (needs `pip install bpy scikit-image fast-simplification`) |
| `python3 trailers.py /tmp/cargo [names] [--quick]` | builds the trailers, one model for each load. All of them take five minutes, `--quick` a quarter of that with coarser shade |
| `godot --headless --path . -s tools/scenery_pipeline/pack_models.gd -- --from=/tmp/cargo --to=res://assets/cargo/ --index=res://data/cargo_models.json` | puts them into the game. The folder has to hold the things on the road too: `python3 tools/scenery_pipeline/models_cargo.py /tmp/cargo` builds everything at once |

`rig.py` is the kit they are built with, `rays.c` works out the soft shade and what can never be seen, `look.py` takes a picture without the game (`python3 look.py /tmp/x.jpg flatbed:2 chase nose`).

**Solid from every side.** A face is only drawn from its front. So everything is a closed piece with a thickness, `box()`, `beam()`, `pipe()`, `cloth()` and the rest see to that. The build says how much of each trailer can be seen from behind, and `tools/trip_test.sh <godot> --only=fight_trailers` fails if it is anything to speak of.

**Places.** 0 is the tow ball, on the ground, +z is backwards. The deck starts at .85 and ends at 6.12, its axle is at 4.6 (`scripts/run_trailer.gd` counts on that, and on nothing being higher than 2.75 or wider than 1.45 to a side).

**A new load.** Write a function with the load in `trailers.py`, add it to the list in `flatbed()`, `box()` or `hauler()`, raise its number in `LOADS`, build, pack, and name it in `CFG.trailers` in `scripts/game.gd` with that number. Keep it about as low as the others: the pickup's gunner shoots over it, how high it stands is measured by the build (`tops` in `data/cargo_models.json`).

Paint: the trailer's own colour is `paint` in `CFG.trailers`. A load that is knocked about makes the whole trailer rustier (`worn` there, `burnt` in `scripts/trailer.gdshader`).

Looking at them in the game: `tools/playtest/trailers.tscn`.
