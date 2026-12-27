# People pipeline: Dev Tool People tab to the game's full-body leads

The two leads are built from code in the Dev Tool's People tab (`people.html`, three.js r128). These scripts turn that page into
`assets/people/greaser.glb`, `seventies.glb`, a ragdoll rig for each, and `people_export.json`.

```
npm i three@0.128.0                                         # three.js and its GLTFExporter, loaded from disk (node_modules is gitignored)
node export_people.js path/to/people.html ../../assets/people
godot --headless --path ../.. --import                       # import the new files
godot --headless --path ../.. --script tools/people_pipeline/check_people.gd
xvfb-run godot --path ../.. -s tools/people_pipeline/pose_people.gd -- /tmp/pose_people.png   # optional: a picture of both posed
```

Needs Node with Playwright and Chrome. Set `PLAYWRIGHT` and `CHROME` if they are not at `/opt/npm-tools/node_modules/playwright`
and `/usr/bin/google-chrome`. Get `people.html` from the Dev Tool artifact (read_file on `people.html`).

What the export does for each lead:
- Builds the character with `makeKind()` from the page itself, once per piece: the body without gear, then bare hands, gloved
  hands, sunglasses and the holstered handgun (pieces are tagged in the page with `Builder.tag`).
- Turns the page's 11 bone frames into a bone hierarchy (Hips at the root) with the page's own bind matrices, and skins every
  piece to it with the page's own weights.
- Bakes texture repeats into the UVs and brings vertex colours above 1 into range (brightening that texture to match).
- Writes the ragdoll rig straight from the page's Rig tab.

`check_people.gd` loads both files in Godot and checks every bone is where the export put it (within 2 mm), every mesh is
skinned to the skeleton, and the gear meshes are there. Checked with Godot 4.6: both pass, and the posed render bends cleanly
at the hips, knees and shoulders.

## Zombies

The two zombies (People tab: Zombie and Big zombie) take another road, because a run can have 26 of them on screen. Nothing is
skinned on the processor: the game draws the whole crowd from six shared meshes, and a shader poses and colours each one.

```
export THREE_JS=path/to/node_modules/three/build/three.min.js                   # three.js r128
node export_zombies.js path/to/people.html /tmp/zfull.json                      # both bodies, the 6 moves, the rig, the palette
python3 lod_zombies.py /tmp/zfull.json /tmp/zlods.json                          # about 31,000 triangles down to 4,100 / 1,200 / 550
godot --headless --path ../.. -s tools/people_pipeline/bake_zombies.gd -- /tmp/zlods.json
xvfb-run godot --path ../.. --rendering-driver opengl3 --resolution 1300x760 res://tools/playtest/zombies.tscn -- --out=/tmp/zombies     # pictures: levels, moves, looks
```

`lod_zombies.py` needs `pip install numpy scipy fast-simplification`. Out come `assets/zombies/` (six meshes and `poses.res`, every
frame of every move as a row of bone matrices) and `data/zombies.json` (palette, zones, clips, joints, ragdoll capsules).

- A look is rolled in the game (`ZombieCrowd._roll_looks`) from the page's own palette with the odds in `CFG.zombies.odds`: skin,
  clothes, hair, cap, torn sleeves, shorts, a missing forearm, eight wounds. Change a colour in `ZPAL` in people.html and export again.
- Changed a move (`PAZ` in people.html)? Export again; nothing else needs touching as long as its id stays the same.
- For a pack right across the road (note N57) there is a fourth, coarsest level of 180 triangles for each: `godot --headless --path ../.. -s tools/people_pipeline/bake_far.gd`
  makes `zombie_small_3.res` and `zombie_big_3.res` out of the third. Run it after `bake_zombies.gd`.
- A rocket can take ninety at once, and ten limp bodies are as many as a phone can work out. All the others play one of a few falls that were recorded from the same limp bodies:
  `godot --headless --fixed-fps 60 --path ../.. res://tools/people_pipeline/bake_falls.tscn` makes `falls.res` and `data/zombie_falls.json`. Run it again after a change to the
  bodies, the capsules or `scripts/zombie_ragdoll.gd`, and look at them with `zombies.tscn -- --falls`.
- `scripts/zombie_crowd.gd` draws and moves them, `scripts/zombie_ragdoll.gd` is the limp body, `scripts/zombie.gdshader` poses them.
- The trip test's "crowd" check covers looks, the ragdoll cap, bodies landing on the road, and that a long fight leaves nothing behind. "rockets_bodies" does the same for a pack that goes up at once.
