# writes assets/enemies/README.md from enemies_rig.json. usage: mkreadme.py enemies_rig.json README.md
import json,sys
rig=json.load(open(sys.argv[1]))
MOVE={
 'technical':{'Steer_FL / Steer_FR':'rotate about Y to steer (about 0.45 rad each way)','Wheel_FL, FR, RL, RR':'spin about Z (rolling forward is negative Z)','SteeringWheel':'rotate about its own X. Its parent SteeringAxis is the fixed column tilt; do not animate that','Gun_Yaw':'rotate about Y. 0 = barrel forward, +PI/2 = barrel out the left side (its rest pose). The gunner rides it','Gun_Pitch':'rotate about Z for elevation; slide along its own -X a few cm for recoil','Door_L / Door_R':'front hinge, rotate about Y','Hood':'hinge at the cowl, rotate about Z (+ opens)','Tailgate':'hinge at the bottom, rotate about Z (+ drops it open)','Body':'the sprung mass: move Y, rotate X (roll) and Z (pitch) for suspension. Axle_Front and Axle_Rear stay put'},
 'bike':{'Body':'rotate about X to lean (positive leans right). The whole bike and both riders are inside it','Fork':'rotate about its own Y to steer. Its parent Fork_Axis is the fixed rake; do not animate that. The front wheel, bars, lamp and the rider\'s hand targets ride in it','Wheel_Front / Wheel_Rear':'spin about Z','Swingarm':'pivot at the frame, rotate about Z for rear suspension','Pillion_Swing':'sits at the pillion\'s right shoulder. Rotate it to swing: rest (0.55, 0, 0.3), wound back (-0.5, 0.2, 0.75), hit (1.85, -0.5, -0.25) as XYZ Euler. Weapon_Bat, Weapon_Bottle and IK_Pillion_HandR ride in it'},
 'rammer':{'Steer_FL / Steer_FR':'rotate about Y to steer','Wheel_FL, FR, ML, MR, RL, RR':'spin about Z. WheelCover_FL / FR ride on the front wheels','SteeringWheel':'rotate about its own X (parent SteeringAxis is the fixed tilt)','Ram':'pivot at the frame mounts, rotate about Z: 0 = carried, -0.1 = dropped for the charge','Door_L / Door_R':'front hinge, rotate about Y','Hood':'hinge at the cab, rotate about Z','Body':'the sprung mass, as on the technical. Axle_Front, Axle_Mid and Axle_Rear stay put'}}
o=[]
o.append('''# Enemy vehicles

Three raider vehicles, built from code in the Dev Tool's Enemies tab (`enemies.html`, three.js r128) and exported to glTF binary.
All original designs: no real make, model, badge or logo.

| File | Root node | Triangles (all states) | Drawn when OK | Surfaces drawn when OK | Size |
|---|---|---|---|---|---|''')
for k,v in rig.items():
    o.append(f"| `{v['file']}` | `{v['node']}` | {v['triangles']:,} | {v['triangles_default_look']:,} | {v['surfaces_default_look']} | {v['bytes']/1e6:.1f} MB |")
o.append('''
`enemies_rig.json` holds everything below in machine-readable form, one entry per vehicle (`technical`, `bike`, `rammer`):
`hidden`, `pieces` (pivot positions), `breakables`, `sag_when_damaged`, `wreck_pose`, `dents`, `glass`, `overlays_when_damaged`,
`fx`, `crew` (IK limbs), `clips` (the Dev Tool animations and their settings), `rest`, and `nodes` (every named node with its parent).

Nothing in the game references these files yet. Godot writes the `.import` files and unpacks the textures the first time it imports them.

## Conventions (same as the car)
- Vehicle space, metres: **x forward, y up, z toward the vehicle's own right**. Ground is y 0. Turn the model `rotation.y = PI/2` to face Godot's -Z, as `car_rig.gd` does.
- Godot wraps each file in a root called `AuxScene`; the vehicle is its one child.
- Every moving or breakable part is a **pivot node at its real hinge or axle**, with its meshes in a child `<Part>_Mesh`. Animate the pivot only.
- glTF has no hidden flag: hide every node in `hidden` after instancing.
- Unnamed geometry was merged into its nearest named node, one mesh per material, named `<Node>__<material>`.
- Do not end a node name in `_Wheel`, `_col`, `_rigid`, `_vehicle`, `_navmesh`, `_occ`, `_loop` or `_cycle`: Godot's importer treats those endings as
  instructions and renames or converts the node. That is why the steering wheel here is `SteeringWheel`. (The car's `Steering_Wheel` is worth checking for the same reason.)

## Damage states
Three states per vehicle: **OK**, **damaged**, **wrecked**.
- **Dents:** each dentable panel has two meshes, `<Panel>_OK` and `<Panel>_Dented`. Show `_OK` when OK, `_Dented` otherwise.
- **Glass:** each pane node has `<Pane>_OK` and `<Pane>_Cracked`. `glass[].shows` says what each pane shows per state (ok, cracked or gone).
- **Overlays:** `Dmg_Holes*` (bullet holes) and `Dmg_Soot*` show from damaged onward.
- **Breakables:** drop the nodes whose `at` is `damaged` when damaged and `wrecked` when wrecked (`never` = designed to come off, but the default states leave it on).
  `c0` is the part's centre and `size` its box, for the rigid body. `v` is an extra launch push where one is set.
- **Sag:** `sag_when_damaged` lists small rotations (XYZ radians) for loose parts that hang instead of falling.
- **Wrecked:** hide every `Crew_*` node and its `_Limbs`, hide all glass, apply `wreck_pose` to `Body` (y offset, rx roll, rz pitch),
  and override materials with the burnt one on the hidden `Mat_Char` mesh (leave tyres as they are).
- **Smoke and fire:** empty `FX_` nodes mark the emitters. `FX_Smoke_*` smoke when damaged; `FX_Fire_*` burn and smoke when wrecked;
  `FX_Exhaust*` puff while driving; `FX_Muzzle` is the gun muzzle; `FX_Sparks_*` are impact points. `Muzzle_Flash` is a hidden cone to flick on per shot.

## Crew and IK
Each person is a `Crew_<Role>` node (pelvis) with `Crew_<Role>_Upper` (lean it about Z) and `Crew_<Role>_Head` inside, and a sibling
`Crew_<Role>_Limbs` under `Body` holding six segments per side pair: `_ArmL_Up`, `_ArmL_Lo`, `_ArmL_Hand`, `_LegL_Up`, `_LegL_Lo`, `_LegL_Foot` (and R).
The limbs are exported in their rest pose. To pose them, solve two-bone IK each frame, the way `enemies.html` does (`solve()`):
from the joint (`crew[].limbs[].joint`, in the space of `from`) to the target node, bending toward `pole` (in the crew node's space),
with the given upper and lower lengths. Targets are empty `IK_` nodes parented to whatever the hand or foot holds, so they move with it.
''')
for k,v in rig.items():
    o.append(f"\n## {v['name']} (`{v['file']}`)\n{v['role']}\n")
    o.append('### Moving parts\n| Node | Pivot (x, y, z) | How to move it |\n|---|---|---|')
    P=v['pieces']
    for label,how in MOVE[k].items():
        first=label.replace(',',' /').split(' / ')[0].strip()
        pos=P.get(first) or next((n['w'] for n in v['nodes'] if n['n']==first),None)
        o.append(f"| `{label}` | {pos if pos else ''} | {how} |")
    rest=', '.join(f"`{n}` {p}" for n,p in P.items() if not any(n in l for l in MOVE[k]))
    o.append(f"\nOther pivots (breakable or hinged, at rest): {rest}")
    o.append('\n### Breakable parts\n| Node | Default states drop it | Centre | Box size |\n|---|---|---|---|')
    for b in v['breakables']: o.append(f"| `{b['node']}` | {b['at']} | {b['c0']} | {b['size']} |")
    o.append('\n### Damage-state nodes')
    o.append('- Dented twins: '+', '.join(f"`{d['dented']}`" for d in v['dents'])+' (each beside its `_OK` mesh)')
    o.append('- Glass: '+', '.join(f"`{g['node']}` ({' / '.join(g['shows'])})" for g in v['glass']) if v['glass'] else '- Glass: none')
    o.append('- Overlays from damaged: '+', '.join(f"`{n}`" for n in v['overlays_when_damaged']))
    o.append('- Sag when damaged: '+', '.join(f"`{s['node']}` {s['rotation']}" for s in v['sag_when_damaged']))
    o.append(f"- Wreck pose for `Body`: {json.dumps(v['wreck_pose'])}")
    o.append('- Effect nodes: '+', '.join(f"`{n}` on `{f['parent']}`" for n,f in v['fx'].items()))
    o.append('- Hidden by default: '+', '.join(f"`{n}`" for n in v['hidden']))
    o.append('\n### Crew and IK targets\n| Crew node | Rides on | Limb | Target node | Target rides on |\n|---|---|---|---|---|')
    for c in v['crew']:
        for l in c['limbs']: o.append(f"| `{c['node']}` | `{c['parent']}` | {l['id']} | `{l['target']}` | `{l['target_parent']}` |")
    o.append('\n### Animations in the Dev Tool\n'+'\n'.join(f"- `{c['id']}` {c['name']}: {c['about']}" for c in v['clips']))
o.append('''
## Rebuilding these files
`tools/enemy_pipeline/` has the exporter. It loads `enemies.html` in headless Chrome, resets each vehicle to OK at rest, merges loose
geometry, indexes it and writes the GLBs, `enemies_rig.json` and this README. See its README.
''')
open(sys.argv[2],'w').write('\n'.join(o))
print('ok',len('\n'.join(o)))
