# Enemy pipeline: Dev Tool Enemies tab to the game's enemy vehicles

The enemies are built from code in the Dev Tool's Enemies tab (`enemies.html`, three.js r128).
These scripts turn that page into `assets/enemies/`: the models, the shared picture and materials, `enemies_rig.json` and `README.md`.

```
npm i three@0.128.0                                    # in this folder: three.js is loaded from disk
pip install numpy scipy Pillow meshoptimizer embreex
./build.sh path/to/enemies.html path/to/godot          # everything, or add ids at the end: ... bike rammer
```

| Step | File | What it does |
|---|---|---|
| 1 | `export_enemies.js` | Opens the page in headless Chrome, puts each vehicle in its OK state at rest, writes its node tree, triangles, materials and rig data as they are |
| 2 | `optimize_enemies.py` | One picture and one paint for all, merges what rides together into a look per damage state, drops hidden faces, simplifies to a budget, makes loose parts and the far version, writes the GLBs and `enemies_rig.json` |
| 3 | `mkreadme.py` | Writes `assets/enemies/README.md` from the rig file |
| 4 | `finish_import.py`, `post_import.gd` | Import settings: the shared `.tres` materials, and the distance at which the far version takes over |
| look | `view_enemies.gd` | Pictures of a model in the game's renderer: states, sides, draw calls and triangles |

The triangle budgets, far budgets and picture layout are at the top of `optimize_enemies.py`.
In `enemies.html`, `moves([...],[...])` on each vehicle lists the nodes that turn, slide or switch on their own. Anything the game should animate has to be
in that list, or it gets merged into what it rides on. Every material has to be in `M`.

Needs Node with Playwright and Chrome. Set `PLAYWRIGHT` (path to the playwright module) and `CHROME` (path to the browser) if they are
not at `/opt/npm-tools/node_modules/playwright` and `/usr/bin/google-chrome`.

The raider truck has four bodies: `technical` (the original), `buggy`, `van` and `boat`. They are four vehicles here and one kind of raider in the game:
`CFG.raiders.kinds.technical.bodies` (scripts/game.gd) says which there are, what each is called and in front of which car it stays home. All four need the same
names for the gun, the gunner, the driver, the wheels and the effects, because `scripts/raider_technical.gd` plays the same fight with each. In `enemies.html` the
three new ones share `gunTruck()`, `mountedGun()` and `gunClips()`. Another body: build it there, add it to `FILES`, `BUDGET` and `FAR` in `optimize_enemies.py`,
to `MOST` in `scripts/enemy_check.gd` and to `bodies`, then run `tools/trip_test.sh <godot> --only=bodies`: it looks for a barrel or a round in its own body.

`scripts/enemy_check.gd` checks the result in every trip test: each node in the rig file is in the model once and in its place, only shared
materials are used, and no vehicle draws more than its limit.
