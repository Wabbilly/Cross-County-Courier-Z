# Enemy pipeline: Dev Tool Enemies tab to the game's enemy vehicles

The three raider vehicles are built from code in the Dev Tool's Enemies tab (`enemies.html`, three.js r128).
These scripts turn that page into `assets/enemies/*.glb`, `enemies_rig.json` and `README.md`.

```
npm i three@0.128.0                                              # three.js, its GLTFExporter and BufferGeometryUtils, loaded from disk
node export_enemies.js path/to/enemies.html ../../assets/enemies  # headless Chrome (Playwright) -> three GLBs + enemies_rig.json
python3 mkreadme.py ../../assets/enemies/enemies_rig.json ../../assets/enemies/README.md
```

Needs Node with Playwright and Chrome. Set `PLAYWRIGHT` (path to the playwright module) and `CHROME` (path to the browser) if they are
not at `/opt/npm-tools/node_modules/playwright` and `/usr/bin/google-chrome`.

What the export does for each vehicle:
- Resets it to the OK state at rest, with nothing taken off or torn off, and solves the crew's IK once.
- Drops the muzzle light. Smoke, fire, sparks, tracers and the thrown bottle are viewer-only and are never in the file.
- Keeps every named node. Merges every unnamed mesh into its nearest named node, one mesh per material (`<Node>__<material>`), and indexes all geometry.
- Writes the rig data straight from the page's own tables, so pivots, breakables, IK targets and hidden nodes cannot drift from the model.

Checked by importing the three files in Godot 4.6 headless: every node in `enemies_rig.json` is present once and every pivot sits where the rig says.
