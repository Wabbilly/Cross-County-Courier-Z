# Cross-County Courier Z (working title, was Road Runner Z): Godot build, first slice

## Play it on a Mac
Run the installer Billy was sent once (`bash ~/Downloads/Install-Cross-County-Courier-Z.sh`). It puts
**Play Cross-County Courier Z** on the Desktop. Double-click that launcher from then on: it downloads the
official Godot the first time, pulls the newest build from this repo whenever `build.txt` has changed, and plays.

To open the project in the Godot editor instead: Godot 4.6, Import, pick `project.godot`.

## For whoever updates the game
The launcher only re-downloads when `build.txt` changes, so write a new stamp into it with every update
that should reach the Mac. The Godot version the launcher fetches is pinned in `tools/godot-version.txt`.

## What is here
- `assets/car/road_runner_z.glb`: the car from the 3D garage prototype, exported with every part as a named
  node (doors, hood, trunk lid, gun carriage, armor steps, engines, crew, cargo). `scripts/car_rig.gd` shows
  and hides parts to match the save.
- Garage (home): the car in 3D. Drag to spin it. Tap Trunk, Back seat or Hitch to load a job from this
  depot's board. Tap Engine, Armor or Gun to upgrade. Service repairs the car and refills ammo.
- Map: the lower 48 with the interstates and 44 household-name depots. Wherever your cargo is going is lit
  in yellow and listed under "Your drops". Tap one, press Drive. Gas for the trip is charged when you leave.
- Run: chase camera behind the car. Drag to steer, hold FIRE for the stowed gun. The seat button swaps to
  the gunner, who looks down the barrel out the passenger window: drag to aim, hold to fire.
  On a Mac: mouse drag steers, arrow keys also steer, Tab or G swaps seats.

## Where things live
- `scripts/game.gd`: every tuning number (`CFG`), cargo types, jobs, routes, money, save data.
- `data/world.json`: towns, which ones are depots, the roads between them, and the map outline.
- `scripts/garage.gd`, `map_screen.gd`, `run.gd`: the three screens. `scripts/ui.gd`: shared look.

## Not ported yet from the web demo
Street race, roadblock ambushes, gas can and ammo pickups, liveries and paint, zombies grabbing the trailer,
the handgun fallback when ammo runs out, sound.

## Known limits
- The car is about 263,000 triangles and 28 MB. Fine on a Mac, too heavy for a phone until it is optimized.
- The project uses the Compatibility renderer for now because that is the one it was tested with.
- Tested by running it headless on Linux with a software renderer. It has not been run on a Mac or iPhone yet.
