# writes assets/enemies/README.md from enemies_rig.json. usage: mkreadme.py enemies_rig.json README.md
import json,sys
rig=json.load(open(sys.argv[1]))
MOVE={
 'technical':{'Steer_FL / Steer_FR':'rotate about Y to steer (about 0.45 rad each way)','Wheel_FL, FR, RL, RR':'spin about Z (rolling forward is negative Z)','SteeringWheel':'rotate about its own X. Its parent SteeringAxis is the fixed column tilt; do not animate that','Gun_Yaw':'rotate about Y. 0 = barrel forward, +PI/2 = barrel out the left side (its rest pose). The gunner rides it','Gun_Pitch':'rotate about Z for elevation; slide along its own -X a few cm for recoil','Door_L / Door_R':'front hinge, rotate about Y','Hood':'hinge at the cowl, rotate about Z (+ opens)','Tailgate':'hinge at the bottom, rotate about Z (+ drops it open)','Body':'the sprung mass: move Y, rotate X (roll) and Z (pitch) for suspension. Axle_Front and Axle_Rear stay put'},
 'bike':{'Body':'rotate about X to lean (positive leans right). The whole bike and both riders are inside it','Fork':'rotate about its own Y to steer. Its parent Fork_Axis is the fixed rake; do not animate that. The front wheel, bars, lamp and the rider\'s hand targets ride in it','Wheel_Front / Wheel_Rear':'spin about Z','Swingarm':'pivot at the frame, rotate about Z for rear suspension','Pillion_Swing':'sits at the pillion\'s right shoulder. Rotate it to swing: rest (0.55, 0, 0.3), wound back (-0.5, 0.2, 0.75), hit (1.85, -0.5, -0.25) as XYZ Euler. Weapon_Bat, Weapon_Bottle and IK_Pillion_HandR ride in it'},
 'rammer':{'Steer_FL / Steer_FR':'rotate about Y to steer','Wheel_FL, FR, ML, MR, RL, RR':'spin about Z. WheelCover_FL / FR ride on the front wheels','SteeringWheel':'rotate about its own X (parent SteeringAxis is the fixed tilt)','Ram':'pivot at the frame mounts, rotate about Z: 0 = carried, -0.1 = dropped for the charge','Door_L / Door_R':'front hinge, rotate about Y','Hood':'hinge at the cab, rotate about Z','Body':'the sprung mass, as on the technical. Axle_Front, Axle_Mid and Axle_Rear stay put'}}
TRUCK={k:MOVE['technical'][k] for k in ('Steer_FL / Steer_FR','Wheel_FL, FR, RL, RR','SteeringWheel')}
GUN={k:v for k,v in MOVE['technical'].items() if k[:4] not in ('Door','Hood','Tail')}      # the raider truck's other bodies: the same moving parts, doors and hoods of their own
for f in ('buggy','van','boat'): MOVE[f]=GUN
MOVE['flatbed']={**TRUCK,'Spot_A / Spot_B':'where each rifleman stands and the way he faces: `aim[].sides` in the rig, or `EnemyParts.face()`','RifleA_Yaw / RifleB_Yaw':'on his chest, about Y. `EnemyParts.aim()` turns chest, head and rifle together','RifleA_Pitch / RifleB_Pitch':'about Z; slide along its own -X for recoil','Body':MOVE['technical']['Body']}
MOVE['bike_smg']={**{k:v for k,v in MOVE['bike'].items() if k!='Pillion_Swing'},'Gun_Yaw':'the machine pistol, about Y: 0 = forward, +PI/2 = left, -PI/2 = right (its rest pose). `EnemyParts.aim()` turns the pillion with it','Gun_Pitch':'about Z'}
MOVE['boss']={'Trailer':'a root of its own, sitting on the hitch. Rotate about Y to bend the rig (up to 1.25 rad), about X to lean it','Steer_FL / Steer_FR':'rotate about Y to steer','Wheel_FL, FR, ML, MR, RL, RR':'the cab\'s wheels, spin about Z','Wheel_T1L, T1R, T2L, T2R':'the trailer\'s wheels, spin about Z; each is also a weak spot','SteeringWheel':'about its own X','Trailer_Door_L / Trailer_Door_R':'weak spots, hinged at the outer edge','Ramp':'slides out from under the floor, then tips','Roof_Hatch':'front hinge','SideDoor_L / SideDoor_R':'slide forward','Mine_Arm':'from up (its rest pose) to down at the road; `Mine_Held` is the mine it carries','Body':'the cab\'s sprung mass'}
for f in ('foot_a','foot_b'):
    n='C' if f=='foot_a' else 'D'; MOVE[f]={'Spot_'+n:'his place and the way he faces','Rifle'+n+'_Yaw':'on his chest, about Y','Rifle'+n+'_Pitch':'about Z'}
o=[]
o.append('''# Enemy vehicles

The raiders, built from code in the Dev Tool's Enemies tab (`enemies.html`, three.js r128) and exported to glTF binary.
All original designs: no real make, model, badge or logo.

| File | Root node | Surfaces / triangles OK | Damaged | Wrecked | Far version | Size |
|---|---|---|---|---|---|---|''')
for k,v in rig.items():
    d=v['drawn']; c=lambda x: f"{d[x]['surfaces']} / {d[x]['triangles']:,}"
    o.append(f"| `{v['file']}` | `{v['node']}` | {c('ok')} | {c('damaged')} | {c('wrecked')} | 1 / {v['far']['triangles']:,} | {v['bytes']/1e6:.1f} MB |")
o.append('''
`enemies_rig.json` holds everything below in machine-readable form, one entry per vehicle: `hidden`, `pieces` (pivot positions),
`breakables`, `sag_when_damaged`, `wreck_pose`, `dents`, `glass`, `overlays_when_damaged`, `fx`, `crew` (IK limbs), `looks`, `far`, `drawn`,
`moves` (nodes meant to be animated), `clips` (the Dev Tool animations and their settings), `rest`, and `nodes` (every named node with its parent).
The game reads it in `scripts/enemy_rig.gd`. `scripts/enemy_check.gd` (part of the trip test) holds every model to it, and to a limit on surfaces and triangles.

## Conventions (same as the car)
- Vehicle space, metres: **x forward, y up, z toward the vehicle's own right**. Ground is y 0. Turn the model `rotation.y = PI/2` to face Godot's -Z, as `car_rig.gd` does.
- Godot wraps each file in a root called `AuxScene`; the vehicle is its one child.
- Every moving or breakable part is a **pivot node at its real hinge or axle**. Animate the pivot only.
- glTF has no hidden flag: hide every node in `hidden` after instancing.
- Do not end a node name in `_Wheel`, `_col`, `_rigid`, `_vehicle`, `_navmesh`, `_occ`, `_loop` or `_cycle`: Godot's importer treats those endings as
  instructions and renames or converts the node. That is why the steering wheel here is `SteeringWheel`.

## Materials: five for all enemies
`enemy.tres` (paint, metal, cloth, skin), `enemy_blend.tres` (glass, mud, soot), `enemy_cut.tres` (mesh screens), `enemy_burnt.tres`, `enemy_flash.tres`.
They share one picture, `enemy_atlas.png`, and one for shine, `enemy_orm.png`. Plain colours and tints are vertex colours, stored sRGB-encoded.
The import settings point every model at these files. To tint or fade one enemy, use a `material_override` copy, never the shared file.

## Looks: what is drawn when nothing has come off
Drawing a vehicle part by part costs one draw call per part, so whatever rides together is one mesh per damage state:
- `Look_<node>_OK`, `_Damaged`, `_Wrecked`: everything that rides on that node, merged. `Look_<node>` alone never changes.
- `Loose_<part>` and `Loose_<part>_OK`: the same breakable part as a mesh of its own, hidden. The default states show it at the moment they drop it.
- `Core_<node>`: what is left on that node with every breakable part off, hidden.
- The switching is in the rig's `glass` list (entries with `"look": true`), so `set_state()` does all of it.
- **To knock off one part by hand** while the rest stays: find the entry in `looks` whose `loose` list has the part. Hide the `whole` mesh that shows now, show `core` and the
  `loose` mesh of every other part (`ok` or `damaged`, to match the state), then drop the part's pivot as `_drop()` does with its own `loose` mesh shown.
- Old mesh nodes such as `Hood_OK` and `Hood_Dented` are still there, with their names and places, but are empty.
- `Far` / `Far_Wrecked`: the whole vehicle as one small mesh. `tools/enemy_pipeline/post_import.gd` gives every mesh a viewing distance, so the swap at
  `far.from` metres from the camera happens by itself.

## Damage states
Three states per vehicle: **OK**, **damaged**, **wrecked**.
- **Looks:** see above. Dents, bullet holes, soot and sagging parts are baked into the Damaged and Wrecked looks.
- **Glass:** each pane node has `<Pane>_OK` and `<Pane>_Cracked`. `glass[].shows` says what each pane shows per state (ok, cracked or gone).
- **Breakables:** drop the nodes whose `at` is `damaged` when damaged and `wrecked` when wrecked (`never` = designed to come off, but the default states leave it on).
  `c0` is the part's centre and `size` its box, for the rigid body. `v` is an extra launch push where one is set.
- **Sag:** `sag_when_damaged` lists small rotations (XYZ radians) for loose parts that hang instead of falling.
- **Wrecked:** hide every `Crew_*` node and its `_Limbs`, hide all glass, apply `wreck_pose` to `Body` (y offset, rx roll, rz pitch),
  and override materials with the burnt one on the hidden `Mat_Char` mesh.
- **Smoke and fire:** empty `FX_` nodes mark the emitters. `FX_Smoke_*` smoke when damaged; `FX_Fire_*` burn and smoke when wrecked;
  `FX_Exhaust*` puff while driving; `FX_Muzzle` is the gun muzzle; `FX_Sparks_*` are impact points. `Muzzle_Flash` is a hidden cone to flick on per shot.

## Crew and IK
Each person is a `Crew_<Role>` node (pelvis) with `Crew_<Role>_Upper` (lean it about Z) and `Crew_<Role>_Head` inside, and a sibling
`Crew_<Role>_Limbs` under `Body` holding six segments per side pair: `_ArmL_Up`, `_ArmL_Lo`, `_ArmL_Hand`, `_LegL_Up`, `_LegL_Lo`, `_LegL_Foot` (and R).
The hand mesh is part of `_Lo`, because the hand always follows the forearm; the `_Hand` node is empty.
**Seated people:** pelvis, legs and feet are drawn as one mesh, `Crew_<Role>_Seated` (`crew[].seated`). The loose ones (`Crew_<Role>_Hips` and the six leg nodes) are hidden.
When someone comes off the vehicle, hide `seated.node` and show everything in `seated.instead_of`.
The limbs are exported in their rest pose. To pose them, solve two-bone IK each frame, the way `enemies.html` does (`solve()`):
from the joint (`crew[].limbs[].joint`, in the space of `from`) to the target node, bending toward `pole` (in the crew node's space),
with the given upper and lower lengths. Targets are empty `IK_` nodes parented to whatever the hand or foot holds, so they move with it.

**Ragdolls:** `crew[].ragdoll` lists the 11 bodies of `data/people_rig.json` for every person: `node` (what carries the body), `pieces` (the meshes that go along), `mass`,
a capsule (`radius`, `height`, `center`, `axis`, in the node's space), `joint` (in its own node's space) and `joint_in_parent` (in the parent body's node's space), `neutral` (its turn when he
stands straight) and `bend` (the hinge for elbows and knees, positive = the way they fold). `foot_on_shin` is where a foot sits once the leg is limp. Call `EnemyParts.unseat()` first.

## `scripts/enemy_parts.gd`: the moves that need more than one node
Parts and people off one at a time, bat swings to both sides, hand-held guns, stances, a runner's legs, the boss's weak spots, doors and trailer. The list is at the top of that file;
every number it uses is in the rig file (`swing`, `aim`, `poses`, `run`, `weak_spots`, `motions`, `hitch`).

## Props (`raider_props.glb`)
Each is a node at its own origin, sitting on the road: `Prop_Caltrops` (a patch of 20, about 1.9 by 1.3 m), `Prop_Caltrop`, `Prop_OilCan`, `Prop_OilSlick` (about 2.2 by 1.5 m), `Prop_FireBottle`, `Prop_Mine` (0.68 m across).
Take the node you want out of an instance. In the file they stand apart from each other, so set its position. No rig entry.
''')
for k,v in rig.items():
    o.append(f"\n## {v['name']} (`{v['file']}`)\n{v['role']}\n")
    o.append('### Moving parts\n| Node | Pivot (x, y, z) | How to move it |\n|---|---|---|')
    P=v['pieces']
    for label,how in MOVE.get(k,{}).items():
        first=label.replace(',',' /').split(' / ')[0].strip()
        pos=P.get(first) or next((n['w'] for n in v['nodes'] if n['n']==first),None)
        o.append(f"| `{label}` | {pos if pos else ''} | {how} |")
    rest=', '.join(f"`{n}` {p}" for n,p in P.items() if not any(n in l for l in MOVE.get(k,{})))
    o.append(f"\nOther pivots (breakable or hinged, at rest): {rest}")
    if v['breakables']: o.append('\n### Breakable parts\n| Node | Default states drop it | Centre | Box size |\n|---|---|---|---|')
    for b in v['breakables']: o.append(f"| `{b['node']}` | {b['at']} | {b['c0']} | {b['size']} |")
    o.append('\n### Damage-state nodes')
    o.append('- Dented twins: '+', '.join(f"`{d['dented']}`" for d in v['dents'])+' (each beside its `_OK` mesh)')
    o.append('- Glass: '+', '.join(f"`{g['node']}` ({' / '.join(g['shows'])})" for g in v['glass']) if v['glass'] else '- Glass: none')
    o.append('- Overlays from damaged: '+', '.join(f"`{n}`" for n in v['overlays_when_damaged']))
    o.append('- Sag when damaged: '+', '.join(f"`{s['node']}` {s['rotation']}" for s in v['sag_when_damaged']))
    o.append(f"- Wreck pose for `Body`: {json.dumps(v['wreck_pose'])}")
    o.append('- Effect nodes: '+', '.join(f"`{n}` on `{f['parent']}`" for n,f in v['fx'].items()))
    o.append('- Hidden by default: every node in the rig\'s `hidden` list (%d)' % len(v['hidden']))
    o.append('\n### Crew and IK targets\n| Crew node | Rides on | Limb | Target node | Target rides on |\n|---|---|---|---|---|')
    for c in v['crew']:
        for l in c['limbs']: o.append(f"| `{c['node']}` | `{c['parent']}` | {l['id']} | `{l['target']}` | `{l['target_parent']}` |")
    if 'weak_spots' in v:
        o.append('\n### Weak spots\nEach has three looks, one shown at a time: `EnemyParts.weak(rig, node, "ok" | "damaged" | "destroyed")`. They do not follow the three damage states: set them all to destroyed before the rig wrecks.\n| Node | What | Shuts down | Aim at | Size (x, y, z) |\n|---|---|---|---|---|')
        for w in v['weak_spots']: o.append(f"| `{w['node']}` | {w['name']} | {w['shuts']} | `{w['hit']}` | {w['size']} |")
        o.append(f"\nCab armor, to drop with `EnemyParts.knock_off()` once they are gone: {', '.join('`'+n+'`' for n in v['cab_armor'])}. Behind it sits `Crew_Driver`.")
        o.append('\nWhere things come out (empty nodes, +x is the way they head out): '+', '.join(f"{k} {', '.join('`'+n+'`' for n in (x if isinstance(x,list) else [x]))}" for k,x in v['spawns'].items())+'. `foot_a` and `foot_b` fit the gunmen\'s places.')
        o.append(f"\nHitch at {v['hitch']['at']}, {v['hitch']['length']:.1f} m ahead of the middle of the trailer's axles. Default wreck: bend {v['hitch']['wreck_bend']}, lean {v['hitch']['wreck_roll']}.")
    if v['clips']: o.append('\n### Animations in the Dev Tool\n'+'\n'.join(f"- `{c['id']}` {c['name']}: {c['about']}" for c in v['clips']))
o.append('''
## Rebuilding these files
`tools/enemy_pipeline/build.sh <enemies.html> <godot>` does all of it, this README included. See the README there.
''')
open(sys.argv[2],'w').write('\n'.join(o))
print('ok',len('\n'.join(o)))
