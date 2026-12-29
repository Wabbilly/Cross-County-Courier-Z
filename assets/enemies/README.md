# Enemy vehicles

The raiders, built from code in the Dev Tool's Enemies tab (`enemies.html`, three.js r128) and exported to glTF binary.
All original designs: no real make, model, badge or logo.

| File | Root node | Surfaces / triangles OK | Damaged | Wrecked | Far version | Size |
|---|---|---|---|---|---|---|
| `raider_technical.glb` | `RaiderTechnical` | 28 / 16,211 | 27 / 19,003 | 8 / 12,284 | 1 / 898 | 2.5 MB |
| `raider_buggy.glb` | `RaiderBuggy` | 23 / 15,805 | 24 / 18,120 | 8 / 10,499 | 1 / 891 | 1.7 MB |
| `raider_van.glb` | `RaiderVan` | 27 / 15,680 | 26 / 18,996 | 8 / 11,852 | 1 / 876 | 2.3 MB |
| `raider_boat.glb` | `RaiderBoat` | 26 / 15,842 | 26 / 18,829 | 8 / 11,825 | 1 / 887 | 1.8 MB |
| `raider_flatbed.glb` | `RaiderFlatbed` | 35 / 17,399 | 34 / 19,237 | 6 / 9,861 | 1 / 998 | 2.3 MB |
| `raider_bike.glb` | `RaiderBike` | 19 / 6,845 | 19 / 6,766 | 5 / 3,653 | 1 / 590 | 0.8 MB |
| `raider_bike_smg.glb` | `RaiderBikeSmg` | 19 / 6,906 | 19 / 6,827 | 5 / 3,714 | 1 / 582 | 0.8 MB |
| `rammer.glb` | `Rammer` | 24 / 14,953 | 23 / 18,068 | 10 / 11,390 | 1 / 999 | 2.5 MB |
| `boss_hauler.glb` | `BossHauler` | 37 / 27,531 | 37 / 30,046 | 22 / 23,759 | 1 / 2,778 | 4.3 MB |
| `raider_foot_a.glb` | `RaiderFootA` | 8 / 2,528 | 8 / 2,528 | 0 / 0 | 1 / 219 | 0.2 MB |
| `raider_foot_b.glb` | `RaiderFootB` | 8 / 2,466 | 8 / 2,466 | 0 / 0 | 1 / 219 | 0.2 MB |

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


## Raider technical (`raider_technical.glb`)
Paces the car on the gun side and trades fire. The medium threat.

### Moving parts
| Node | Pivot (x, y, z) | How to move it |
|---|---|---|
| `Steer_FL / Steer_FR` | [1.4, 0.4, -0.7] | rotate about Y to steer (about 0.45 rad each way) |
| `Wheel_FL, FR, RL, RR` | [1.4, 0.4, -0.7] | spin about Z (rolling forward is negative Z) |
| `SteeringWheel` | [0.36, 1.13, -0.36] | rotate about its own X. Its parent SteeringAxis is the fixed column tilt; do not animate that |
| `Gun_Yaw` | [-1.25, 1.63, -0.2] | rotate about Y. 0 = barrel forward, +PI/2 = barrel out the left side (its rest pose). The gunner rides it |
| `Gun_Pitch` | [-1.25, 1.78, -0.2] | rotate about Z for elevation; slide along its own -X a few cm for recoil |
| `Door_L / Door_R` | [0.76, 0.84, -0.79] | front hinge, rotate about Y |
| `Hood` | [0.8, 1.13, 0] | hinge at the cowl, rotate about Z (+ opens) |
| `Tailgate` | [-2.52, 0.62, 0] | hinge at the bottom, rotate about Z (+ drops it open) |
| `Body` | [0.0, 0.0, 0.0] | the sprung mass: move Y, rotate X (roll) and Z (pitch) for suspension. Axle_Front and Axle_Rear stay put |

Other pivots (breakable or hinged, at rest): `Wheel_FR` [1.4, 0.4, 0.7], `Wheel_RR` [-1.4, 0.4, 0.7], `Wheel_RL` [-1.4, 0.4, -0.7], `Fender_FR` [1.5, 0.9, 0.67], `Fender_FL` [1.5, 0.9, -0.67], `Bumper_Front` [2.2, 0.6, 0], `Roof` [-0.03, 1.69, 0], `Armor_Door_R` [0.18, 0.72, 0.81], `Armor_Door_L` [0.18, 0.72, -0.81], `Armor_Windshield` [0.62, 1.41, 0], `BedSide_R` [-1.5, 0.84, 0.76], `Armor_Bed_R` [-1.45, 1.14, 0.76], `BedSide_L` [-1.5, 0.84, -0.76], `Armor_Bed_L` [-1.45, 1.14, -0.76], `Bumper_Rear` [-2.6, 0.5, 0]

### Breakable parts
| Node | Default states drop it | Centre | Box size |
|---|---|---|---|
| `Tailgate` | damaged | [-2.5072, 0.86, 0] | [0.1176, 0.4901, 1.5055] |
| `Armor_Bed_L` | wrecked | [-1.4826, 1.4186, -0.7585] | [1.8798, 0.6228, 0.082] |
| `Armor_Bed_R` | never | [-1.4826, 1.4898, 0.7585] | [1.8798, 0.7196, 0.082] |
| `BedSide_L` | never | [-1.5008, 0.8046, -0.7532] | [2.0896, 0.6609, 0.1546] |
| `BedSide_R` | never | [-1.5003, 0.8047, 0.777] | [2.0854, 0.6607, 0.1639] |
| `Armor_Windshield` | wrecked | [0.6475, 1.415, 0.0239] | [0.3722, 0.4938, 1.3122] |
| `Hood` | wrecked | [1.4546, 1.0753, 0] | [1.3325, 0.2172, 1.142] |
| `Door_L` | wrecked | [0.1872, 1.0804, -0.8424] | [1.1545, 1.1702, 0.2929] |
| `Fender_FL` | wrecked | [1.4625, 0.8102, -0.6795] | [1.3832, 0.6824, 0.2709] |
| `Bumper_Front` | wrecked | [2.195, 0.7473, 0] | [0.35, 0.7174, 1.62] |
| `Armor_Door_R` | wrecked | [0.18, 1.0424, 0.7814] | [0.8492, 1.0298, 0.1032] |
| `Wheel_FR` | wrecked | [1.4, 0.4, 0.7] | [0.838, 0.838, 0.26] |
| `Fender_FR` | never | [1.4549, 0.8109, 0.6796] | [1.3998, 0.6827, 0.2707] |
| `Door_R` | never | [0.1872, 1.0804, 0.7645] | [1.1545, 1.1702, 0.137] |
| `Armor_Door_L` | never | [0.18, 0.7, -0.819] | [0.8492, 0.3451, 0.028] |
| `Roof` | never | [-0.03, 1.6683, 0.0001] | [1.0294, 0.1143, 1.4631] |
| `Bumper_Rear` | never | [-2.548, 0.5, 0] | [0.296, 0.11, 1.52] |

### Damage-state nodes
- Dented twins: `Fender_FR_Dented`, `Fender_FL_Dented`, `Hood_Dented`, `Roof_Dented`, `Door_R_Skin_Dented`, `Door_L_Skin_Dented`, `BedSide_R_Dented`, `BedSide_L_Dented`, `Tailgate_Dented` (each beside its `_OK` mesh)
- Glass: `Glass_Windshield` (ok / cracked / gone), `Glass_Rear` (ok / ok / gone), `Glass_Door_R` (ok / gone / gone), `Glass_Door_L` (ok / cracked / gone), `Body` (ok / cracked / gone), `Body` (gone / gone / ok), `Tailgate` (gone / cracked / cracked), `Armor_Bed_L` (gone / gone / cracked), `Armor_Windshield` (gone / gone / cracked), `Hood` (gone / gone / cracked), `Door_L` (gone / gone / cracked), `Fender_FL` (gone / gone / cracked), `Bumper_Front` (gone / gone / cracked), `Armor_Door_R` (gone / gone / cracked), `Armor_Door_L` (gone / gone / cracked), `Body` (gone / gone / cracked), `Body` (ok / ok / gone)
- Overlays from damaged: `Dmg_Holes`, `Dmg_Soot_Hood`, `Dmg_Soot_Side`
- Sag when damaged: `Bumper_Front` [0.08, 0, 0], `Hood` [0, 0, 0.05], `Door_R` [0, 0.07, 0], `Bumper_Rear` [-0.07, 0, 0]
- Wreck pose for `Body`: {"y": -0.12, "rx": 0.05, "rz": -0.035}
- Effect nodes: `FX_Muzzle` on `Gun_Pitch`, `FX_Smoke_Engine` on `Body`, `FX_Fire_Engine` on `Body`, `FX_Fire_Bed` on `Body`, `FX_Exhaust` on `Body`, `FX_Sparks_Side` on `Body`
- Hidden by default: every node in the rig's `hidden` list (68)

### Crew and IK targets
| Crew node | Rides on | Limb | Target node | Target rides on |
|---|---|---|---|---|
| `Crew_Gunner` | `Gun_Yaw` | ArmL | `IK_Gunner_HandL` | `Gun_Pitch` |
| `Crew_Gunner` | `Gun_Yaw` | ArmR | `IK_Gunner_HandR` | `Gun_Pitch` |
| `Crew_Gunner` | `Gun_Yaw` | LegL | `IK_Gunner_FootL` | `Gun_Yaw` |
| `Crew_Gunner` | `Gun_Yaw` | LegR | `IK_Gunner_FootR` | `Gun_Yaw` |
| `Crew_Driver` | `Body` | ArmL | `IK_Driver_HandL` | `SteeringWheel` |
| `Crew_Driver` | `Body` | ArmR | `IK_Driver_HandR` | `SteeringWheel` |
| `Crew_Driver` | `Body` | LegL | `IK_Driver_FootL` | `Body` |
| `Crew_Driver` | `Body` | LegR | `IK_Driver_FootR` | `Body` |

### Animations in the Dev Tool
- `t_drive` Driving: Rolling at speed: suspension bounce, wheels spinning, front wheels and the steering wheel working, the gunner riding the bumps.
- `t_fire` Attack: gunner firing: The gunner sweeps the mounted gun across the car side and fires in bursts: muzzle flash, tracers, recoil.
- `t_hit` Getting hit: Rounds land on the truck: sparks, the body rocks, the crew flinches. After enough hits it goes to the damaged state, then starts over.
- `t_wreck` Wrecking: It takes the killing hit: a blast, panels and a wheel torn off, the crew gone, and a burning hulk. Then it resets.

## Raider buggy (`raider_buggy.glb`)
The raider truck's job on a pipe frame: low, light, engine out in the open.

### Moving parts
| Node | Pivot (x, y, z) | How to move it |
|---|---|---|
| `Steer_FL / Steer_FR` | [1.62, 0.38, -0.84] | rotate about Y to steer (about 0.45 rad each way) |
| `Wheel_FL, FR, RL, RR` | [1.62, 0.38, -0.84] | spin about Z (rolling forward is negative Z) |
| `SteeringWheel` | [0.48, 0.92, 0] | rotate about its own X. Its parent SteeringAxis is the fixed column tilt; do not animate that |
| `Gun_Yaw` | [-1, 1.625, -0.1] | rotate about Y. 0 = barrel forward, +PI/2 = barrel out the left side (its rest pose). The gunner rides it |
| `Gun_Pitch` | [-1, 1.775, -0.1] | rotate about Z for elevation; slide along its own -X a few cm for recoil |
| `Body` | [0.0, 0.0, 0.0] | the sprung mass: move Y, rotate X (roll) and Z (pitch) for suspension. Axle_Front and Axle_Rear stay put |

Other pivots (breakable or hinged, at rest): `Wheel_FR` [1.62, 0.38, 0.84], `Wheel_RR` [-1.42, 0.5, 0.88], `Wheel_RL` [-1.42, 0.5, -0.88], `Door_R` [1.05, 0.6, 0.56], `Door_L` [1.05, 0.6, -0.56], `Hood` [1.05, 0.9, 0], `Bumper_Front` [2.1, 0.5, 0], `Roof` [0.6, 1.6, 0], `Fender_RR` [-1.42, 1.06, 0.7], `Fender_RL` [-1.42, 1.06, -0.7], `Armor_Bed_L` [-1.32, 1.05, -0.7], `Armor_Bed_R` [-1.3, 1.04, 0.7], `Armor_Door_L` [0.28, 0.9, -0.6], `Exhaust_R` [-2.2, 0.72, 0.45], `Exhaust_L` [-2.2, 0.72, -0.45], `Bumper_Rear` [-2.45, 0.8, 0], `Tailgate` [-2.52, 0.88, 0]

### Breakable parts
| Node | Default states drop it | Centre | Box size |
|---|---|---|---|
| `Tailgate` | damaged | [-2.5245, 0.7707, 0] | [0.1095, 0.212, 0.84] |
| `Roof` | wrecked | [0.1391, 1.6161, 0] | [0.9954, 0.1476, 1.012] |
| `Hood` | wrecked | [1.5982, 0.6995, 0] | [1.115, 0.5612, 1.1214] |
| `Door_L` | wrecked | [0.2673, 0.6975, -0.5848] | [1.6653, 0.591, 0.1308] |
| `Exhaust_L` | wrecked | [-2.2935, 1.1411, -0.5066] | [0.6147, 0.9578, 0.2768] |
| `Bumper_Front` | wrecked | [2.2639, 0.653, 0] | [0.4395, 0.447, 1.0655] |
| `Fender_RL` | wrecked | [-1.4351, 0.8982, -0.8512] | [1.0876, 0.3941, 0.5327] |
| `Armor_Bed_R` | wrecked | [-1.3, 0.84, 0.705] | [0.819, 0.4395, 0.028] |
| `Wheel_FR` | wrecked | [1.62, 0.38, 0.84] | [0.798, 0.798, 0.22] |
| `Door_R` | never | [0.2483, 0.7, 0.5562] | [1.6294, 0.595, 0.1383] |
| `Fender_RR` | never | [-1.4348, 0.9244, 0.8518] | [1.0875, 0.4403, 0.5338] |
| `Exhaust_R` | never | [-2.2935, 1.1411, 0.5066] | [0.6147, 0.9578, 0.2768] |
| `Armor_Bed_L` | never | [-1.32, 0.84, -0.705] | [0.8162, 0.4517, 0.028] |
| `Armor_Door_L` | never | [0.28, 0.66, -0.606] | [0.7055, 0.7055, 0.026] |
| `Bumper_Rear` | never | [-2.5108, 0.6489, 0] | [0.1812, 0.4397, 0.9373] |

### Damage-state nodes
- Dented twins: `Door_R_Dented`, `Door_L_Dented`, `Hood_Dented`, `Roof_Dented`, `Fender_RR_Dented`, `Fender_RL_Dented`, `Tailgate_Dented` (each beside its `_OK` mesh)
- Glass: `Body` (ok / cracked / gone), `Body` (gone / gone / ok), `Tailgate` (gone / cracked / cracked), `Roof` (gone / gone / cracked), `Hood` (gone / gone / cracked), `Door_L` (gone / gone / cracked), `Exhaust_L` (gone / gone / cracked), `Bumper_Front` (gone / gone / cracked), `Fender_RL` (gone / gone / cracked), `Armor_Bed_R` (gone / gone / cracked), `Body` (gone / gone / cracked), `Body` (ok / ok / gone)
- Overlays from damaged: `Dmg_Holes`, `Dmg_Soot_Side`, `Dmg_Soot_Hood`
- Sag when damaged: `Bumper_Front` [0.12, 0, 0], `Hood` [0, 0, 0.05], `Exhaust_L` [-0.25, 0, 0.1], `Fender_RR` [0.12, 0, 0], `Roof` [0, 0, -0.03]
- Wreck pose for `Body`: {"y": -0.12, "rx": 0.05, "rz": -0.035}
- Effect nodes: `FX_Muzzle` on `Gun_Pitch`, `FX_Smoke_Engine` on `Body`, `FX_Fire_Engine` on `Body`, `FX_Fire_Bed` on `Body`, `FX_Exhaust` on `Body`, `FX_Sparks_Side` on `Body`
- Hidden by default: every node in the rig's `hidden` list (58)

### Crew and IK targets
| Crew node | Rides on | Limb | Target node | Target rides on |
|---|---|---|---|---|
| `Crew_Gunner` | `Gun_Yaw` | ArmL | `IK_Gunner_HandL` | `Gun_Pitch` |
| `Crew_Gunner` | `Gun_Yaw` | ArmR | `IK_Gunner_HandR` | `Gun_Pitch` |
| `Crew_Gunner` | `Gun_Yaw` | LegL | `IK_Gunner_FootL` | `Gun_Yaw` |
| `Crew_Gunner` | `Gun_Yaw` | LegR | `IK_Gunner_FootR` | `Gun_Yaw` |
| `Crew_Driver` | `Body` | ArmL | `IK_Driver_HandL` | `SteeringWheel` |
| `Crew_Driver` | `Body` | ArmR | `IK_Driver_HandR` | `SteeringWheel` |
| `Crew_Driver` | `Body` | LegL | `IK_Driver_FootL` | `Body` |
| `Crew_Driver` | `Body` | LegR | `IK_Driver_FootR` | `Body` |

### Animations in the Dev Tool
- `bu_drive` Driving: Rolling at speed: suspension bounce, wheels spinning, front wheels and the steering wheel working, the gunner riding the bumps.
- `bu_fire` Attack: gunner firing: The gunner sweeps the mounted gun across the car side and fires in bursts: muzzle flash, tracers, recoil.
- `bu_hit` Getting hit: Rounds land on the buggy: sparks, the body rocks, the crew flinches. After enough hits it goes to the damaged state, then starts over.
- `bu_wreck` Wrecking: It takes the killing hit: a blast, panels and a wheel torn off, the crew gone, and a burning hulk. Then it resets.

## Raider van (`raider_van.glb`)
The raider truck's job in an old ice cream van, cut open behind the cab.

### Moving parts
| Node | Pivot (x, y, z) | How to move it |
|---|---|---|
| `Steer_FL / Steer_FR` | [1.35, 0.4, -0.76] | rotate about Y to steer (about 0.45 rad each way) |
| `Wheel_FL, FR, RL, RR` | [1.35, 0.4, -0.76] | spin about Z (rolling forward is negative Z) |
| `SteeringWheel` | [1.11, 1.31, -0.42] | rotate about its own X. Its parent SteeringAxis is the fixed column tilt; do not animate that |
| `Gun_Yaw` | [-1.32, 1.63, -0.1] | rotate about Y. 0 = barrel forward, +PI/2 = barrel out the left side (its rest pose). The gunner rides it |
| `Gun_Pitch` | [-1.32, 1.78, -0.1] | rotate about Z for elevation; slide along its own -X a few cm for recoil |
| `Body` | [0.0, 0.0, 0.0] | the sprung mass: move Y, rotate X (roll) and Z (pitch) for suspension. Axle_Front and Axle_Rear stay put |

Other pivots (breakable or hinged, at rest): `Wheel_FR` [1.35, 0.4, 0.76], `Wheel_RR` [-1.4, 0.4, 0.76], `Wheel_RL` [-1.4, 0.4, -0.76], `BedSide_R` [-1.2, 0.8, 0.92], `Door_R` [0.42, 1.2, 0.92], `Fender_FR` [1.9, 0.8, 0.92], `BedSide_L` [-1.2, 0.8, -0.92], `Door_L` [0.42, 1.2, -0.92], `Fender_FL` [1.9, 0.8, -0.92], `Roof` [0.1, 2.37, 0], `Roof_Cone` [0.72, 2.4, 0], `Armor_Windshield` [1.44, 2.24, 0], `Hood` [1.72, 1.14, 0], `Bumper_Front` [2.1, 0.5, 0], `Tailgate` [-2.5, 0.52, 0.46], `Armor_Tail` [-2.52, 0.98, -0.46], `Bumper_Rear` [-2.55, 0.46, 0], `Armor_Bed_L` [-0.62, 1.37, -0.965], `Armor_Bed_R` [-1.2, 1.4, 0.965]

### Breakable parts
| Node | Default states drop it | Centre | Box size |
|---|---|---|---|
| `Tailgate` | damaged | [-2.5222, 1.0411, 0.4613] | [0.1053, 1.0722, 0.8826] |
| `Roof_Cone` | wrecked | [0.6239, 3.0022, 0.0121] | [0.6478, 1.2871, 0.695] |
| `Hood` | wrecked | [1.9085, 1.0686, -0.0011] | [0.3872, 0.2286, 1.8453] |
| `Door_L` | wrecked | [1.142, 1.2669, -1.0236] | [1.516, 1.6462, 0.2914] |
| `Fender_FL` | wrecked | [1.4416, 0.7902, -0.911] | [1.2661, 0.6947, 0.1386] |
| `Bumper_Front` | wrecked | [2.269, 0.76, 0] | [0.258, 0.7334, 1.9] |
| `Armor_Bed_R` | wrecked | [-1.2, 1.2, 0.97] | [1.0115, 0.4298, 0.028] |
| `Armor_Windshield` | wrecked | [1.62, 1.69, 0.48] | [0.3599, 1.1061, 0.72] |
| `Wheel_FR` | wrecked | [1.35, 0.4, 0.76] | [0.838, 0.838, 0.24] |
| `Roof` | never | [0.72, 2.9819, 0] | [1.3445, 1.3277, 1.8871] |
| `Door_R` | never | [1.0408, 1.2673, 0.9025] | [1.3093, 1.6454, 0.125] |
| `Fender_FR` | never | [1.4465, 0.7921, 0.9336] | [1.2759, 0.6891, 0.1314] |
| `BedSide_L` | never | [-1.0602, 1.3985, -0.9223] | [2.91, 1.9127, 0.1863] |
| `BedSide_R` | never | [-1.0593, 1.3989, 0.9253] | [2.9122, 1.9137, 0.1825] |
| `Armor_Bed_L` | never | [-0.62, 1.17, -0.97] | [0.8026, 0.4461, 0.028] |
| `Armor_Tail` | never | [-2.5255, 0.8, -0.46] | [0.031, 0.3856, 0.8704] |
| `Bumper_Rear` | never | [-2.608, 0.4675, 0] | [0.156, 0.115, 1.86] |

### Damage-state nodes
- Dented twins: `BedSide_R_Dented`, `BoxTop_R_Dented`, `Door_R_Skin_Dented`, `Fender_FR_Dented`, `BedSide_L_Dented`, `BoxTop_L_Dented`, `Door_L_Skin_Dented`, `Fender_FL_Dented`, `Roof_Dented`, `Hood_Dented`, `Tailgate_Dented` (each beside its `_OK` mesh)
- Glass: `Glass_Door_R` (ok / gone / gone), `Glass_Door_L` (ok / cracked / gone), `Glass_Windshield` (ok / cracked / gone), `Body` (ok / cracked / gone), `Body` (gone / gone / ok), `Tailgate` (gone / cracked / cracked), `Roof_Cone` (gone / gone / cracked), `Hood` (gone / gone / cracked), `Door_L` (gone / gone / cracked), `Fender_FL` (gone / gone / cracked), `Bumper_Front` (gone / gone / cracked), `Armor_Bed_R` (gone / gone / cracked), `Armor_Windshield` (gone / gone / cracked), `Body` (gone / gone / cracked), `Body` (ok / ok / gone)
- Overlays from damaged: `Dmg_Holes`, `Dmg_Soot_Side`, `Dmg_Soot_Hood`
- Sag when damaged: `Roof_Cone` [-0.3, 0, 0.16], `Bumper_Front` [0.07, 0, 0], `Hood` [0, 0, 0.12], `Bumper_Rear` [-0.06, 0, 0], `Armor_Tail` [0.12, 0, 0]
- Wreck pose for `Body`: {"y": -0.12, "rx": 0.05, "rz": -0.035}
- Effect nodes: `FX_Muzzle` on `Gun_Pitch`, `FX_Smoke_Engine` on `Body`, `FX_Fire_Engine` on `Body`, `FX_Fire_Bed` on `Body`, `FX_Exhaust` on `Body`, `FX_Sparks_Side` on `Body`
- Hidden by default: every node in the rig's `hidden` list (69)

### Crew and IK targets
| Crew node | Rides on | Limb | Target node | Target rides on |
|---|---|---|---|---|
| `Crew_Gunner` | `Gun_Yaw` | ArmL | `IK_Gunner_HandL` | `Gun_Pitch` |
| `Crew_Gunner` | `Gun_Yaw` | ArmR | `IK_Gunner_HandR` | `Gun_Pitch` |
| `Crew_Gunner` | `Gun_Yaw` | LegL | `IK_Gunner_FootL` | `Gun_Yaw` |
| `Crew_Gunner` | `Gun_Yaw` | LegR | `IK_Gunner_FootR` | `Gun_Yaw` |
| `Crew_Driver` | `Body` | ArmL | `IK_Driver_HandL` | `SteeringWheel` |
| `Crew_Driver` | `Body` | ArmR | `IK_Driver_HandR` | `SteeringWheel` |
| `Crew_Driver` | `Body` | LegL | `IK_Driver_FootL` | `Body` |
| `Crew_Driver` | `Body` | LegR | `IK_Driver_FootR` | `Body` |

### Animations in the Dev Tool
- `va_drive` Driving: Rolling at speed: suspension bounce, wheels spinning, front wheels and the steering wheel working, the gunner riding the bumps.
- `va_fire` Attack: gunner firing: The gunner sweeps the mounted gun across the car side and fires in bursts: muzzle flash, tracers, recoil.
- `va_hit` Getting hit: Rounds land on the van: sparks, the body rocks, the crew flinches. After enough hits it goes to the damaged state, then starts over.
- `va_wreck` Wrecking: It takes the killing hit: a blast, panels and a wheel torn off, the crew gone, and a burning hulk. Then it resets.

## Raider boat (`raider_boat.glb`)
The raider truck's job in a speedboat, bolted to a truck's frame.

### Moving parts
| Node | Pivot (x, y, z) | How to move it |
|---|---|---|
| `Steer_FL / Steer_FR` | [1.3, 0.42, -0.87] | rotate about Y to steer (about 0.45 rad each way) |
| `Wheel_FL, FR, RL, RR` | [1.3, 0.42, -0.87] | spin about Z (rolling forward is negative Z) |
| `SteeringWheel` | [0.54, 1.38, -0.36] | rotate about its own X. Its parent SteeringAxis is the fixed column tilt; do not animate that |
| `Gun_Yaw` | [-1.15, 1.76, -0.1] | rotate about Y. 0 = barrel forward, +PI/2 = barrel out the left side (its rest pose). The gunner rides it |
| `Gun_Pitch` | [-1.15, 1.91, -0.1] | rotate about Z for elevation; slide along its own -X a few cm for recoil |
| `Body` | [0.0, 0.0, 0.0] | the sprung mass: move Y, rotate X (roll) and Z (pitch) for suspension. Axle_Front and Axle_Rear stay put |

Other pivots (breakable or hinged, at rest): `Wheel_FR` [1.3, 0.42, 0.87], `Wheel_RR` [-1.45, 0.42, 0.87], `Wheel_RL` [-1.45, 0.42, -0.87], `Hull_R` [-0.2, 1, 0.9], `Hull_L` [-0.2, 1, -0.9], `Hood` [0.8, 1.5, 0], `Outboard` [-2.42, 1.34, 0], `Windscreen` [1.02, 1.5, 0], `Bow_Rail` [1.2, 1.6, 0], `Bumper_Front` [1.7, 0.52, 0], `Ring_L` [-0.35, 1.4, -0.99], `Tire_R` [-0.35, 1.4, 0.99], `Armor_Bed_L` [-1.5, 1.37, -0.975], `Armor_Bed_R` [-1.5, 1.37, 0.975]

### Breakable parts
| Node | Default states drop it | Centre | Box size |
|---|---|---|---|
| `Bow_Rail` | damaged | [1.8725, 1.7552, 0] | [1.3748, 0.405, 1.5956] |
| `Outboard` | wrecked | [-2.702, 1.1129, 0] | [0.5786, 1.2694, 0.42] |
| `Hood` | wrecked | [1.7116, 1.5959, 0] | [1.8289, 0.2982, 1.8227] |
| `Windscreen` | wrecked | [0.6621, 1.6498, 0] | [0.7514, 0.5795, 1.7175] |
| `Armor_Bed_R` | wrecked | [-1.5, 1.2, 0.975] | [0.813, 0.3698, 0.077] |
| `Ring_L` | wrecked | [-0.35, 1.12, -0.985] | [0.6156, 0.6247, 0.2274] |
| `Bumper_Front` | wrecked | [2.1013, 0.5525, 0] | [1.0133, 0.1548, 1.2962] |
| `Wheel_FR` | wrecked | [1.3, 0.42, 0.87] | [0.878, 0.878, 0.27] |
| `Hull_L` | never | [0.1185, 1.1471, -0.5107] | [5.0488, 1.195, 1.0478] |
| `Hull_R` | never | [0.1185, 1.1471, 0.5193] | [5.0488, 1.1951, 1.0506] |
| `Armor_Bed_L` | never | [-1.5, 1.2, -0.975] | [0.9129, 0.3738, 0.0776] |
| `Tire_R` | never | [-0.35, 1.1221, 0.99] | [0.5361, 0.5596, 0.2242] |

### Damage-state nodes
- Dented twins: `Topside_R_Dented`, `Hull_R_Dented`, `Topside_L_Dented`, `Hull_L_Dented`, `Hood_Dented` (each beside its `_OK` mesh)
- Glass: `Glass_Windshield` (ok / cracked / gone), `Glass_Door_R` (ok / gone / gone), `Glass_Door_L` (ok / cracked / gone), `Body` (ok / cracked / gone), `Body` (gone / gone / ok), `Bow_Rail` (gone / cracked / cracked), `Outboard` (gone / gone / cracked), `Hood` (gone / gone / cracked), `Windscreen` (gone / gone / cracked), `Armor_Bed_R` (gone / gone / cracked), `Ring_L` (gone / gone / cracked), `Bumper_Front` (gone / gone / cracked), `Body` (gone / gone / cracked), `Body` (ok / ok / gone)
- Overlays from damaged: `Dmg_Holes`, `Dmg_Soot_Side`, `Dmg_Soot_Hood`
- Sag when damaged: `Outboard` [0.22, 0, -0.14], `Bumper_Front` [0.07, 0, 0], `Hood` [0, 0, 0.03], `Armor_Bed_L` [0, 0, -0.2]
- Wreck pose for `Body`: {"y": -0.12, "rx": 0.05, "rz": -0.035}
- Effect nodes: `FX_Muzzle` on `Gun_Pitch`, `FX_Smoke_Engine` on `Body`, `FX_Fire_Engine` on `Body`, `FX_Fire_Bed` on `Body`, `FX_Exhaust` on `Body`, `FX_Sparks_Side` on `Body`
- Hidden by default: every node in the rig's `hidden` list (53)

### Crew and IK targets
| Crew node | Rides on | Limb | Target node | Target rides on |
|---|---|---|---|---|
| `Crew_Gunner` | `Gun_Yaw` | ArmL | `IK_Gunner_HandL` | `Gun_Pitch` |
| `Crew_Gunner` | `Gun_Yaw` | ArmR | `IK_Gunner_HandR` | `Gun_Pitch` |
| `Crew_Gunner` | `Gun_Yaw` | LegL | `IK_Gunner_FootL` | `Gun_Yaw` |
| `Crew_Gunner` | `Gun_Yaw` | LegR | `IK_Gunner_FootR` | `Gun_Yaw` |
| `Crew_Driver` | `Body` | ArmL | `IK_Driver_HandL` | `SteeringWheel` |
| `Crew_Driver` | `Body` | ArmR | `IK_Driver_HandR` | `SteeringWheel` |
| `Crew_Driver` | `Body` | LegL | `IK_Driver_FootL` | `Body` |
| `Crew_Driver` | `Body` | LegR | `IK_Driver_FootR` | `Body` |

### Animations in the Dev Tool
- `bo_drive` Driving: Rolling at speed: suspension bounce, wheels spinning, front wheels and the steering wheel working, the gunner riding the bumps.
- `bo_fire` Attack: gunner firing: The gunner sweeps the mounted gun across the car side and fires in bursts: muzzle flash, tracers, recoil.
- `bo_hit` Getting hit: Rounds land on the boat: sparks, the body rocks, the crew flinches. After enough hits it goes to the damaged state, then starts over.
- `bo_wreck` Wrecking: It takes the killing hit: a blast, panels and a wheel torn off, the crew gone, and a burning hulk. Then it resets.

## Raider flatbed (`raider_flatbed.glb`)
The technical's cousin: two riflemen on a flat deck, shooting from different stances on either side.

### Moving parts
| Node | Pivot (x, y, z) | How to move it |
|---|---|---|
| `Steer_FL / Steer_FR` | [1.4, 0.4, -0.7] | rotate about Y to steer (about 0.45 rad each way) |
| `Wheel_FL, FR, RL, RR` | [1.4, 0.4, -0.7] | spin about Z (rolling forward is negative Z) |
| `SteeringWheel` | [0.36, 1.13, -0.36] | rotate about its own X. Its parent SteeringAxis is the fixed column tilt; do not animate that |
| `Spot_A / Spot_B` | [-1.25, 1, -0.42] | where each rifleman stands and the way he faces: `aim[].sides` in the rig, or `EnemyParts.face()` |
| `RifleA_Yaw / RifleB_Yaw` | [-1.0709, 2.3606, -0.4567] | on his chest, about Y. `EnemyParts.aim()` turns chest, head and rifle together |
| `RifleA_Pitch / RifleB_Pitch` | [-1.0709, 2.3606, -0.4567] | about Z; slide along its own -X for recoil |
| `Body` | [0.0, 0.0, 0.0] | the sprung mass: move Y, rotate X (roll) and Z (pitch) for suspension. Axle_Front and Axle_Rear stay put |

Other pivots (breakable or hinged, at rest): `Wheel_FR` [1.4, 0.4, 0.7], `Wheel_RR` [-1.4, 0.4, 0.7], `Wheel_RL` [-1.4, 0.4, -0.7], `Fender_FR` [1.5, 0.9, 0.67], `Fender_FL` [1.5, 0.9, -0.67], `Hood` [0.8, 1.13, 0], `Bumper_Front` [2.2, 0.6, 0], `Roof` [-0.03, 1.69, 0], `Door_R` [0.76, 0.84, 0.79], `Armor_Door_R` [0.18, 0.72, 0.81], `Door_L` [0.76, 0.84, -0.79], `Armor_Door_L` [0.18, 0.72, -0.81], `Armor_Windshield` [0.62, 1.41, 0], `Headboard` [-0.54, 1, 0], `Headboard_Plate` [-0.58, 1.72, 0.4], `Rail_R` [-1.6, 1, 0.93], `Rail_L` [-1.6, 1, -0.93], `Tail_Board` [-2.62, 1, 0], `Deck_Drum` [-0.84, 1, 0.1], `Bumper_Rear` [-2.6, 0.5, 0]

### Breakable parts
| Node | Default states drop it | Centre | Box size |
|---|---|---|---|
| `Tail_Board` | damaged | [-2.61, 1.18, 0] | [0.07, 0.4, 1.7] |
| `Rail_L` | wrecked | [-1.735, 1.2074, -0.8243] | [1.85, 0.4441, 0.2833] |
| `Deck_Drum` | wrecked | [-0.8578, 1.3, 0.0134] | [0.4204, 0.6, 0.7492] |
| `Headboard_Plate` | wrecked | [-0.5905, 1.72, 0.42] | [0.029, 0.4533, 0.8561] |
| `Rail_R` | never | [-1.735, 1.2074, 0.8243] | [1.85, 0.4441, 0.2833] |
| `Headboard` | never | [-0.545, 1.488, 0] | [0.12, 1.016, 1.9] |
| `Armor_Windshield` | wrecked | [0.6475, 1.415, 0.0239] | [0.3722, 0.4938, 1.3122] |
| `Hood` | wrecked | [1.4546, 1.0753, 0] | [1.3325, 0.2172, 1.142] |
| `Door_L` | wrecked | [0.1872, 1.0804, -0.8424] | [1.1545, 1.1702, 0.2929] |
| `Fender_FL` | wrecked | [1.4625, 0.8102, -0.6795] | [1.3832, 0.6824, 0.2709] |
| `Bumper_Front` | wrecked | [2.195, 0.7473, 0] | [0.35, 0.7174, 1.62] |
| `Armor_Door_R` | wrecked | [0.18, 1.0424, 0.7814] | [0.8492, 1.0298, 0.1032] |
| `Wheel_FR` | wrecked | [1.4, 0.4, 0.7] | [0.838, 0.838, 0.26] |
| `Fender_FR` | never | [1.4549, 0.8109, 0.6796] | [1.3998, 0.6827, 0.2707] |
| `Door_R` | never | [0.1872, 1.0804, 0.7645] | [1.1545, 1.1702, 0.137] |
| `Armor_Door_L` | never | [0.18, 0.7, -0.819] | [0.8492, 0.3451, 0.028] |
| `Roof` | never | [-0.03, 1.6683, 0.0001] | [1.0294, 0.1143, 1.4631] |
| `Bumper_Rear` | never | [-2.548, 0.5, 0] | [0.296, 0.11, 1.52] |

### Damage-state nodes
- Dented twins: `Fender_FR_Dented`, `Fender_FL_Dented`, `Hood_Dented`, `Roof_Dented`, `Door_R_Skin_Dented`, `Door_L_Skin_Dented` (each beside its `_OK` mesh)
- Glass: `Glass_Windshield` (ok / cracked / gone), `Glass_Rear` (ok / ok / gone), `Glass_Door_R` (ok / gone / gone), `Glass_Door_L` (ok / cracked / gone), `Body` (ok / cracked / gone), `Body` (gone / gone / ok), `Tail_Board` (gone / cracked / cracked), `Rail_L` (gone / gone / cracked), `Deck_Drum` (gone / gone / cracked), `Headboard_Plate` (gone / gone / cracked), `Armor_Windshield` (gone / gone / cracked), `Hood` (gone / gone / cracked), `Door_L` (gone / gone / cracked), `Fender_FL` (gone / gone / cracked), `Bumper_Front` (gone / gone / cracked), `Armor_Door_R` (gone / gone / cracked), `Armor_Door_L` (gone / gone / cracked), `Body` (gone / gone / cracked), `Body` (ok / ok / gone)
- Overlays from damaged: `Dmg_Holes`, `Dmg_Soot_Hood`, `Dmg_Soot_Side`
- Sag when damaged: `Bumper_Front` [0.08, 0, 0], `Hood` [0, 0, 0.05], `Door_R` [0, 0.07, 0], `Bumper_Rear` [-0.07, 0, 0]
- Wreck pose for `Body`: {"y": -0.12, "rx": 0.05, "rz": -0.035}
- Effect nodes: `FX_Muzzle_A` on `RifleA_Pitch`, `FX_Muzzle_B` on `RifleB_Pitch`, `FX_Smoke_Engine` on `Body`, `FX_Fire_Engine` on `Body`, `FX_Fire_Bed` on `Body`, `FX_Exhaust` on `Body`, `FX_Sparks_Side` on `Body`
- Hidden by default: every node in the rig's `hidden` list (81)

### Crew and IK targets
| Crew node | Rides on | Limb | Target node | Target rides on |
|---|---|---|---|---|
| `Crew_RiflemanA` | `Spot_A` | ArmL | `IK_RiflemanA_HandL` | `RifleA_Pitch` |
| `Crew_RiflemanA` | `Spot_A` | ArmR | `IK_RiflemanA_HandR` | `RifleA_Pitch` |
| `Crew_RiflemanA` | `Spot_A` | LegL | `IK_RiflemanA_FootL` | `Spot_A` |
| `Crew_RiflemanA` | `Spot_A` | LegR | `IK_RiflemanA_FootR` | `Spot_A` |
| `Crew_RiflemanB` | `Spot_B` | ArmL | `IK_RiflemanB_HandL` | `RifleB_Pitch` |
| `Crew_RiflemanB` | `Spot_B` | ArmR | `IK_RiflemanB_HandR` | `RifleB_Pitch` |
| `Crew_RiflemanB` | `Spot_B` | LegL | `IK_RiflemanB_FootL` | `Spot_B` |
| `Crew_RiflemanB` | `Spot_B` | LegR | `IK_RiflemanB_FootR` | `Spot_B` |
| `Crew_Driver` | `Body` | ArmL | `IK_Driver_HandL` | `SteeringWheel` |
| `Crew_Driver` | `Body` | ArmR | `IK_Driver_HandR` | `SteeringWheel` |
| `Crew_Driver` | `Body` | LegL | `IK_Driver_FootL` | `Body` |
| `Crew_Driver` | `Body` | LegR | `IK_Driver_FootR` | `Body` |

### Animations in the Dev Tool
- `f_drive` Driving: Rolling at speed with the two riflemen riding the bumps, rifles up and watching their side.
- `f_fire` Attack: rifles firing: Both riflemen fire short bursts at the car, each in his own time. Pick the side and a stance for each, or leave it on 0 to see them change.
- `f_hit` Getting hit: Rounds land on the truck: sparks, the body rocks, the men flinch. After enough hits it goes to the damaged state, then starts over.
- `f_wreck` Wrecking: It takes the killing hit: a blast, panels, a rail and a wheel torn off, the men gone, and a burning hulk. Then it resets.

## Raider bike (`raider_bike.glb`)
Small and fast. Comes up on either side and swings a bat or lobs fire bottles. Dies to gunfire or a swerve.

### Moving parts
| Node | Pivot (x, y, z) | How to move it |
|---|---|---|
| `Body` | [0.0, 0.0, 0.0] | rotate about X to lean (positive leans right). The whole bike and both riders are inside it |
| `Fork` | [0.515, 0.92, 0] | rotate about its own Y to steer. Its parent Fork_Axis is the fixed rake; do not animate that. The front wheel, bars, lamp and the rider's hand targets ride in it |
| `Wheel_Front / Wheel_Rear` | [0.7802, 0.3397, 0] | spin about Z |
| `Swingarm` | [-0.22, 0.46, 0] | pivot at the frame, rotate about Z for rear suspension |
| `Pillion_Swing` | [-0.5, 1.47, 0.2] | sits at the pillion's right shoulder. Rotate it to swing: rest (0.55, 0, 0.3), wound back (-0.5, 0.2, 0.75), hit (1.85, -0.5, -0.25) as XYZ Euler. Weapon_Bat, Weapon_Bottle and IK_Pillion_HandR ride in it |

Other pivots (breakable or hinged, at rest): `Exhaust` [-0.2, 0.45, 0.18], `Tank` [0.14, 0.92, 0], `Seat` [-0.5, 0.87, 0], `Fender_Rear` [-0.8, 0.74, 0], `Saddlebag` [-0.62, 0.74, -0.2], `Headlight` [0.6101, 0.9525, 0], `Shield` [0.5122, 1.0946, 0], `Mirror_R` [0.3913, 1.0944, 0.24], `Mirror_L` [0.3913, 1.0944, -0.24], `Fender_Front` [0.6527, 0.763, 0]

### Breakable parts
| Node | Default states drop it | Centre | Box size |
|---|---|---|---|
| `Saddlebag` | damaged | [-0.64, 0.6612, -0.1864] | [0.373, 0.3701, 0.1852] |
| `Fender_Front` | wrecked | [0.7346, 0.7776, 0] | [0.4366, 0.1296, 0.2] |
| `Seat` | wrecked | [-0.5, 0.885, 0] | [0.7627, 0.1165, 0.2785] |
| `Exhaust` | wrecked | [-0.3305, 0.5492, 0.1432] | [1.4338, 0.4748, 0.2337] |
| `Headlight` | wrecked | [0.609, 0.9483, 0] | [0.1689, 0.1931, 0.18] |
| `Mirror_L` | damaged | [0.3338, 1.1918, -0.3077] | [0.1329, 0.215, 0.1486] |
| `Mirror_R` | wrecked | [0.3339, 1.1916, 0.3083] | [0.1331, 0.2155, 0.1473] |
| `Tank` | never | [0.147, 0.9382, 0] | [0.6662, 0.3586, 0.3085] |
| `Shield` | never | [0.5293, 1.0967, 0] | [0.1446, 0.174, 0.3] |
| `Fender_Rear` | never | [-0.7015, 0.5933, 0] | [0.7622, 0.2926, 0.2] |
| `Wheel_Front` | never | [0.7802, 0.3397, 0] | [0.9515, 0.9515, 0.11] |

### Damage-state nodes
- Dented twins: `Tank_Dented` (each beside its `_OK` mesh)
- Glass: `Body` (ok / cracked / gone), `Body` (gone / gone / ok), `Saddlebag` (gone / cracked / cracked), `Seat` (gone / gone / cracked), `Exhaust` (gone / gone / cracked), `Fork` (ok / cracked / gone), `Fork` (gone / gone / ok), `Fender_Front` (gone / gone / cracked), `Headlight` (gone / gone / cracked), `Mirror_L` (gone / cracked / cracked), `Mirror_R` (gone / gone / cracked), `Body` (gone / gone / cracked), `Body` (ok / ok / gone)
- Overlays from damaged: `Dmg_Holes`, `Dmg_Holes_Bag`
- Sag when damaged: `Fender_Front` [0.25, 0, 0.12], `Shield` [0.2, 0.15, 0]
- Wreck pose for `Body`: {"y": 0.2, "rx": -1.4}
- Effect nodes: `FX_Smoke_Engine` on `Body`, `FX_Fire_Engine` on `Body`, `FX_Exhaust` on `Body`
- Hidden by default: every node in the rig's `hidden` list (48)

### Crew and IK targets
| Crew node | Rides on | Limb | Target node | Target rides on |
|---|---|---|---|---|
| `Crew_Rider` | `Body` | ArmL | `IK_Rider_HandL` | `Fork` |
| `Crew_Rider` | `Body` | ArmR | `IK_Rider_HandR` | `Fork` |
| `Crew_Rider` | `Body` | LegL | `IK_Rider_FootL` | `Body` |
| `Crew_Rider` | `Body` | LegR | `IK_Rider_FootR` | `Body` |
| `Crew_Pillion` | `Body` | ArmL | `IK_Pillion_HandL` | `Crew_Rider_Upper` |
| `Crew_Pillion` | `Body` | ArmR | `IK_Pillion_HandR` | `Pillion_Swing` |
| `Crew_Pillion` | `Body` | LegL | `IK_Pillion_FootL` | `Body` |
| `Crew_Pillion` | `Body` | LegR | `IK_Pillion_FootR` | `Body` |

### Animations in the Dev Tool
- `b_drive` Driving: weaving: Weaving between lanes at speed: the bike leans into each turn, the fork steers, both riders lean with it and keep their heads level.
- `b_swing` Attack: bat swing: The pillion winds the spiked bat back over the shoulder and swings it out at the car, on the right and then on the left.
- `b_throw` Attack: fire bottle: The pillion lobs a burning bottle at the car side. It smashes and flares on the road.
- `b_drop` Attack: caltrops and oil: Riding ahead of the car, the pillion swings a sack or an oil can down behind the bike and lets it go on the road.
- `b_hit` Getting hit: Handgun rounds land: sparks, the bike wobbles and the riders flinch. After enough hits it goes to the damaged state, then starts over.
- `b_wreck` Wrecking: The killing hit: the riders are thrown, the bike goes down on its side and scrapes to a stop, parts tear off and it burns. Then it resets.

## Raider bike, machine pistol (`raider_bike_smg.glb`)
The same bike, but the pillion sprays a machine pistol at the car, from either side.

### Moving parts
| Node | Pivot (x, y, z) | How to move it |
|---|---|---|
| `Body` | [0.0, 0.0, 0.0] | rotate about X to lean (positive leans right). The whole bike and both riders are inside it |
| `Fork` | [0.515, 0.92, 0] | rotate about its own Y to steer. Its parent Fork_Axis is the fixed rake; do not animate that. The front wheel, bars, lamp and the rider's hand targets ride in it |
| `Wheel_Front / Wheel_Rear` | [0.7802, 0.3397, 0] | spin about Z |
| `Swingarm` | [-0.22, 0.46, 0] | pivot at the frame, rotate about Z for rear suspension |
| `Gun_Yaw` | [-0.42, 1.42, 0] | the machine pistol, about Y: 0 = forward, +PI/2 = left, -PI/2 = right (its rest pose). `EnemyParts.aim()` turns the pillion with it |
| `Gun_Pitch` | [-0.42, 1.42, 0] | about Z |

Other pivots (breakable or hinged, at rest): `Exhaust` [-0.2, 0.45, 0.18], `Tank` [0.14, 0.92, 0], `Seat` [-0.5, 0.87, 0], `Fender_Rear` [-0.8, 0.74, 0], `Saddlebag` [-0.62, 0.74, -0.2], `Headlight` [0.6101, 0.9525, 0], `Shield` [0.5122, 1.0946, 0], `Mirror_R` [0.3913, 1.0944, 0.24], `Mirror_L` [0.3913, 1.0944, -0.24], `Fender_Front` [0.6527, 0.763, 0]

### Breakable parts
| Node | Default states drop it | Centre | Box size |
|---|---|---|---|
| `Saddlebag` | damaged | [-0.64, 0.6612, -0.1864] | [0.373, 0.3701, 0.1852] |
| `Fender_Front` | wrecked | [0.7346, 0.7776, 0] | [0.4366, 0.1296, 0.2] |
| `Seat` | wrecked | [-0.5, 0.885, 0] | [0.7627, 0.1165, 0.2785] |
| `Exhaust` | wrecked | [-0.3305, 0.5492, 0.1432] | [1.4338, 0.4748, 0.2337] |
| `Headlight` | wrecked | [0.609, 0.9483, 0] | [0.1689, 0.1931, 0.18] |
| `Mirror_L` | damaged | [0.3338, 1.1918, -0.3077] | [0.1329, 0.215, 0.1486] |
| `Mirror_R` | wrecked | [0.3339, 1.1916, 0.3083] | [0.1331, 0.2155, 0.1473] |
| `Tank` | never | [0.147, 0.9382, 0] | [0.6662, 0.3586, 0.3085] |
| `Shield` | never | [0.5293, 1.0967, 0] | [0.1446, 0.174, 0.3] |
| `Fender_Rear` | never | [-0.7015, 0.5933, 0] | [0.7622, 0.2926, 0.2] |
| `Wheel_Front` | never | [0.7802, 0.3397, 0] | [0.9515, 0.9515, 0.11] |

### Damage-state nodes
- Dented twins: `Tank_Dented` (each beside its `_OK` mesh)
- Glass: `Body` (ok / cracked / gone), `Body` (gone / gone / ok), `Saddlebag` (gone / cracked / cracked), `Seat` (gone / gone / cracked), `Exhaust` (gone / gone / cracked), `Fork` (ok / cracked / gone), `Fork` (gone / gone / ok), `Fender_Front` (gone / gone / cracked), `Headlight` (gone / gone / cracked), `Mirror_L` (gone / cracked / cracked), `Mirror_R` (gone / gone / cracked), `Body` (gone / gone / cracked), `Body` (ok / ok / gone)
- Overlays from damaged: `Dmg_Holes`, `Dmg_Holes_Bag`
- Sag when damaged: `Fender_Front` [0.25, 0, 0.12], `Shield` [0.2, 0.15, 0]
- Wreck pose for `Body`: {"y": 0.2, "rx": -1.4}
- Effect nodes: `FX_Muzzle` on `Gun_Pitch`, `FX_Smoke_Engine` on `Body`, `FX_Fire_Engine` on `Body`, `FX_Exhaust` on `Body`
- Hidden by default: every node in the rig's `hidden` list (46)

### Crew and IK targets
| Crew node | Rides on | Limb | Target node | Target rides on |
|---|---|---|---|---|
| `Crew_Rider` | `Body` | ArmL | `IK_Rider_HandL` | `Fork` |
| `Crew_Rider` | `Body` | ArmR | `IK_Rider_HandR` | `Fork` |
| `Crew_Rider` | `Body` | LegL | `IK_Rider_FootL` | `Body` |
| `Crew_Rider` | `Body` | LegR | `IK_Rider_FootR` | `Body` |
| `Crew_Pillion` | `Body` | ArmL | `IK_Pillion_HandL` | `Crew_Rider_Upper` |
| `Crew_Pillion` | `Body` | ArmR | `IK_Pillion_HandR` | `Gun_Pitch` |
| `Crew_Pillion` | `Body` | LegL | `IK_Pillion_FootL` | `Body` |
| `Crew_Pillion` | `Body` | LegR | `IK_Pillion_FootR` | `Body` |

### Animations in the Dev Tool
- `s_drive` Driving: weaving: Weaving between lanes at speed: the bike leans into each turn, the fork steers, both riders lean with it and keep their heads level.
- `s_fire` Attack: machine pistol: The pillion twists round and sprays bursts at the car, first on one side, then on the other. One hand on the gun, one on the rider.
- `s_hit` Getting hit: Handgun rounds land: sparks, the bike wobbles and the riders flinch. After enough hits it goes to the damaged state, then starts over.
- `s_wreck` Wrecking: The killing hit: the riders are thrown, the bike goes down on its side and scrapes to a stop, parts tear off and it burns. Then it resets.

## Rammer (`rammer.glb`)
Heavy and armored. Comes from the front or behind and tries to ram the car off the road. Driving matters more than shooting.

### Moving parts
| Node | Pivot (x, y, z) | How to move it |
|---|---|---|
| `Steer_FL / Steer_FR` | [2.15, 0.55, -1.05] | rotate about Y to steer |
| `Wheel_FL, FR, ML, MR, RL, RR` | [2.15, 0.55, -1.05] | spin about Z. WheelCover_FL / FR ride on the front wheels |
| `SteeringWheel` | [1.32, 2, -0.5] | rotate about its own X (parent SteeringAxis is the fixed tilt) |
| `Ram` | [3.2, 1, 0] | pivot at the frame mounts, rotate about Z: 0 = carried, -0.1 = dropped for the charge |
| `Door_L / Door_R` | [1.7, 1.6, -1.15] | front hinge, rotate about Y |
| `Hood` | [1.76, 2.02, 0] | hinge at the cab, rotate about Z |
| `Body` | [0.0, 0.0, 0.0] | the sprung mass, as on the technical. Axle_Front, Axle_Mid and Axle_Rear stay put |

Other pivots (breakable or hinged, at rest): `Wheel_FR` [2.15, 0.55, 1.05], `Wheel_MR` [-1.55, 0.55, 0.96], `Wheel_ML` [-1.55, 0.55, -0.96], `Wheel_RR` [-2.75, 0.55, 0.96], `Wheel_RL` [-2.75, 0.55, -0.96], `Armor_Hood` [2.5, 2.07, 0], `Armor_Grille` [3.3, 1.56, 0], `Fender_FR` [2.15, 1.3, 1.04], `Fender_FL` [2.15, 1.3, -1.04], `Cage_Windshield` [1.84, 2.42, 0], `Cage_Door_R` [1.05, 2.4, 1.19], `Cage_Door_L` [1.05, 2.4, -1.19], `LightBar` [1.3, 2.94, 0], `Stack_R` [0.18, 1.3, 1.02], `Stack_L` [0.18, 1.3, -1.02], `Box_Wall_R` [-1.7, 1.4, 1.2], `Box_Wall_L` [-1.7, 1.4, -1.2], `Tail_Plate` [-3.6, 1.4, 0], `Skirt_R` [-2.15, 1.28, 1.33], `Skirt_L` [-2.15, 1.28, -1.33], `Ram_Teeth` [4, 1.6, 0]

### Breakable parts
| Node | Default states drop it | Centre | Box size |
|---|---|---|---|
| `LightBar` | damaged | [1.3322, 3.0626, 0] | [0.1077, 0.2651, 1.9] |
| `Ram_Teeth` | damaged | [4.0574, 1.7097, 0] | [0.8901, 0.1823, 2.8235] |
| `Ram` | wrecked | [3.9208, 1.015, -0.0211] | [1.507, 1.59, 3.1842] |
| `Skirt_L` | wrecked | [-2.1732, 0.9009, -1.2575] | [2.5545, 0.8421, 0.215] |
| `Door_L` | wrecked | [1.115, 1.9895, -1.3174] | [1.44, 1.681, 0.4053] |
| `Box_Wall_L` | wrecked | [-1.8264, 2.0726, -1.196] | [3.5566, 1.4052, 0.192] |
| `Hood` | wrecked | [2.5004, 2.043, -0.0001] | [1.5339, 0.2032, 1.7662] |
| `Stack_R` | wrecked | [0.1676, 2.3989, 1.02] | [0.2447, 2.2978, 0.21] |
| `Cage_Windshield` | wrecked | [1.845, 2.41, 0] | [0.0751, 0.87, 2.21] |
| `Fender_FL` | wrecked | [2.2114, 1.3583, -1.04] | [1.6732, 0.7634, 0.4518] |
| `Skirt_R` | never | [-2.173, 0.9025, 1.2575] | [2.5554, 0.845, 0.215] |
| `Door_R` | never | [1.115, 1.9892, 1.281] | [1.44, 1.6816, 0.478] |
| `Box_Wall_R` | never | [-1.8264, 2.0726, 1.1978] | [3.5566, 1.4052, 0.1955] |
| `Stack_L` | never | [0.1676, 2.3989, -1.02] | [0.2447, 2.2978, 0.21] |
| `Tail_Plate` | never | [-3.61, 1.9, 0] | [0.05, 1.0517, 2.3] |
| `Fender_FR` | never | [2.2115, 1.3573, 1.04] | [1.673, 0.7654, 0.4519] |
| `Cage_Door_L` | never | [1.06, 2.39, -1.1935] | [1.2704, 0.8504, 0.0289] |
| `Cage_Door_R` | never | [1.06, 2.39, 1.1965] | [1.2704, 0.8504, 0.0289] |
| `Armor_Grille` | never | [3.31, 1.56, 0] | [0.0836, 0.96, 1.74] |
| `Armor_Hood` | never | [2.4795, 2.0753, -0.047] | [1.2262, 0.0475, 1.6624] |

### Damage-state nodes
- Dented twins: `Hood_Dented`, `Fender_FR_Dented`, `Fender_FL_Dented`, `Door_R_Skin_Dented`, `Door_L_Skin_Dented`, `Skirt_R_Dented`, `Skirt_L_Dented`, `Ram_Blade_R_Dented`, `Ram_Blade_L_Dented` (each beside its `_OK` mesh)
- Glass: `Glass_Windshield_R` (ok / ok / gone), `Glass_Windshield_L` (ok / cracked / gone), `Glass_Rear` (ok / ok / gone), `Glass_Door_R` (ok / gone / gone), `Glass_Door_L` (ok / cracked / gone), `Body` (ok / cracked / gone), `Body` (gone / gone / ok), `LightBar` (gone / cracked / cracked), `Skirt_L` (gone / gone / cracked), `Door_L` (gone / gone / cracked), `Box_Wall_L` (gone / gone / cracked), `Hood` (gone / gone / cracked), `Stack_R` (gone / gone / cracked), `Cage_Windshield` (gone / gone / cracked), `Fender_FL` (gone / gone / cracked), `Cage_Door_L` (gone / gone / cracked), `Armor_Hood` (gone / gone / cracked), `Ram` (ok / cracked / gone), `Ram` (gone / gone / ok), `Ram_Teeth` (gone / cracked / cracked), `Body` (gone / gone / cracked), `Body` (ok / ok / gone)
- Overlays from damaged: `Dmg_Holes`, `Dmg_Soot`
- Sag when damaged: `Stack_R` [0.14, 0, 0.1], `Cage_Windshield` [0, 0, -0.07], `Skirt_R` [0.07, 0, 0], `Hood` [0, 0, 0.04], `Armor_Grille` [0, 0, -0.12]
- Wreck pose for `Body`: {"y": -0.2, "rx": -0.04, "rz": -0.035}
- Effect nodes: `FX_Exhaust_R` on `Stack_R`, `FX_Exhaust_L` on `Stack_L`, `FX_Smoke_Radiator` on `Body`, `FX_Fire_Engine` on `Body`, `FX_Fire_Cab` on `Body`, `FX_Fire_Box` on `Body`, `FX_Sparks_Ram` on `Ram`
- Hidden by default: every node in the rig's `hidden` list (69)

### Crew and IK targets
| Crew node | Rides on | Limb | Target node | Target rides on |
|---|---|---|---|---|
| `Crew_Driver` | `Body` | ArmL | `IK_Driver_HandL` | `SteeringWheel` |
| `Crew_Driver` | `Body` | ArmR | `IK_Driver_HandR` | `SteeringWheel` |
| `Crew_Driver` | `Body` | LegL | `IK_Driver_FootL` | `Body` |
| `Crew_Driver` | `Body` | LegR | `IK_Driver_FootR` | `Body` |

### Animations in the Dev Tool
- `r_drive` Driving: Rolling heavy: slow suspension heave, six wheels turning, both stacks puffing smoke, the plow carried just off the road.
- `r_charge` Attack: charge and ram: It drops back, lowers the plow, squats and charges. On impact the nose dives, sparks fly, and it keeps shoving before backing off.
- `r_hit` Getting hit: Rounds ring off the armor: ricochet sparks and barely a shudder. It takes a lot of hits before it shows damage, then starts over.
- `r_wreck` Wrecking: It finally dies: two blasts, the plow, a skirt, a door and a wall torn off, the driver gone, and a burning hulk settling on its axles. Then it resets.

## Boss hauler (`boss_hauler.glb`)
Guards the road into a tougher region. Lays mines and lets out zombies, bikes and gunmen. Shoot out the hazard-striped weak spots, then the driver.

### Moving parts
| Node | Pivot (x, y, z) | How to move it |
|---|---|---|
| `Trailer` | [2.35, 1.25, 0] | a root of its own, sitting on the hitch. Rotate about Y to bend the rig (up to 1.25 rad), about X to lean it |
| `Steer_FL / Steer_FR` | [6.55, 0.56, -1.08] | rotate about Y to steer |
| `Wheel_FL, FR, ML, MR, RL, RR` | [6.55, 0.56, -1.08] | the cab's wheels, spin about Z |
| `Wheel_T1L, T1R, T2L, T2R` | [-5.7, 0.56, -0.98] | the trailer's wheels, spin about Z; each is also a weak spot |
| `SteeringWheel` | [4.92, 2.42, -0.5] | about its own X |
| `Trailer_Door_L / Trailer_Door_R` | [-8.1, 2.7, -1.25] | weak spots, hinged at the outer edge |
| `Ramp` | [-8.05, 1.34, 0.5] | slides out from under the floor, then tips |
| `Roof_Hatch` | [0.55, 4.08, 0] | front hinge |
| `SideDoor_L / SideDoor_R` | [-2.3, 1.5, -1.355] | slide forward |
| `Mine_Arm` | [-8.5, 1.5, -0.72] | from up (its rest pose) to down at the road; `Mine_Held` is the mine it carries |
| `Body` | [0.0, 0.0, 0.0] | the cab's sprung mass |

Other pivots (breakable or hinged, at rest): `Wheel_FR` [6.55, 0.56, 1.08], `Wheel_MR` [3.05, 0.56, 0.98], `Wheel_ML` [3.05, 0.56, -0.98], `Wheel_RR` [1.72, 0.56, 0.98], `Wheel_RL` [1.72, 0.56, -0.98], `Hood` [5.4, 2.4, 0], `Grille` [7.7, 1.8, 0], `Headlight_R` [7.5, 1.75, 1.12], `Headlight_L` [7.5, 1.75, -1.12], `Ram_Front` [7.7, 0.8, 0], `Fender_FR` [6.55, 1.3, 1.12], `Fender_FL` [6.55, 1.3, -1.12], `Armor_Cab_Front` [5.5, 3.05, 0], `Armor_Cab_R` [4.76, 3, 1.22], `Armor_Cab_L` [4.76, 3, -1.22], `LightBar` [4.9, 3.7, 0], `Stack_R` [3.6, 1.6, 1.3], `Stack_L` [3.6, 1.6, -1.3], `Release_Hatch` [-8.2, 4.3, 0], `Mine_Dropper` [-8.3, 1, -0.72], `Wheel_T1R` [-5.7, 0.56, 0.98], `Wheel_T2R` [-7.05, 0.56, 0.98], `Wheel_T2L` [-7.05, 0.56, -0.98], `Armor_Trailer_R1` [1.4, 2.5, 1.36], `Armor_Trailer_R2` [-3.9, 2.1, 1.36], `Armor_Trailer_R3` [-7.4, 2.9, 1.36], `Armor_Trailer_L1` [1.4, 2.5, -1.36], `Armor_Trailer_L2` [-3.9, 2.1, -1.36], `Armor_Trailer_L3` [-7.4, 2.9, -1.36]

### Breakable parts
| Node | Default states drop it | Centre | Box size |
|---|---|---|---|
| `LightBar` | damaged | [4.828, 3.8621, 0] | [0.956, 0.3641, 2] |
| `Armor_Trailer_L1` | damaged | [1.4, 2.5, -1.3743] | [0.9373, 0.9852, 0.0437] |
| `Armor_Trailer_R2` | damaged | [-3.9, 2.1, 1.3743] | [1, 0.8, 0.0437] |
| `Hood` | wrecked | [6.4802, 2.3549, 0.0001] | [2.208, 0.3197, 1.7276] |
| `Ram_Front` | wrecked | [8.065, 0.7, 0] | [1.4299, 0.95, 2.7642] |
| `Fender_FL` | wrecked | [6.5243, 1.3762, -1.122] | [2.0094, 0.6296, 0.5259] |
| `Door_L` | wrecked | [4.76, 2.461, -1.1478] | [1.1119, 2.208, 0.1345] |
| `Stack_R` | wrecked | [3.4234, 3.0857, 1.29] | [0.6214, 3.1715, 0.26] |
| `Armor_Cab_Front` | wrecked | [5.6275, 3.015, 0] | [0.275, 1.21, 2.23] |
| `Armor_Cab_L` | wrecked | [4.76, 3.0107, -1.2444] | [1.1814, 1.1215, 0.0449] |
| `Armor_Cab_R` | wrecked | [4.76, 3.0107, 1.2444] | [1.1814, 1.1215, 0.0449] |
| `Headlight_R` | wrecked | [7.46, 1.841, 1.1] | [0.42, 0.6821, 0.5939] |
| `Armor_Trailer_R1` | wrecked | [1.4, 2.5, 1.3743] | [0.9373, 0.9852, 0.0437] |
| `Armor_Trailer_L3` | wrecked | [-7.4, 2.9, -1.3743] | [0.8433, 1.1311, 0.0437] |
| `Roof_Hatch` | wrecked | [0, 4.1198, 0] | [1.12, 0.0696, 1.02] |
| `SideDoor_L` | wrecked | [-2.3, 2.48, -1.37] | [1.5, 1.95, 0.08] |
| `Grille` | never | [7.8285, 1.835, 0] | [0.3769, 1.59, 1.78] |
| `Fender_FR` | never | [6.5243, 1.3755, 1.1221] | [2.0104, 0.6311, 0.5257] |
| `Door_R` | never | [4.76, 2.4611, 1.1828] | [1.1119, 2.2078, 0.1808] |
| `Stack_L` | never | [3.4234, 3.0857, -1.29] | [0.6214, 3.1715, 0.26] |
| `Headlight_L` | never | [7.46, 1.841, -1.1] | [0.42, 0.6821, 0.5939] |
| `Armor_Trailer_L2` | never | [-3.9, 2.1, -1.3743] | [1, 0.8, 0.0437] |
| `Armor_Trailer_R3` | never | [-7.4, 2.9, 1.3743] | [0.8433, 1.1311, 0.0437] |
| `SideDoor_R` | never | [-2.3, 2.48, 1.37] | [1.5, 1.95, 0.08] |
| `Ramp` | never | [-6.5, 1.3675, 0.5] | [3.1, 0.105, 1.1] |
| `Mine_Arm` | never | [-8.7096, 2.0391, -0.72] | [0.6353, 1.2215, 0.646] |

### Damage-state nodes
- Dented twins: `Hood_R_Dented`, `Hood_L_Dented`, `Fender_FR_Dented`, `Fender_FL_Dented`, `Door_R_Skin_Dented`, `Door_L_Skin_Dented` (each beside its `_OK` mesh)
- Glass: `Glass_Windshield_R` (ok / cracked / gone), `Glass_Windshield_L` (ok / cracked / gone), `Glass_Door_R` (ok / cracked / gone), `Glass_Door_L` (ok / cracked / gone), `Body` (ok / cracked / gone), `Body` (gone / gone / ok), `LightBar` (gone / cracked / cracked), `Hood` (gone / gone / cracked), `Ram_Front` (gone / gone / cracked), `Fender_FL` (gone / gone / cracked), `Door_L` (gone / gone / cracked), `Stack_R` (gone / gone / cracked), `Armor_Cab_Front` (gone / gone / cracked), `Armor_Cab_L` (gone / gone / cracked), `Armor_Cab_R` (gone / gone / cracked), `Headlight_R` (gone / gone / cracked), `Trailer` (ok / cracked / gone), `Trailer` (gone / gone / ok), `Armor_Trailer_L1` (gone / cracked / cracked), `Armor_Trailer_R2` (gone / cracked / cracked), `Armor_Trailer_R1` (gone / gone / cracked), `Armor_Trailer_L3` (gone / gone / cracked), `Body` (gone / gone / cracked), `Body` (ok / ok / gone), `Trailer` (gone / gone / cracked), `Trailer` (ok / ok / gone)
- Overlays from damaged: `Dmg_Holes`, `Dmg_Holes_Trailer`, `Dmg_Soot`
- Sag when damaged: `Hood` [0, 0, 0.06], `Stack_R` [0.12, 0, 0.08], `Armor_Trailer_L3` [0, 0, 0.3], `Armor_Trailer_R1` [0, 0, -0.24], `Headlight_R` [0, 0, -0.25]
- Wreck pose for `Body`: {"y": -0.18, "rx": 0.07, "rz": -0.03}
- Effect nodes: `FX_Exhaust_R` on `Stack_R`, `FX_Exhaust_L` on `Stack_L`, `FX_Smoke_Engine` on `Body`, `FX_Fire_Engine` on `Body`, `FX_Fire_Cab` on `Body`, `FX_Fire_Box` on `Trailer`, `FX_Fire_Rear` on `Trailer`, `FX_Sparks_Ram` on `Body`
- Hidden by default: every node in the rig's `hidden` list (87)

### Crew and IK targets
| Crew node | Rides on | Limb | Target node | Target rides on |
|---|---|---|---|---|
| `Crew_Driver` | `Body` | ArmL | `IK_Driver_HandL` | `SteeringWheel` |
| `Crew_Driver` | `Body` | ArmR | `IK_Driver_HandR` | `SteeringWheel` |
| `Crew_Driver` | `Body` | LegL | `IK_Driver_FootL` | `Body` |
| `Crew_Driver` | `Body` | LegR | `IK_Driver_FootR` | `Body` |

### Weak spots
Each has three looks, one shown at a time: `EnemyParts.weak(rig, node, "ok" | "damaged" | "destroyed")`. They do not follow the three damage states: set them all to destroyed before the rig wrecks.
| Node | What | Shuts down | Aim at | Size (x, y, z) |
|---|---|---|---|---|
| `Trailer_Door_R` | Trailer door, right | zombies, bikes | `Hit_Trailer_Door_R` | [0.2, 2.3, 1.22] |
| `Trailer_Door_L` | Trailer door, left | zombies, bikes | `Hit_Trailer_Door_L` | [0.2, 2.3, 1.22] |
| `Release_Hatch` | Release hatch | zombies, bikes, gunmen | `Hit_Release_Hatch` | [0.5, 0.55, 1] |
| `Mine_Dropper` | Mine dropper | mines | `Hit_Mine_Dropper` | [0.62, 0.95, 0.95] |
| `Wheel_T1R` | Trailer tire, front right | speed | `Hit_Wheel_T1R` | [1.12, 1.12, 0.62] |
| `Wheel_T1L` | Trailer tire, front left | speed | `Hit_Wheel_T1L` | [1.12, 1.12, 0.62] |
| `Wheel_T2R` | Trailer tire, rear right | speed | `Hit_Wheel_T2R` | [1.12, 1.12, 0.62] |
| `Wheel_T2L` | Trailer tire, rear left | speed | `Hit_Wheel_T2L` | [1.12, 1.12, 0.62] |

Cab armor, to drop with `EnemyParts.knock_off()` once they are gone: `Armor_Cab_Front`, `Armor_Cab_L`, `Armor_Cab_R`. Behind it sits `Crew_Driver`.

Where things come out (empty nodes, +x is the way they head out): zombies `Spawn_Zombie_1`, `Spawn_Zombie_2`, `Spawn_Zombie_3`, bike `Spawn_Bike`, bike_out `Spawn_Bike_Out`, gunmen `Spawn_Gunman_Door_L`, `Spawn_Gunman_Door_R`, `Spawn_Gunman_Roof_1`, `Spawn_Gunman_Roof_2`, hatch `Spawn_Gunman_Hatch`, mine `Spawn_Mine`, held_mine `Mine_Held`. `foot_a` and `foot_b` fit the gunmen's places.

Hitch at [2.35, 1.25, 0], 8.8 m ahead of the middle of the trailer's axles. Default wreck: bend 0.42, lean -0.1.

### Animations in the Dev Tool
- `x_drive` Driving: Rolling heavy, the trailer swaying on its hitch, four stacks smoking.
- `x_mines` Attack: laying mines: The arm takes a mine from the rack and sets it on the road behind the trailer, one after the other. The car has to steer round them.
- `x_zombies` Release: zombies: The rear doors swing open and zombies spill out of the back onto the road.
- `x_bikes` Release: bikes: The doors open, the ramp slides out and drops to the road, and a raider bike rides down it.
- `x_gunmen` Release: gunmen: The side doors slide open and the roof hatch lifts: foot raiders shoot from the doors and the roof.
- `x_weak` Weak spots breaking: Each weak spot takes hits, shows damage, then blows: the two rear doors, the release hatch, the mine dropper and the tires. What it shuts down is in the Damage tab.
- `x_expose` Driver exposed: With the weak spots gone the armor drops off the cab glass, window by window, and the driver can be hit.
- `x_hit` Getting hit: Rounds ring off the armor. It takes a great many before it shows damage, then starts over.
- `x_crash` The crash: The driver is dead: the cab snaps round, the trailer swings wide and jackknifes, the rig blows and burns across the road. Then it resets.

## Foot raider, hood (`raider_foot_a.glb`)
One man with a rifle. The boss lets him out at the trailer doors and on the roof; on the road he runs, stops and shoots.

### Moving parts
| Node | Pivot (x, y, z) | How to move it |
|---|---|---|
| `Spot_C` | [0, 0, 0] | his place and the way he faces |
| `RifleC_Yaw` | [0.0367, 1.3606, 0.1791] | on his chest, about Y |
| `RifleC_Pitch` | [0.0367, 1.3606, 0.1791] | about Z |

Other pivots (breakable or hinged, at rest): 

### Damage-state nodes
- Dented twins:  (each beside its `_OK` mesh)
- Glass: `Body` (ok / ok / gone)
- Overlays from damaged: 
- Sag when damaged: 
- Wreck pose for `Body`: {}
- Effect nodes: `FX_Muzzle_C` on `RifleC_Pitch`
- Hidden by default: every node in the rig's `hidden` list (12)

### Crew and IK targets
| Crew node | Rides on | Limb | Target node | Target rides on |
|---|---|---|---|---|
| `Crew_RiflemanC` | `Spot_C` | ArmL | `IK_RiflemanC_HandL` | `RifleC_Pitch` |
| `Crew_RiflemanC` | `Spot_C` | ArmR | `IK_RiflemanC_HandR` | `RifleC_Pitch` |
| `Crew_RiflemanC` | `Spot_C` | LegL | `IK_RiflemanC_FootL` | `Spot_C` |
| `Crew_RiflemanC` | `Spot_C` | LegR | `IK_RiflemanC_FootR` | `Spot_C` |

### Animations in the Dev Tool
- `g_run` Running: Running with the rifle up. Feet follow the ground at the speed you set.
- `g_fire` Attack: firing: Bursts from each stance in turn: standing, kneeling, one foot up, leaning out with one hand on a bar.
- `g_hit` Getting hit: A round lands: he jerks back and steadies himself.
- `g_down` Going down: He drops: the pose he ends in, folded by the ragdoll data. In the game the ragdoll does the falling.

## Foot raider, mohawk (`raider_foot_b.glb`)
One man with a rifle. The boss lets him out at the trailer doors and on the roof; on the road he runs, stops and shoots.

### Moving parts
| Node | Pivot (x, y, z) | How to move it |
|---|---|---|
| `Spot_D` | [0, 0, 0] | his place and the way he faces |
| `RifleD_Yaw` | [0.0367, 1.3606, 0.1791] | on his chest, about Y |
| `RifleD_Pitch` | [0.0367, 1.3606, 0.1791] | about Z |

Other pivots (breakable or hinged, at rest): 

### Damage-state nodes
- Dented twins:  (each beside its `_OK` mesh)
- Glass: `Body` (ok / ok / gone)
- Overlays from damaged: 
- Sag when damaged: 
- Wreck pose for `Body`: {}
- Effect nodes: `FX_Muzzle_D` on `RifleD_Pitch`
- Hidden by default: every node in the rig's `hidden` list (12)

### Crew and IK targets
| Crew node | Rides on | Limb | Target node | Target rides on |
|---|---|---|---|---|
| `Crew_RiflemanD` | `Spot_D` | ArmL | `IK_RiflemanD_HandL` | `RifleD_Pitch` |
| `Crew_RiflemanD` | `Spot_D` | ArmR | `IK_RiflemanD_HandR` | `RifleD_Pitch` |
| `Crew_RiflemanD` | `Spot_D` | LegL | `IK_RiflemanD_FootL` | `Spot_D` |
| `Crew_RiflemanD` | `Spot_D` | LegR | `IK_RiflemanD_FootR` | `Spot_D` |

### Animations in the Dev Tool
- `h_run` Running: Running with the rifle up. Feet follow the ground at the speed you set.
- `h_fire` Attack: firing: Bursts from each stance in turn: standing, kneeling, one foot up, leaning out with one hand on a bar.
- `h_hit` Getting hit: A round lands: he jerks back and steadies himself.
- `h_down` Going down: He drops: the pose he ends in, folded by the ragdoll data. In the game the ragdoll does the falling.

## Rebuilding these files
`tools/enemy_pipeline/build.sh <enemies.html> <godot>` does all of it, this README included. See the README there.
