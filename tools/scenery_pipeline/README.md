# How the scenery is made

Everything beside the road is built by code in this folder and packed into `assets/scenery`. Nothing here goes into the phone build.

| Step | What it does |
|---|---|
| `fetch_ph.py`, `fetch_acg.py` | download the CC0 pictures from Poly Haven and ambientCG into a source folder of your own (not in the repo). What was used is listed in `assets/scenery/CREDITS.md` |
| `python3 textures.py <source folder> <repo> [solid\|leaf\|ground\|road]` | makes the picture sheets. `layers.json` says which square is which |
| `python3 far.py <source folder> <repo>` | the far country round the horizon and the clouds (`-` as the source folder paints the horizon alone) |
| `python3 models.py <folder> [names]` | builds the models (all of them, or just the named ones). `models.py` holds the first half, `models2.py` the rest, `models_jersey.py` what stands only in southern New Jersey (note N62), `kit.py` the tools they are built with (boxes, rods, rocks, leaves, soft shadows baked in by `ao.c`) |
| `godot --headless --path . -s tools/scenery_pipeline/pack_models.gd -- --from=<folder>` | turns them into `assets/scenery/models/*.res` and writes `data/scenery_models.json`. With `--add` only the models in the folder, all others stay |
| `view_models.tscn` | a picture of any models in the light of any look: `--models=barn,silo --look=farm --out=/tmp/m.jpg` |

After new pictures run `godot --headless --path . --import` once.

A new model: write a function with `@model(...)` in `models2.py`. Its front looks to -x, its length runs along z, 0 is the ground. `m.tinted = 1` paints take the colour a look gives, `0` keeps its own.
`leaf=True` if it uses cut-out pictures, `rigid=True` for tall or big things, `thin="name"` for a simpler version far off. Then name it in `scripts/scenery_cfg.gd`.

Where things stand: `scripts/scenery_cfg.gd` (looks, densities, landmarks, weather), `data/world.json` (which look a stretch of road has, real places and rivers at their miles).
Looking at it: `tools/playtest/looks.tscn`.

## Closed exits
The blockades on the exits nobody can use are built by `models_exits.py`, straight in the place where they stand on a ramp, and packed into `assets/exits` and `data/exit_models.json`:

    python3 tools/scenery_pipeline/models_exits.py /tmp/mx
    godot --headless --path . -s tools/scenery_pipeline/pack_models.gd -- --from=/tmp/mx --to=res://assets/exits/ --index=res://data/exit_models.json

It says so when one comes too near to the road, reaches too far up the ramp or gets heavy. A new one also needs a line in `scripts/blocks_cfg.gd` (how often, in which country). Their hand-painted letters are in `data/brush_font.json`, which the signs use too.
Looking at them: `tools/playtest/exits.tscn` (`--kinds=all`, `--exits=FLG:ABQ@Winslow`, `--at=290,60,0`, `--views=`), and `--headless -- --list` prints what stands at every exit of the country.

## What lies in the road
The wrecks, the small stuff and what a blast leaves (`scripts/run_hazards.gd`, note N56) are built by `models_road.py`, one file for each variant, and packed into `assets/road` and `data/road_models.json`:

    python3 tools/scenery_pipeline/models_road.py /tmp/mr
    godot --headless --path . -s tools/scenery_pipeline/pack_models.gd -- --from=/tmp/mr --to=res://assets/road/ --index=res://data/road_models.json

With names behind the folder it makes only those, for looking at; pack all of them, or the others are gone from the game. How far each reaches is measured from the model (`solid`), and that is what the car hits.
A new one needs a line in `things` in `scripts/hazards_cfg.gd` (what it costs, how heavy it is) and a place in `compose()` in `scripts/run_hazards.gd`.
Looking at them: `view_road.tscn` (`--models=car_roof_2:30,heli_1 --out=/tmp/m.jpg`, `:30` = turned) and in the game `tools/playtest/hazards.tscn`.

## The Dev Tool's scenery page
`scenery.html` in the Dev Tool flies along any road. Its data is written by the game, so make it again after a change to looks, models or `data/world.json`:

    godot --headless --path . res://tools/scenery_pipeline/flights.tscn -- --out=/tmp/flights        (about 40 seconds)
    python3 tools/scenery_pipeline/pack_flights.py /tmp/flights <folder of models.py> . <tool folder>

The page's own shaders follow the game's by hand (haze, sky tip, skirts, near and far models crossing over); its numbers for them come along in `index.json` under `far`, and so does the list of before and after pictures (`PICS` in `flights.gd`).

and publish the files in `<tool folder>/scenery/` (about 22 MB: index, models, pictures, eleven packs of roads).
