# Menu art

How the pictures in `assets/ui` and the room in `assets/garage` were made. Everything is original: modelled and rendered in Blender
(the `bpy` Python package, Cycles on the CPU), nothing downloaded. The part pictures are renders of the game's own car file.

- `kit.py`: the materials (steel, enamel, wood, rust) and the one lamp everything is rendered under.
- `ui1.py`: top plate, tab holders, buttons, plates, tags, drawer. `peg.py`, `peg2.py`: pegboard, chalkboard, nails and stop discs.
- `parts.py`, `parts2.py`: every car part with a model, cut out for the pegboard.
- `print_map.py`: the printed road map, `data/map_print.json`: state shapes and tints, coast, neighbours, lakes. Shapes from the US
  Census Bureau (via us-atlas 3.0.1) and Natural Earth (via world-atlas 2.0.2), both public domain; the Great Lakes are drawn by hand.
- `paper.py`: the map's paper grain. The creases, highlighter and marker are drawn by the game.
- `tiles.py` (with the materials in `maps.py`): the seamless metals of the first, steel map. Not used now.
- `room.py bake`, then `compose.py`: the depot garage and its baked light. The muscle car's shadow is baked into the floor. `floor_bare.py` takes it out again and keeps it as a picture of its own, for the
  other cars and for one that is still rolling in (`scripts/garage_floor.gd`). Run it again after a new bake.
- `car_card.tscn` (in Godot, not Blender): a car's five pictures for the shop, in the car's folder: `card.webp` from ahead, `top.webp` from above, and beside each one with `_paint` its painted panels
  alone, in white, so that the game can put any paint on them. `card_shine.webp` is the light that lies on glossy paint, drawn over it as strongly as the finish of the paint says. Run it for every new car and again after a car's model changes: `xvfb-run -a godot --path . --audio-driver Dummy
  --rendering-driver opengl3 res://tools/menu_art/car_card.tscn -- --car=<id>`, then import.
- `togame.py`: crops, calms the surfaces behind words, and writes the files the game loads.

They were run in a scratch folder (`/home/claude/w`), so the paths at the top of each file need changing before running them again.
