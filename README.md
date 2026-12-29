# Cross Country Courier: Z (was Road Runner Z): Godot build

## Play it on a Mac
Run the installer Billy was sent once (`bash ~/Downloads/Install-Cross-County-Courier-Z.sh`). It puts
**Play Cross-County Courier Z** on the Desktop. Double-click that launcher from then on: it downloads the
official Godot the first time, pulls the newest build from this repo whenever `build.txt` has changed, and plays.

To open the project in the Godot editor instead: Godot 4.6, Import, pick `project.godot`.

## For whoever updates the game
The launcher only re-downloads when `build.txt` changes, so write a new stamp into it with every update
that should reach the Mac. The Godot version the launcher fetches is pinned in `tools/godot-version.txt`.

## What is here
- `assets/cars/muscle/road_runner_z.glb`: the car from the Dev Tool garage, with every moving, swappable and breakable part as a
  named node, optimized for phones (about 98,900 triangles in the whole file, about 47,400 on a stock build, 4.8 MB).
  `assets/cars/muscle/car_rig.json` lists what starts hidden, the hinge points and the breakable parts. `tools/car_pipeline/`
  rebuilds both from the Dev Tool's garage page. `scripts/car_rig.gd` shows and hides parts to match the save.
- `scripts/cars/`: one file per car with everything the game knows about that car and no other (note N58): its parts and which camera sees them, its
  cargo spots, damage zones, guns, where things are bolted on, the garage's cameras, its pros and cons. `Game.car()` is the file of the car you drive,
  `scripts/cars/cars.gd` the list of all of them. No other script holds a number of a car. How to add one: claude/new-car-playbook.md in the project.
  `scripts/my_cars.gd` has the ones you own and changes between them, `scripts/spots.gd` its cargo spots, `scripts/car_size.gd` how big it is in a run.
- Garage (home): the car in 3D. Drag to spin it. Tap Trunk, Back seat or Hitch to load a job from this
  depot's board. Tap Armor, Gun, Rockets, Engine, Wheels or Crew for parts: 20 slots that each climb on their own (the next
  part needs only the one before it in that slot; warheads and racks also need a launcher). Everything bought stays owned and refits for free; "Parts you own"
  lists it all. Service repairs the car, fills the tank and refills ammo.
  Paint fits any colour or livery you own and shows how to earn the rest.
- Map: the lower 48 with the interstates and 44 household-name depots. Wherever your cargo is going is lit
  in yellow and listed under "Your drops". Tap one, press Drive. If it is too far for one tank the button drives
  the first leg instead (and, inside a 25% margin, offers to risk it). The gas the leg needs is bought as you leave.
- Run: chase camera behind the car, with a dash HUD drawn by `scripts/run_hud.gd`. Drag the see-through steering
  wheel sideways to steer, push it forward to go faster (up to 12% over what the engine cruises at with the wheel in
  the middle, `CFG.run.push_power`) and pull it back to brake. Raiders, the boss and the street racer speed up with you, so
  that alone shakes nobody off; nitrous does. Down the left edge: seat swap, NOS and the rockets (empty sockets until a
  boost and a launcher are bought) and FIRE for the stowed gun; the ring round FIRE is the belt. The eye button bottom right steps
  through three chase cameras. The seat button swaps to the gunner, who looks down the barrel out the passenger
  window: drag the grips to aim without firing, drag anywhere else on the view to aim and fire, or hold FIRE.
  Up top: a speedometer with the gas gauge in its lower gap, a green sign with the destination and miles left, a
  trip line, and a bar with the car's side view (front, doors, rear go yellow, orange, red as they take damage),
  an ammo can and a trailer lamp (green down to red, flashing when the load is nearly gone, dark with no trailer).
  The thin red line under the bar is the car's health. A screen edge glows red when the car is hit from that side.
  On a Mac: mouse drag on the wheel steers, arrow keys or WASD steer, speed up and brake, Space fires, Shift or B boosts,
  R fires a rocket, Tab or G swaps seats, V changes the view, P or Esc pauses.
  The car picture is `assets/cars/muscle/hud_car.json`, traced from the car model by `tools/hud/make_hud_car.py`.
- A trip is one run past every depot on its way. Each depot has an exit lane on the gun side: steer into it to stop there,
  or stay left and drive on (`scripts/run_exits.gd`; the card about the depot ahead is `run_exit_card.gd`). The depot where
  a load is due is always a stop. `run_ramp_drive.gd` films the car coming down the on-ramp and going up the exit, and
  `run_depot.gd` builds the depot at the top of the ramp.
- Regions (`data/regions.json`, `scripts/regions.gd`): danger 1 to 4, what only one region sells, and gates (none yet).
  The bolt-on extras are in `CFG.extras`; `scripts/car_extras.gd` builds them on the car.
- On the road: gas cans, ammo packs and paint cans to drive over; the street race against the roadster
  (`scripts/run_race.gd`); roadblock ambushes (`scripts/run_roadblock.gd`); zombies that grab the trailer; the gunner's
  handgun when the machine gun runs dry; running out of gas and getting towed back.
- In the road (`scripts/run_hazards.gd`, every number in `CFG.hazards`, `scripts/hazards_cfg.gd`): wrecks to steer round (cars on their wheels, side or
  roof, pile-ups, trailers, semis, buses, a helicopter, rockfall, a fallen tree) and small stuff between them. One lane is always free. Red fuel drums in
  front of some clear the way when they are shot, and nothing says so. `run.hazards.blast()` does the same for anything else that blows up. The models
  come from `tools/scenery_pipeline/models_road.py`; `tools/playtest/hazards.tscn` takes a picture of each.
- Rockets (note N57; `scripts/run_rockets.gd`, what can be bought is `CFG.slots.rocket`, `.warhead` and `.rack`, every other number `scripts/rockets_cfg.gd`): four
  launchers bolted under the nose (`scripts/rocket_rig.gd` builds them, the car's file says where they hang), three warheads, three racks. One tap throws everything the
  launcher holds down the lane. It goes off at the first wreck, roadblock, fuel or raider, or a little inside the first zombies, and a yellow ring shows where that is. The
  button is `scripts/run_hud_rocket.gd`. A blast never hurts the car. What anything that blows up looks like is `scripts/run_blast.gd` (`run.blast.boom()`, all of it one draw call).
- Packs (`scripts/run_packs.gd`, `CFG.packs`): 26 to 90 zombies right across the road, only for who has a launcher and a shot for it, smaller on a slow phone. When a blast
  takes many at once five are limp bodies with physics and the rest play recorded falls (`tools/people_pipeline/bake_falls.gd`). `tools/playtest/rockets.tscn` films all of
  this and prints what it costs.
- Damage you can see: every hit lands on a zone of the body (`CFG.damage` in `scripts/game.gd`, the zones are in the car's file). Panels dent, bolt-on
  parts (bumpers, hood, trunk lid, front fenders) tear off and tumble away, welded ones (doors, rear quarters, roof)
  dent and rip but stay on, glass cracks and shatters, and a tired car picks up bullet holes, soot and engine smoke.
  `scripts/car_rig.gd` (`show_damage`) draws it; `scripts/debris.gd` is a part flying off. Service puts it back.
  The gun-side doors are welded shut for the gun rail and never open.
- Raiders (`scripts/run_raiders.gd` runs the event, numbers in `CFG.raiders`): one event at a time comes after the car. What all of them
  share is in `scripts/raider.gd`, each person on one (own health, can be shot off) is a `raider_person.gd`, a body on the road a
  `raider_doll.gd`. Kinds: bikes in packs of 1 to 5 (`raider_pack.gd` picks the plan: side harassment, pincer, ride ahead, tailgate and
  leap, hit and run; `raider_bike.gd` rides; `raider_drops.gd` is caltrops and oil; `raider_boarder.gd` the man on the trunk;
  `bike_wreck.gd` a bike going down), the technical, the flatbed with two riflemen, and the rammer with four moves. Kill the shooters and
  the driver drops back and comes again to ram or kick; kill the driver and it crashes. `scripts/enemy_rig.gd` and `enemy_parts.gd` run
  the models in `assets/enemies/`; `scripts/limb_ik.gd` keeps hands and feet on what they hold.
- Cameras (`Game.cams()`: the list in `CFG.run.cams` with what the car's own file says on top; the eye button, kept in the save by number, so new ones go at the end): three chase cameras and the
  ones that ride on the car (`scripts/run_cams.gd`, entries with `on_car`). Bumper: at the very front, with the fitted front end in
  frame and what you run down hitting the view. Those views draw only the parts of the car they can see (render layers, `CarRig.SEEN`),
  and the HUD marks what is hanging on, beside or coming up behind (`RunHud.threats`). An exit or merge camera takes over by setting
  `run.takeover`.
- The driver's view (the last camera, `"on_car": "cabin"`): the cockpit is the `Cabin_*` nodes of the car file, drawn on their own render
  layer so no other view pays for them. `scripts/run_cabin.gd` (numbers in `CFG.cabin`) runs the needles, the mirror (a small picture of
  the road behind, drawn every second frame, `mirror.every` 0 turns it off), the wipers, blood on the glass, the swinging tags, his head,
  and which cracks, splinters, holes and shutters show. What he does not see is listed in the car's file (`parts.cabin_hides`). Markers for what is behind stand
  over the mirror.
- Guns (`scripts/run_guns.gd`): every gun on the car in a run. Headlight guns are an upgrade (slot `headgun`, T1 to T4, numbers in
  `CFG.slots.headgun` and `CFG.headgun`): one beside the inside edge of each pair of lamps, behind a door in the grille. Hold FIRE and
  the doors fold down, the barrels run out and they fire straight ahead, on the same ammo bar as the main gun. With them fitted the
  gunner turns to the gun side (or behind) whenever something is there and fires forward when nothing is. While you are on the main
  gun the AI driver fires them in short bursts, never below a fifth of the ammo. They are in the headlights, so they outlive the bumper.
  `CarRig.nose_out` runs them out or in; `CarRig.nose_seen` is off in the cameras behind the car, which cannot see them.
- Crew animation (`scripts/crew_rig.gd`, timings in `CFG.crew`): the Dev Tool's Animations moves, driven by the game.
  The driver steers with his hands on the rim, checks his mirrors, punches the boost button, and cranks his window
  down to draw, aim and fire his handgun. The gunner turns to the window with the gun, rides its recoil, and when it
  runs dry draws from his jacket and leans out. Back-seat passengers thrash (captive) or shoot and duck (armed).
  Everyone leans in turns, flinches at hits and braces for the rammer. Hands follow what they hold with two-bone IK.
  The driver and gunner wear the two leads' look from the Dev Tool's People tab (`tools/crew_pipeline`). Each hand has a
  closed and an open shape, bare and gloved: closed round the wheel, the gun grips and a pistol, open on a lap or in the
  air. Driving gloves and sunglasses show on both of them when fitted.
- Garage tabs (`scripts/garage.gd`): Jobs (trunk, back seat, trailer), Customize (upgrades and paint) and Service (fix, fuel,
  reload). Each tab tags only its own spots on the car, in a row above and a row below it with a line to each spot.
- Range rule (`Game.job_reach`): a job can be loaded only if the car can finish it from here. Fuel stops are fine as long as
  they add no more than a quarter to the drive (`CFG.job_detour`). Each job card says how: one tank, which fuel stops, drop
  the trailer first, or out of range. A bigger tank or roof cans cannot come off while a load on board needs them.
- Ads and the remove-ads purchase (`scripts/store.gd`, switch and numbers in `CFG.store`): off by default. "mock" shows
  stand-in ads to try the flow (`-- --store=mock`); "live" uses AdMob and StoreKit 2 on a phone through two plugins that
  are not in this repo. Forced ads only when the garage opens after a run, capped; reward ads only from a button;
  Remove ads and Restore Purchases in the garage's Settings. `docs/ios-release.md` is the hand-off for the App Store.
- Quality pass (Dec 14): the save is written to a temporary file and swapped in, with the save before it kept as
  `save.bak`; a broken or incomplete save is repaired on load instead of starting over. A run pauses by itself when the
  window or app loses focus, and nothing more is lost once a run has ended. The garage shows a worn load or a hurt
  passenger and patches it up for cash (`CFG.cargo_fix_per_point`). Settings has Start over. The run's handling numbers
  moved out of `scripts/run.gd` into `CFG.run`.
- Scenery by region (`scripts/run_scenery.gd`; every colour, prop and density in `scripts/scenery_cfg.gd`, `CFG.scenery`): a run looks
  like the country it crosses. 36 looks, from saguaro desert, Mojave, salt flats and red rock over snowy passes, wheat plains, corn belt,
  rust belt, hardwood hills and red clay pines to bayou, Florida, rain forest, California coast, suburbs, cities and a casino strip. A state has a look
  (`CFG.scenery.states`), every road says which look each stretch has (`biomes` in `data/world.json`), and big towns have
  city and suburbs around them (`metro`, `CFG.scenery.metro_looks`). A change is mixed over a short stretch of road. Each look has several prop
  sets that take turns, big things one at a time (motels, wrecks, water towers), fences and power lines, its own billboards and weather.
  Landmarks and some 200 real rivers stand at their own mile (`landmarks` in `data/world.json`, what each kind is made of: `CFG.scenery.marks`).
  Every depot and exit has its bit of town. Higher danger means more wreckage.
- The land (`scripts/run_land.gd`): hills, cuts with rock walls, banks, rivers with bridges, the highway on legs over swamp and bay, roads crossing
  over, the sea, and the other half of the highway. One draw call. It is level within 15.5 m of the middle of the road; further out ask
  `run.scenery.land.height(x, metre)`.
- Weather (`scripts/run_weather.gd`): rain, snow, blown dust and mist where a look has them, and an hour of the day per trip. One draw call, none in clear air.
- The models and pictures (`assets/scenery`, about 8 MB) are our own work or made from CC0 sources: `assets/scenery/CREDITS.md`, `tools/scenery_pipeline/README.md`.
- Road signs (`scripts/run_signs.gd`, spacing, letter sizes and colours in `CFG.signs`), made to look like the real ones:
  Highway Gothic lettering (the open-source Overpass font, `assets/fonts/`), white on green guide signs with a white edge,
  blue for services and welcomes, black on white for shields and speed limits, mixed-case place names. A route shield with
  the road's number under a heading plate (an original outline in black on white, not the trademarked Interstate shield; a
  plain marker for the Florida Turnpike), speed limit signs, a board of what is ahead with the miles, mile markers with
  stacked digits counting down to the next town, exit signs with an EXIT tab, a gore sign and a ramp peeling off, "Welcome
  to" signs over the road at state lines, and an overhead sign before each town with a blue DEPOT plaque on the last one
  and a junction plaque where the trip changes highway. An exit in `data/world.json` may carry `num` to show its number. State lines and exits are in
  `data/world.json` (see below); the positions are approximate.
- `export_presets.cfg`: the iOS export preset (bundle identifier `com.wabbilly.crosscountrycourierz`; the Team ID is left empty for Billy).
  `assets/app/`: the app icon (default, dark, tinted, and one for the test app) and the launch image, made by `tools/ios/make_icons.py` from the game's own car. It also draws the title screen's logo, `assets/ui/title_logo.png`.
- Sound: `scripts/sfx.gd` plays the recordings in `assets/audio/` (sources and licences: `CREDITS.md` there; how each is made: `tools/audio/`). `scripts/run_sound.gd` runs the engine, wind, tires and the engines of others.
- `assets/vehicles/roadster.glb`: the rival roadster, built by `tools/make_roadster.py`.

## Where things live
- `scripts/game.gd`: every tuning number (`CFG`), the parts catalogue (`CFG.slots`, `CFG.groups`), cargo types, jobs, routes, money, save data.
- `data/world.json`: towns, which ones are depots, the roads between them, the state names and the map outline.
  A road may carry `lines` (state lines: `at`, `from`, `to`), `exits` (`at`, `name`) and `biomes` (the looks along
  it: `at`, `look`, each running to the next one or the end of the road) and `landmarks` (`at`, `name`, `kind`, `side`). Every `at` is in miles from the road's `a`
  town; a trip that drives the road the other way reads them backwards (`Game.trip_track`). A town may carry `metro`: miles of
  city scenery around it. `godot --headless --path . -- --check-world` checks all of it (the trip test runs the same check).
- `scripts/garage.gd`, `map_screen.gd`, `run.gd`: the three screens. `scripts/ui.gd`: shared look.
- `scripts/run_pickups.gd`, `run_race.gd`, `run_roadblock.gd`, `run_raiders.gd`: what happens on the road. `scripts/sfx.gd`: sound.
- `scripts/run_trailer.gd`: the trailer on the hitch, on the road and in the garage. Its models, one for each load, are built in `tools/trailers` (see the README there).
- `scripts/run_scenery.gd`, `run_land.gd`, `run_weather.gd`, `scenery_cfg.gd`: the roadside, the land, the weather and all their numbers. `run_signs.gd`: the signs (`run_shapes.gd` builds their posts and panels).
- Looking at a stretch of road: `godot --path . -- --screen=run --road=FLG:GAL --at=160 --calm` starts a run on that road (town
  codes from `data/world.json`), 160 miles in, with nothing spawning. Add `--shot=/tmp/run.png --stats` for a picture and the draw calls.
- `tools/trip_test.sh`: plays a full trip by script with no screen (garage, load a job, map, drive, arrive) and fails on any error.

## Known limits
- Uses the Compatibility renderer. Nothing here has a GPU to compare renderers on, so it stays on the lighter one
  until it can be timed on a real iPhone. `docs/ios-release.md` says how the test app gets onto one.
- Tested by running it headless on Linux with a software renderer. It has not been run on a Mac or iPhone yet.
- Roadblock wrecks and pickups are placeholder shapes. Exit ramps are strips of asphalt nobody drives on.
- State-line and exit positions were written from memory of the real highways and scaled to the map's miles. They are approximate.
- The sounds are generated and have not been listened to on real speakers yet; volumes are a first guess.
