# The two leads, full body: `greaser.glb` and `seventies.glb`

Exported from the Dev Tool's People tab (`people.html`, the look Billy approved on Dec 14, 2026) by `tools/people_pipeline/`.
These are the standing, full-body leads for menus, the garage and ragdolls. The seated crew inside the car is a separate job
(the Dev Tool's Car tab, `garage.html`) and is not in these files.

Units: meters, Y up, the character faces +Z, +X is its left. Feet on y = 0. Rest pose: standing, arms
hanging at the sides. Greaser 1.82 m to the top of the pompadour, 70s partner 2.00 m to the top of the afro.

## Nodes
- A `Skeleton3D` with 11 bones (Godot humanoid names): `Hips` (root), `Chest`, `Head`, `LeftUpperArm`, `LeftLowerArm`,
  `RightUpperArm`, `RightLowerArm`, `LeftUpperLeg`, `LeftLowerLeg`, `RightUpperLeg`, `RightLowerLeg`. Left/right are the
  character's own. Bend a limb about its bone's local X axis (positive X on an upper leg lifts it forward; negative X on a lower
  leg bends the knee; positive X on an upper arm raises it forward).
- `Body`: everything that is always there, post-apocalyptic kit included.
- Crew gear, one mesh each, skinned to the same skeleton, so the game shows what the player owns:
  - `Hands_Bare` and `Hands_Gloved`: show exactly one (driving gloves upgrade).
  - `Sunglasses` (sunglasses upgrade).
  - `Handgun_Holstered` (greaser only: the driver's handgun on his right hip). The 70s partner's fallback pistol is under
    his blazer and has no mesh.
- All gear meshes are visible in the file. Hide the ones the player does not own.

## Rigs
`greaser_rig.json` and `seventies_rig.json` are the ragdoll rigs from the People tab's Rig tab, one per character: rest points,
a capsule per bone (bone names as above), joint types and limits, masses for a 76 kg adult and the physics settings the Dev
Tool uses. They match the skeletons here (same rest points). Use them for PhysicalBone3D ragdolls (note N4).

## Look notes
- Materials are matte `StandardMaterial3D`s with base colour, roughness and, where there is one, a texture. Texture repeats
  are baked into the UVs, so no texture transform is needed.
- Vertex colours carry painted detail (faces, lips, stubble, the worn denim fades, whiskers and seams) and multiply the albedo.
  The denim's colours were above 1 in the viewer, so the exporter scaled them into range and brightened the denim texture to
  match.
- Viewer-only, not in the files: the road-grime shader (dust from the boots up) and the cool rim light. Recreate them in Godot
  if wanted (a grime overlay keyed to height, a rim term in a shader or a back light in the menu scene).

## Size
`people_export.json` has the triangle counts per mesh. Greaser: body 48,713, bare hands 2,304, gloved hands 2,864,
sunglasses 84, holstered handgun 216. 70s partner: body 57,365, bare hands 3,904, gloved hands 4,464, sunglasses 1,240.
One surface per material: about 30 draw calls per character. Fine for a menu with one or two of them; too heavy for crowds.
