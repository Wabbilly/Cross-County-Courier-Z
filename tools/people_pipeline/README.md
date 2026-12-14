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
