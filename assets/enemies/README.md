# Enemy vehicles

Three raider vehicles, built from code in the Dev Tool's Enemies tab (`enemies.html`, three.js r128) and exported to glTF binary.
All original designs: no real make, model, badge or logo.

| File | Root node | Triangles (all states) | Drawn when OK | Surfaces drawn when OK | Size |
|---|---|---|---|---|---|
| `raider_technical.glb` | `RaiderTechnical` | 43,040 | 32,846 | 177 | 2.7 MB |
| `raider_bike.glb` | `RaiderBike` | 13,049 | 12,660 | 85 | 1.2 MB |
| `rammer.glb` | `Rammer` | 42,747 | 27,388 | 151 | 2.6 MB |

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
| `Body` | [0, 0, 0] | the sprung mass: move Y, rotate X (roll) and Z (pitch) for suspension. Axle_Front and Axle_Rear stay put |

Other pivots (breakable or hinged, at rest): `Wheel_FR` [1.4, 0.4, 0.7], `Wheel_RR` [-1.4, 0.4, 0.7], `Wheel_RL` [-1.4, 0.4, -0.7], `Fender_FR` [1.5, 0.9, 0.67], `Fender_FL` [1.5, 0.9, -0.67], `Bumper_Front` [2.2, 0.6, 0], `Roof` [-0.03, 1.69, 0], `Armor_Door_R` [0.18, 0.72, 0.81], `Armor_Door_L` [0.18, 0.72, -0.81], `Armor_Windshield` [0.62, 1.41, 0], `BedSide_R` [-1.5, 0.84, 0.76], `Armor_Bed_R` [-1.45, 1.14, 0.76], `BedSide_L` [-1.5, 0.84, -0.76], `Armor_Bed_L` [-1.45, 1.14, -0.76], `Bumper_Rear` [-2.6, 0.5, 0]

### Breakable parts
| Node | Default states drop it | Centre | Box size |
|---|---|---|---|
| `Tailgate` | damaged | [-2.5106, 0.8603, 0] | [0.1108, 0.4895, 1.5055] |
| `Armor_Windshield` | wrecked | [0.6475, 1.415, 0.024] | [0.372, 0.4931, 1.312] |
| `Hood` | wrecked | [1.4538, 1.0582, 0] | [1.3311, 0.1872, 1.142] |
| `Door_L` | wrecked | [0.1872, 1.0804, -0.8404] | [1.1545, 1.1702, 0.2889] |
| `Fender_FL` | wrecked | [1.4625, 0.8108, -0.6784] | [1.3832, 0.6813, 0.2732] |
| `Bumper_Front` | wrecked | [2.195, 0.7507, 0] | [0.35, 0.7105, 1.62] |
| `Armor_Bed_L` | wrecked | [-1.4826, 1.4186, -0.7585] | [1.8798, 0.6228, 0.082] |
| `Armor_Door_R` | wrecked | [0.18, 1.0424, 0.7814] | [0.8492, 1.0298, 0.1032] |
| `Wheel_FR` | wrecked | [1.4, 0.4, 0.7] | [0.838, 0.838, 0.26] |
| `Fender_FR` | never | [1.4422, 0.8109, 0.6796] | [1.4253, 0.6827, 0.2707] |
| `Door_R` | never | [0.1872, 1.0804, 0.7645] | [1.1545, 1.1702, 0.137] |
| `Armor_Door_L` | never | [0.18, 0.7, -0.819] | [0.8492, 0.3451, 0.028] |
| `Armor_Bed_R` | never | [-1.4826, 1.4898, 0.7585] | [1.8798, 0.7196, 0.082] |
| `Roof` | never | [-0.03, 1.692, 0] | [1.0294, 0.0669, 1.4632] |
| `Bumper_Rear` | never | [-2.548, 0.5, 0] | [0.296, 0.11, 1.52] |
| `BedSide_L` | never | [-1.5008, 0.8046, -0.7635] | [2.0896, 0.6609, 0.1805] |
| `BedSide_R` | never | [-1.5003, 0.8056, 0.765] | [2.0854, 0.6588, 0.1399] |

### Damage-state nodes
- Dented twins: `Fender_FR_Dented`, `Fender_FL_Dented`, `Hood_Dented`, `Roof_Dented`, `Door_R_Skin_Dented`, `Door_L_Skin_Dented`, `BedSide_R_Dented`, `BedSide_L_Dented`, `Tailgate_Dented` (each beside its `_OK` mesh)
- Glass: `Glass_Windshield` (ok / cracked / gone), `Glass_Rear` (ok / ok / gone), `Glass_Door_R` (ok / gone / gone), `Glass_Door_L` (ok / cracked / gone)
- Overlays from damaged: `Dmg_Holes`, `Dmg_Soot_Hood`, `Dmg_Soot_Side`
- Sag when damaged: `Bumper_Front` [0.08, 0, 0], `Hood` [0, 0, 0.05], `Door_R` [0, 0.07, 0], `Bumper_Rear` [-0.07, 0, 0]
- Wreck pose for `Body`: {"y": -0.12, "rx": 0.05, "rz": -0.035}
- Effect nodes: `FX_Muzzle` on `Gun_Pitch`, `FX_Smoke_Engine` on `Body`, `FX_Fire_Engine` on `Body`, `FX_Fire_Bed` on `Body`, `FX_Exhaust` on `Body`, `FX_Sparks_Side` on `Body`
- Hidden by default: `BedSide_L_Dented`, `BedSide_R_Dented`, `Dmg_Holes`, `Dmg_Soot_Hood`, `Dmg_Soot_Side`, `Door_L_Skin_Dented`, `Door_R_Skin_Dented`, `Fender_FL_Dented`, `Fender_FR_Dented`, `Glass_Door_L_Cracked`, `Glass_Door_R_Cracked`, `Glass_Rear_Cracked`, `Glass_Windshield_Cracked`, `Hood_Dented`, `Mat_Char`, `Muzzle_Flash`, `Roof_Dented`, `Tailgate_Dented`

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

## Raider bike (`raider_bike.glb`)
Small and fast. Weaves between lanes and harasses the driver side. Dies to the handgun or a swerve.

### Moving parts
| Node | Pivot (x, y, z) | How to move it |
|---|---|---|
| `Body` | [0, 0, 0] | rotate about X to lean (positive leans right). The whole bike and both riders are inside it |
| `Fork` | [0.515, 0.92, 0] | rotate about its own Y to steer. Its parent Fork_Axis is the fixed rake; do not animate that. The front wheel, bars, lamp and the rider's hand targets ride in it |
| `Wheel_Front / Wheel_Rear` | [0.7802, 0.3397, 0] | spin about Z |
| `Swingarm` | [-0.22, 0.46, 0] | pivot at the frame, rotate about Z for rear suspension |
| `Pillion_Swing` | [-0.5, 1.47, 0.2] | sits at the pillion's right shoulder. Rotate it to swing: rest (0.55, 0, 0.3), wound back (-0.5, 0.2, 0.75), hit (1.85, -0.5, -0.25) as XYZ Euler. Weapon_Bat, Weapon_Bottle and IK_Pillion_HandR ride in it |

Other pivots (breakable or hinged, at rest): `Exhaust` [-0.2, 0.45, 0.18], `Tank` [0.14, 0.92, 0], `Seat` [-0.5, 0.87, 0], `Fender_Rear` [-0.8, 0.74, 0], `Saddlebag` [-0.62, 0.74, -0.2], `Headlight` [0.6101, 0.9525, 0], `Shield` [0.5122, 1.0946, 0], `Fender_Front` [0.6527, 0.763, 0]

### Breakable parts
| Node | Default states drop it | Centre | Box size |
|---|---|---|---|
| `Saddlebag` | damaged | [-0.64, 0.6623, -0.1864] | [0.3687, 0.368, 0.1852] |
| `Fender_Front` | wrecked | [0.7346, 0.8004, 0] | [0.4392, 0.2922, 0.2] |
| `Seat` | wrecked | [-0.5, 0.8857, 0] | [0.7599, 0.1151, 0.2785] |
| `Exhaust` | wrecked | [-0.3225, 0.5411, 0.1432] | [1.4179, 0.4586, 0.2337] |
| `Headlight` | wrecked | [0.609, 0.9483, 0] | [0.1689, 0.1931, 0.18] |
| `Tank` | never | [0.1424, 0.9386, 0] | [0.6675, 0.3595, 0.3085] |
| `Shield` | never | [0.5289, 1.0967, 0] | [0.1453, 0.1989, 0.3] |
| `Fender_Rear` | never | [-0.7015, 0.5933, 0] | [0.7622, 0.2926, 0.2] |

### Damage-state nodes
- Dented twins: `Tank_Dented` (each beside its `_OK` mesh)
- Glass: none
- Overlays from damaged: `Dmg_Holes`, `Dmg_Holes_Bag`
- Sag when damaged: `Fender_Front` [0.25, 0, 0.12], `Shield` [0.2, 0.15, 0]
- Wreck pose for `Body`: {"y": 0.2, "rx": -1.4}
- Effect nodes: `FX_Smoke_Engine` on `Body`, `FX_Fire_Engine` on `Body`, `FX_Exhaust` on `Body`
- Hidden by default: `Dmg_Holes`, `Dmg_Holes_Bag`, `Mat_Char`, `Tank_Dented`, `Weapon_Bottle`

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
- `b_swing` Attack: bat swing: The pillion winds the spiked bat back over the shoulder and swings it out at the car on the right side.
- `b_throw` Attack: fire bottle: The pillion lobs a burning bottle at the car side. It smashes and flares on the road.
- `b_hit` Getting hit: Handgun rounds land: sparks, the bike wobbles and the riders flinch. After enough hits it goes to the damaged state, then starts over.
- `b_wreck` Wrecking: The killing hit: the riders are thrown, the bike goes down on its side and scrapes to a stop, parts tear off and it burns. Then it resets.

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
| `Body` | [0, 0, 0] | the sprung mass, as on the technical. Axle_Front, Axle_Mid and Axle_Rear stay put |

Other pivots (breakable or hinged, at rest): `Wheel_FR` [2.15, 0.55, 1.05], `Wheel_MR` [-1.55, 0.55, 0.96], `Wheel_ML` [-1.55, 0.55, -0.96], `Wheel_RR` [-2.75, 0.55, 0.96], `Wheel_RL` [-2.75, 0.55, -0.96], `Armor_Hood` [2.5, 2.07, 0], `Armor_Grille` [3.3, 1.56, 0], `Fender_FR` [2.15, 1.3, 1.04], `Fender_FL` [2.15, 1.3, -1.04], `Cage_Windshield` [1.84, 2.42, 0], `Cage_Door_R` [1.05, 2.4, 1.19], `Cage_Door_L` [1.05, 2.4, -1.19], `LightBar` [1.3, 2.94, 0], `Stack_R` [0.18, 1.3, 1.02], `Stack_L` [0.18, 1.3, -1.02], `Box_Wall_R` [-1.7, 1.4, 1.2], `Box_Wall_L` [-1.7, 1.4, -1.2], `Tail_Plate` [-3.6, 1.4, 0], `Skirt_R` [-2.15, 1.28, 1.33], `Skirt_L` [-2.15, 1.28, -1.33], `Ram_Teeth` [4, 1.6, 0]

### Breakable parts
| Node | Default states drop it | Centre | Box size |
|---|---|---|---|
| `LightBar` | damaged | [1.3322, 3.0626, 0] | [0.1077, 0.2651, 1.9] |
| `Ram_Teeth` | damaged | [4.0574, 1.7097, 0] | [0.8901, 0.1823, 2.8235] |
| `Ram` | wrecked | [3.885, 1.015, 0.0024] | [1.4296, 1.59, 3.1273] |
| `Skirt_L` | wrecked | [-2.1732, 0.9009, -1.2983] | [2.5545, 0.8421, 0.2966] |
| `Door_L` | wrecked | [1.115, 1.9892, -1.2828] | [1.44, 1.6816, 0.4745] |
| `Box_Wall_L` | wrecked | [-1.8264, 2.0726, -1.196] | [3.5566, 1.4052, 0.192] |
| `Hood` | wrecked | [2.4988, 1.9968, 0] | [1.5336, 0.2044, 1.7665] |
| `Stack_R` | wrecked | [0.1676, 2.3989, 1.02] | [0.2447, 2.2978, 0.21] |
| `Cage_Windshield` | wrecked | [1.845, 2.41, 0] | [0.0751, 0.87, 2.21] |
| `Fender_FL` | wrecked | [2.2112, 1.3572, -1.04] | [1.6736, 0.7657, 0.4518] |
| `Skirt_R` | never | [-2.173, 0.9025, 1.2575] | [2.5554, 0.845, 0.215] |
| `Door_R` | never | [1.115, 1.9892, 1.3108] | [1.44, 1.6816, 0.4183] |
| `Box_Wall_R` | never | [-1.8264, 2.0726, 1.1978] | [3.5566, 1.4052, 0.1955] |
| `Stack_L` | never | [0.1676, 2.3989, -1.02] | [0.2447, 2.2978, 0.21] |
| `Tail_Plate` | never | [-3.61, 1.9, 0] | [0.05, 1.0431, 2.3] |
| `Fender_FR` | never | [2.2122, 1.3573, 1.04] | [1.6716, 0.7654, 0.4519] |
| `Cage_Door_L` | never | [1.06, 2.39, -1.1935] | [1.2704, 0.8504, 0.0289] |
| `Cage_Door_R` | never | [1.06, 2.39, 1.1965] | [1.2704, 0.8504, 0.0289] |
| `Armor_Grille` | never | [3.31, 1.56, 0] | [0.0836, 0.96, 1.74] |
| `Armor_Hood` | never | [2.4795, 2.0753, -0.047] | [1.2262, 0.0475, 1.6624] |

### Damage-state nodes
- Dented twins: `Hood_Dented`, `Fender_FR_Dented`, `Fender_FL_Dented`, `Door_R_Skin_Dented`, `Door_L_Skin_Dented`, `Skirt_R_Dented`, `Skirt_L_Dented`, `Ram_Blade_R_Dented`, `Ram_Blade_L_Dented` (each beside its `_OK` mesh)
- Glass: `Glass_Windshield_R` (ok / ok / gone), `Glass_Windshield_L` (ok / cracked / gone), `Glass_Rear` (ok / ok / gone), `Glass_Door_R` (ok / gone / gone), `Glass_Door_L` (ok / cracked / gone)
- Overlays from damaged: `Dmg_Holes`, `Dmg_Soot`
- Sag when damaged: `Stack_R` [0.14, 0, 0.1], `Cage_Windshield` [0, 0, -0.07], `Skirt_R` [0.07, 0, 0], `Hood` [0, 0, 0.04], `Armor_Grille` [0, 0, -0.12]
- Wreck pose for `Body`: {"y": -0.2, "rx": -0.04, "rz": -0.035}
- Effect nodes: `FX_Exhaust_R` on `Stack_R`, `FX_Exhaust_L` on `Stack_L`, `FX_Smoke_Radiator` on `Body`, `FX_Fire_Engine` on `Body`, `FX_Fire_Cab` on `Body`, `FX_Fire_Box` on `Body`, `FX_Sparks_Ram` on `Ram`
- Hidden by default: `Dmg_Holes`, `Dmg_Soot`, `Door_L_Skin_Dented`, `Door_R_Skin_Dented`, `Fender_FL_Dented`, `Fender_FR_Dented`, `Glass_Door_L_Cracked`, `Glass_Door_R_Cracked`, `Glass_Rear_Cracked`, `Glass_Windshield_L_Cracked`, `Glass_Windshield_R_Cracked`, `Hood_Dented`, `Mat_Char`, `Ram_Blade_L_Dented`, `Ram_Blade_R_Dented`, `Skirt_L_Dented`, `Skirt_R_Dented`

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

## Rebuilding these files
`tools/enemy_pipeline/` has the exporter. It loads `enemies.html` in headless Chrome, resets each vehicle to OK at rest, merges loose
geometry, indexes it and writes the GLBs, `enemies_rig.json` and this README. See its README.
