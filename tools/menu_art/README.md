# Menu art

How the pictures in `assets/ui` and the room in `assets/garage` were made. Everything is original: modelled and rendered in Blender
(the `bpy` Python package, Cycles on the CPU), nothing downloaded. The part pictures are renders of the game's own car file.

- `kit.py`: the materials (steel, enamel, wood, rust) and the one lamp everything is rendered under.
- `ui1.py`: top plate, tab holders, buttons, plates, tags, drawer. `peg.py`, `peg2.py`: pegboard, chalkboard, nails and stop discs.
- `parts.py`, `parts2.py`: every car part with a model, cut out for the pegboard.
- `tiles.py` (with the materials in `maps.py`): the seamless metals of the map.
- `room.py bake`, then `compose.py`: the depot garage and its baked light.
- `togame.py`: crops, calms the surfaces behind words, and writes the files the game loads.

They were run in a scratch folder (`/home/claude/w`), so the paths at the top of each file need changing before running them again.
