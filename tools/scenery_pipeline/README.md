# How the scenery is made

Everything beside the road is built by code in this folder and packed into `assets/scenery`. Nothing here goes into the phone build.

| Step | What it does |
|---|---|
| `fetch_ph.py`, `fetch_acg.py` | download the CC0 pictures from Poly Haven and ambientCG into a source folder of your own (not in the repo). What was used is listed in `assets/scenery/CREDITS.md` |
| `python3 textures.py <source folder> <repo> [solid\|leaf\|ground\|road]` | makes the picture sheets. `layers.json` says which square is which |
| `python3 far.py <source folder> <repo>` | the far country round the horizon and the clouds |
| `python3 models.py <folder> [names]` | builds the models (all of them, or just the named ones). `models.py` holds the first half, `models2.py` the rest, `kit.py` the tools they are built with (boxes, rods, rocks, leaves, soft shadows baked in by `ao.c`) |
| `godot --headless --path . -s tools/scenery_pipeline/pack_models.gd -- --from=<folder>` | turns them into `assets/scenery/models/*.res` and writes `data/scenery_models.json` |
| `view_models.tscn` | a picture of any models in the light of any look: `--models=barn,silo --look=farm --out=/tmp/m.jpg` |

After new pictures run `godot --headless --path . --import` once.

A new model: write a function with `@model(...)` in `models2.py`. Its front looks to -x, its length runs along z, 0 is the ground. `m.tinted = 1` paints take the colour a look gives, `0` keeps its own.
`leaf=True` if it uses cut-out pictures, `rigid=True` for tall or big things, `thin="name"` for a simpler version far off. Then name it in `scripts/scenery_cfg.gd`.

Where things stand: `scripts/scenery_cfg.gd` (looks, densities, landmarks, weather), `data/world.json` (which look a stretch of road has, real places and rivers at their miles).
Looking at it: `tools/playtest/looks.tscn`.

## The Dev Tool's scenery page
`scenery.html` in the Dev Tool flies along any road. Its data is written by the game, so make it again after a change to looks, models or `data/world.json`:

    godot --headless --path . res://tools/scenery_pipeline/flights.tscn -- --out=/tmp/flights        (about 40 seconds)
    python3 tools/scenery_pipeline/pack_flights.py /tmp/flights <folder of models.py> . <tool folder>

and publish the files in `<tool folder>/scenery/` (about 17 MB: index, models, pictures, eleven packs of roads).
