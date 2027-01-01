extends Node
# Game state, tuning numbers and save data. Autoloaded as "Game".

var save_name := _save_name()      # "save", or a game kept beside yours, to try something in:  -- --game=pickup --drive=pickup
var SAVE_PATH: String:
    get: return "user://%s.json" % save_name
const SCENERY_LAYERS := {"far": ["none", "mesas", "peaks", "range", "ridges", "hills", "plains", "woods", "conifers", "skyline", "coast", "swamp", "farms", "works"], "clouds": ["scattered", "streaks", "overcast", "evening"]}      # the order of the strips in assets/scenery/far.webp and clouds.webp

# ---- every tuning number in one place
var CFG := {
    "start_cash": 350, "mpg": 22.0, "trailer_burn": 1.25,
    # gas: a leg is safe inside your range; up to risk_factor times your range you may try it and hope for gas cans
    # a job counts as out of range when its fuel stops make the drive more than job_detour times the direct miles
    "job_detour": 1.25,
    "garage_people": true,      # the two leads stand in the garage (about 110,000 triangles between them before level of detail)
    "gas_risk_factor": 1.25, "gas_low_warn": 0.15, "service_low": 0.5,
    # ammo_more: all the ammo there is times this (note N26): the reserve, what a new game starts with, the packs on the road and what a broke player
    # gets. It is worked into ammo_max, pickups.ammo.rounds and broke.ammo once, when the game starts, so everything else just reads those. The price
    # is per round, so a full refill costs as much more. A save keeps its share of a full bar when this changes.
    "ammo_max": 600, "ammo_more": 1.15, "tow_fee": 150, "repair_per_point": 1.5, "wreck_health": 0.6,      # the tow patches a wreck up to this share of full health
    # broke at a depot (less than "cash" in hand): it still sends you out able to fight. Without this one bad wreck was the end:
    # no cash, so no ammo and no repairs, so another wreck. Health is a share of full by the danger tier of that depot's region, ammo is rounds; both only ever top up.
    "broke": {"cash": 50.0, "health": [0.8, 0.8, 1.0, 1.0], "ammo": 400.0},      # (at 60% and 288 rounds the next long trip ended in a wreck about every other time, and debts piled up)
    # dropping a load picked up at another depot: this share of its pay, and at least so many dollars. On the tab if cash is short.
    "drop": {"share": 0.1, "least": 25.0},
    "miles_per_day": 300.0, "late_fee_per_day": 0.15, "late_floor": 0.4,
    "run_sec_per_mile": 0.45, "run_min_sec": 60.0, "run_max_sec": 210.0,
    # how far a job goes at least, by the danger tier of the depot (job_least). 60: Philadelphia and Atlantic City trade. In the easy country, where everybody starts, it stays at 80: with
    # Albuquerque and Santa Fe trading, 65 miles apart, what auto-pick loads there for a new player earned him 30% less a minute
    "job_min_miles": [80.0, 60.0, 60.0, 60.0], "job_max_miles": 900.0, "board_jobs": [5, 7],
    # what pushes the player outward (note N12). long: pay per mile climbs from its normal rate at from_miles up to 1 + extra times that rate at
    # full_miles. tier: pay by the danger tier of the drop; step_up: more for every tier it lies above this depot; homeward: less when it lies below.
    # Every board has one long haul toward a farther region (at least long_min miles if there is one, long_max at most) that this car can finish, and
    # it pays at least "lead" times the best of the rest. special_pay: what only this region or this town ships. same_way: "on your way" and auto-pick call
    # it the same way as long as the drive gets no longer than this many times the miles.
    "jobs": {"long": {"from_miles": 250.0, "full_miles": 1200.0, "extra": 0.5}, "tier": [1.0, 1.12, 1.27, 1.45], "step_up": 0.08, "homeward": 0.9,
        "long_min": 350.0, "long_max": 1400.0, "lead": 1.05, "special_pay": 1.25,
        "same_way": 1.1},
    # extras: bolt-on parts sold in one region only (data/regions.json says where). Never part of a T1 to T4 track, so no tier needs one. Once bought
    # they are yours and go on or off for free at any depot. Each has its own place on the car (scripts/car_extras.gd), so all can be on at once.
    # gives: what it does, as a factor (Game.perk). says: the same in a few words.
    "extras": {
        "skull": {"name": "Cow skull", "cost": 260, "gives": {"bounty": 1.1}, "says": "+10% raider pay"},
        "ducktail": {"name": "Ducktail spoiler", "cost": 380, "gives": {"steer": 1.04}, "says": "+4% lane change speed"},
        "spare": {"name": "Spare wheel", "cost": 320, "gives": {"tow": 0.6}, "says": "-40% tow fee"},
        "horns": {"name": "Longhorn horns", "cost": 420, "gives": {"shake": 1.12}, "says": "+12% shaking zombies off"},
        "flaps": {"name": "Mud flaps", "cost": 340, "gives": {"shoulder": 1.12}, "says": "+12% speed on the shoulder"},
        "toolbox": {"name": "Road toolbox", "cost": 480, "gives": {"repair": 0.88}, "says": "-12% repair cost"},
        "locker": {"name": "Ammo locker", "cost": 460, "gives": {"pickup": 1.35}, "says": "+35% from gas cans and ammo packs"},
        "sidepipes": {"name": "Side pipes", "cost": 620, "gives": {"speed": 1.02}, "says": "+2% top speed"},
        "airhorn": {"name": "Train horn", "cost": 700, "gives": {"crowd": 0.94}, "says": "-6% zombies"},
        "straps": {"name": "Gator straps", "cost": 660, "gives": {"cargo": 1.12}, "says": "+12% cargo toughness"}},
    # loads only one region ships
    "special_jobs": {
        "silver": {"slot": "trunk", "name": "Silver and turquoise"}, "film": {"slot": "trunk", "name": "Film reels", "fragile": true},
        "blood": {"slot": "seat", "name": "Blood supply", "fragile": true}, "cattle": {"slot": "trailer", "name": "Longhorn cattle", "trailer": "Box", "fragile": true},
        "cedar": {"slot": "trailer", "name": "Old cedar logs", "trailer": "Flatbed"}, "seedcorn": {"slot": "trunk", "name": "Seed corn"},
        "amps": {"slot": "seat", "name": "Blues amps", "fragile": true}, "engines": {"slot": "trailer", "name": "V8 blocks", "trailer": "Flatbed"},
        "guard": {"slot": "seat", "name": "Bank guard", "person": "armed"}, "gators": {"slot": "trailer", "name": "Live gators", "trailer": "Box"}},
    # loads only some towns ship ("ships" on a town in data/world.json): one of them is on every board there, beside what the region ships and paid like it
    "town_jobs": {
        "slots": {"slot": "trailer", "name": "Slot machines", "trailer": "Box"}, "chips": {"slot": "trunk", "name": "Casino cash"}, "roller": {"slot": "seat", "name": "High roller", "person": "helpless"}},
    "pay_base": 60.0, "pay_per_mile": {"trailer": 1.15, "trunk": 0.7, "seat": 0.9},
    "fragile_bonus": 1.2, "person_bonus": 1.25, "arrival_restore": 25.0,
    "cargo_fix_per_point": 1.0,      # dollars per point of cargo condition (or passenger health) patched up at a depot
    # ---- parts. Every slot climbs on its own: the next part needs only the one before it in the same slot.
    # Everything you buy stays yours and swaps for free at any depot. Part 0 of each slot is what the car starts with.
    "base_health": 100.0,
    # the pages of Customize; which slots are on each is in the car's file ("upgrades"), and Game.groups() has both
    "groups": [{"id": "armor", "name": "Armor"}, {"id": "gun", "name": "Gun"}, {"id": "rockets", "name": "Rockets"}, {"id": "engine", "name": "Engine"}, {"id": "wheels", "name": "Wheels"}, {"id": "crew", "name": "Crew"}],
    "slots": {
        "front": {"name": "Front end", "short": "Front", "what": "Takes the hit when you ram something. Less damage to the car per zombie or wreck.", "parts": [
            {"name": "Stock chrome bumper", "cost": 0, "ram": 1.0, "health": 0},
            {"name": "T1 · Rusted I-beam and ram bars", "cost": 180, "ram": 0.8, "health": 10},
            {"name": "T2 · Fabricated push bar", "cost": 420, "ram": 0.62, "health": 20},
            {"name": "T3 · Spiked plow", "cost": 1200, "ram": 0.45, "health": 30},
            {"name": "T4 · Machined ram", "cost": 2700, "ram": 0.3, "health": 40}]},
        "plate": {"name": "Body plating", "short": "Plating", "what": "More health.", "parts": [
            {"name": "Stock bare doors", "cost": 0, "health": 0},
            {"name": "T1 · Rusted plates with cross braces", "cost": 220, "health": 30},
            {"name": "T2 · Welded steel plates", "cost": 480, "health": 60},
            {"name": "T3 · Riveted armor panels", "cost": 1250, "health": 95},
            {"name": "T4 · Composite armor", "cost": 2900, "health": 130}]},
        "win": {"name": "Window guards", "short": "Windows", "what": "Zombies hanging on the car do less damage.", "parts": [
            {"name": "Stock bare glass", "cost": 0, "grab": 1.0},
            {"name": "T1 · Chain-link over the windows", "cost": 150, "grab": 0.82},
            {"name": "T2 · Mesh guards", "cost": 360, "grab": 0.66},
            {"name": "T3 · Slatted shutters", "cost": 1000, "grab": 0.5},
            {"name": "T4 · Ballistic glass", "cost": 2250, "grab": 0.36}]},
        "roof": {"name": "Roof", "short": "Roof", "what": "A little health, and a rack of gas cans that adds range.", "parts": [
            {"name": "Stock bare roof", "cost": 0, "health": 0, "cans_gal": 0.0},
            {"name": "T1 · Barbed wire, one small can", "cost": 160, "health": 8, "cans_gal": 2.0},
            {"name": "T2 · Roll cage, two small cans", "cost": 380, "health": 16, "cans_gal": 4.0},
            {"name": "T3 · Cage and roof plate, one jerry can", "cost": 1050, "health": 26, "cans_gal": 5.0},
            {"name": "T4 · Tactical rack, two jerry cans", "cost": 2350, "health": 36, "cans_gal": 10.0}]},
        "gun": {"name": "Machine gun", "short": "Gun", "what": "Damage per round. The big ones kick harder.", "parts": [
            {"name": "T1 · Salvaged .30 cal", "cost": 0, "damage": 14.0, "kick": 1.0, "wide": 0.85},
            {"name": "T2 · Rebuilt .30 cal", "cost": 350, "damage": 17.0, "kick": 1.15, "wide": 1.0},
            {"name": "T3 · Heavy-barrel .50", "cost": 1100, "damage": 21.0, "kick": 1.6, "wide": 1.45},
            {"name": "T4 · Twin-feed .50", "cost": 2700, "damage": 26.0, "kick": 1.85, "wide": 1.7}]},
        "ammo": {"name": "Ammo type", "short": "Ammo", "what": "Multiplies the gun's damage, and the dear ones do something extra.", "parts": [
            {"name": "Ball", "cost": 0, "mult": 1.0, "tracer": "ffd27a"},
            {"name": "Armor piercing", "cost": 280, "mult": 1.2, "tracer": "e8f4ff", "through": 1},
            {"name": "Incendiary", "cost": 900, "mult": 1.4, "tracer": "ff7a2c", "burn": 0.5},
            {"name": "Explosive tip", "cost": 2150, "mult": 1.65, "tracer": "ff4a35", "splash": 0.3}]},
        "sight": {"name": "Sight", "short": "Sight", "what": "The gunner hits more often and reaches further.", "parts": [
            {"name": "Iron sights", "cost": 0, "hit": 0.75, "range": 30.0},
            {"name": "Ring sight", "cost": 200, "hit": 0.82, "range": 34.0},
            {"name": "Reflector sight", "cost": 700, "hit": 0.9, "range": 38.0},
            {"name": "Scope", "cost": 1700, "hit": 0.96, "range": 42.0}]},
        "belt": {"name": "Ammo capacity", "short": "Belt", "what": "Rounds before the gun has to cool.", "parts": [
            {"name": "Short belt", "cost": 0, "capacity": 40},
            {"name": "Long belt", "cost": 300, "capacity": 65},
            {"name": "Ammo can feed", "cost": 1000, "capacity": 95},
            {"name": "Twin can feed", "cost": 2150, "capacity": 130}]},
        # damage is per shot, rate is shots a second (one side after the other), rounds is what a shot takes out of the ammo bar,
        # range in metres from the bumper, through = how many more a round goes on to hit
        "headgun": {"name": "Headlight guns", "short": "Nose", "what": "Two guns beside the headlights that the driver fires straight ahead. They share the gun's ammo, and leave the gunner free to cover the side.", "parts": [
            {"name": "None", "cost": 0, "damage": 0.0, "rate": 1.0, "rounds": 0, "range": 0.0, "through": 0, "tracer": "ffd27a"},
            {"name": "T1 · Pipe guns", "cost": 260, "damage": 7.0, "rate": 8.0, "rounds": 1, "range": 34.0, "through": 0, "tracer": "e8b060"},
            {"name": "T2 · Jacketed .30s", "cost": 540, "damage": 9.0, "rate": 9.5, "rounds": 1, "range": 38.0, "through": 0, "tracer": "ffd27a"},
            {"name": "T3 · Heavy .50s", "cost": 1400, "damage": 16.0, "rate": 9.0, "rounds": 1, "range": 42.0, "through": 1, "tracer": "ffb84a"},
            {"name": "T4 · Twin .50s", "cost": 3050, "damage": 24.0, "rate": 8.0, "rounds": 2, "range": 46.0, "through": 2, "tracer": "ff8a3c"}]},
        # a shot = everything the launcher throws at once (one tube or two). blast in metres from the middle, apart = between two that land side by side, price = one shot at an average depot
        "rocket": {"name": "Rocket launcher", "short": "Launcher", "what": "Fires straight ahead from under the nose.", "parts": [
            {"name": "None", "cost": 0, "tubes": 0, "big": false, "blast": 0.0, "damage": 0.0, "reload": 1.0, "apart": 0.0, "price": 0.0},
            {"name": "T1 · Stovepipe", "cost": 320, "tubes": 1, "big": false, "blast": 5.0, "damage": 160.0, "reload": 5.0, "apart": 0.0, "price": 10.0},
            {"name": "T2 · Twin stovepipes", "cost": 680, "tubes": 2, "big": false, "blast": 5.0, "damage": 160.0, "reload": 5.0, "apart": 3.7, "price": 15.0},
            {"name": "T3 · Big bore", "cost": 1750, "tubes": 1, "big": true, "blast": 8.0, "damage": 420.0, "reload": 7.0, "apart": 0.0, "price": 20.0},
            {"name": "T4 · Twin big bore", "cost": 3600, "tubes": 2, "big": true, "blast": 8.0, "damage": 420.0, "reload": 7.0, "apart": 3.7, "price": 30.0}]},
        "warhead": {"name": "Warhead", "short": "Warhead", "what": "Blast size and damage. The two dear ones do more than that.", "parts": [
            {"name": "Black powder", "cost": 0, "wide": 1.0, "hard": 1.0},
            {"name": "Frag case", "cost": 300, "wide": 1.2, "hard": 1.15},
            {"name": "Thermite", "cost": 1000, "wide": 1.3, "hard": 1.35, "burn": 3.0},
            {"name": "Fuel-air", "cost": 2350, "wide": 1.5, "hard": 1.6, "burn": 3.0, "shock": true}]},
        "rack": {"name": "Rocket rack", "short": "Rack", "what": "How many shots you carry.", "parts": [
            {"name": "Loose pair", "cost": 0, "shots": 2},
            {"name": "Ammo crate", "cost": 250, "shots": 4},
            {"name": "Side rack", "cost": 850, "shots": 6},
            {"name": "Trunk magazine", "cost": 2000, "shots": 8}]},
        "engine": {"name": "Engine", "short": "Engine", "what": "Top speed.", "parts": [
            {"name": "T1 · Tired 383", "cost": 0, "speed": 1.0},
            {"name": "T2 · Rebuilt 440", "cost": 350, "speed": 1.08},
            {"name": "T3 · Tri-carb 440", "cost": 1100, "speed": 1.16},
            {"name": "T4 · Supercharged big block", "cost": 2700, "speed": 1.25}]},
        "boost": {"name": "Boost button", "short": "Boost", "what": "A burst of speed on a button, then a wait.", "parts": [
            {"name": "No boost", "cost": 0, "power": 0.0, "seconds": 0.0, "cooldown": 0.0},
            {"name": "Nitrous shot", "cost": 300, "power": 0.28, "seconds": 2.5, "cooldown": 22.0},
            {"name": "Two-stage nitrous", "cost": 1000, "power": 0.34, "seconds": 3.5, "cooldown": 18.0},
            {"name": "Big bottle", "cost": 2350, "power": 0.4, "seconds": 4.5, "cooldown": 14.0}]},
        "trans": {"name": "Transmission", "short": "Gearbox", "what": "How fast you get back up to speed after a hit.", "parts": [
            {"name": "3-speed automatic", "cost": 0, "accel": 0.5},
            {"name": "4-speed manual", "cost": 260, "accel": 0.66},
            {"name": "Close-ratio 4-speed", "cost": 850, "accel": 0.84},
            {"name": "Race 5-speed", "cost": 2000, "accel": 1.05}]},
        "wheels": {"name": "Wheels", "short": "Wheels", "what": "Quicker lane changes. Pick a stance below for the trade-off.", "parts": [
            {"name": "Steelies", "cost": 0, "steer": 1.0},
            {"name": "Five-spoke mags", "cost": 240, "steer": 1.1},
            {"name": "Beadlocks", "cost": 850, "steer": 1.2}]},
        "tank": {"name": "Gas tank", "short": "Gas tank", "what": "More range on a fill.", "parts": [
            {"name": "Stock tank", "cost": 0, "gallons": 20.0},
            {"name": "Bigger tank with racing cap", "cost": 300, "gallons": 26.0},
            {"name": "Fuel cell", "cost": 1150, "gallons": 32.0}]},
        # only on a car that lists it ("only" in its file). bend = the share of a bend's push that is left
        "wing": {"name": "Wing", "short": "Wing", "what": "Holds the tail down: a bend pushes you out less, and you change lanes quicker.", "parts": [
            {"name": "No wing", "cost": 0, "steer": 1.0, "bend": 1.0},
            {"name": "Road sign", "cost": 120, "steer": 1.04, "bend": 0.85},
            {"name": "Brushed steel", "cost": 300, "steer": 1.08, "bend": 0.75},
            {"name": "Riveted plate", "cost": 850, "steer": 1.12, "bend": 0.65},
            {"name": "Twin blades", "cost": 2000, "steer": 1.16, "bend": 0.55}]},
        "handgun": {"name": "Driver's handgun", "short": "Handgun", "what": "The driver shoots small ones on his side by himself.", "parts": [
            {"name": "None", "cost": 0, "on": false}, {"name": "Handgun", "cost": 150, "on": true}]},
        "gloves": {"name": "Driving gloves", "short": "Gloves", "what": "Sharper steering and harder shakes.", "parts": [
            {"name": "Bare hands", "cost": 0, "steer": 1.0, "shake": 1.0}, {"name": "Driving gloves", "cost": 120, "steer": 1.08, "shake": 1.2}]},
        "shades": {"name": "Sunglasses", "short": "Shades", "what": "The crew's handguns and the AI gunner hit more often.", "parts": [
            {"name": "None", "cost": 0, "aim": 0.0}, {"name": "Sunglasses", "cost": 180, "aim": 0.08}]}},
    # the run
    "world_speed": 30.0, "max_lateral": 11.0, "swerve_speed": 7.0, "shake_power": 2.4,
    "small_rate": 0.38, "big_rate": 0.11,
    "small": {"hp": 20.0, "speed": 5.0, "grab_dps": 0.38, "grip": 1.0, "hit": 1.5},
    "big": {"hp": 150.0, "speed": 3.2, "grab_dps": 2.5, "grip": 2.4, "hit": 12.0},
    # zombies scale with the car (Billy, Dec 14: "slightly" tougher, but more of them). How far the car is upgraded is the
    # share of all upgrades owned (Game.upgrade_share, 0 on a new car, 1 with everything bought). Each pair is the value on a
    # new car and on a car with everything: "count" multiplies how often zombies come (and roadblock crowds), "tough"
    # multiplies their health, the damage they do hanging on and the hit from running one down.
    # "hurt" multiplies everything that hits the car outside a boss fight, raiders and wrecks too, by how much armor is on it (armor_share): without it a car
    # with three times the health hardly felt a run. "big_hit" is on top of that for running a big one down, by how tough the front is: the front already takes
    # most of any hit off, and a big one is what FIRE and a good swerve are for. Armor still always pays: a hit takes a smaller share of a tougher car.
    "threat": {"count": [1.0, 1.8], "tough": [1.0, 1.25], "big_hit": [1.0, 1.9], "hurt": [1.0, 2.1]},
    # danger tiers (data/regions.json, scripts/regions.gd): what tier 1 to 4 does to zombies, on top of "threat". The two together never
    # go past "most", or a car with everything in a top region would meet a crowd nobody gets through. Raiders: raiders.tier. Pay: jobs.
    "danger": {"count": [1.0, 1.1, 1.22, 1.38], "tough": [1.0, 1.04, 1.09, 1.16], "most": {"count": 2.3, "tough": 1.45}},
    # how the car and the crew handle in a run (scripts/run.gd)
    "run": {
        "steer_drag": 0.045,           # metres of lane change per pixel the wheel is dragged sideways
        "brake_min": 0.45, "brake_rate": 1.6,      # the wheel pulled all the way back: share of speed held, and speed lost per second getting there
        "push_power": 0.12, "push_secs": 0.7, "push_ease": 0.4,      # the wheel pushed all the way forward: share of the engine's top speed that adds (nitrous comes on top), seconds until it is there, and until it is gone again
        # chase cameras the eye button steps through: height, how far behind, where it looks (height, distance ahead), field of view
        "cam_far": 760.0,              # metres: nothing is drawn beyond this (the haze is complete before it, CFG.scenery.see_ahead)
        "cams": [      # near: metres in front of the lens where the picture begins
            {"name": "Chase", "y": 5.4, "back": 10.5, "look_y": -2.4, "look_z": -16.0, "fov": 54.0, "near": 0.5},
            {"name": "Close", "y": 3.3, "back": 7.4, "look_y": -1.4, "look_z": -16.0, "fov": 58.0, "near": 0.4},
            {"name": "High", "y": 9.5, "back": 13.5, "look_y": -6.5, "look_z": -14.0, "fov": 54.0, "near": 0.5},
            # cameras that ride on the car (scripts/run_cams.gd): where they sit and look is in the car's file ("cams"). New ones go at the end: the save remembers the number.
            # sway: share of the car's own turning, diving and leaning it takes part in. into: how far it looks into a bend
            {"name": "Bumper", "on_car": "nose", "near": 0.15, "sway": 0.7, "into": 0.6},
            # jolt: share of a hit's shake that moves the camera from its place (from his seat a full one would put his head through the roof)
            # cabin: how muffled the world outside is (scripts/run_sound.gd)
            {"name": "Driver", "on_car": "cabin", "near": 0.03, "fov": 58.0, "tall": 74.0, "jolt": 0.12, "sway": 0.75, "into": 0.5, "cabin": 0.8}],
        "steer_keys": 12.0,            # the same on the arrow keys, metres a second
        "steer_spring": 9.0,           # how hard the car chases the spot you steered to
        "grip": 85.0, "grip_shoulder": 0.55, "grip_towing": 0.8,      # sideways pull of the tires, m/s2, times what wheels, gloves and stance add; share left on the shoulder and with a trailer
        "throw": 0.13,                 # changing direction this hard (m/s2 times this) counts like moving sideways that fast: for shaking zombies off and for hurting the load
        "bend_pull": 0.24,             # how hard a bend pulls the car wide (share of the real sideways force, as metres a second the car drifts)
        "bend_wheel": 110.0,           # how far the wheel is turned to follow a bend
        "look_into": 55.0, "look_share": 0.3,      # the chase camera looks this many metres up the road, and follows this share of the bend there
        "creep": 1.0, "turn_in": 0.6,  # top sideways speed is at most creep + this share of the road speed: a car that barely rolls cannot jump a lane
        "ai_lateral": 10.0,            # top sideways speed of the AI driver, m/s
        "ai_ram": 0.65,                # you on the gun: running a big one down costs this share, since it was not you who steered into it
        "aim_drag": [0.006, 0.004],    # gunner aim per pixel dragged, radians: sideways, up
        "grab_drag": {"small": 0.05, "big": 0.1, "trailer": 0.04, "max": 0.45},      # share of top speed lost per zombie hanging on
        "max_grabs": 8,                # zombies that fit on the car at once
        "slow_down": 0.8, "coast_down": 0.22,      # speed lost per second: easing off after a hit; rolling to a stop out of gas
        "boost_accel": 2.2,            # pickup is this many times quicker while the boost burns
        "swerve_cargo": {"fragile": 4.0, "person": 3.0},      # condition lost per second of hard swerving, once sway_free is used up
        "sway_free": 0.9, "sway_calm": 0.8, "sway_max": 1.4,      # seconds of swerving that cost nothing; how fast calm driving wins them back; the most that counts
        "ram_keep": {"small": 0.94, "big": 0.55},  # share of speed kept after running one down
        "big_ram_cargo": 10.0,         # jolt to fragile cargo and passengers from running down a big one
        "spawn_ramp": 0.5,             # zombies come this much thicker by the end of a run
        "small_from": {"L": 0.36, "R": 0.36, "F": 0.16},      # where small ones come from; the rest come from behind
        "front_walk": 0.45,            # one ahead comes at the car at no less than this share of its walk, however fast the car is
        "big_front": 0.7,              # share of big ones that come from the front; the rest come from the gun side
        "run_speed": 13.0,             # how fast a zombie sprints over the ground, m/s: only a slow car can be caught from behind
        "lunge_reach": 2.8,            # a small one in front jumps for the car's side from this far off its centre line (metres); in the car's path it is run over
        "ram_power": 110.0, "ram_weak": 0.2, "ram_slow": 0.4,      # what running a big one down takes off it at full speed on a stock bumper; share of its hit a nearly dead one still deals; share of any ram at walking pace
        "big_commit": 14.0,            # a big one stops following the car this many metres out
        "ai_shake_after": 1.2,         # you on the gun: the AI driver throws off whatever has hung on this long, seconds
        "cam_ceiling": 9.6,            # no camera goes higher than this, however far it is pulled back: the roads that cross over the highway begin at 10.2 metres
        "tow_camera": 5.0,             # the chase camera pulls back this far with a trailer on, so the car is not hidden behind it
        "ai_gunner_reach": 0.6,        # the AI gunner opens fire inside this share of the gun's reach
        "grabber_first": 8.0,          # the AI gunner treats a zombie that is hanging on as this many metres closer
        "belt_rest": 0.6, "belt_recover": 0.3,     # a belt that is not cooling wins back this share a second after this long without firing
        "end_wait": {"wreck": 1.6, "arrive": 1.2, "gas": 4.0, "quit": 1.8}},      # seconds between the end of a run and its summary
    # losing the car (scripts/run_wreck.gd): a picture only. secs: until the summary; a tap skips it after skip_after. At roll_from of full speed or more it rolls
    # this often ("rolls"), else it spins; with a trailer on it folds up against it. Angles in degrees. over: how far it goes over (270 = on its side, 180 = on the roof, 360 = back on its wheels)
    "wreck": {"secs": 2.9, "skip_after": 0.35, "roll_from": 0.6, "rolls": 0.6, "over": [180.0, 180.0, 270.0, 360.0], "broadside": 78.0, "trip": 0.42, "roll_secs": 1.45,
        "spin": [190.0, 340.0], "spin_secs": 1.9, "fold": 58.0, "slide": 4.5, "edge": 8.2, "hop": 0.55, "parts": 6,
        "cam": [3.4, 3.1, 8.6], "cam_secs": 0.7, "fov": 54.0, "cut_near": 5.0, "cam_tow": [1.0, 1.6, 4.0]},      # the camera: aside of the car, up, behind; and how much further with a trailer
    # how the car and the camera move, and what the tires throw up (scripts/car_feel.gd). None of it changes the rules.
    "feel": {
        "stiff": 95.0, "damp": 9.0,    # the body's springs: higher stiff = quicker, higher damp = fewer wobbles
        "roll": 0.0017, "roll_max": 0.085, "pitch": 0.0016, "pitch_max": 0.05,      # lean and dive, radians per m/s2, and their limits
        "bend": 1.6,                   # how much it leans while it is held in a bend
        "yaw": 0.62, "yaw_lead": 0.0012, "yaw_max": 0.3, "yaw_quick": 13.0,      # how far the nose turns into a lane change, how much it leads, limit, how fast
        "bump": {"road": 0.02, "shoulder": 0.07},      # metres the body rides up and down
        "cam": {"follow": 6.5, "tilt": 0.0035, "tilt_bend": 9.0, "fov_speed": 9.0, "fov_push": 2.5, "fov_boost": 11.0, "back": 0.035},      # how closely the camera follows sideways, its tilt, degrees the view narrows when slow and widens with the wheel pushed forward and on nitrous, how far it drops back or closes in
        "shake": 1.0, "shake_speed": 11.0, "calm_down": 1.7,      # strength (0 = none), how fast it jitters, how much dies away a second. The switch is settings.shake in the save
        "knock": {"mine": 0.95, "ram": 0.3, "ram_big": 0.75, "roadblock": 0.9, "wreckage": 0.85, "junk": 0.14, "rear": 0.75, "shove": 0.45, "fire": 0.5, "gunfire": 0.16, "boost": 0.35, "mg": 0.055, "headgun": 0.016, "rocket": 0.3, "rocket_big": 0.45},      # how hard each thing shakes the picture, 0..1
        "rumble": {"boost": 0.05, "shoulder": 0.06},      # steady shake
        "buzz_from": 0.3,              # knocks this hard also buzz the phone (settings.vibrate in the save)
        "dust": {"amount": 60}, "smoke": {"amount": 46}, "skid": {"count": 120, "dark": 0.5}, "streaks": 26},
    # curves and hills (scripts/run_bend.gd). They bend the picture, not the rules: lanes, distances and hits work as on a straight road.
    "road_shape": {
        "first_after": 90.0, "last_before": 130.0,      # metres left straight after the start and before the depot
        "bend": {"long": [170.0, 340.0], "gap": [30.0, 190.0], "radius": [250.0, 460.0], "most": 0.48, "back": 0.75},      # a bend's length, the straight after it, its radius at strength 1 (metres); the furthest the road turns from where it started (radians); how often the next one goes the other way
        "hill": {"long": [140.0, 300.0], "gap": [0.0, 120.0], "radius": [480.0, 850.0], "most": 0.11, "back": 0.85},      # the same for rises and dips; most is how steep it gets (0.11 = 11%)
        "relief": 4.0,                 # how strongly slopes catch the light (1 = real)
        # strength of [bends, hills] by the look of the country; 0 = straight or flat
        "looks": {"mountain": [1.15, 1.25], "high_pass": [1.15, 1.2], "smoky": [1.15, 1.15], "columbia": [1.0, 0.8], "ponderosa": [1.0, 1.0], "north": [1.0, 0.95], "northwoods": [0.75, 0.6], "pines": [0.8, 0.75], "golden": [0.9, 1.1], "hill_country": [0.9, 1.0], "red_rock": [0.8, 0.9], "badlands": [0.8, 0.95], "bigsky": [0.75, 0.8],
            "lowcountry": [0.6, 0.2], "florida": [0.55, 0.2], "petro": [0.55, 0.25], "suburbs": [0.75, 0.6], "sunbelt": [0.7, 0.45], "strip": [0.6, 0.4], "valley": [0.45, 0.25], "dry_lake": [0.2, 0.1], "high_plains": [0.55, 0.7], "scrub": [0.6, 0.6], "mojave": [0.65, 0.75], "rust": [0.7, 0.55], "forest": [1.0, 1.0], "woods": [0.95, 0.9], "coast": [0.95, 0.55], "high_desert": [0.8, 0.85], "desert": [0.7, 0.6], "city": [0.75, 0.5], "farm": [0.6, 0.6], "swamp": [0.55, 0.2], "plains": [0.45, 0.4], "pine_barrens": [0.6, 0.3], "back_bay": [0.5, 0.12], "boardwalk": [0.5, 0.1], "other": [0.7, 0.6]}},
    # marker posts beside the road (scripts/run_road.gd)
    "road_dressing": {"posts": 44, "post_gap": 12.0, "post_out": 1.7, "post": "dedacb", "reflector": "ffb43c"},
    # headlight guns (scripts/run_guns.gd); what each tier does is in slots.headgun
    "headgun": {"deploy": 0.28, "linger": 1.2,      # seconds for the doors to open and the barrels to run out, and how long they stay out after the last shot
        "aim": 1.0,                # metres beside the car's width they will still turn a round onto
        "hit": 0.88, "through_keep": 0.7,      # share of rounds that go where they are aimed; what is left of a round after each one it went through
        "ai": {"floor": 0.2, "reach": 28.0, "burst": 0.6, "wait": 0.8}},      # you on the main gun: the AI driver fires bursts (seconds, and the wait between) at what is in his lane this close, never below this share of the ammo
    # the gunner's two views and the camera's way to him are in the car's file ("gunner", scripts/run_gunview.gd)
    "gun_cam_change": 0.3,             # seconds from one of his views to the other
    "gun_rate": 11.0, "gun_cooldown": 2.6, "stowed_range_mult": 1.6,
    # the dash HUD (scripts/run_hud.gd): pixels of pull for full brake and of push for flat out, how far the thumb may drift either way and still
    # be in the middle, when the ammo can and the trailer lamp start to flash,
    # and the cargo conditions (percent) at which the HUD says the trunk or back-seat load is getting hurt
    # and how long (seconds) a screen edge glows red after a hit from that side, and blood stays on the bumper camera
    "hud": {"brake_pull": 70.0, "push_reach": 70.0, "wheel_rest": 10.0, "ammo_low": 0.2, "trailer_flash": 15.0, "cargo_warn": [75.0, 50.0, 25.0], "hit_glow": 0.45, "splat": 1.5},
    "handgun_damage": 8.0, "handgun_rate": 1.1, "handgun_range": 11.0, "handgun_hit": 0.8,
    # things lying on the road. rate = how many per minute of driving on average
    "pickups": {
        "gas": {"rate": 1.1, "gallons": 2.5}, "ammo": {"rate": 0.9, "rounds": 90}, "paint": {"rate": 0.35},
        "reach": 1.5, "first_after": 6.0},
    # zombies hanging on the trailer hurt what it carries instead of the car
    # How zombies look, move and fall (scripts/zombie_crowd.gd). Their colours are in data/zombies.json, made in the Dev Tool's People tab.
    "zombies": {
        "ragdolls": 10,                # limp bodies at once, zombies and raiders together; the oldest is used again when there are more
        "lod": [6.5, 32.0, 55.0],      # metres from the camera: full detail up to the first, middle up to the second, coarse up to the third, coarser still after that
        "many": {"from": 24, "full": 70, "lod": 18.0},      # with more than so many about (a pack, note N57) the middle one only reaches so far, all the way at "full", and shadows are thrown by the coarsest
        # bodies that play a recorded fall instead of being physics: when a blast takes many (scripts/zombie_crowd.gd, blown). real = so many at most are ragdolls all the same, and only this near;
        # hard = how hard it throws them, in the middle and at its edge; from = one shot down further off than this plays one too when every ragdoll is in use; lies = seconds until it sinks away
        "flung": {"real": 5, "near": 30.0, "hard": [1.25, 0.7], "blood": 60, "from": 18.0, "lies": 7.0},
        "shadow_far": 45.0,
        "lift": 1.45,                  # how much brighter than their palette, so they stand out from the road
        "blend": 0.16,                 # seconds from one move into the next
        "pace": {"small": 4.2, "big": 3.6},      # faster than this over the ground (m/s) they run, and their legs speed up with it
        "hang": {"hold": 1.25, "trail": 0.75, "up": -0.3, "big_up": -0.55},      # hanging on: height of the hands, how far the legs trail (radians), how far the body is let down
        "over_roof": 0.45,             # share of small ones hit square on that go over the car instead of off to the side
        "fall": 2.6, "throw_up": 1.0, "throw_on": 1.0,      # how hard bodies drop (times real gravity: on a small screen real gravity reads as floating), and how hard a hit throws them up and along
        "grip": 0.75, "bounce": 0.06, "stiff": 0.5, "wind": 30.0,      # ragdolls: how the road holds and bounces them, how much their joints resist, how hard the wind pulls them off the roof
        "settle": 1.2, "gone_behind": 34.0,      # seconds lying still before one sinks away; metres behind the car where it is dropped
        "blood": 90,                   # drops in the air and on the road at once
        "odds": {"shirtless": 0.12, "torn_sleeve": 0.35, "shorts": 0.18, "stump": 0.09, "wound": 0.36, "hair": {"HairThin": 0.4, "HairLong": 0.25, "Cap": 0.15, "bald": 0.2}}},
    "trailer_grab_dps": {"small": 0.5, "big": 1.6}, "trailer_max_grabs": 3,
    # out of machine gun ammo: the gunner fires a handgun out the passenger window
    "gunner_handgun": {"damage": 9.0, "rate": 1.6, "range": 13.0, "hit_chance": 0.8},
    "back_seat_gun": {"damage": 8.0, "rate": 0.9, "range": 10.0, "hit_chance": 0.7},
    # road events. each is rolled once per run; "at" is how far into the run it starts (0..1)
    # ---- shooting. Guns and ammo are in slots: kick = how hard a gun shoves, wide = how thick its tracers are; ammo: tracer = their colour,
    # through = how many more a round goes on to hit, burn = share of a round's damage a second while the target burns, splash = share that those beside it take.
    # how fine the 3D picture is drawn (scripts/quality.gd). levels: share of the screen's own pixels each way, and smoothed edges or not. guess: from this iPhone
    # generation on ("iPhone17,2" is 17), start at this level. A window of so many seconds is slow when more than late_share of its frames took over late_ms; so many
    # slow windows in a row go one level down. A run with at least "enough" frames looked at and fewer than clean_share of them late is a good one: after one of those (after
    # a try that failed 2, 4, wait_most) it goes a level up. grace: the first seconds of driving in a session do not count. settle: frames left out after a change.
    # v: raise it when a kept level says nothing any more, because a run costs something else than it did (2: the ground is drawn on phones since Dec 26)
    "quality": {"levels": [{"scale": 1.0, "smooth": true}, {"scale": 0.85, "smooth": true}, {"scale": 0.7, "smooth": true}, {"scale": 0.6, "smooth": true}, {"scale": 0.5, "smooth": true}, {"scale": 0.5, "smooth": false}],
        "guess": {"iPhone": [[16, 0], [15, 1], [14, 2], [13, 3], [12, 3], [11, 4]],
            # newest first: A17 Pro and M4 on, then A16, M3, M2, A15, the tenth iPad (A14), M1, A14, A13, A12, A12X. Before that it is an A10. (More picture to fill than on a phone with the same chip)
            "iPad": [[16, 1, 0], [15, 7, 2], [15, 1, 0], [14, 3, 0], [14, 1, 2], [13, 18, 3], [13, 4, 1], [13, 1, 3], [12, 1, 4], [11, 1, 5], [8, 1, 3]]}, "window": 2.5, "windows": 2, "late_ms": 19.5, "late_share": 0.2, "ignore_ms": 250.0, "settle": 90, "grace": 20.0, "clean_share": 0.03, "enough": 900, "wait_most": 8, "v": 2},
    # getting every kind of surface ready while a run loads (scripts/run_warm.gd): frames they are drawn behind the cover, its colour, and files that only load when something happens
    "warm": {"frames": 3, "cover": "121315", "buzz": [1, 0.01],
        # read before the first run (scripts/read_ahead.gd). pics: at the launch. The rest in the menus: seconds until it starts, between two files, and after a finger was on the screen
        "ahead": {"first": 1.0, "every": 0.12, "quiet": 0.5, "pics": ["ground", "road", "clouds", "far", "solid", "leaf"]},
        # everything a run shows is drawn once before the first one, on a stage nobody sees (scripts/draw_ahead.gd), and the garage before it opens (draw_garage.gd). on: false = as until Dec 28.
        # at_logo: so many kinds of surface in one picture while the intro's logo stands still, before the title comes. logo: for so many seconds at most, and for so many times
        # as long as the title's own first picture took. (That is no more than what the title's drive got ready there for nothing until then, so the title comes no later: 1.7 s
        # after an install and 0.2 s after that on Billy's phone, Dec 26.) After that only where nothing moves. hold: the title's car stands still for so many seconds at most, until the garage is
        # through. still: how far the garage's camera may be from where it is going. most: meshes in one picture, one at first and then twice as many each time, until a picture takes longer than
        # longest (ms), because a finger that comes meanwhile waits for it. A new kind of surface is one thing in a picture there. read: ms for reading files in one. quiet: seconds after a finger
        # was on the screen. new_car: and after changing cars (it rolls in first).
        # simple: a mesh as if it stood at so many distances, for the simpler versions of it. wrecks: what else lies on the road, and how many variants of it
        # at_run: somebody who taps through right after installing sets out before it is through: his first run stays covered so many seconds longer at most, with so many things in each picture
        "draw": {"on": true, "logo": [1.5, 1.3], "at_logo": 4, "hold": 4.0, "at_run": [0.25, 3], "most": 24, "longest": 80.0, "read": 2.0, "still": 0.02, "quiet": 0.8, "new_car": 5.0, "size": 64, "simple": 10,
            "wrecks": {"dead_car": 4, "car_pile": 1, "bus": 1}},
        "files": ["res://assets/enemies/raider_props.glb", "res://assets/vehicles/roadster.glb"],
        "props": ["pick_gas", "pick_ammo", "pick_paint", "burn_barrel", "fuel_drums", "finish"]},
    "shots": {"puffs": 90, "brass": {"count": 40, "size": 1.35},
        "glow_from": 0.55,             # the barrel starts to glow at this share of the belt
        "through": {"reach": 9.0, "wide": 0.35, "keep": 0.6}, "burn": {"secs": 1.6}, "splash": {"radius": 1.1, "shown": 0.35}},
    # the aiming mark in the gunner's seat, in pixels of a 390 wide screen (scripts/run_sight.gd)
    "sight": {"gap": 9.0, "tick": 9.0, "spread": 13.0, "kick": 0.3, "settle": 3.2, "ring": 34.0, "hit_secs": 0.14, "kill_secs": 0.35,
        "hit_size": 0.75, "hit_least": 0.5, "hit_most": 1.5},      # the mark and the cross on a hit: their size at 100% in Settings (1 = as they were until Dec 19), and how far the slider there goes (settings.hit_size in the save, 1 = 100%)
    # help for a thumb: the gun's swing over a target (1 = none), how near the mark that counts (metres beside its edge), how fast the gun goes
    # along with a target while you fire (radians a second) once you have not dragged for "rest" seconds
    "aim_help": {"over": 0.6, "reach": 1.3, "follow": 0.3, "rest": 0.08},
    "race": {"chance": 0.45, "at": [0.18, 0.5], "stake": [60, 140], "seconds": 26.0, "offer_seconds": 7.0,
        "room": 1.5, "rub": 2.0,      # room: the road left must fit this many times the race, so a slow race still ends before the depot; rub: damage for leaning on the roadster
        "min_run_seconds": 70.0,
        "nudge": [1.4, 5.0],           # seconds of racing without the wheel pushed forward before the run says to, and before it says so again
        # the roadster against your own top speed with the wheel pushed forward: holding your lane loses. gunner: its pace while your crew drives and you shoot. wait, chase: it
        # eases off once it is this far ahead, and pushes once it is this far behind (metres, share of speed), so it stays a race.
        "rival_pace": 1.01, "rival_surge": 0.012, "rival_accel": 0.22, "gunner": 0.95, "wait": [20.0, 0.035], "chase": [18.0, 0.02],
        "nitrous": {"at": [0.55, 0.75], "secs": 1.8, "power": 0.1},      # its one shot: somewhere in this part of the race
        # what beats it. draft: tuck in behind it (metres from your middle to its middle, how far to the side still counts) and the hole in the air
        # pulls you along; it builds and fades in seconds, so you keep it for the pass. lean: what rubbing costs it a second. zombie: what running one down costs it. worst: the most it can lose to both. edge: what being pushed to the edge of the road costs it.
        "draft": {"near": 4.0, "far": 17.0, "wide": 1.3, "power": 0.165, "build": 0.9, "fade": 4.5},
        "cover": {"times": 2, "after": 0.5, "secs": 1.3, "speed": 2.2},      # how often it moves over to keep you behind it
        "lean": 0.07, "zombie": 0.04, "recover": 0.03, "worst": 0.1, "edge": 0.08},
    "roadblock": {"chance": 0.5, "at": [0.55, 0.85], "warn_seconds": 5.0, "open_lanes": 1, "zombies": [4, 7],
        "hit_damage": 18.0, "hit_slow": 0.35, "cargo_jolt": 12.0, "hit_slowest": 0.4,      # hit_slowest: share of the damage that is left if you have braked right down
        "bus": 0.5, "pile": 0.6,       # the chance of a bus where three shut lanes lie together, and of a heap of cars where two do
        "gravity": 11.0, "drag": 9.0,  # how a wreck that was hit comes down and stops
        # fuel drums stand in one of the shut lanes. Shoot them and they take the wrecks round them along: a way through of your own.
        "fuel": {"chance": 0.75, "hp": 40.0, "blast": 7.5, "kills": 8.0, "hurts": 9.0, "near": 9.0}},
    # trailers: which model and paint each type gets, and which of its variants each load is (scripts/run_trailer.gd, assets/cargo)
    "trailers": {
        "Flatbed": {"model": "flatbed", "paint": "6f7f86", "loads": {"Lumber": 1, "Scrap steel": 2, "Old cedar logs": 3, "V8 blocks": 4}},
        "Box": {"model": "box", "paint": "918c72", "loads": {"Canned food": 1, "Water barrels": 4, "Slot machines": 1, "Longhorn cattle": 2, "Live gators": 3}},
        "Tanker": {"model": "tanker", "paint": "86938c", "loads": {"Diesel": 1}},
        "Car hauler": {"model": "hauler", "paint": "8c3a2c", "loads": {}},      # (no list: any of its variants)
        "worn": [[75.0, 0.18], [50.0, 0.38], [25.0, 0.6]]},      # below this condition of the load it is this much rustier and dirtier
    # what you carry. durability: every hit on a load, whatever did it, is divided by this (2 = it takes twice as much to ruin it).
    # full_pay: at this condition (percent) or better it pays in full. Below it the pay falls in a straight line to "worst" just above zero; at zero the job fails.
    "cargo": {"durability": 2.0, "full_pay": 75.0, "worst": 0.7},
    # raiders: one event at a time comes after the car (scripts/run_raiders.gd). A run rolls "chance" for one; long runs can get a second.
    # A kind only shows up once the player has driven "from_miles" in total. hp is against the car's guns; r is how big a target it is.
    # tier: what the danger tier of the country (Game.danger_tier, 1 to 4) does: how often they come, how tough they are, what they pay.
    # with_car: health times this against a car with every upgrade (in between in step), so a strong gun does not make driving pointless.
    # Each kind's tier_weight shifts the mix. "arrives": the sound it turns up with. "wreck": how a wreck slows and slides aside.
    "raiders": {"chance": 0.5, "second_chance": 0.45, "second_min_seconds": 150.0, "min_run_seconds": 60.0, "at": [0.2, 0.6],
        "quiet_end_seconds": 16.0, "damaged_at": 0.5,
        # people: everyone on a vehicle has a little health of his own. cover = the share of a hit that gets through to him (the rest goes into
        # the vehicle), open = "all" or only through the "side" window, share = how many of the crew's own hits land on him (share_alone: a
        # driver with nobody left to shoot for him), thrown = the chance that a crash throws him clear, holds = what he drops. person_size: how close to him, in
        # metres, you have to aim from the gunner's seat.
        "person_size": 0.55, "in_sight": 6.0,      # in_sight: your crew opens fire once it is no further behind than this
        # the shooter is dead: startled for so long, then it drops back this many metres for this long, up to lane metres aside. Every time different.
        "regroup": {"startled": [0.45, 0.85], "wobble": 1.1, "wobble_rate": 13.0, "back": [7.0, 15.0], "time": [0.8, 2.6], "lane": 3.4},
        # the driver is dead: seconds until it crashes, how hard it veers, how fast it slows, the chance it veers away from the car, what it costs if it hits you, and how the camera makes room to watch (aside at most, back)
        "loose": {"secs": [0.9, 1.5], "swerve": 6.5, "slows": 4.0, "away": 0.6, "off_road": 1.4, "knock": 3.0, "camera": [2.6, 6.0]},
        # beside the road stand rails, lamps and wrecks: it looks so many seconds ahead and moves in, to so many metres clear of the car. half = half its width, a bike and everything else
        "squeeze": {"ahead": 1.0, "gap": 0.9, "half": [0.45, 1.1]},
        # how people fall (metres a second aside, up, along), how long the camera stays on it, and what running one over does to the car
        "fall": {"shot": [0.8, 1.8, 2.6], "ram": [4.2, 4.6, 3.0], "thrown": [2.6, 4.4, 8.0], "over": [5.4, 7.0], "look": 1.1, "bump": 1.3, "shake": 0.22, "slow": 0.985},
        "tier": {"often": [1.0, 1.25, 1.5, 1.8], "tough": [1.0, 1.15, 1.3, 1.5], "bounty": [1.0, 1.3, 1.7, 2.2]},
        # ---- a pack of bikes (scripts/raider_pack.gd). It counts as one event.
        "pack": {
            "size": [[1, 3], [2, 4], [3, 5], [4, 5]],      # fewest and most bikes, for danger tier 1 to 4
            "smg_share": [0.25, 0.35, 0.45, 0.5],          # chance that a bike is the one with the machine pistol, by danger tier
            "left": 0.5,                                   # chance that a bike starts on the driver side (a pack always has one on each side)
            "bounty": 0.6,                                 # in a pack each bike pays this share of its bounty
            "stay": 24.0, "stay_each": 5.0,                # seconds before they give up, and more for every bike
            "tactics": {"harass": 2.0, "pincer": 2.0, "ahead": 2.2, "leap": 1.6, "hit_run": 1.8},      # how often each is picked
            "lasts": [6.0, 10.0], "first": 4.8, "pause": 1.3,      # seconds a tactic lasts, before the first strike, and after a change of plan
            "every": 2.9, "gap_between": 1.6, "run_gap": 2.4, "swap": 0.5,      # seconds between strikes (one bike; a pack of four twice as often), between two specials, between two runs; chance that one swaps sides
            "places": [[0.0, 0.4], [1.3, 4.4], [1.1, -4.6]],      # where the 1st, 2nd and 3rd bike on a side ride: metres further out than its gap, metres back
            "room": [1.3, 2.6, 7.0, 3.0],                  # two bikes closer than this (metres aside, metres along) push apart, at up to so many metres a second. The last: along the road so many times as fast if a rail or a wreck keeps one of them from going aside
            "camera_back": 5.0,
            # getting in front: how far, seconds it shows the spot before it lets go, how fast it follows your lane until then, and what it drops (caltrops, oil, bottle)
            "ahead": 17.0, "aim": 1.25, "track": 3.2, "drops": [1.0, 0.8, 0.6],
            # tailgating: metres off the bumper, seconds he crouches first, how far aside he can still reach the car
            "leap_from": 2.0, "crouch": 0.95, "leap_reach": 1.3,
            "run_speed": 15.0, "oncoming": 0.4, "turn_at": 110.0, "oncoming_speed": 13.0},      # hit and run: how fast it passes; chance it turns round ahead, how far up the road, and its speed coming back
        # what they leave on the road. reach = how close to its middle you have to pass.
        "drops": {"size": 1.15, "reach": 1.75,
            "caltrops": {"secs": 4.5, "speed": 0.72, "pull": 0.8, "hurt": 3.0},      # seconds the tire is flat, the top speed left, metres a second it pulls aside
            "oil": {"secs": 1.5, "grip": 0.18, "slide": 2.6, "spin": 5.0}},          # seconds, the share of grip left, metres a second it slides, how far the car turns
        # a pillion on the trunk (where he lies: the car's file, size.trunk)
        "board": {"gun_side": 0.5, "hp": 30.0, "grip": 0.75, "jump": 0.5, "every": 1.5, "hurt": 2.2, "stay": 12.0, "bounty": 20.0},
        # the car puts a bike down (scripts/bike_wreck.gd). full_at = the speed of a full-force hit; pause = seconds the picture holds, pause_speed = how slow;
        # tail_speed = brake this much harder than a tailgater and he runs into you
        "crash": {"full_at": 9.0, "pause": 0.09, "pause_speed": 0.12, "shake": 0.75, "slow": 0.93, "dent": 0.16, "tail_speed": 4.0,
            "impulse": 7.5, "gravity": 15.0, "friction": 9.0, "flip": 4.6, "lie_height": 0.28, "burns": 0.5,
            "parts": 3.0, "sparks": 1.0, "burst": 34.0, "dust": 12.0},
        "kinds": {
            # bike: rides beside the car, alone or in a pack (see "pack" below). gap = where it paces, reach = how close it comes to swing,
            # contact = closer than this and you are touching.
            "bike": {"name": "Raider bike", "from_miles": 150.0, "weight": 3.0, "tier_weight": [1.0, 1.0, 1.0, 1.0], "hp": 80.0, "with_car": 2.4, "in_sight": 2.6, "r": 0.9, "big": false, "bounty": 40.0, "arrives": "bike_rev",
                "gap": 2.6, "reach": 1.75, "contact": 1.55, "wind": 0.55, "bat": 3.5, "bottle_chance": 0.3, "bottle": 6.0, "bottle_fly": 0.75,
                "lateral": 6.0, "surge": 16.0, "accel": 18.0, "brakes": 18.0, "eager": 1.8, "top": 1.25, "top_share": 1.0,      # surge: how much faster than the car it can go
                "people": [{"node": "Crew_Pillion", "holds": "Pillion_Swing", "role": "shooter", "name": "pillion", "hp": 36.0, "cover": 1.0, "open": "all", "share": 0.45, "thrown": 1.0, "bounty": 15.0},
                    {"node": "Crew_Rider", "role": "driver", "name": "rider", "hp": 44.0, "cover": 1.0, "open": "all", "share": 0.2, "share_alone": 0.5, "thrown": 1.0}],
                "kick": {"stay": 14.0, "reach": 1.65, "time": 0.9, "hit": 2.5, "every": [1.4, 2.8]},      # the rider alone
                "swerve_kill": 0.55, "swerve_cost": 2.0,      # swerve_kill: share of CFG.swerve_speed you must be moving at when you touch it
                "dodge": {"chance": 0.72, "react": 0.06, "sees": 1.6, "speed": 13.0, "brake": 40.0, "time": 0.7},      # he sees your swerve coming and gets out of the way, unless he is busy swinging, shooting, kicking or jumping
                "wreck": {"sound": "bike_crash"}},
            # bike_smg: the same bike, its pillion has a machine pistol. It only comes as part of a pack (weight 0 = never picked by itself).
            "bike_smg": {"name": "Raider bike", "drives": "bike", "from_miles": 300.0, "weight": 0.0, "tier_weight": [1.0, 1.0, 1.0, 1.0], "hp": 80.0, "with_car": 2.4, "in_sight": 2.6, "r": 0.9, "big": false, "bounty": 45.0, "arrives": "bike_rev",
                "gap": 2.6, "reach": 1.75, "contact": 1.55, "wind": 0.55, "bat": 3.5, "bottle_chance": 0.0, "bottle": 6.0, "bottle_fly": 0.75,
                # its gun: rounds in a burst, rounds a minute, seconds it takes aim first, how far off it rides to shoot, and what a round does
                "smg": {"burst": 7, "rpm": 620.0, "wind": 0.5, "gap": 3.1, "hit_chance": 0.42, "swerve_dodge": 0.4, "round": 0.8, "cargo_per_hit": 0.25},
                "lateral": 6.0, "surge": 16.0, "accel": 18.0, "brakes": 18.0, "eager": 1.8, "top": 1.25, "top_share": 1.0,      # surge: how much faster than the car it can go
                "people": [{"node": "Crew_Pillion", "holds": "Gun_Yaw", "role": "shooter", "name": "pillion", "hp": 36.0, "cover": 1.0, "open": "all", "share": 0.45, "thrown": 1.0, "bounty": 15.0},
                    {"node": "Crew_Rider", "role": "driver", "name": "rider", "hp": 44.0, "cover": 1.0, "open": "all", "share": 0.2, "share_alone": 0.5, "thrown": 1.0}],
                "kick": {"stay": 14.0, "reach": 1.65, "time": 0.9, "hit": 2.5, "every": [1.4, 2.8]},      # the rider alone
                "swerve_kill": 0.55, "swerve_cost": 2.0,      # swerve_kill: share of CFG.swerve_speed you must be moving at when you touch it
                "dodge": {"chance": 0.72, "react": 0.06, "sees": 1.6, "speed": 13.0, "brake": 40.0, "time": 0.7},      # he sees your swerve coming and gets out of the way, unless he is busy swinging, shooting, kicking or jumping
                "wreck": {"sound": "bike_crash"}},
            # technical: paces the gun side and fires bursts. swerve_dodge multiplies its hit chance while you swerve.
            # bodies: what it can look like (keys of enemies_rig.json). They all fight the same. called = the word in messages, not_with = cars of yours it would be mixed up with: that body stays home then
            "technical": {"name": "Raider technical", "bodies": {"technical": {"name": "Raider technical", "called": "truck", "not_with": ["pickup"]}, "buggy": {"name": "Raider buggy", "called": "buggy"},
                    "van": {"name": "Raider van", "called": "van"}, "boat": {"name": "Raider boat", "called": "boat"}}, "from_miles": 300.0, "weight": 2.0, "tier_weight": [1.0, 1.2, 1.3, 1.4], "hp": 700.0, "with_car": 3.0, "r": 1.6, "bounty": 90.0, "arrives": "horn", "stay": 34.0,
                "gap": 3.9, "contact": 2.3, "lateral": 4.0, "close_speed": 10.0, "burst": 6, "rpm": 480.0, "burst_gap": 2.6,
                "round": 1.3, "hit_chance": 0.5, "swerve_dodge": 0.45, "cargo_per_hit": 0.4, "swipe": 5.0, "swipe_self": 80.0, "camera_back": 5.0,
                "accel": 14.0, "brakes": 14.0, "eager": 1.5, "top": 1.12, "top_share": 0.8,
                "people": [{"node": "Crew_Gunner", "role": "shooter", "name": "gunner", "hp": 170.0, "cover": 1.0, "open": "all", "share": 0.4, "thrown": 1.0, "bounty": 25.0},
                    {"node": "Crew_Driver", "role": "driver", "name": "driver", "hp": 130.0, "cover": 0.35, "open": "side", "share": 0.0, "share_alone": 0.25, "thrown": 0.5}],
                # the driver alone: he comes back and rams. gap = where he lines up, wind = the warning, reach and speed = the lunge, shove = how far it pushes the car
                "ram": {"stay": 20.0, "gun_side": 0.7, "gap": 3.6, "wind": [0.6, 1.1], "reach": 2.6, "speed": 7.5, "hit": 6.0, "cargo": 6.0, "shove": 1.6, "self": 60.0, "every": [1.2, 2.6]},
                "brake_lamps": {"at": [-2.62, 0.84, 0.76], "size": [0.14, 0.16]},
                "wreck": {"brake": 9.0, "aside": 0.8, "sound": "crash"}},
            # flatbed: two riflemen on an open deck, either side of the car. They fire in turns and duck in between; when both are dead the driver comes back to ram.
            "flatbed": {"name": "Raider flatbed", "from_miles": 500.0, "weight": 1.6, "tier_weight": [1.0, 1.2, 1.4, 1.5], "hp": 700.0, "with_car": 2.6, "r": 1.7, "bounty": 100.0, "arrives": "horn", "stay": 28.0,
                "gap": 4.0, "contact": 2.3, "lateral": 3.6, "close_speed": 10.0, "gun_side": 0.65, "swipe": 5.0, "swipe_self": 80.0, "camera_back": 5.0,
                # a rifle: rounds in a burst, rounds a minute, seconds he takes to get up and aim, seconds down between bursts, and how far the second man is behind the first
                "rifle": {"burst": 3, "rpm": 150.0, "ready": 0.7, "gap": 2.6, "turns": 1.8, "hit_chance": 0.46, "swerve_dodge": 0.4, "round": 2.1, "cargo_per_hit": 0.5},
                "accel": 14.0, "brakes": 14.0, "eager": 1.5, "top": 1.1, "top_share": 0.8,
                "people": [{"node": "Crew_RiflemanA", "role": "shooter", "name": "rifleman", "hp": 110.0, "cover": 1.0, "open": "all", "share": 0.3, "thrown": 1.0, "bounty": 20.0},
                    {"node": "Crew_RiflemanB", "role": "shooter", "name": "rifleman", "hp": 110.0, "cover": 1.0, "open": "all", "share": 0.3, "thrown": 1.0, "bounty": 20.0},
                    {"node": "Crew_Driver", "role": "driver", "name": "driver", "hp": 260.0, "cover": 0.35, "open": "side", "share": 0.0, "share_alone": 0.25, "thrown": 0.5}],
                "ram": {"stay": 14.0, "gun_side": 0.6, "gap": 3.6, "wind": [0.7, 1.2], "reach": 2.6, "speed": 7.0, "hit": 6.0, "cargo": 6.0, "shove": 1.6, "self": 60.0, "every": [1.4, 2.8]},
                "brake_lamps": {"at": [-2.9, 0.8, 0.8], "size": [0.14, 0.16]},
                "wreck": {"brake": 9.0, "aside": 0.8, "sound": "crash"}},
            # rammer: fights like a light boss until it is wrecked or outrun (the four moves are explained in scripts/raider_rammer.gd).
            # Speeds are metres a second, places metres. "track" is how fast it can follow your lane before it commits to its line.
            "rammer": {"name": "Rammer", "from_miles": 800.0, "weight": 1.5, "tier_weight": [1.0, 1.2, 1.5, 1.8], "hp": 1400.0, "with_car": 2.6, "r": 2.0, "bounty": 160.0, "arrives": "rammer_roar",
                "people": [{"node": "Crew_Driver", "role": "driver", "name": "driver", "hp": 160.0, "cover": 0.1, "open": "side", "share": 0.0, "thrown": 0.35}],      # caged in: he is beaten by wrecking it
                "half_length": 3.9, "width": 1.9, "contact": 1.9, "warn": 2.0, "camera_back": 9.0, "camera_beside": 3.0,
                "lateral": 4.5, "track": 2.4, "berth": 3.5,      # berth: how far off the car's middle it drives beside it
                "accel": 15.0, "brakes": 15.0, "eager": 1.5, "top": 1.04, "top_share": 0.6, "surge": 16.0, "fresh": 30.0, "fresh_top": 1.04,      # top: its own top speed against a stock car's; top_share: how much of your engine upgrades it makes up for; surge: what it has in hand during a move; for its first "fresh" seconds it is always fresh_top times as fast as your car
                "breather": [1.6, 2.8], "station": 4.5, "close": 12.0, "line_time": 6.0,      # seconds between moves; how far behind it hangs meanwhile; a move it cannot get into place for is dropped after line_time
                "lost_gap": 11.0, "lost_time": 0.6, "give_up": 75.0,      # outrun: this far clear for this long. It gives up by itself after give_up seconds
                "swipe": {"along": 0.3, "warn": 0.9, "speed": 8.5, "reach": 3.6, "hit": 7.0, "cargo": 8.0, "pin": 2.0, "push": 3.2, "follow": 4.5, "dps": 3.5, "cargo_dps": 3.0},
                "block": {"ahead": 9.0, "close": 13.0, "track_ready": 1.4, "warn": 1.1, "slam": 1.5, "brake": 26.0, "down_to": 0.3, "hit": 16.0, "least": 0.35, "full_at": 14.0, "slow": 0.45, "cargo": 12.0, "self": 70.0},
                "push": {"gap": 6.0, "track": 2.8, "track_ready": 1.4, "warn": 1.1, "lunge": 10.0, "hit": 6.0, "cargo": 6.0, "time": 2.6, "dps": 3.5, "cargo_dps": 3.0, "speed": 1.1, "follow": 3.2, "slip": 1.35, "wander": 2.2},
                # the charge: from behind it drops back rear_run metres, closes, and commits rear_commit metres out; head-on it commits front_commit seconds out
                "rear_share": 0.5, "rear_run": 18.0, "rear_close": 9.0, "rear_commit": 11.0, "rear_lunge": 11.0, "rear_hit": 14.0, "rear_shove": 2.4, "trailer_hit": 18.0,
                "away_speed": 42.0, "away_accel": 26.0, "front_from": 150.0, "front_turn": 1.2, "turn": 2.2,
                "front_speed": 16.0, "front_commit": 1.1, "front_hit": 22.0, "front_slow": 0.3, "front_self": 90.0, "cargo_jolt": 12.0,
                "bump": 6.0, "swipe_hurt": 4.0, "swipe_self": 40.0, "ai_react": 0.35,
                "brake_lamps": {"at": [-3.68, 1.15, 0.95], "size": [0.34, 0.2]}, "wreck": {"brake": 9.0, "aside": 0.8, "sound": "crash"}}}},
    # ---- visible damage (a proposal, see the overview). Every hit lowers health as before AND lands on zones of the car.
    # A zone's damage runs 0..1: past dent_at it shows dented; at 1 a bolt-on part tears off and a welded panel is ripped (it never leaves the car).
    # Which zones and panes a car has, how much each takes and what it looks like is in the car's file (scripts/cars).
    "one_tap": {"secs": 0.3, "near": 48.0, "erase": 1.0},      # in the menus a second tap at the same place (layout units) within so many seconds does not count (scripts/one_tap.gd). erase: so long after the first tap on Start over the second one does nothing
    "away": {"secs": [1.0, 2.5], "after": 20, "quick": 0.25},      # no picture for so many seconds (on the road, in the menus), after so many that each came within quick seconds: the player was in another app (scripts/was_away.gd)
    "awake": 180.0,      # in the menus the screen stays lit for so many seconds after the last touch, then the phone may go dark (scripts/stay_awake.gd)
    "lid_stays": 1.1,      # seconds the trunk or the back door stays open in the garage after you have loaded something into it, so you see it in there
    "damage": {
        "dent_at": 0.4, "tear_at": 1.0, "crack_at": 0.45,
        "hud_worn": 0.7,            # between dented and torn: the HUD's car picture turns that stretch orange (yellow from dent_at, red at tear_at)
        # where each kind of hit lands: [zone, share of the hit]. "?" becomes L or R for the side the hit came from. "glass": [pane, share].
        # A car without one of these zones says in its file which one takes its hits ("instead").
        "sources": {
            "ram": {"zones": [["bumpF", 0.75], ["hood", 0.25]], "glass": ["ws", 0.08]},
            "ram_big": {"zones": [["bumpF", 0.55], ["hood", 0.45]], "glass": ["ws", 0.3]},
            "roadblock": {"zones": [["bumpF", 0.6], ["fen?", 0.4]], "glass": ["ws", 0.15]},
            "wreckage": {"zones": [["bumpF", 0.6], ["fen?", 0.4]], "glass": ["ws", 0.15]},      # a wreck in the road, and the small stuff (scripts/run_hazards.gd)
            "junk": {"zones": [["bumpF", 0.8], ["fen?", 0.2]]},
            "mine": {"zones": [["bumpF", 0.45], ["fen?", 0.35], ["hood", 0.2]], "glass": ["ws", 0.1]},
            "rear": {"zones": [["bumpR", 0.6], ["lid", 0.4]], "glass": ["rw", 0.25]},
            "side_front": {"zones": [["fen?", 1.0]]},
            "side_mid_front": {"zones": [["dF?", 1.0]], "glass": ["side", 0.35]},
            "side_mid_rear": {"zones": [["dR?", 1.0]], "glass": ["side", 0.35]},
            "side_rear": {"zones": [["q?", 1.0]]},
            "gunfire": {"zones": [["dF?", 0.35], ["dR?", 0.35], ["q?", 0.15], ["fen?", 0.15]], "glass": ["side", 0.6], "holes": true},
            "fire": {"zones": [["roof", 0.5], ["hood", 0.3], ["dF?", 0.2]]},
            "shove": {"zones": [["dF?", 0.4], ["dR?", 0.4], ["fen?", 0.2]], "glass": ["side", 0.2]}},
        "plate_shield": 0.12,       # each plating tier cuts panel damage to doors, fenders and quarters by this share
        "plated": ["fenL", "fenR", "dFL", "dRL", "dFR", "dRR", "qL", "qR"],
        "wear_light": 0.75, "wear_heavy": 0.4,      # health share below which the car looks lightly / heavily worn (holes, soot, smoke)
        "soot": [0.0, 0.14, 0.34],                  # how far the paint darkens at each wear level
        # the same damage from close by, in the garage and after a run (note N46, scripts/car_wear.gd). A run does not read this.
        "close": {"scuff_at": 0.12,                 # a zone hit this much has scraped paint, long before it dents
            "scuff": [0.8, 1.15], "lift": 0.0025,   # how big a scrape is next to its dent, and how far it stands off the paint (metres)
            "grid": [0.09, 0.2], "grid_run": 0.17, "shade": 1.6,    # the longest edge left round a dent, and under a scrape (metres), and round a door's dent in a run; how much stronger than real its light and shade are
            "grime": 0.85, "grime_size": 0.75,      # the most dirt there can be, and how often its picture repeats in a metre
            "smoke": "8c8a86a0", "tap": 46.0},      # the engine's smoke against a dark wall; how near a damaged spot a tap has to be (pixels) to open Service
        "mend": {"secs": 0.24, "gap": 0.09, "from": 0.6},      # torn parts going back on after a repair: seconds each, seconds apart, from how far off (metres)
        "wreck": {"zones": {"hood": 1.0, "bumpF": 1.0, "fenL": 0.7, "dFL": 0.7, "dFR": 0.6, "qR": 0.5, "lid": 0.5}, "glass": {"ws": 1.0, "dw": 0.6, "gw": 0.6, "rw": 0.5}}},
    # the look of the car (names and numbers match the Dev Tool garage)
    # paint: 3 cans of a colour unlock it for good. cans turn up on roads of the colour's region. "starter" colours are owned from day one.
    "paint_cans_needed": 3,
    "paints": [
        {"name": "Surf blue", "color": "#2d6aa3", "region": "starter"}, {"name": "Factory primer", "color": "#7d8285", "region": "starter"},
        {"name": "Bone white", "color": "#e4e1d8", "region": "starter"},
        {"name": "Desert tan", "color": "#c4a272", "region": "desert"}, {"name": "Oxidized red", "color": "#9a3b2b", "region": "desert"},
        {"name": "Seafoam", "color": "#79c2ae", "region": "coast"}, {"name": "Taxi yellow", "color": "#efbd2c", "region": "city"},
        {"name": "Gloss black", "color": "#0f1012", "region": "city"}, {"name": "Barn red", "color": "#7a1d18", "region": "farm"},
        {"name": "Tractor green", "color": "#2e6a3a", "region": "farm"},
        # sold at the depots of one region (data/regions.json), never found as cans. New ones go at the end: the save remembers the number.
        {"name": "Turquoise", "color": "#1d7f80", "region": "", "cost": 180}, {"name": "Sunset orange", "color": "#c9581f", "region": "", "cost": 240},
        {"name": "Spruce", "color": "#1f4a3d", "region": "", "cost": 240}, {"name": "Bluebonnet", "color": "#4a4fae", "region": "", "cost": 240},
        {"name": "Blackberry", "color": "#4b2547", "region": "", "cost": 300}, {"name": "Prairie green", "color": "#8a9a3c", "region": "", "cost": 300},
        {"name": "Magnolia pink", "color": "#c08f8c", "region": "", "cost": 300}, {"name": "Forge grey", "color": "#3a3f46", "region": "", "cost": 300},
        {"name": "Harbor navy", "color": "#1b2c50", "region": "", "cost": 360}, {"name": "Flamingo", "color": "#b04c62", "region": "", "cost": 360}],
    "region_names": {"desert": "desert highways", "coast": "coastal roads", "city": "city corridors", "farm": "farm country"},
    "regions": {
        "desert": ["AZ", "NM", "NV", "UT", "CO", "WY", "MT", "ID"],
        "coast": ["CA", "OR", "WA", "FL", "SC", "NC", "GA", "LA", "MS", "AL", "ME"],
        "city": ["NY", "MA", "PA", "MD", "DC", "VA", "IL", "MI", "OH", "IN"]},     # every other state is farm country
    # liveries are earned in different ways: street races, carrying people, miles on the road
    "liveries": [
        {"id": "Stripes", "name": "Racing stripes", "how": "race", "need": 1, "hint": "Win a street race"},
        {"id": "Bumblebee", "name": "Bumblebee stripe", "how": "race", "need": 2, "hint": "Win 2 street races"},
        {"id": "Taxi", "name": "Taxi", "how": "passengers", "need": 5, "hint": "Deliver 5 passengers"},
        {"id": "Police", "name": "Police", "how": "miles", "need": 3000, "hint": "Drive 3,000 miles"},
        # sold in one region only: the stripes of another livery in their own colour
        {"id": "Surfline", "name": "Surfline stripes", "how": "sold", "need": 1, "cost": 300, "like": "Stripes", "stripe": "#f1e6c8", "hint": "Only sold in California"},
        {"id": "Nightrider", "name": "Nightrider stripe", "how": "sold", "need": 1, "cost": 380, "like": "Bumblebee", "stripe": "#a3161c", "hint": "Only sold in the Deep South"},
        {"id": "Midnight", "name": "Midnight stripes", "how": "sold", "need": 1, "cost": 450, "like": "Stripes", "stripe": "#c79a3a", "hint": "Only sold in the Northeast"},
        {"id": "Sunburst", "name": "Sunburst stripe", "how": "sold", "need": 1, "cost": 450, "like": "Bumblebee", "stripe": "#f2a51f", "hint": "Only sold in Florida"}],
    # how the paint shines (note N54, scripts/car_paint.gd): one switch for every car and every color, free at any depot. "finish" is what a new save has, and an older one. Matte is
    # the car's own materials and nothing else. For the others "paint" holds everywhere, "garage" also on the screens after a run, "road" in a run, where "country" makes what the
    # paint mirrors out of the sky there; engine = how much of an engine that stands up through the hood shows in it; card = how much light lies on the car's picture in the shop; mats = material: [roughness]. What each number does is
    # written beside it in car_paint.gdshaderinc. [color, 0.8] = how bright that color is. A car with flat sides can have less of it there: "sides" in the "parts" of its file.
    "finish": "gloss",
    "finishes": [{"id": "matte", "name": "Matte"},
        {"id": "gloss", "name": "Gloss", "card": 0.55, "engine": 0.0,
            "paint": {"deep_pale": 0.9, "rich": 1.2, "rough": 0.34, "coat": 0.5},
            "garage": {"sky_high": "384a74", "sky_low": "d2c8d6", "land": "33271e", "under": "0c0a09", "bands": [0.1, 0.55, 0.25, 0.9], "line": ["fff2e2", 0.35], "deep": 0.95, "veil": 0.35, "tint": 0.6,
                "streak": ["fff0ee", 0.8], "streak_way": [-0.92, 0.39], "streak_slim": 14.0, "dust": "a8866c", "dusty": 0.6, "uneven": 0.022},
            "road": {"under": "0d0d10", "bands": [0.08, 0.5, 0.2, 0.9], "deep": 0.85, "graze": 0.75, "tint": 0.25, "streak_way": [0.06, -0.998], "streak_slim": 260.0, "dust": "7c6652", "dusty": 0.5, "uneven": 0.02},
            "country": {"high": 0.6, "low": 0.9, "pale": 0.6, "land": 0.3, "line": 0.4, "streak": 0.7, "inside": 0.45},      # shares of the sky above, the sky low down and the ground; inside: what is left of it all from the driver's seat
            "dust": {"garage": [0.05, 1.0], "road": [0.15, 1.3]},      # how dark the paint's own picture has to be to count as dust, and as all of it
            "mats": {"chrome": [0.2], "chromeD": [0.22], "glass": [0.1], "lensD": [0.12], "flat_m90_r30": [0.2], "flat_m90_r30_2s": [0.22]}},
        {"id": "high", "name": "High gloss", "card": 1.0, "engine": 0.85,
            "paint": {"deep_pale": 0.8, "rich": 1.55, "rough": 0.25, "coat": 0.75},
            "garage": {"sky_high": "3a4e94", "sky_low": "e6cfe0", "land": "3a281c", "under": "070605", "bands": [0.09, 0.45, 0.2, 1.4], "line": ["fff0e6", 0.65], "line_high": 0.12, "deep": 1.12, "veil": 0.8, "tint": 0.6,
                "streak": ["ffe0ea", 3.0], "streak_way": [-0.95, 0.31], "streak_slim": 30.0, "dust": "a8866c", "dusty": 0.9, "uneven": 0.022},
            "road": {"under": "0d0d10", "bands": [0.05, 0.45, 0.15, 1.0], "deep": 0.7, "graze": 0.75, "tint": 0.5, "streak_way": [0.06, -0.998], "streak_slim": 500.0, "dust": "7c6450", "dusty": 0.8, "uneven": 0.02},
            "country": {"high": 0.6, "low": 1.0, "pale": 0.6, "land": 0.25, "line": 1.0, "streak": 1.6, "inside": 0.35},
            "dust": {"garage": [0.03, 0.8], "road": [0.12, 1.15]},
            "mats": {"chrome": [0.12], "chromeD": [0.14], "glass": [0.06], "lensD": [0.08], "amber": [0.2], "tail": [0.2], "tail2": [0.2], "grille": [0.42], "brushed": [0.46], "alloy": [0.3],
                "flat_m90_r30": [0.12], "flat_m90_r30_2s": [0.14], "flat_m75_r50": [0.4], "flat_m75_r50_2s": [0.4], "flat_m50_r50": [0.42], "flat_m50_r50_2s": [0.42], "flat_m25_r50": [0.42], "flat_m25_r50_2s": [0.42], "flat_m25_r70": [0.55]}}],
    # stance is free to change. steer = lane-change speed, shoulder = how much speed you keep off the asphalt. How the car stands in each is in its file ("parts", "stand")
    "stances": [{"name": "Lowered", "steer": 1.08, "shoulder": 0.62, "note": "Quicker steering, slower on the shoulder"},
        {"name": "Stock", "steer": 1.0, "shoulder": 0.72, "note": "No trade-off"},
        {"name": "Lifted", "steer": 0.93, "shoulder": 0.94, "note": "Barely slows on the shoulder, slower steering"}],
    # the cockpit from the driver's seat (scripts/run_cabin.gd); what is measured on the car is in its file ("cabin")
    "cabin": {
        "head": {"lean": 0.0042, "nod": 0.003, "most": Vector3(0.04, 0.0, 0.06), "stiff": 60.0, "damp": 11.0,      # metres his head is thrown per m/s2, and the limit
            "bob": 0.007, "quick": 3.2, "tilt": 0.0028,      # metres it rides up and down; tilt per m/s sideways
            # with his own gun out he keeps looking down the road and sits back until he sees it: metres his head goes back and down (never aside: the road and the wheel stay in the middle), degrees more across the picture, and how
            # quickly (6 = nearly there after 0.8 seconds). A car with less room behind his head has a "back" of its own in its file's "cabin"
            "back": [-0.12, -0.025], "wide": 3.0, "back_quick": 6.0},
        "needle": 7.0, "shiver": 0.35, "temp": [0.4, 0.86], "oil": [0.66, 0.2],      # how quickly needles follow, degrees they tremble; temperature and oil: with a whole car and with a wreck
        "revs": {"idle": 0.12, "change_up": 0.66, "change_down": 0.38},      # shares of the tachometer
        # the mirror's picture, drawn every so many frames (0 = plain glass): pixels, degrees across, metres it sees, how far it looks down, how bright (over 1 makes up for
        # the picture being toned twice); hold: how much of its place in his view it keeps while his head moves (0 = fixed to the car); clear: metres it stays off the windscreen; full: raiders behind that it draws in full, the rest as one small mesh each; mark: see RunCabin.marks()
        "mirror": {"size": [512, 134], "every": 2, "fov": 25.0, "far": 120.0, "look": -0.02, "light": 1.1, "hold": 0.85, "clear": 0.004, "full": 1, "mark": {"badge": 26.0, "most": 5}},
        "wiper": {"wait": 0.35, "time": 0.95, "sweeps": 2},      # seconds
        "blood": {"small": 3, "big": 7, "most": 16, "dries": 9.0},
        "tags": {"stiff": 70.0, "damp": 2.2}, "smoke": 0.3},      # smoke: how much of the engine's smoke he sees
    # ads and the remove-ads purchase (scripts/store.gd). mode: "off" = none of it exists, "mock" = stand-in ads to try the flow,
    # "live" = real AdMob and StoreKit on a phone (needs the two plugins, see docs/ios-release.md).
    "store": {"mode": "off",                 # everywhere but in the App Store build: the Mac, the trip test, the test app
        "phone_mode": "live",                # the App Store build on an iPhone or iPad (Store.mode_for)
        "ids": "test",                       # which ad units it asks for: "test" is Google's stand-in ads, "real" earns money. Stays "test" here for good: tools/ios/store_release.sh makes it "real" in the build that goes to Apple, and only there
        "ad_rating": "T",                    # the roughest ads Google may send: G, PG, T (teens) or MA
        "test_devices": [],                  # phones that get test ads even with the real units: the id AdMob prints in the phone's log
        "ad_keeps": 3300.0,                  # seconds a loaded ad is good for (Google's limit is an hour)
        "retry_first": 15.0, "retry_most": 300.0,      # seconds before an ad that did not load is asked for again, doubling each time, and the longest wait
        "grace_runs": 3,                     # no forced ad until this many runs have been driven, ever
        "interstitial_every_runs": 3,        # then at most one forced ad per this many runs...
        "interstitial_min_seconds": 240.0,   # ...and never two within this many seconds
        # Save the load (note N43, scripts/save_load.gd): after a wreck one ad keeps what was on board. cond: the best condition it can still be in, percent
        "save_load": {"cond": 50.0},
        # boosted take, on the board after a run: everything earned on it pays this share again, and never less than floor (or the haul itself,
        # if that is smaller), so that a small haul is worth an ad too. The button is named after the first step it reaches. No cap.
        "take": {"share": 0.5, "floor": 300.0, "least": 40.0, "names": [[2.0, "Double your take"], [1.75, "x1.75 your take"], [1.5, "x1.5 your take"]]},
        "mock_seconds": 3.0,
        "remove_ads_product": "remove_ads",  # the product id to create in App Store Connect
        "remove_ads_price_hint": "$4.99",    # Billy's price (Dec 14). Set the real one in App Store Connect; the store's own text replaces this once known
        # test: Google's public TEST ad units. They always serve test ads. real: from Billy's AdMob account (docs/ios-release.md, section 3).
        "ios": {"test": {"app_id": "ca-app-pub-3940256099942544~1458002511", "interstitial": "ca-app-pub-3940256099942544/4411468910", "rewarded": "ca-app-pub-3940256099942544/1712485313"},
            "real": {"app_id": "ca-app-pub-2736588621894448~6402193447", "interstitial": "ca-app-pub-2736588621894448/9348434339", "rewarded": "ca-app-pub-2736588621894448/8042578172"}},
        "android": {"test": {"app_id": "ca-app-pub-3940256099942544~3347511713", "interstitial": "ca-app-pub-3940256099942544/1033173712", "rewarded": "ca-app-pub-3940256099942544/5224354917"},
            "real": {"app_id": "", "interstitial": "", "rewarded": ""}}},
    # ---- gates and the bosses who hold them (note N9): every number is in scripts/boss_cfg.gd
    "boss": BossCfg.DATA.duplicate(true),
    "early": EarlyCfg.DATA.duplicate(true),      # the first hours: short jobs, which load is picked, part pay (note N49)
    "shop": ShopCfg.DATA.duplicate(true),      # buying and changing cars, loads that wait, jobs for the car you drive (note N58)
    "hints": HintsCfg.DATA.duplicate(true),
    "guide": GuideCfg.DATA.duplicate(true),      # a new player's guided start (note N51)
    "messages": MessagesCfg.DATA.duplicate(true),
    # the music and the car's radio (note N64): every number is in scripts/music_cfg.gd
    "music": MusicCfg.DATA.duplicate(true),
    # the title screen (scripts/title.gd, scripts/title_drive.gd). miles: how long a road out of town it looks for; start: how far down it; hour: how low the sun, how warm, toward what color;
    # lamp: a light on its face; hero: the car, degrees turned from facing you, nose up, leaning, metres off the road, how it bobs (metres, pace), how fast its wheels spin, the gun's swing; slow: how fast the road creeps by, m/s, and for how many metres
    # before it starts again; chasers: the dead, those in front only as arms from below [aside, behind the camera's side of it, move, 1 = a big one, turned, up]; fetch: what the garage needs, loaded behind the title.
    # Where the camera stands, what it looks at and where the headlights are is in the car's file ("title")
    "title": {"miles": 300.0, "start": 0.22, "hour": {"sun": 0.55, "warm": 0.75, "tone": "ff7a30"}, "lane": 0.0, "drift": 0.35, "dead": 212,
        "hero": {"yaw": 0.0, "rock": [0.7, 0.012], "wheels": 9.0, "gun": 50.0}, "slow": 0.7, "room": 45.0,
        "roll": -8.0, "fov": 49.0,
        "lamp": {"from": [-2.5, 5.0, 7.0], "color": "fff0dc", "energy": 0.6}, "fade": 0.45, "chase_pace": 0.35, "starts": 1.4,      # starts: it takes so many seconds to get going, when it stood still at first (scripts/draw_ahead.gd)
        "chasers": [[-1.92, 3.28, "hang", 0, 2.7, -1.14], [-0.85, 3.70, "hang", 0, 3.5, -1.24], [4.4, -28.0, "run", 0, 0.1, 0.0], [5.6, -34.0, "run", 1, 0.0, 0.0]],
        "fetch": ["res://scripts/garage.gd", "res://scripts/map_screen.gd", "res://assets/garage/depot_light.png"],
        "early": ["res://scripts/title_drive.gd"]},      # read while the studio's intro plays
    # ---- the road director (note N42): when things come, never how many. Every number is in scripts/director_cfg.gd
    "director": DirectorCfg.DATA.duplicate(true),
    # what lies in the road: wrecks to steer round, small stuff, and the fuel in front of some (scripts/run_hazards.gd)
    "hazards": HazardsCfg.DATA.duplicate(true),
    # the rockets under the nose, what an explosion looks like, and the packs of zombies they are for (note N57): every number is in scripts/rockets_cfg.gd
    "rockets": RocketsCfg.ROCKETS.duplicate(true), "blast": RocketsCfg.BLAST.duplicate(true), "packs": RocketsCfg.PACKS.duplicate(true),
    # ---- closed exits and the lamps at the open ones (note N25): every number is in scripts/blocks_cfg.gd
    "blocks": BlocksCfg.DATA,
    # ---- scenery by region: every look, prop and landmark is in scripts/scenery_cfg.gd
    "scenery": SceneryCfg.DATA,
    # the map in data/world.json, for its check (world_problems): how many miles one step on the map stands for, and how much longer (real
    # roads wind) or shorter (no map is exact) than its straight line a road may be
    "map_scale": {"miles_per_unit": 3.475, "longer": 0.2, "shorter": 0.1,
        "line_slack": 4.0,      # how far from 0 the real miles may be where a road crosses a state line
        "clear_way": 0.35},     # a road's line on the map must run at least this much north-south (or east-west) to judge which way its miles count
    # ---- exit ramps and on-ramps (scripts/run_ramps.gd), metres
    "ramps": {
        "width": 4.6, "gravel": 1.4,      # its lane, and the gravel on either side of it
        "taper": 60.0, "lane": 12.0, "lane_depot": 84.0,      # an exit: the run over which its lane opens, and how long it then runs beside the road before it leaves (longer at a depot, where you choose)
        "taper_on": 90.0, "lane_on": 40.0,      # an on-ramp: how long it runs beside the road, and the run over which it closes
        "long": 230.0, "radius": 330.0, "most_turn": 0.6,      # how far it goes past the point where it leaves the road, how tightly it curves away, and the most it turns (sideways metres per metre ahead)
        "gore": 54.0, "chevrons_from": 18.0,      # the painted fork, and where its chevrons start
        "rise": [5.0, 7.5], "rise_after": 56.0, "rise_by": 155.0, "crest": 172.0, "bank": 1.6,      # how high it climbs or how deep it drops, where that starts, where it is reached, where a climbing one tips over, and how far its banks run out per metre of height
        "bank_soft": 0.55,      # how much of the light a bank takes as level ground does: with the sun behind it, it was nearly black beside pale land
        "up": 0.45, "down": 0.3, "level_looks": ["swamp", "lowcountry", "florida", "petro", "dry_lake", "back_bay", "boardwalk"],      # the share that climb and that drop; the rest, and all in these looks, stay level
        "apron": 16.0, "end_bank": 19.0, "fade": 60.0, "step": 4.0,      # land carried along beside a cut, to meet the strips of ground; the last metres, where a dropping one comes back up to the land; the last stretch, which melts into the country; how finely it is cut
        "rail_from": 26.0, "rail_from_shut": 58.0, "rail_out": 0.95, "rail_post": 4.0,      # guardrails: where they start past the nose (and at a closed exit), how far outside the surface they stand, their posts
        "depot_before": 70.0, "start_at": 40.0,      # a depot's exit leaves the road this far before the depot; the ramp a trip starts on joins it this far in
        "on_gap": 10.0, "clear_after": 96.0,      # between an exit's far end and the on-ramp's; how far past its nose a ramp is clear of the road
        "see_ahead": 420.0,
        "paint": "c9c9c4", "paint_left": "b98f2e", "rail": "8d9194"},
    # ---- driving past depots and choosing an exit (scripts/run_exits.gd), metres
    "exits": {
        "info_from": 360.0,        # the card about the depot ahead comes up this far before its lane opens
        "pull_from": 170.0, "pull_speed": 6.0,        # a stop you have to make: the car steers itself into the lane this far before the ramp leaves the road
        "take_at": 0.75,           # the exit is taken when the middle of the car is this far past the road's edge where the ramp leaves
        "lane_room": 1.15,         # how close to the far side of the lane the middle of the car gets
        "quiet_from": 260.0, "quiet_after": 30.0,      # no new zombies from this far before the ramp until this far after it
        "spare": 1.03,             # the gas has to last this much longer than the way to count as enough
        "flash": 0.7},             # seconds of a LOW FUEL flash
    # coming and going (scripts/run_ramp_drive.gd, note N18). hold = where the camera stays: metres along from where the ramp leaves (or joins) the
    # road, metres across from the ramp's near edge, height. Any tap skips it.
    "ramp_drive": {
        "out": {"hold": [12.0, -1.0, 2.6], "settle": 1.0, "frame": 17.0, "fov": 12.0, "speed": 0.86, "seconds": 6.2, "to": 200.0, "fade": 0.35, "depot": 0.6, "cut_near": 5.0},      # seconds until the camera stands still; it zooms after the car to keep this many metres across in the picture, down to fov, and turns this share of the way from the car to the depot; the car's speed, at most; it ends after this long or this far up the ramp; a camera nearer to the car than cut_near is left with a cut
        "in": {"hold": [-48.0, -2.6, 2.1], "from": -9.0, "speed": [0.6, 0.95], "lane": 3, "merge": [44.0, 94.0], "follow": -2.0, "hand_over": 94.0, "frame": 14.0, "fov": 20.0}},      # the car starts here (metres of the trip); speeds up; changes over into this lane between these metres; the camera sets off after it at follow and is behind it by hand_over; frame and fov as above
    # the walled depots at the top of their ramps (scripts/run_depot.gd), metres: across the road, and along it past where the ramp leaves
    "depot": {"see_ahead": 460.0, "x": [97.0, 141.0], "from": 212.0, "to": 262.0, "gate": 11.0, "wall": 5.2},
    # ---- road signs (scripts/run_signs.gd). Where state lines and exits are is in data/world.json; how the signs look is here.
    "signs": {
        "see_ahead": 250.0,          # metres ahead of the car a sign appears
        "first_after": 60.0,         # no sign stands closer to the start of a run than this, metres
        "marker_every": 10,          # a mile marker at every this many real miles of the highway
        "guide_before": 60.0,        # the overhead sign of a town without a depot stands this many metres before it
        "advance": [215.0], "advance_depot": [310.0, 205.0],      # an exit is announced this many metres before its lane opens: "1 MILE", and "1/2 MILE" as well for a depot
        "advance_says": ["1 MILE", "1/2 MILE"],
        "exit_before": 2.0,          # the exit's own sign stands this far before its lane is at its full width (a depot's) or before it leaves the road
        "gore_after": 56.0,          # the small EXIT sign in the fork, this far past the point where the ramp leaves the road
        "shield_after": 85.0,        # a route shield stands this many metres after the start, after each town and where the highway changes
        "mileage_after": 230.0,      # the board listing what is ahead stands this many metres after the start and after each town
        "mileage_rows": 3,
        "two_lines": 11,             # an exit's town with more letters than this goes on two lines
        "min_gap": 24.0,             # metres kept between two signs; when two would crowd, the lesser one moves on or is left out
        "shift": 48.0,               # a welcome sign, a town's sign or an advance sign steps up to this far aside when its spot is taken
        "side_x": 9.8,               # how far from the centre line the roadside signs stand, metres (inner post)
        "lift": 1.2,                 # how much higher the overhead signs hang than they are drawn, so the chase cameras pass under them
        # an overhead sign the camera will not pass under: it starts to go see-through this many metres before the camera, and so many more for each metre the camera is above its lower
        # edge; at that share of the distance it is gone. room: metres of air the camera wants under a sign, ahead and behind: metres sooner it gets ready, and how far past it that ends
        "see_through": {"from": 13.0, "per": 3.5, "gone": 0.5, "room": 0.6, "ahead": 20.0, "behind": 4.0},
        "lean": 0.04,                # how far a roadside sign may lean, radians
        "border": 0.14, "corner": 0.34,      # width of the white edge round a sign face and the radius of its corners, metres
        # light weathering: how grimy the lower half gets, stains per square metre, the share of signs somebody shot at
        "wear": {"grime": "2c2a22", "low": 0.28, "stains": 0.16, "rust": "4a2d1a", "shot": 0.3},
        "clean": 1.25,               # how much brighter than the others the sign faces of a depot are, which somebody keeps clean
        # Overpass: an open-source cut of Highway Gothic, the lettering on real American road signs (assets/fonts/README.md)
        "font": "res://assets/fonts/overpass-latin-700-normal.woff", "font_heavy": "res://assets/fonts/overpass-latin-800-normal.woff",
        "speed_after": 150.0,        # a speed limit sign stands this many metres after the start and after each town
        "speed": {"city": 55, "sunbelt": 55, "strip": 55, "boardwalk": 55, "suburbs": 65, "pine_barrens": 65, "back_bay": 65, "rust": 65, "smoky": 65, "high_pass": 65, "desert": 75, "mojave": 75, "high_desert": 75, "red_rock": 75, "painted": 75, "grassland": 75, "scrub": 75, "badlands": 75, "dry_lake": 75, "high_plains": 75, "plains": 75, "bigsky": 75, "mountain": 75},      # by scenery look
        "speed_default": 70,
        # The standard sign colours, darkened so they come out right under the game's sun.
        "colors": {"post": "55585c", "border": "c9c9c4", "guide": "06382b", "service": "0a2c62", "white": "c9c9c4", "black": "151618", "only": "c08a08",
            "text": "f4f4f0", "text_dark": "101113", "shield_white": "d6d6d2", "shield_red": "8e1f25", "shield_blue": "123a7c", "turnpike": "0b5a3c", "sun": "c9701a",
            "ticket": "d8d0ba", "amber": "d4920c", "park": "4a2a17", "sunrise": "d2701c", "sea": "0c3f4e",
            "earth": "6b2f1c", "forest": "123f24"},
        # letter heights, metres
        "letters": {"town": 1.4, "line": 0.85, "heading": 0.62, "control": 0.95, "welcome": 1.6, "welcome_small": 0.8, "nickname": 0.62, "marker": 0.92, "marker_small": 0.38,
            "exit": 1.35, "exit_two": 1.05, "exit_tab": 0.68, "gore": 0.62, "shield": 1.25, "banner": 0.68, "mileage": 0.95,
            "speed": 1.5, "speed_small": 0.5, "service": 0.72},
        # state welcome signs: the line under the name, and the colour of the board where it is not blue
        "nicknames": {"AL": "Yellowhammer State", "AZ": "Grand Canyon State", "AR": "The Natural State", "CA": "The Golden State", "CO": "Colorful Colorado", "CT": "Constitution State", "DE": "The First State",
            "DC": "The Nation's Capital", "FL": "The Sunshine State", "GA": "The Peach State", "ID": "The Gem State", "IL": "Land of Lincoln", "IN": "Crossroads of America", "IA": "The Hawkeye State",
            "KS": "The Sunflower State", "KY": "The Bluegrass State", "LA": "Bienvenue en Louisiane", "ME": "The Pine Tree State", "MD": "The Old Line State", "MA": "The Bay State", "MI": "Great Lakes State",
            "MN": "Land of 10,000 Lakes", "MS": "The Magnolia State", "MO": "The Show-Me State", "MT": "Big Sky Country", "NE": "The Cornhusker State", "NV": "The Silver State", "NH": "The Granite State",
            "NJ": "The Garden State", "NM": "Land of Enchantment", "NY": "The Empire State", "NC": "The Tar Heel State", "ND": "The Peace Garden State", "OH": "The Buckeye State", "OK": "The Sooner State",
            "OR": "The Beaver State", "PA": "The Keystone State", "RI": "The Ocean State", "SC": "The Palmetto State", "SD": "The Mount Rushmore State", "TN": "The Volunteer State", "TX": "The Lone Star State",
            "UT": "The Beehive State", "VT": "Green Mountain State", "VA": "The Old Dominion", "WA": "The Evergreen State", "WV": "Wild and Wonderful", "WI": "America's Dairyland", "WY": "The Equality State"},
        "welcome_colors": {"earth": ["AZ", "NM", "UT", "NV", "CO", "TX", "OK"], "forest": ["WA", "OR", "ID", "MT", "WY", "ME", "NH", "VT", "PA", "WV", "TN", "NC", "AR", "MS", "WI", "MI", "NY"]}},
    # the crew's animation (scripts/crew_rig.gd). Seconds unless noted; the Dev Tool's Animations tab has the same moves as clips.
    "crew": {"wheel_turn": 0.9,              # how far the steering wheel turns at full lock, radians
        "road_wheel_gain": 3.0,              # front wheels turn 1/13 of the rim, times this so it can be seen
        "idle_check": 3.5, "swap_beat": 0.7, "boost_reach": 0.18,
        "gun_linger": 2.5,                   # a handgun stays out this long after its last target
        "driver_gun": {"to_crank": 0.2, "crank": 0.45, "to_holster": 0.25, "draw": 0.3},
        "gunner_gun": {"to_jacket": 0.25, "draw": 0.3, "lean": 0.35},
        "armed": {"raise": 0.45, "duck": 1.2}, "captive_rest": 1.5,
        "flinch_from": 1.5, "flinch_full": 10.0,      # health lost in one hit: where a flinch starts, and where it is full size
        "whip_from": 10.0, "whip_full": 22.0},        # the same for the whip of a big impact
}
# Every sound the game knows: how loud it is in the mix, in dB. The recordings are all levelled to the same loudness (tools/audio), so these
# numbers are the mix. The names other code calls are these; "engine" and "mg" stand for what is fitted. Files: assets/audio.
var SOUND := {
    # the car
    "engine_t1": -9.5, "engine_t2": -9.5, "engine_t3": -9.0, "engine_t4": -8.5,      # pulling
    "engine_t1_idle": -9.5, "engine_t2_idle": -9.5, "engine_t3_idle": -9.0, "engine_t4_idle": -8.5,      # ticking over and rolling slowly
    "engine_t1_off": -12.5, "engine_t2_off": -12.5, "engine_t3_off": -12.0, "engine_t4_off": -11.5,      # foot off
    "blower": -18.5, "boost": -5.0, "boost_burn": -9.0, "wind": -15.5, "skid": -6.0, "gravel": -8.0, "gear": -14.0,
    # your guns
    "mg_t1": -4.5, "mg_t2": -6.5, "mg_t3": -5.5, "mg_t4": -6.0, "headgun_t1": -9.0, "headgun_t2": -9.0, "headgun_t3": -9.0, "headgun_t4": -9.5,
    "headgun_deploy": -10.0, "gun_deploy": -10.0, "pistol": -7.0, "casing": -24.0, "empty": -8.0, "rocket_launch": -3.5, "rocket_load": -11.0,
    # the radio (its songs are not in here: scripts/music.gd)
    "radio_tune": -13.0, "radio_off": -12.0,
    # what gets hit
    "ricochet": -11.0, "bullet_metal": -12.0, "bullet_glass": -10.0, "glass_crack": -7.0, "glass_shatter": -5.0, "hit": -6.0, "big_hit": -4.0,
    "crash": -3.0, "ram_metal": -5.0, "panel_tear": -5.0, "body_thud": -11.0, "grab": -9.0,
    # zombies
    "groan": -13.0, "big_groan": -10.0, "zombie_attack": -9.0,
    # raiders
    "raider_mg": -8.0, "raider_smg": -9.0, "raider_rifle": -8.0, "bottle_throw": -10.0, "bottle_burst": -5.0, "bat_hit": -5.0,
    "bike_engine": -12.0, "truck_engine": -11.0, "rammer_engine": -9.0, "boss_engine": -8.0, "bike_rev": -6.0, "rammer_roar": -2.5, "boss_horn": -2.5, "horn": -6.0,
    "bike_crash": -4.0, "bike_scrape": -10.0, "caltrops": -8.0, "tire_pop": -4.0, "oil": -8.0, "mine_drop": -8.0, "mine_blast": -2.5, "hatch_break": -5.0, "ramp_drop": -5.0,
    # travel and menus
    "exit_ramp": -12.0, "depart": -9.0, "arrive": -10.0, "pickup": -7.0, "cash": -7.0, "click": -12.0, "buy": -7.0, "fit": -8.0, "load": -9.0, "error": -11.0,
    "beep": -8.0, "win": -6.0, "lose": -8.0,
    # places
    "amb_desert": -24.0, "amb_rain": -20.0, "amb_swamp": -23.0, "amb_city": -23.0,
}
var SOUND_MIX := {
    "voices": 18, "loops": 14,         # most one-shots and most loops at once: the least important give way
    "ceiling": -1.0,                   # nothing leaves the game louder than this, dB
    "vary_db": 1.0,                    # each shot is up to this much louder or softer
    "unknown": -10.0,
    "looped": ["engine_t1", "engine_t2", "engine_t3", "engine_t4", "engine_t1_idle", "engine_t2_idle", "engine_t3_idle", "engine_t4_idle",
        "engine_t1_off", "engine_t2_off", "engine_t3_off", "engine_t4_off", "blower", "boost_burn", "wind", "skid", "gravel",
        "bike_engine", "truck_engine", "rammer_engine", "boss_engine", "bike_scrape", "amb_desert", "amb_rain", "amb_swamp", "amb_city"],
    "once": 0.45,                      # a loop played as a one-shot sounds this long, seconds
    "menu": ["click", "radio_tune", "radio_off", "buy", "fit", "load", "error", "cash", "beep", "win", "lose"],      # never muffled by the cabin and never stopped by the pause menu
    # 1 to 9, higher wins a voice. Everything not named is 4.
    "priority": {"rammer_roar": 9, "boss_horn": 9, "horn": 9, "bike_rev": 8, "beep": 9, "mine_blast": 8, "rocket_launch": 8, "crash": 8, "error": 8, "win": 8, "lose": 8, "click": 7, "radio_tune": 8, "radio_off": 8,
        "mg_t1": 7, "mg_t2": 7, "mg_t3": 7, "mg_t4": 7, "headgun_t1": 7, "headgun_t2": 7, "headgun_t3": 7, "headgun_t4": 7, "pistol": 6, "empty": 7, "boost": 7,
        "glass_shatter": 7, "glass_crack": 6, "panel_tear": 7, "ram_metal": 7, "tire_pop": 8, "bottle_burst": 7, "bat_hit": 7, "big_hit": 7, "hit": 6, "bike_crash": 7,
        "casing": 1, "bullet_metal": 2, "ricochet": 3, "groan": 2, "big_groan": 4, "body_thud": 2,
        "engine_t1": 9, "engine_t2": 9, "engine_t3": 9, "engine_t4": 9, "skid": 8, "gravel": 6, "boss_engine": 8, "rammer_engine": 8, "truck_engine": 7, "bike_engine": 6, "bike_scrape": 6,
        "wind": 5, "amb_desert": 1, "amb_rain": 2, "amb_swamp": 1, "amb_city": 1},
    # how many of the same sound may overlap
    "at_once": {"any": 3, "mg_t1": 4, "mg_t2": 4, "mg_t3": 4, "mg_t4": 4, "raider_mg": 3, "casing": 2, "bullet_metal": 3, "groan": 2, "click": 2, "horn": 1, "rammer_roar": 1, "crash": 2},
    "rest": {"rammer_roar": 2.5, "boss_horn": 3.0, "bike_rev": 1.2},      # seconds before these are heard again, whoever asks
    "warnings": ["horn", "rammer_roar", "boss_horn", "bike_rev", "beep"],      # these push the engine and the wind down for a moment
    "ducked": ["engine_t1", "engine_t2", "engine_t3", "engine_t4", "engine_t1_idle", "engine_t2_idle", "engine_t3_idle", "engine_t4_idle",
        "engine_t1_off", "engine_t2_off", "engine_t3_off", "engine_t4_off", "blower", "wind", "gravel", "amb_desert", "amb_rain", "amb_swamp", "amb_city"],
    "duck_db": 5.0, "duck_hold": 0.9,
    "near": 9.0, "falloff": 5.0, "far": 160.0, "pan": 0.8,      # full volume within near metres of the camera, then falloff dB quieter each time the distance doubles
    "rise": 7.0, "fall": 4.0, "glide": 9.0,      # how quickly a loop's level comes up and goes down (share a second), and its pitch follows
    "cabin": {"open_hz": 14000.0, "shut_hz": 900.0, "db": -3.0, "speed": 4.0, "gunner": 0.0},      # the world heard from inside the car; gunner = how much of it applies at the open gun window
    # the car's engine: share of top speed where each gear starts, and pitch of the recording at the bottom and top of a gear. A climb makes it work harder (climb) and rev a little more (climb_revs), a drop lets it ease off
    "engine": {"gears": [0.0, 0.3, 0.52, 0.76], "low": 0.42, "top_span": 0.75, "shift": 0.16, "wander": 0.02, "climb": 7.0, "climb_revs": 0.6,
        "pitch": [0.78, 1.28], "idle_pitch": [0.95, 1.9], "pull_gain": 3.0, "cruise": 0.5, "push": 0.5,      # how hard it works: cruising, and that much more with the wheel pushed all the way forward
        "blower_pitch": [0.7, 1.35]},
    "wind_from": 0.35, "skid_from": 1.0, "thud_after": 0.28,
    "doppler": 0.0026,                 # how much the pitch of a passing vehicle bends per metre a second
    "kinds": {"bike": "bike_engine", "bike_smg": "bike_engine", "technical": "truck_engine", "flatbed": "truck_engine", "rammer": "rammer_engine", "boss": "boss_engine"},      # which engine each raider has
    "places": {"desert": "amb_desert", "mojave": "amb_desert", "high_desert": "amb_desert", "red_rock": "amb_desert", "painted": "amb_desert", "grassland": "amb_desert", "scrub": "amb_desert", "badlands": "amb_desert", "dry_lake": "amb_desert", "high_plains": "amb_desert", "plains": "amb_desert", "bigsky": "amb_desert", "golden": "amb_desert",
        "swamp": "amb_swamp", "lowcountry": "amb_swamp", "back_bay": "amb_swamp", "boardwalk": "amb_city", "petro": "amb_city", "city": "amb_city", "sunbelt": "amb_city", "strip": "amb_city", "rust": "amb_city"},
}
var CARGO := {
    "trailer": [{"name": "Lumber", "trailer": "Flatbed"}, {"name": "Scrap steel", "trailer": "Flatbed"}, {"name": "Canned food", "trailer": "Box"},
        {"name": "Water barrels", "trailer": "Box"}, {"name": "Diesel", "trailer": "Tanker", "fragile": true}, {"name": "Salvaged cars", "trailer": "Car hauler"}],
    "trunk": [{"name": "Medicine crate", "fragile": true}, {"name": "Ammo crate"}, {"name": "Seed stock"}, {"name": "Radio parts", "fragile": true},
        {"name": "Moonshine jars", "fragile": true}, {"name": "Tool chest"}],
    "seat": [{"name": "Generator"}, {"name": "Vaccine cooler", "fragile": true}, {"name": "Prisoner", "person": "helpless"},
        {"name": "Captured raider", "person": "helpless"}, {"name": "Hired gun", "person": "armed"}, {"name": "Marshal", "person": "armed"}],
}

var towns := {}
var roads := []
var map := {}
var states := {}         # state code -> full name, for the welcome signs
var adj := {}            # town id -> [{to, miles, hwy, road}]   road = index into roads
var state := {}
var pending_run := {}    # {to, miles, stops, hwy} set by the map, read by the run
var last_summary := {}
var start_town := "FLG"
var regions: Regions

func _ready() -> void:
    for at in [[CFG, "ammo_max"], [CFG.pickups.ammo, "rounds"], [CFG.broke, "ammo"]]: at[0][at[1]] = roundf(float(at[0][at[1]]) * float(CFG.ammo_more))
    var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
    towns = world.towns
    roads = world.roads
    map = world.map
    states = world.get("states", {})
    for id in towns:
        adj[id] = []
    for i in range(roads.size()):
        var r: Dictionary = roads[i]
        adj[r.a].append({"to": r.b, "miles": float(r.miles), "hwy": r.hwy, "road": i})
        adj[r.b].append({"to": r.a, "miles": float(r.miles), "hwy": r.hwy, "road": i})
    start_town = String(world.start)
    regions = Regions.new()
    TryShop.begin()      # (only with its switch: a save of its own to try the shop on)
    if not load_game():
        new_game(start_town, false, OS.get_cmdline_user_args().is_empty())      # (a test switch: not a player)
    gates_changed()

# ---------- the car you drive (note N58): its file, scripts/cars. Everything about it that another car would have otherwise is in there
func car() -> Dictionary: return Cars.of(String(state.get("car", Cars.FIRST)))
func cams() -> Array: return Cars.cams(car())      # the cameras to drive it with, in the order the eye button steps through them
func slots() -> Array: return Cars.slots(car())      # the ids of what can be upgraded on it
func groups() -> Array: return Cars.groups(car())      # the same by the pages of Customize: [{id, name, slots}]
func slot_def(slot: String) -> Dictionary:      # a slot with its parts (CFG.slots), by the names this car has for it
    var own_words: Dictionary = car().called.get(slot, {})
    return CFG.slots[slot] if own_words.is_empty() else (CFG.slots[slot] as Dictionary).merged({"name": own_words.name, "short": own_words.short}, true)
func own(what: String) -> float:      # what the slots that only this car has add to something ("steer", "bend"): 1 = nothing
    var out := 1.0
    for slot in car().only: out *= float(part(slot).get(what, 1.0))
    return out

# ---------- derived numbers
func part(slot: String) -> Dictionary:      # the part fitted in a slot
    return CFG.slots[slot].parts[fitted(slot)]
func fitted(slot: String) -> int:
    return clampi(int(state.fit.get(slot, 0)), 0, CFG.slots[slot].parts.size() - 1)
func owns(slot: String, i: int) -> bool:
    for o in state.owned.get(slot, [0]):
        if int(o) == i:
            return true
    return i == 0
func stance() -> Dictionary: return CFG.stances[clampi(int(state.stance), 0, CFG.stances.size() - 1)]
# (car().share: this car's pros and cons, as shares of the first one's total)
func max_health() -> float: return roundf((float(CFG.base_health) + armor_health()) * float(car().share.health))      # (a whole number: the signs show it as one)
func armor_health() -> float: return float(part("front").health) + float(part("plate").health) + float(part("roof").health)      # what its armor adds, before the car's own share
func tank_gal() -> float: return float(part("tank").gallons) * float(car().share.tank) + float(part("roof").cans_gal)
func mpg() -> float: return float(CFG.mpg) * float(car().share.mpg)
func ammo_max() -> float: return float(CFG.ammo_max) * float(car().share.ammo)      # rounds on board when it is full
func top_speed() -> float: return float(part("engine").speed) * perk("speed") * float(car().share.speed)
func accel() -> float: return float(part("trans").accel) * float(car().share.accel)
func flat_out() -> float: return 1.0 + float(CFG.run.push_power)      # top_speed() is with the wheel in the middle; with it pushed all the way forward the car goes this many times that
func steer() -> float: return float(part("wheels").steer) * float(part("gloves").steer) * float(stance().steer) * perk("steer") * float(car().share.steer) * own("steer")
func shake() -> float: return float(CFG.shake_power) * float(part("gloves").shake) * perk("shake")
func shoulder() -> float: return minf(1.0, float(stance().shoulder) * perk("shoulder") * float(car().share.shoulder))      # share of top speed left off the asphalt
func durability() -> float: return float(CFG.cargo.durability) * perk("cargo")
func tow_fee() -> float: return roundf(float(CFG.tow_fee) * perk("tow") / 5.0) * 5.0
func repair_price() -> float: return float(CFG.repair_per_point) * perk("repair")      # a health point
func gun_damage() -> float: return float(part("gun").damage) * float(part("ammo").mult)
# How big the aiming mark and the cross on a hit are drawn: what the slider in Settings says, 0.5 to 1.5.
func hit_size() -> float:
    var v = state.get("settings", {}).get("hit_size", 1.0)
    return clampf(float(v), float(CFG.sight.hit_least), float(CFG.sight.hit_most)) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 1.0

func gun_range() -> float: return float(part("sight").range)
func gun_hit() -> float: return minf(0.99, float(part("sight").hit) + float(part("shades").aim))
func belt() -> float: return belt_of(fitted("belt"))
func belt_of(i: int) -> float:      # rounds before a pause, with this part of the belt slot
    var mags: Array = car().gun.get("rounds", [])      # (a rifle with magazines has round numbers of its own)
    return float(CFG.slots.belt.parts[i].capacity) * float(car().share.belt) if mags.is_empty() else float(mags[i])
func aim_bonus() -> float: return float(part("shades").aim)
func slot_job(slot: String):      # the load in a cargo spot (scripts/spots.gd), or null
    for j in state.cargo:
        if j.slot == slot:
            return j
    return null
func burn() -> float: return float(CFG.trailer_burn) if slot_job("trailer") != null else 1.0
func range_miles() -> float: return float(state.gas) * mpg() / burn()               # on what is in the tank now
func full_range() -> float: return tank_gal() * mpg() / burn()                      # on a full tank
func gallons_for(miles: float) -> float: return miles / mpg() * burn()
func gas_price() -> float: return float(towns[state.at].gas)

# Which region a town's roads belong to (decides which paint cans turn up there).
func region_of(town: String) -> String:
    for r in CFG.regions:
        if CFG.regions[r].has(towns[town].st):
            return r
    return "farm"

# ---------- the road ahead: what a trip passes, in miles from where it starts
# Which look a state's roads have (CFG.scenery.states). Not the paint regions above: those stay as they were.
func look_of_state(st: String) -> String:
    for look in CFG.scenery.states:
        if CFG.scenery.states[look].has(st):
            return look
    return String(CFG.scenery.fallback)

func state_name(st: String) -> String:
    return String(states.get(st, st))

# Which way a road runs when driven from one town to another: even interstates run east-west, odd ones north-south,
# anything else by the longer side of the map distance.
func heading(from: String, to: String, hwy: String) -> String:
    var dx: float = float(towns[to].x) - float(towns[from].x)
    var dy: float = float(towns[to].y) - float(towns[from].y)
    var east_west: bool = absf(dx) >= absf(dy)
    var num := route_number(hwy)
    if num > 0:
        east_west = num % 2 == 0
    if east_west:
        return "EAST" if dx >= 0.0 else "WEST"
    return "SOUTH" if dy >= 0.0 else "NORTH"

func road_called(hwy: String) -> String: return hwy if hwy.contains("-") else "the " + hwy.replace("FL ", "Florida ")      # in a sentence: "I-40", "the Garden State Parkway"

func route_number(hwy: String) -> int:      # 40 for "I-40"; 0 for a road that is not a numbered interstate
    var h := hwy.strip_edges().to_upper()
    if h.begins_with("I-") and h.substr(2).is_valid_int():
        return int(h.substr(2))
    return 0

# Everything the signs and the scenery need to know about a trip, measured in miles from its start:
#   towns  [{at, town, hwy, control, num}]   each town the trip reaches, the highway that leads to it, the city that highway is signed for
#                                        and the number of the town's own exit ("" = none known)
#   states [{from, to, st}]              which state the road is in
#   lines  [{at, from, to}]              state lines, with the state on each side in driving order
#   exits  [{at, name, num, road, exit}] real towns passed between the map's towns, with the exit's real number ("" = none known), and
#                                        which road and which exit of that road it is
#   posts  [{from, to, hwy, real, by, dir, mile0, mile1}]   the highway really followed, and (when real) its own miles at both ends: they
#                                        start again at state lines and count down when it is driven south or west (mile_at); dir = the way it
#                                        is signed as driven, where the road says so ("dir" in data/world.json, as signed from its "a" end)
#   landmarks [{at, name, kind, side}]   things worth seeing, side "left" or "right" as driven, or "sea": it stands the same way round whichever way you drive
#   looks  [{from, to, look}]            which scenery look each stretch has (CFG.scenery.looks)
#   blend                                how many miles a change of look is spread over on this trip
# Roads store their data from their "a" end; a leg driven the other way is read backwards.
func trip_track(run: Dictionary) -> Dictionary:
    var out := {"miles": float(run.miles), "towns": [], "states": [], "lines": [], "exits": [], "looks": [], "posts": [], "landmarks": []}
    out.blend = float(CFG.scenery.blend_metres) / trip_mpm(run)      # how many miles a change of look is spread over
    var here: String = run.stops[0]
    var at := 0.0
    var looks := []
    for leg in run.legs:
        var road: Dictionary = roads[int(leg.road)]
        var length := float(leg.miles)
        var back: bool = String(road.a) != here
        # state lines on this leg, in driving order
        var cuts := []
        for l in road.get("lines", []):
            if back: cuts.push_front({"at": length - float(l.at), "from": String(l.to), "to": String(l.from)})
            else: cuts.append({"at": float(l.at), "from": String(l.from), "to": String(l.to)})
        var st: String = String(cuts[0].from) if not cuts.is_empty() else String(towns[here].st)
        var from := 0.0
        var spans := []      # this leg's scenery: the states first, then the road's own stretches over them
        for c in cuts:
            out.states.append({"from": at + from, "to": at + float(c.at), "st": st})
            spans.append({"from": from, "to": float(c.at), "look": look_of_state(st)})
            out.lines.append({"at": at + float(c.at), "from": st, "to": String(c.to)})
            st = String(c.to)
            from = float(c.at)
        out.states.append({"from": at + from, "to": at + length, "st": st})
        spans.append({"from": from, "to": length, "look": look_of_state(st)})
        var over: Array = road.get("biomes", [])
        for i in range(over.size()):
            var look := String(over[i].look)
            if not CFG.scenery.looks.has(look):
                continue
            var a := float(over[i].at)
            var b := float(over[i + 1].at) if i + 1 < over.size() else length
            spans = _lay(spans, length - b if back else a, length - a if back else b, look)
        for s in spans:
            looks.append({"from": at + float(s.from), "to": at + float(s.to), "look": s.look})
        var exits := []
        for e in road.get("exits", []):
            var x := {"at": at + (length - float(e.at) if back else float(e.at)), "name": String(e.name), "num": String(e.get("num", "")), "road": int(leg.road), "exit": road.exits.find(e)}
            if back: exits.push_front(x)
            else: exits.append(x)
        out.exits.append_array(exits)
        # the highway really followed and its real miles, stretch by stretch
        var posts: Array = road.get("posts", [])
        var legs_posts := []
        for i in range(posts.size()):
            var p: Dictionary = posts[i]
            var p0 := float(p.at)
            var p1 := float(posts[i + 1].at) if i + 1 < posts.size() else length
            var q := {"from": at + (length - p1 if back else p0), "to": at + (length - p0 if back else p1), "hwy": String(p.hwy), "real": p.has("from"), "by": p.has("by")}
            if p.has("dir"): q.dir = AGAINST[String(p.dir)] if back else String(p.dir)
            if q.real:
                q.mile0 = float(p.to if back else p.from)
                q.mile1 = float(p.from if back else p.to)
            if back: legs_posts.push_front(q)
            else: legs_posts.append(q)
        if posts.is_empty(): legs_posts.append({"from": at, "to": at + length, "hwy": String(leg.hwy), "real": false})
        out.posts.append_array(legs_posts)
        var marks := []
        for m in road.get("landmarks", []):
            var k: Dictionary = m.duplicate()
            k.at = at + (length - float(m.at) if back else float(m.at))
            if back: k.side = {"left": "right", "right": "left"}.get(String(m.get("side", "")), m.get("side", ""))
            if back: marks.push_front(k)
            else: marks.append(k)
        out.landmarks.append_array(marks)
        var control: Array = road.get("control", [])
        var ends: Array = road.get("ends", [])
        at += length
        here = leg.to
        out.towns.append({"at": at, "town": here, "hwy": String(leg.hwy), "control": String(control[0 if back else 1]) if control.size() == 2 else String(towns[here].name),
            "num": String(ends[0 if back else 1]) if ends.size() == 2 else ""})
    # city scenery around the big towns the trip starts at, passes and ends at
    var mark := 0.0
    for i in range(run.stops.size()):
        var reach := float(towns[run.stops[i]].get("metro", 0.0))
        if reach > 0.0:
            var ring: Array = CFG.scenery.metro_looks.get(run.stops[i], CFG.scenery.metro_looks.other)      # [its middle, its edge]
            looks = _lay(looks, maxf(0.0, mark - reach), minf(out.miles, mark + reach), String(ring[1]))
            reach *= float(CFG.scenery.metro_middle)
            looks = _lay(looks, maxf(0.0, mark - reach), minf(out.miles, mark + reach), String(ring[0]))
        if i < run.legs.size():
            mark += float(run.legs[i].miles)
    out.looks = _tidy(looks, float(out.blend))
    return out

# The stretch of highway at a mile of a trip ({} past its ends), and the real mile a marker there would show (-1 = not known).
func post_at(t: Dictionary, at: float) -> Dictionary:
    for p in t.posts:
        if at < float(p.to): return p
    return t.posts[-1] if not t.posts.is_empty() else {}

# The direction on a sign at a mile of a trip: what the road says itself ("dir"), else by the way the real miles count there, or by the map when they are not known.
const AGAINST := {"NORTH": "SOUTH", "SOUTH": "NORTH", "EAST": "WEST", "WEST": "EAST"}
func sign_heading(t: Dictionary, at: float, fallback: String) -> String:
    var p := post_at(t, at)
    if p.has("dir"): return String(p.dir)
    var num := route_number(String(p.get("hwy", "")))
    if num <= 0 or num > 99 or not p.get("real", false) or p.get("by", false): return fallback
    var up: bool = float(p.mile1) > float(p.mile0)
    return ("EAST" if up else "WEST") if num % 2 == 0 else ("NORTH" if up else "SOUTH")

func mile_at(t: Dictionary, at: float) -> float:
    var p := post_at(t, at)
    if not p.get("real", false): return -1.0
    return lerpf(float(p.mile0), float(p.mile1), clampf((at - float(p.from)) / maxf(0.01, float(p.to) - float(p.from)), 0.0, 1.0))

# Lays one stretch over a list of back-to-back stretches, replacing whatever was there.
func _lay(spans: Array, from: float, to: float, look: String) -> Array:
    if to <= from:
        return spans
    var out := []
    var placed := false
    for s in spans:
        if float(s.to) <= from or float(s.from) >= to:
            out.append(s)
            continue
        if float(s.from) < from:
            out.append({"from": s.from, "to": from, "look": s.look})
        if not placed:
            out.append({"from": from, "to": to, "look": look})
            placed = true
        if float(s.to) > to:
            out.append({"from": to, "to": s.to, "look": s.look})
    return out

# Joins neighbours with the same look and folds any stretch too short to blend into the one before it.
func _tidy(spans: Array, shortest: float) -> Array:
    var out := []
    for s in spans:
        if float(s.to) <= float(s.from):
            continue
        if not out.is_empty() and (out[-1].look == s.look or float(s.to) - float(s.from) < shortest):
            out[-1].to = s.to
        else:
            out.append({"from": s.from, "to": s.to, "look": s.look})
    if out.size() > 1 and float(out[0].to) - float(out[0].from) < shortest:      # a short first stretch joins the second
        out[1].from = out[0].from
        out.remove_at(0)
    var joined := []
    for s in out:
        if not joined.is_empty() and joined[-1].look == s.look: joined[-1].to = s.to
        else: joined.append(s)
    return joined

# What is wrong with the sign and scenery data in data/world.json, as a list of plain sentences (empty = all good).
# Checks: every position lies inside its road and in order; the states along a road start with the state of its "a"
# town, follow on from one another and end with the state of its "b" town; names and looks exist; a road's miles fit the
# distance between its towns on the map (CFG.map_scale); exit numbers are text; the real miles run the right way and start
# again at state lines (_post_problems); a direction is one of four, a road's least time fits its miles; landmarks lie inside the road.
func world_problems() -> Array:
    var out := []
    for id in towns:
        var t: Dictionary = towns[id]
        if not states.has(t.st):
            out.append("%s is in a state with no name in \"states\": %s" % [t.name, t.st])
        if float(t.get("metro", 0.0)) < 0.0:
            out.append("%s has a metro size below zero" % t.name)
        for load in t.get("ships", []):
            if not CFG.town_jobs.has(load): out.append("%s ships \"%s\", which nobody knows (CFG.town_jobs)" % [t.name, load])
        if t.has("ships") and not t.get("depot", false): out.append("%s ships loads and is no depot" % t.name)
    for r in roads:
        if not towns.has(r.a) or not towns.has(r.b):
            out.append("a road points at a town that does not exist (%s to %s)" % [r.a, r.b])
            continue
        var label := "%s, %s to %s" % [r.hwy, towns[r.a].name, towns[r.b].name]
        var miles := float(r.miles)
        var line := Vector2(towns[r.a].x, towns[r.a].y).distance_to(Vector2(towns[r.b].x, towns[r.b].y)) * float(CFG.map_scale.miles_per_unit)
        if miles < line * (1.0 - float(CFG.map_scale.shorter)) or miles > line * (1.0 + float(CFG.map_scale.longer)):
            out.append("%s: %d miles does not fit the map, where its towns are %d miles apart in a straight line" % [label, int(miles), int(line)])
        var st: String = towns[r.a].st
        var last := 0.0
        for l in r.get("lines", []):
            if float(l.at) <= last or float(l.at) >= miles:
                out.append("%s: the state line at mile %s is outside the road or out of order" % [label, str(l.at)])
            if String(l.from) != st:
                out.append("%s: the state line at mile %s leaves %s, but the road is in %s there" % [label, str(l.at), l.from, st])
            for side in [l.from, l.to]:
                if not states.has(side):
                    out.append("%s: state %s has no name in \"states\"" % [label, side])
            st = String(l.to)
            last = float(l.at)
        if st != String(towns[r.b].st):
            out.append("%s: the states along the road end in %s, but %s is in %s" % [label, st, towns[r.b].name, towns[r.b].st])
        last = 0.0
        for e in r.get("exits", []):
            if float(e.at) <= last or float(e.at) >= miles:
                out.append("%s: the exit at mile %s is outside the road or out of order" % [label, str(e.at)])
            if String(e.get("name", "")).strip_edges() == "":
                out.append("%s: the exit at mile %s has no name" % [label, str(e.at)])
            if e.has("num") and (typeof(e.num) != TYPE_STRING or String(e.num).strip_edges() == ""):
                out.append("%s: the exit number at mile %s is empty or not text" % [label, str(e.at)])
            last = float(e.at)
        out.append_array(_post_problems(r, label))
        for p in r.get("posts", []):
            if p.has("dir") and not AGAINST.has(p.dir): out.append("%s: \"%s\" at mile %s is no direction (NORTH, SOUTH, EAST or WEST)" % [label, str(p.dir), str(p.at)])
        if r.has("secs") and (not typeof(r.secs) in [TYPE_INT, TYPE_FLOAT] or float(r.secs) < run_seconds(miles) or float(r.secs) > float(CFG.run_max_sec)):
            out.append("%s: secs is %s, but %d miles take %d seconds anyway and no drive may take more than %d" % [label, str(r.secs), int(miles), int(run_seconds(miles)), int(CFG.run_max_sec)])
        for m in r.get("landmarks", []):
            if float(m.get("at", -1.0)) < 0.0 or float(m.get("at", -1.0)) > miles:
                out.append("%s: the landmark \"%s\" is outside the road" % [label, m.get("name", "")])
            if not m.get("side", "right") in ["left", "right", "sea"]: out.append("%s: the landmark \"%s\" stands on no side there is (left, right or sea)" % [label, m.get("name", "")])
        if r.has("ends") and (typeof(r.ends) != TYPE_ARRAY or r.ends.size() != 2 or typeof(r.ends[0]) != TYPE_STRING or typeof(r.ends[1]) != TYPE_STRING):
            out.append("%s: ends needs two exit numbers as text, the one in %s and the one in %s" % [label, towns[r.a].name, towns[r.b].name])
        if r.has("control") and (typeof(r.control) != TYPE_ARRAY or r.control.size() != 2 or String(r.control[0]) == "" or String(r.control[1]) == ""):
            out.append("%s: control needs two cities, the one toward %s and the one toward %s" % [label, towns[r.a].name, towns[r.b].name])
        last = -1.0
        for b in r.get("biomes", []):
            if float(b.at) <= last or float(b.at) >= miles:
                out.append("%s: the scenery stretch at mile %s is outside the road or out of order" % [label, str(b.at)])
            if not CFG.scenery.looks.has(String(b.get("look", ""))):
                out.append("%s: there is no scenery look called \"%s\"" % [label, b.get("look", "")])
            last = float(b.at)
    out.append_array(regions.problems())
    return out

# The real miles along a road ("posts"): stretches in order from its start, a new one at every state line; miles that count up to the
# north and east as interstates do; and a new state starts (or ends) at 0, unless the count runs on over the line as Georgia's I-24
# does. A stretch with "by" shows the miles of another highway it shares the road with, which may run the other way.
func _post_problems(r: Dictionary, label: String) -> Array:
    var out := []
    var posts: Array = r.get("posts", [])
    if posts.is_empty(): return out
    var last := -1.0
    if float(posts[0].at) != 0.0: out.append("%s: the mile data does not start at the road's start" % label)
    var cuts := {}
    for p in posts:
        if float(p.at) <= last or float(p.at) >= float(r.miles): out.append("%s: the mile data at mile %s is outside the road or out of order" % [label, str(p.at)])
        last = float(p.at)
        cuts[float(p.at)] = true
        if p.has("from") != p.has("to"): out.append("%s: the mile data at mile %s needs both its first and its last mile" % [label, str(p.at)])
        if not p.has("from"): continue
        if float(p.from) < 0.0 or float(p.to) < 0.0 or float(p.from) == float(p.to): out.append("%s: the mile data at mile %s does not count" % [label, str(p.at)])
        var num := route_number(String(p.hwy))
        if num <= 0 or num > 99 or p.has("by") or String(p.hwy) != String(r.hwy): continue      # only two-digit interstates follow the rule for sure
        var way := Vector2(float(towns[r.b].x) - float(towns[r.a].x), float(towns[r.b].y) - float(towns[r.a].y)).normalized().abs()
        if (way.x if num % 2 == 0 else way.y) < float(CFG.map_scale.clear_way): continue      # the map's straight line hardly goes that way
        var up: bool = heading(r.a, r.b, String(p.hwy)) in ["EAST", "NORTH"]
        if (float(p.to) > float(p.from)) != up: out.append("%s: the miles of %s count the wrong way at mile %s" % [label, p.hwy, str(p.at)])
    for l in r.get("lines", []):
        if not cuts.has(float(l.at)):
            out.append("%s: no mile data starts at the state line at mile %s" % [label, str(l.at)])
            continue
        for i in range(1, posts.size()):
            if float(posts[i].at) != float(l.at) or not posts[i].has("from") or not posts[i - 1].has("from") or posts[i].has("by") or posts[i - 1].has("by"): continue
            var low := minf(float(posts[i].from), float(posts[i - 1].to))
            if low > float(CFG.map_scale.line_slack) and absf(float(posts[i].from) - float(posts[i - 1].to)) > float(CFG.map_scale.line_slack):
                out.append("%s: the miles do not start again at the state line at mile %s" % [label, str(l.at)])
    return out

func run_days(miles: float) -> float: return maxf(0.5, roundf(miles / float(CFG.miles_per_day) * 2.0) / 2.0)
func run_seconds(miles: float) -> float: return clampf(miles * float(CFG.run_sec_per_mile), float(CFG.run_min_sec), float(CFG.run_max_sec))
# How much road slides past per mile of a trip, metres: a run squeezes its miles into run_seconds at world_speed.
func metres_per_mile(miles: float) -> float: return float(CFG.world_speed) * run_seconds(miles) / maxf(1.0, miles)

# One run can go on past depots (note N17). Its time grows with the stretches between them, so a long trip is not squeezed into the time of a
# short one and its signs, exits and events keep their room.
# A short road with a lot on it can ask for more time than its miles would get: "secs" of a road in data/world.json.
func stretches(trip: Dictionary) -> Array:      # [{from, to, town, secs}] in miles of the trip; town = the depot at its end, secs = how long it takes
    var out := []
    var at := 0.0
    var from := 0.0
    var least := 0.0
    for i in range(trip.legs.size()):
        at += float(trip.legs[i].miles)
        if trip.legs[i].has("road"): least = maxf(least, float(roads[int(trip.legs[i].road)].get("secs", 0.0)))
        if towns[trip.legs[i].to].depot or i == trip.legs.size() - 1:
            out.append({"from": from, "to": at, "town": String(trip.legs[i].to), "secs": maxf(run_seconds(at - from), least)})
            from = at
            least = 0.0
    return out
func stretch_seconds(trip: Dictionary, from: float, to: float) -> float:      # how long the stretch between these two miles takes
    for s in stretches(trip): if absf(float(s.from) - from) < 0.01 and absf(float(s.to) - to) < 0.01: return float(s.secs)
    return run_seconds(to - from)
func trip_seconds(trip: Dictionary) -> float:
    if trip.has("mpm"): return float(trip.miles) * float(trip.mpm) / float(CFG.world_speed)      # (a run to a boss has road put in for the fight: scripts/run_boss.gd)
    var secs := 0.0
    for s in stretches(trip): secs += float(s.secs)
    return secs
func trip_mpm(trip: Dictionary) -> float: return float(CFG.world_speed) * trip_seconds(trip) / maxf(1.0, float(trip.miles))      # metres of road for a mile of this trip

# What the car looks like right now, for CarRig: which part is fitted in each slot and what is on board.
func look() -> Dictionary:
    var load := {}      # cargo spot -> what lies or sits there
    for j in state.cargo: if j.slot != "trailer": load[j.slot] = "item" if j.person == "" else String(j.person)
    return {"front": fitted("front"), "plate": fitted("plate"), "win": fitted("win"), "roof": fitted("roof"), "engine": fitted("engine") + 1,
        "fuel": fitted("tank"), "rim": fitted("wheels"), "stance": int(state.stance),
        "paint": paint().color, "finish": String(state.finish), "livery": livery_look(String(state.livery))[0], "stripe": livery_look(String(state.livery))[1], "extras": state.extras_on.duplicate(), "load": load,
        "driver_handgun": bool(part("handgun").on), "gunner_handgun": false,
        "gloves": fitted("gloves") > 0, "shades": fitted("shades") > 0, "headgun": fitted("headgun"), "gun": fitted("gun") + 1, "rocket": fitted("rocket"), "warhead": fitted("warhead")}.merged(own_look())
func own_look() -> Dictionary:      # the slots only this car has
    var out := {}
    for slot in car().only: out[slot] = fitted(slot)
    if car().parts.has("noses"): out.nose = int(state.nose)      # which headlights
    return out

# ---------- damage: where hits land and what shows (a proposal, see the overview)
func zone_state(z: String) -> int:      # 0 fine, 1 dented, 2 torn off (bolt-on parts) or ripped (welded panels)
    var d := float(state.dmg.get(z, 0.0))
    return 2 if d >= float(CFG.damage.tear_at) else (1 if d >= float(CFG.damage.dent_at) else 0)
func zone_torn(z: String) -> bool: return zone_state(z) == 2 and bool(car().zones.get(z, {}).get("bolt_on", false))
# The zone that takes the hits meant for this one: itself, or on a car that does not have it the one its file names. "" = nothing takes them.
func zone_here(z: String) -> String: return z if car().zones.has(z) else String(car().get("instead", {}).get(z, ""))
func glass_state(k: String) -> int:      # 0 fine, 1 cracked, 2 shattered
    var d := float(state.glass.get(k, 0.0))
    return 2 if d >= 1.0 else (1 if d >= float(CFG.damage.crack_at) else 0)
func wear() -> int:                      # 0 clean, 1 light, 2 heavy
    var hf: float = float(state.health) / max_health()
    var w := 2 if hf < float(CFG.damage.wear_heavy) else (1 if hf < float(CFG.damage.wear_light) else 0)
    return maxi(w, 1 if bool(state.get("holed", false)) else 0)
func body_damaged() -> bool:
    for z in state.dmg:
        if float(state.dmg[z]) > 0.0: return true
    for k in state.glass:
        if float(state.glass[k]) > 0.0: return true
    return false
func ram_factor() -> float:              # a torn-off front end protects nothing until it is repaired
    return (1.0 if zone_torn("bumpF") else float(part("front").ram)) * float(car().share.ram)

# One hit: takes "amount" off health and lands it on the zones its source names. side is "L" (driver) or "R" (gun side).
# Returns the zones and panes whose look just changed, e.g. [{"zone": "hood", "state": 2}, {"glass": "ws", "state": 1}].
func hit(amount: float, source: String, side := "L") -> Array:
    state.health = float(state.health) - amount
    var D: Dictionary = CFG.damage
    var C := car()
    var src: Dictionary = D.sources.get(source, {})
    var changes := []
    for zs in src.get("zones", []):
        var z := zone_here(String(zs[0]).replace("?", side))
        if z == "": continue
        var before := zone_state(z)
        var shield := 1.0 - (float(D.plate_shield) * fitted("plate") if D.plated.has(z) else 0.0)
        state.dmg[z] = minf(1.0, float(state.dmg.get(z, 0.0)) + amount * float(zs[1]) * shield / float(C.zones[z].hp))
        if zone_state(z) != before:
            changes.append({"zone": z, "state": zone_state(z)})
    if src.has("glass"):
        var k: String = src.glass[0]
        if k == "side":
            k = "dw" if side == "L" else "gw"
        if C.panes.has(k):
            var gb := glass_state(k)
            state.glass[k] = minf(1.0, float(state.glass.get(k, 0.0)) + amount * float(src.glass[1]) * float(part("win").grab) / float(C.panes[k].hp))
            if glass_state(k) != gb:
                changes.append({"glass": k, "state": glass_state(k)})
    if src.get("holes", false):
        state.holed = true
    return changes

func wreck_damage() -> void:            # what a wreck leaves the car looking like
    for of in CFG.damage.wreck.zones:
        var z := zone_here(of)
        if z != "": state.dmg[z] = maxf(float(state.dmg.get(z, 0.0)), float(CFG.damage.wreck.zones[of]))
    for k in CFG.damage.wreck.glass:
        if car().panes.has(k): state.glass[k] = maxf(float(state.glass.get(k, 0.0)), float(CFG.damage.wreck.glass[k]))
    state.holed = true

# A short list of what is wrong with the body, for the garage and the run summary.
func damage_report() -> Array:
    var torn := []
    var ripped := 0
    var dented := 0
    var C := car()
    for z in C.zones:
        match zone_state(z):
            2:
                if bool(C.zones[z].bolt_on): torn.append(String(C.zones[z].name).to_lower())
                else: ripped += 1
            1: dented += 1
    var out := []
    if not torn.is_empty(): out.append("torn off: " + ", ".join(torn))
    if ripped > 0: out.append("%d panel%s ripped" % [ripped, "" if ripped == 1 else "s"])
    if dented > 0: out.append("%d dented" % dented)
    var broken := []
    for k in C.panes:
        if glass_state(k) > 0:
            broken.append("%s %s" % [String(C.panes[k].name).to_lower(), "cracked" if glass_state(k) == 1 else "shattered"])
    if not broken.is_empty(): out.append(", ".join(broken))
    return out

# ---------- parts: buy the next one in a slot, fit anything you own for free
#   "fitted" | "owned" | "buy" (next in line and you can pay) | "short" (next in line, not enough cash) | "locked" (needs the one before it)
func part_state(slot: String, i: int) -> String:
    if i > 0 and needs_launcher(slot): return "locked"
    if fitted(slot) == i:
        return "fitted"
    if owns(slot, i):
        return "owned"
    if not owns(slot, i - 1):
        return "locked"
    return "buy" if float(state.cash) >= float(CFG.slots[slot].parts[i].cost) else "short"

func _refit(slot: String, i: int) -> void:      # swapping armor or tanks keeps the damage and the gas you had
    var hp0 := max_health()
    state.fit[slot] = i
    state.health = clampf(float(state.health) + max_health() - hp0, 1.0, max_health())
    state.gas = minf(float(state.gas), tank_gal())

func buy_part(slot: String, i: int) -> bool:
    if part_state(slot, i) != "buy":
        return false
    state.cash = float(state.cash) - float(CFG.slots[slot].parts[i].cost)
    if not state.owned.has(slot):
        state.owned[slot] = [0]
    state.owned[slot].append(i)
    _refit(slot, i)
    if slot == "rocket" and i == 1 or slot == "rack": state.rockets = rack()      # it comes loaded
    Savings.tidy()
    Guide.bought(slot)
    CarShop.look()      # (far enough for another car to go on sale?)
    save_game()
    return true

func fit_part(slot: String, i: int) -> bool:
    if not owns(slot, i) or refit_strands(slot, i) != "":
        return false
    _refit(slot, i)
    save_game()
    return true

func set_stance(i: int) -> void:
    state.stance = clampi(i, 0, CFG.stances.size() - 1)
    save_game()

# How far the car you drive is upgraded: upgrades owned out of all there are for it (the stock part of each slot does not count). Owned,
# not fitted, so refitting an old part does not make the road easier. (How far you are, on the best of your cars: MyCars.most().)
func upgrade_share() -> float:
    var have := 0
    var all := 0
    for slot in slots():
        all += CFG.slots[slot].parts.size() - 1
        have += owned_count(slot) - 1
    return clampf(float(have) / float(maxi(1, all)), 0.0, 1.0)
func zombie_count_mult() -> float: return lerpf(float(CFG.threat.count[0]), float(CFG.threat.count[1]), upgrade_share())

# How much of all the armor there is this car carries: 0 on a new car, 1 with the toughest front, plating and roof. How hard things hit goes by this and not by
# upgrade_share(): a player who spent his money on a sight and gloves has a new car's health, and must not be hit like a tank.
func armor_share() -> float:
    var most := 0.0
    var least := 0.0
    for slot in ["front", "plate", "roof"]:
        var all: Array = CFG.slots[slot].parts.map(func(p): return float(p.health))
        most += all.max()
        least += all[0]
    return clampf((armor_health() - least) / maxf(1.0, most - least), 0.0, 1.0)      # (its share of health is a pro or a con, not armor)
func hurt_mult() -> float: return lerpf(float(CFG.threat.hurt[0]), float(CFG.threat.hurt[1]), armor_share())
func big_hit_mult() -> float:
    var fronts: Array = CFG.slots.front.parts.map(func(p): return float(p.health))
    return lerpf(float(CFG.threat.big_hit[0]), float(CFG.threat.big_hit[1]), clampf(float(part("front").health) / maxf(1.0, fronts.max()), 0.0, 1.0))
func zombie_tough_mult() -> float: return lerpf(float(CFG.threat.tough[0]), float(CFG.threat.tough[1]), upgrade_share())

# How dangerous the country is at this mile of a trip: 1 (home) to 4, by the region the road is in there (data/regions.json).
# Zombies and raiders come more often, tougher and better paid with it. Testing:  -- --tier=3
var _test_tier := -1
func danger_tier(trip: Dictionary, mile: float) -> int:
    if _test_tier < 0:
        _test_tier = 0
        for a in OS.get_cmdline_user_args():
            if a.begins_with("--tier="): _test_tier = clampi(int(a.trim_prefix("--tier=")), 1, 4)
    if _test_tier > 0: return _test_tier
    return int(regions.span_at(trip, mile).tier) if trip.has("legs") else 1

# Zombies at a danger tier against this car: x = how many times as often, y = how many times as tough. Car and country together are capped.
func zombie_threat(tier: int) -> Vector2:
    var d: Dictionary = CFG.danger
    return Vector2(minf(float(d.most.count), zombie_count_mult() * float(d.count[tier - 1])) * perk("crowd"), minf(float(d.most.tough), zombie_tough_mult() * float(d.tough[tier - 1])))

# Is the way along this road (index into roads) to the town "to" held shut by a boss that has not been beaten (note N9)? Every search for a way
# asks this one function: routes, range, job boards, free travel and where a wreck is towed. Leave "to" out to ask about either direction.
# state.gates = the regions whose boss is beaten. A gate only shuts the way into its region.
var _past := ""      # planning a challenge: the gates of this region count as open ("*" = all of them)
func gate_closed(road: int, to := "") -> bool: return gate_on(road, to) != ""

func gate_on(road: int, to := "") -> String:      # the region whose boss stands there, or ""
    if not regions.on_road.has(road) or _past == "*" or not CFG.boss.gates: return ""
    for g in regions.on_road[road]:
        if (to == "" or g.into == to) and g.boss != _past and not state.get("gates", []).has(g.boss): return g.boss
    return ""

func held(region: String) -> bool: return CFG.boss.gates and regions.guarded().has(region) and not state.get("gates", []).has(region)

# Works something out as if the gates of a region (or all, "*") were open.
func _as_if_open(region: String, what: Callable):
    var was := _past
    _past = region
    var out = what.call()
    _past = was
    return out

# The first region whose boss stands between the car and a depot that cannot be reached ("" = none: it is open, or there is no road at all).
func held_by(to: String) -> String: return _first_gate(state.at, to)

func _first_gate(from: String, to: String) -> String:
    if depot_miles(from, to) < INF: return ""
    var way: Dictionary = _as_if_open("*", func(): return route(from, to))
    for leg in way.get("legs", []):
        var g := gate_on(int(leg.road), leg.to)
        if g != "": return g
    return ""

# The drive that meets a region's boss: to the nearest depot behind his gates that this car can get to, as from plan_drive(), with
#   gate   the region            ways   the towns of each leg of the marks (they cannot be asked for later: the road is shut)
#   run.gate {"region", "leg", "at", "in_leg"}   if the fight is on the first run of the drive: on which of its legs, and at which mile of the run and of that leg
# {} when nothing behind his gates can be reached even with them open (another boss stands before him). kind "far" = this car lacks the range.
func plan_challenge(region: String) -> Dictionary:
    return _as_if_open(region, func():
        var ids: Array = towns.keys().filter(func(id): return towns[id].depot and regions.of_town(id).id == region and depot_miles(state.at, id) < INF)
        ids.sort_custom(func(a, b): return depot_miles(state.at, a) < depot_miles(state.at, b))
        if ids.is_empty(): return {}
        var plan := {}
        for id in ids:      # the shortest way counting its fuel stops
            var p := plan_drive(id)
            if plan.is_empty() or (p.kind != "far" and (plan.kind == "far" or float(p.marks[-1].total) < float(plan.marks[-1].total))): plan = p
        plan.gate = region
        if plan.kind == "far": return plan
        plan.ways = []
        var here: String = state.at
        for m in plan.marks:
            plan.ways.append(route(here, m.town).stops)
            here = m.town
        var at := 0.0
        for i in range(plan.run.legs.size()):
            var leg: Dictionary = plan.run.legs[i]
            if regions.on_road.get(int(leg.road), []).any(func(g): return g.boss == region and g.into == leg.to):
                var in_leg: float = regions.stands_at(int(leg.road), leg.to) * float(leg.miles)
                plan.run.gate = {"region": region, "leg": i, "at": at + in_leg, "in_leg": in_leg}
                break
            at += float(leg.miles)
        return plan)

# What the map says about a car's chances against a region's boss: 0 = far from ready, 1 = close, 2 = ready (scripts/boss_ready.gd).
func boss_chance(region: String) -> int: return BossReady.chance(region)
func boss_bounty(region: String) -> float: return float(CFG.boss.tier.bounty[clampi(int(regions.by_id[region].tier), 1, 4) - 1])

# A boss is beaten: every road into his region is open for good. Saved at once, so nothing that happens on the rest of the run can take it back.
func open_gate(region: String) -> void:
    if not state.gates.has(region): state.gates.append(region)
    gates_changed()
    save_game()

# Gates that are new to a save (all of them, the first time an older one is loaded) must never lock a player in or cut off a load: whatever
# region the car is in or a load on board goes to counts as beaten, and so does every one on the way from there to the start and to the car.
func _gates_arrive() -> void:
    if not CFG.boss.gates: return
    var new_ones: Array = regions.guarded().filter(func(id): return not state.gates_known.has(id))
    if new_ones.is_empty(): return
    var ways := [[start_town, state.at]]
    for j in state.cargo: ways.append([state.at, j.dest])
    for w in ways:
        var ends := [regions.of_town(w[0]).id, regions.of_town(w[1]).id]
        for leg in _as_if_open("*", func(): return route(w[0], w[1])).get("legs", []):
            for g in regions.on_road.get(int(leg.road), []):
                if g.into == leg.to: ends.append(g.boss)
        for id in ends:
            if new_ones.has(id) and not state.gates.has(id): state.gates.append(id)
    state.gates_known.append_array(new_ones)

# Call after a gate was opened, or the list of gates changed: distances are worked out again, and a load whose drop now lies behind a
# closed road is to be left at the open depot nearest to it instead, so nothing on board is ever stranded.
func gates_changed() -> void:
    _depot_dist = {}
    for j in state.cargo + state.waiting:
        if depot_miles(state.at, j.dest) < INF: continue
        var best := ""
        var to := Vector2(towns[j.dest].x, towns[j.dest].y)
        for id in _depot_dist[state.at]:
            if best == "" or Vector2(towns[id].x, towns[id].y).distance_to(to) < Vector2(towns[best].x, towns[best].y).distance_to(to): best = id
        j.dest = best
    if state.board.any(func(j): return depot_miles(state.at, j.dest) == INF):      # and nothing on the board leads through a closed road
        state.board = state.board.filter(func(j): return depot_miles(state.at, j.dest) < INF)
        if state.board.is_empty(): refresh_board()

# Is there a part in these slots (all of them if none are named) that can be bought right now? The green mark in the menus.
func can_upgrade(in_slots := []) -> bool:
    for slot in (in_slots if not in_slots.is_empty() else slots()):
        for i in range(CFG.slots[slot].parts.size()):
            if part_state(slot, i) == "buy": return true
    return false

func owned_count(slot: String) -> int:
    var n := 0
    for i in range(CFG.slots[slot].parts.size()):
        if owns(slot, i):
            n += 1
    return n

# ---------- roads: shortest path over the interstate network
func distances(from: String) -> Dictionary:
    var dist := {from: 0.0}
    var prev := {}
    var open := [from]
    while not open.is_empty():
        var best := 0
        for i in range(open.size()):
            if dist[open[i]] < dist[open[best]]:
                best = i
        var cur: String = open[best]
        open.remove_at(best)
        for e in adj[cur]:
            if gate_closed(int(e.road), e.to): continue
            var nd: float = dist[cur] + e.miles
            if not dist.has(e.to) or nd < dist[e.to]:
                dist[e.to] = nd
                prev[e.to] = {"from": cur, "hwy": e.hwy, "miles": e.miles, "road": e.road}
                if not open.has(e.to):
                    open.append(e.to)
    return {"dist": dist, "prev": prev}

func route(from: String, to: String) -> Dictionary:
    var d := distances(from)
    if not d.dist.has(to):
        return {}
    var stops := [to]
    var legs := []
    var cur := to
    while cur != from:
        var p: Dictionary = d.prev[cur]
        legs.push_front({"to": cur, "hwy": p.hwy, "miles": p.miles, "road": p.road})
        cur = p.from
        stops.push_front(cur)
    return {"to": to, "miles": float(d.dist[to]), "stops": stops, "legs": legs}

# ---------- trips and range
var _depot_dist := {}     # depot -> {depot: miles}, filled on first use
var _dist_gates := 0      # which gates were open when it was: another save, a new game or a win starts it afresh
func depot_miles(a: String, b: String) -> float:
    var open_now := hash([state.get("gates", []), CFG.boss.gates, _past])
    if open_now != _dist_gates:
        _dist_gates = open_now
        _depot_dist = {}
    if not _depot_dist.has(a):
        var d: Dictionary = distances(a).dist
        _depot_dist[a] = {}
        for id in d:
            if towns[id].depot:
                _depot_dist[a][id] = float(d[id])
    return float(_depot_dist[a].get(b, INF))

# The depots to stop at on the way to "to" so that no leg is longer than max_leg miles (fewest miles overall).
# Returns [] when there is no such chain.
func hops(from: String, to: String, max_leg: float) -> Array:
    var dist := {from: 0.0}
    var prev := {}
    var open := [from]
    while not open.is_empty():
        var best := 0
        for i in range(open.size()):
            if dist[open[i]] < dist[open[best]]:
                best = i
        var cur: String = open[best]
        open.remove_at(best)
        if cur == to:
            break
        for id in towns:
            if not towns[id].depot or id == cur:
                continue
            var leg := depot_miles(cur, id)
            if leg > max_leg:
                continue
            var nd: float = dist[cur] + leg
            if not dist.has(id) or nd < dist[id]:
                dist[id] = nd
                prev[id] = cur
                if not open.has(id):
                    open.append(id)
    if not dist.has(to):
        return []
    var chain := [to]
    while chain[0] != from:
        chain.push_front(prev[chain[0]])
    return chain

# What the map offers for a destination: drive straight there, make the first leg, or (inside the risk margin) risk it.
#   kind: "direct" | "leg" | "far" (no chain of depots reaches it on this tank size; "after_trailer" names the trailer's
#   drop when getting rid of the trailer there would put it in reach)
func plan_trip(to: String) -> Dictionary:
    var miles := depot_miles(state.at, to)
    var full := full_range()
    var out := {"to": to, "miles": miles, "kind": "direct", "first": to, "stops": [], "risk": false}
    if miles <= full:
        return out
    out.risk = miles <= full * float(CFG.gas_risk_factor)
    var chain := hops(state.at, to, full)
    if chain.is_empty():
        out.kind = "far"
        var tow = slot_job("trailer")      # too far while towing, but in reach once the trailer is dropped?
        if tow != null and tow.dest != to and not hops(state.at, tow.dest, full).is_empty() and not hops(tow.dest, to, full * burn()).is_empty():
            out.after_trailer = tow.dest
        return out
    out.kind = "leg"
    out.first = chain[1]
    out.stops = chain.slice(1)
    return out

# A drive through these depots in order, as one trip: {to, miles, stops, legs}.
func trip_through(chain: Array) -> Dictionary:
    var out := {"to": chain[-1], "miles": 0.0, "stops": [chain[0]], "legs": []}
    for i in range(1, chain.size()):
        var r := route(chain[i - 1], chain[i])
        out.legs += r.legs
        out.stops += r.stops.slice(1)
        out.miles += float(r.miles)
    return out

# The same trip, ending at the first place this is true for (or where it ended anyway).
func cut_trip(trip: Dictionary, ends_at: Callable) -> Dictionary:
    var miles := 0.0
    for i in range(trip.legs.size()):
        miles += float(trip.legs[i].miles)
        if ends_at.call(String(trip.legs[i].to)): return {"to": String(trip.legs[i].to), "miles": miles, "stops": trip.stops.slice(0, i + 2), "legs": trip.legs.slice(0, i + 1)}
    return trip

# Planning a drive to any depot, loaded or empty (notes N14 and N17). On top of plan_trip:
#   run    the next run, ready for pending_run. It goes past every depot on the way up to the first one with a drop, or to the end of the trip.
#          run.fuel = the depots on it where the tank has to be filled; run.final = where the whole trip ends
#   gas    about what the gas of the whole drive costs
#   marks  what happens on the way, in order: [{town, miles since the one before, what "fuel" | "drop" | "end", day}]
# straight = risk it: the shortest way, hoping for gas cans.
func plan_drive(to: String, straight := false) -> Dictionary:
    var out := plan_trip(to)
    if out.kind == "far" and not straight: return out
    var chain: Array = [state.at] + (out.stops if out.kind == "leg" and not straight else [to])
    var whole := trip_through(chain)
    var fuel: Array = chain.slice(1, -1)
    var has_drop := func(id: String) -> bool: return state.cargo.any(func(j): return j.dest == id)
    out.run = cut_trip(whole, has_drop)
    out.run.final = to
    out.run.fuel = fuel.filter(func(id): return id != out.run.to and out.run.stops.has(id))
    out.marks = []
    var since := 0.0
    var day: float = state.day
    var total := 0.0
    for leg in whole.legs:
        since += float(leg.miles)
        var id := String(leg.to)
        var what := "drop" if has_drop.call(id) else ("end" if id == to else ("fuel" if fuel.has(id) else ""))
        if what == "" or out.marks.any(func(m): return m.town == id): continue
        day += run_days(since)
        total += since
        out.marks.append({"town": id, "miles": since, "what": what, "day": day, "total": total})
        since = 0.0
    # what the gas of the whole drive comes to: this depot's price now, then each fuel stop's for the stretch after it
    out.gas = gas_to_buy(out.run.miles) * gas_price()
    for i in range(1, out.marks.size()):
        if out.marks[i - 1].what != "end": out.gas += minf(tank_gal(), gallons_for(out.marks[i].miles)) * float(towns[out.marks[i - 1].town].gas)
    return out

# What a drive does to every load on board: [{job, day = when it can be at its drop, late = days, share = of its pay}], in the order loaded.
func after_detour(plan: Dictionary) -> Array:
    var out := []
    for j in state.cargo:
        var day: float = plan.marks[-1].day + run_days(depot_miles(plan.to, j.dest)) if plan.to != j.dest else plan.marks[-1].day
        for m in plan.marks:
            if m.town == j.dest: day = m.day
        out.append({"job": j, "day": day, "late": days_late(j, day), "share": late_share(j, day)})
    return out

# ---------- jobs on the way
# The drive to a depot with these jobs from the board on board as well, or {} if that is not simply "on the way": their drops have to lie on the
# road the car takes anyway, no miles are added, nothing already on board gets there later and they are in time themselves.
# gate = the region of the boss this drive is going to fight ("" = none).
func along(to: String, gate: String, jobs: Array) -> Dictionary:
    return _as_if_open(gate, func():
        var was := plan_drive(to)
        if was.kind == "far": return {}
        var shares: Array = after_detour(was).map(func(a): return float(a.share))
        var before: Array = state.cargo
        state.cargo = before + jobs
        var now := plan_drive(to)
        var ok: bool = now.kind != "far" and float(now.marks[-1].total) <= float(was.marks[-1].total) + 1.0 \
            and jobs.all(func(j): return now.marks.any(func(m): return m.town == j.dest))
        if ok:
            var after := after_detour(now)
            for i in range(after.size()): ok = ok and float(after[i].share) >= (shares[i] if i < shares.size() else 1.0) - 0.001
        state.cargo = before
        return now if ok else {})

func jobs_along(to: String, gate := "") -> Array:      # what this board has for a drive to a depot, best paid first
    var out: Array = state.board.filter(func(j): return Spots.room(j) and job_reach(j).ok and not along(to, gate, [j]).is_empty())
    out.sort_custom(func(a, b): return float(a.pay) > float(b.pay))
    return out

func set_off(run: Dictionary) -> void:      # leave on a run from plan_drive()
    var before: float = state.cash
    buy_gas(gas_to_buy(run.miles), true)      # its gas goes on the tab even if cash is short, so you are never stranded
    run.gas_paid = before - float(state.cash)
    run.depart = true      # it starts on the on-ramp (note N18)
    state.trip = String(run.final)
    pending_run = run
    save_game()

func days_late(j: Dictionary, day: float) -> float: return maxf(0.0, ceilf(day - float(j.due)))
func late_share(j: Dictionary, day: float) -> float:
    return maxf(float(CFG.late_floor), 1.0 - days_late(j, day) * float(CFG.late_fee_per_day)) if days_late(j, day) > 0.0 else 1.0

# What is left of a load's pay for the state it arrives in: 1 = all of it. Asked before the depot looks after it (arrival_restore).
func cond_share(j: Dictionary) -> float:
    return lerpf(float(CFG.cargo.worst), 1.0, clampf(float(j.cond) / float(CFG.cargo.full_pay), 0.0, 1.0))

# Gallons to buy before leaving so the tank covers "miles" (never more than the tank holds).
func gas_to_buy(miles: float) -> float:
    return maxf(0.0, minf(tank_gal(), gallons_for(miles) * 1.02) - float(state.gas))

func buy_gas(gallons: float, on_credit := false) -> void:
    var price := gas_price()
    var g := minf(gallons, tank_gal() - float(state.gas))
    if not on_credit:
        g = minf(g, floorf(maxf(0.0, state.cash) / price * 10.0) / 10.0)
    if g <= 0.0:
        return
    state.gas = float(state.gas) + g
    state.cash = float(state.cash) - g * price
    save_game()

# ---------- paint and liveries
func paint() -> Dictionary: return paint_def(int(state.paint))
func paint_def(i: int) -> Dictionary: return car().paint if i < 0 and not car().paint.is_empty() else CFG.paints[clampi(i, 0, CFG.paints.size() - 1)]      # (-1 = the colour this car came in)
func paint_owned(i: int) -> bool:      # saved numbers come back as floats, so compare by value
    if i < 0: return not car().paint.is_empty()
    for p in state.paints:
        if int(p) == i:
            return true
    return MyCars.ids().any(func(id): return Cars.of(id).paint.get("name", "") == CFG.paints[i].name)      # (it came on one of your cars)
func cans_of(i: int) -> int: return int(state.cans.get(str(i), 0))
func liveries() -> Array: return car().comes + CFG.liveries.filter(func(l): return car().liveries.has(l.id))      # all there are for this car: its own, then those that fit
func its_livery(id: String) -> bool: return car().comes.any(func(l): return l.id == id)
func livery_owned(id: String) -> bool: return state.liveries.has(id) or its_livery(id)
func fits_car(kind: String, id: String) -> bool:      # is there a place on this car for a bolt-on or a livery? (any paint goes on any car)
    return kind == "paint" or id == "" or (car().extras.has(id) if kind == "part" else car().liveries.has(id) or its_livery(id))

func add_paint_can(i: int) -> bool:      # true when this can completed the colour
    if paint_owned(i):
        return false
    state.cans[str(i)] = cans_of(i) + 1
    if cans_of(i) >= int(CFG.paint_cans_needed):
        state.paints.append(i)
        return true
    return false

# A colour whose cans turn up in this region and that is not owned yet (-1 if they all are).
func paint_for_region(region: String) -> int:
    var options := []
    for i in range(CFG.paints.size()):
        if CFG.paints[i].region == region and not paint_owned(i):
            options.append(i)
    return -1 if options.is_empty() else int(options.pick_random())

func livery_progress(l: Dictionary) -> float:
    match String(l.get("how", "")):
        "race": return float(state.stats.races_won)
        "passengers": return float(state.stats.passengers)
        "miles": return float(state.stats.miles)
    return 0.0

# Unlocks anything whose target has been reached; returns the names of what was just earned.
func check_liveries() -> Array:
    var earned := []
    for l in CFG.liveries:
        if not livery_owned(l.id) and livery_progress(l) >= float(l.need):
            state.liveries.append(l.id)
            earned.append(l.name)
    return earned

# How a livery is drawn: [the stripes on the model it uses, their own colour or ""].
func livery_look(id: String) -> Array:
    for l in car().comes + CFG.liveries:
        if l.id == id and l.has("like"): return [String(l.like), String(l.stripe)]
    return [id, ""]

# ---------- extras: what only one region sells (note N12). kind = "part" | "paint" | "livery"; id = its key, or a paint's name
func perk(what: String) -> float:      # everything bolted on that changes this, multiplied together
    var out := 1.0
    for id in state.get("extras_on", []):
        if CFG.extras.has(id): out *= float(CFG.extras[id].gives.get(what, 1.0))
    return out

func paint_named(id: String) -> int:
    for i in range(CFG.paints.size()):
        if CFG.paints[i].name == id: return i
    return -1

func extra_def(kind: String, id: String) -> Dictionary:      # {} when there is no such thing
    match kind:
        "part": return CFG.extras.get(id, {})
        "paint": return CFG.paints[paint_named(id)] if paint_named(id) >= 0 else {}
        "livery":
            for l in CFG.liveries:
                if l.id == id: return l
    return {}

func region_goods() -> Dictionary:      # everything a region can be given to sell, for the Dev Tool's Map tab (--dump-parts)
    var jobs := []
    for id in CFG.special_jobs: jobs.append({"id": id, "name": CFG.special_jobs[id].name, "does": "job for the " + Spots.title(CFG.special_jobs[id].slot).to_lower()})
    return {"part": CFG.extras.keys().map(func(id): return {"id": id, "name": CFG.extras[id].name, "cost": CFG.extras[id].cost, "does": CFG.extras[id].says}),
        "paint": CFG.paints.filter(func(q): return q.has("cost")).map(func(q): return {"id": q.name, "name": q.name, "cost": q.cost, "color": q.color}),
        "livery": CFG.liveries.filter(func(q): return q.how == "sold").map(func(q): return {"id": q.id, "name": q.name, "cost": q.cost, "color": q.stripe}), "job": jobs}

func extra_owned(kind: String, id: String) -> bool:
    match kind:
        "part": return state.extras.has(id)
        "paint": return paint_owned(paint_named(id))
    return livery_owned(id)

# "owned" | "buy" | "short" (not enough cash) | "elsewhere" (this depot does not sell it, or there is no place for it on this car)
func extra_state(kind: String, id: String) -> String:
    if extra_owned(kind, id): return "owned"
    if regions.sells(state.at, kind) != id or not fits_car(kind, id): return "elsewhere"
    return "buy" if float(state.cash) >= float(extra_def(kind, id).cost) else "short"

func buy_extra(kind: String, id: String) -> bool:      # bought and put on the car
    if extra_state(kind, id) != "buy": return false
    state.cash = float(state.cash) - float(extra_def(kind, id).cost)
    match kind:
        "part":
            state.extras.append(id)
            state.extras_on.append(id)
        "paint":
            state.paints.append(paint_named(id))
            state.paint = paint_named(id)
        "livery":
            state.liveries.append(id)
            state.livery = id
    Savings.tidy()
    save_game()
    return true

func fit_extra(id: String, on: bool) -> void:      # a part you own goes on or off, free
    state.extras_on.erase(id)
    if on and state.extras.has(id) and fits_car("part", id): state.extras_on.append(id)
    save_game()

func set_paint(i: int) -> void:
    if paint_owned(i):
        state.paint = i
        save_game()

func set_finish(id: String) -> void:      # matte, gloss or high gloss: free, and the same on every car
    state.finish = String(CarPaint.of(id).id)
    save_game()

func set_nose(i: int) -> void:
    state.nose = i
    save_game()

func set_livery(id: String) -> void:
    if id == "" or livery_owned(id) and fits_car("livery", id):
        state.livery = id
        save_game()

# ---------- jobs
# Does a drop lead away from home? Into a tougher region; from the toughest ones, into another of them.
func outward(from: String, to: String) -> bool:
    var a := regions.tier_of(from)
    var b := regions.tier_of(to)
    return b > a or (b == a and a == Regions.TIERS and regions.of_town(from).id != regions.of_town(to).id)

# What a load pays: by the mile, more a mile the farther it goes, more for dangerous country and for going up into it (CFG.jobs).
func job_pay(slot: String, from: String, to: String, miles: float) -> float:
    var c: Dictionary = CFG.jobs
    var far := 1.0 + float(c.long.extra) * clampf((miles - float(c.long.from_miles)) / (float(c.long.full_miles) - float(c.long.from_miles)), 0.0, 1.0)
    var up := regions.tier_of(to) - regions.tier_of(from)
    return (float(CFG.pay_base) + miles * float(CFG.pay_per_mile[slot]) * far) * float(c.tier[regions.tier_of(to) - 1]) * (1.0 + float(c.step_up) * up if up > 0 else (float(c.homeward) if up < 0 else 1.0))

func job_least(from: String) -> float: return float(CFG.job_min_miles[regions.tier_of(from) - 1])      # how far a job from this depot goes at least, miles

# What only this depot's region ("special") or only this town ("town") ships and the car you drive has a place for: {id: load}.
func own_loads(from: String, want: String) -> Dictionary:
    var out := {}
    var sold: String = regions.sells(from, "job") if want == "special" else ""
    if sold != "": out[sold] = CFG.special_jobs[sold]
    if want == "town":
        for id in towns[from].get("ships", []): out[id] = CFG.town_jobs[id]
    for id in out.keys():
        if Spots.of(out[id]) == "": out.erase(id)
    return out

# One job from this depot. want: "long" = a long haul into a farther region, "special" = what only this region ships, "town" = what only this town ships, "" = anything.
func make_job(from: String, dist: Dictionary, want := "") -> Dictionary:
    var own := own_loads(from, want)
    var special: String = "" if own.is_empty() else (own.keys()[0] if own.size() == 1 else own.keys().pick_random())
    var slots: Array = ["trailer", "trunk", "trunk", "seat", "seat"].filter(func(s): return not Spots.goods(s).is_empty())
    slots.shuffle()
    if special != "": slots = [own[special].slot]
    var slot := ""
    var options := []
    for any_way in [false, true]:      # a long haul goes outward; from a corner of the map where this car gets no further out, into any other region
        for pick in slots:      # (and it tries the other spots when this car cannot tow that far)
            slot = pick
            var leg: float = tank_gal() * mpg() / (float(CFG.trailer_burn) if slot == "trailer" else 1.0)     # a full tank with this load
            var most := float(CFG.jobs.long_max if want == "long" else CFG.job_max_miles)
            options = dist.keys().filter(func(id): return id != from and towns[id].depot and dist[id] >= job_least(from) and dist[id] <= most \
                and (want != "long" or (regions.of_town(id).id != regions.of_town(from).id if any_way else outward(from, id))) and not _fair_chain(from, id, leg).is_empty())
            if not options.is_empty() or want != "long": break
        if not options.is_empty() or want != "long": break
    if options.is_empty(): return {}
    if want == "long":
        var far := options.filter(func(id): return dist[id] >= float(CFG.jobs.long_min))
        if not far.is_empty(): options = far
    var c: Dictionary = own[special] if special != "" else Spots.goods(slot).pick_random()
    var dest: String = options.pick_random()
    var j := new_job(from, dest, dist[dest], slot, c, randf_range(0.85, 1.2) * (float(CFG.jobs.special_pay) if special != "" else 1.0))
    j.special = special
    j.long = want == "long"
    return j

# A load for the board. c = what it is (CARGO, CFG.special_jobs, CFG.town_jobs), times = on top of what the distance and the country pay.
func new_job(from: String, dest: String, miles: float, slot: String, c: Dictionary, times: float) -> Dictionary:
    var pay: float = job_pay(slot, from, dest, miles) * times
    if c.get("fragile", false): pay *= float(CFG.fragile_bonus)
    if c.has("person"): pay *= float(CFG.person_bonus)
    state.seq = int(state.seq) + 1
    return {"id": int(state.seq), "name": c.name, "slot": slot, "trailer": c.get("trailer", ""), "person": c.get("person", ""), "special": "", "long": false,
        "fragile": c.get("fragile", false), "from": from, "dest": dest, "miles": miles, "pay": roundf(pay / 5.0) * 5.0,
        "due": ceilf(float(state.day) + run_days(miles) * 1.6 + 1.0), "cond": 100.0}

func refresh_board() -> void:
    _new_board()
    Waiting.show()      # what waits here comes first (scripts/waiting.gd)

func _new_board() -> void:
    var dist: Dictionary = distances(state.at).dist
    state.board = []
    var wants := ["long", "special"] + (["town"] if towns[state.at].has("ships") else [])
    for i in range(randi_range(int(CFG.board_jobs[0]), int(CFG.board_jobs[1]))):
        var j := make_job(state.at, dist, wants[i] if i < wants.size() else "")
        if not j.is_empty():
            state.board.append(j)
    Early.add_short(dist)
    Boards.fill(dist)      # enough of them for the car you drive, and some for the others you own (scripts/boards.gd)
    Boards.for_the_others(dist)
    if state.board.is_empty() or not state.board[0].long: return
    var lead: Dictionary = state.board[0]      # the best money on every board leads away from home
    var best := 0.0
    for j in state.board:
        if j.id != lead.id and not outward(state.at, j.dest): best = maxf(best, float(j.pay))
    lead.pay = maxf(float(lead.pay), ceilf(best * float(CFG.jobs.lead) / 5.0) * 5.0)

func board_for(spot: String) -> Array:      # the jobs here that would ride in this spot of the car
    return state.board.filter(func(j): return Spots.of(j) == spot)

func chain_miles(chain: Array) -> float:
    var total := 0.0
    for i in range(1, chain.size()):
        total += depot_miles(chain[i - 1], chain[i])
    return total

# Fuel stops on the way are fine, a tour of the country to find them is not (CFG.job_detour).
func _fair_chain(from: String, to: String, max_leg: float) -> Array:
    var chain := hops(from, to, max_leg)
    return chain if chain_miles(chain) <= depot_miles(from, to) * float(CFG.job_detour) else []

# Can this car finish this job from here? Counted on full tanks with this job on board: a trailer shortens the range until
# it is dropped, so another load may have to wait until after the trailer's drop.
#   {"ok": worth taking, "stops": depots to refuel at on the way, "after": the trailer's drop if that has to come first, or "",
#    "miles": by way of the stops (0 when no chain of depots gets there at all)}
func job_reach(j: Dictionary) -> Dictionary:
    var tank := tank_gal() * mpg()
    var towing := tank / float(CFG.trailer_burn)
    var trailer = j if j.slot == "trailer" else slot_job("trailer")
    var leg := tank if trailer == null else towing
    var chain := _fair_chain(state.at, j.dest, leg)
    if not chain.is_empty():
        return {"ok": true, "stops": chain.slice(1, -1), "after": "", "miles": chain_miles(chain)}
    if trailer != null and j.slot != "trailer":
        var first := hops(state.at, trailer.dest, towing)
        var then := _fair_chain(trailer.dest, j.dest, tank)
        if not first.is_empty() and not then.is_empty():
            chain = first + then.slice(1)      # going by way of the trailer's drop is held to the same limit as fuel stops
            var fair: bool = chain_miles(chain) <= depot_miles(state.at, j.dest) * float(CFG.job_detour)
            return {"ok": fair, "stops": chain.slice(1, -1), "after": trailer.dest, "miles": chain_miles(chain)}
    chain = hops(state.at, j.dest, leg)
    return {"ok": false, "stops": chain.slice(1, -1), "after": "", "miles": chain_miles(chain)}

# The load that could no longer be finished if this part were fitted (a smaller tank, fewer roof cans), or "".
func refit_strands(slot: String, i: int) -> String:
    if not slot in ["tank", "roof"] or state.cargo.is_empty():
        return ""
    var now: int = fitted(slot)
    var could: Array = state.cargo.filter(func(j): return job_reach(j).ok)
    state.fit[slot] = i
    var lost: Array = could.filter(func(j): return not job_reach(j).ok)
    state.fit[slot] = now
    return "" if lost.is_empty() else String(lost[0].name)

func take_job(id: int) -> bool:
    for j in state.board:
        if int(j.id) == id:
            if not Spots.room(j) or not job_reach(j).ok:
                return false
            state.board.erase(j)
            Waiting.took(j)      # (one that waited here)
            if not j.has("made"): j.made = j.slot      # the spot it was made for: back on a board it says so again
            j.slot = Spots.of(j)
            state.cargo.append(j)
            save_game()
            return true
    return false

func put_back(id: int) -> void:   # changed your mind before leaving: the job goes back on the board
    for j in state.cargo:
        if int(j.id) == id:
            state.cargo.erase(j)
            j.slot = String(j.get("made", j.slot))
            state.board.append(j)
            save_game()
            return

# Dropping a load for good. One taken on at this depot still comes off for free and goes back on the board; for one from anywhere else there is a fee.
# What it has paid on the way (Early.pay_parts) goes back as well, wherever it is dropped. One that was waiting here until you picked it up on this visit just waits on (scripts/waiting.gd).
# at = where it is dropped: "" = here, "away" = in a town it does not come from
func drop_fee(j: Dictionary, at := "") -> float:
    if at == "" and Waiting.here(j): return 0.0
    return Early.paid(j) + (0.0 if j.from == (state.at if at == "" else at) else maxf(float(CFG.drop.least), roundf(float(j.pay) * float(CFG.drop.share) / 5.0) * 5.0))

# Takes it off the car and the fee off the cash (below zero if need be). False if it is not on board.
func drop_load(j: Dictionary) -> bool:
    for mine in state.cargo:
        if int(mine.id) != int(j.id): continue
        if Waiting.here(mine):
            state.cargo.erase(mine)
            Waiting.put(mine)
            save_game()
            return true
        var fee := drop_fee(mine)
        state.cash = float(state.cash) - fee
        if mine.from == state.at:
            mine.erase("paid")
            put_back(int(mine.id))
            return true
        state.cargo.erase(mine)
        if state.trip == mine.dest and not state.cargo.any(func(o): return o.dest == mine.dest): state.trip = ""      # nothing left to go there for
        save_game()
        return true
    return false

func drops() -> Array:   # where your cargo has to go, nearest first
    var dist: Dictionary = distances(state.at).dist
    var seen := {}
    for j in state.cargo:
        if not seen.has(j.dest):
            seen[j.dest] = {"town": j.dest, "miles": float(dist.get(j.dest, 0.0)), "jobs": []}
        seen[j.dest].jobs.append(j)
    var out := seen.values()
    out.sort_custom(func(a, b): return a.miles < b.miles)
    return out

# ---------- cargo care: a depot restores some by itself on arrival; the rest can be paid for
func cargo_fix_cost(j: Dictionary) -> float:
    return ceilf(maxf(0.0, 100.0 - float(j.cond))) * float(CFG.cargo_fix_per_point)

func fix_cargo(id: int) -> bool:
    for j in state.cargo:
        if int(j.id) == id:
            var cost := cargo_fix_cost(j)
            if cost <= 0.0 or float(state.cash) < cost:
                return false
            state.cash = float(state.cash) - cost
            j.cond = 100.0
            save_game()
            return true
    return false

# ---------- rockets (note N57, scripts/run_rockets.gd). A shot is everything the launcher throws at once: a twin's two count as one.
func rack() -> int: return roundi(int(part("rack").shots) * float(car().share.rockets)) if fitted("rocket") > 0 else 0      # shots it holds
func rockets_left() -> int: return clampi(int(state.rockets), 0, rack())      # (with an older, smaller rack on, the others stay in the garage)
func shot_price() -> float: return maxf(1.0, roundf(float(part("rocket").price) * float(towns[state.at].ammo) / float(CFG.rockets.ammo_price)))      # goes up and down with the town's price of ammo
func blast() -> float: return float(part("rocket").blast) * float(part("warhead").wide)      # metres from the middle
func blast_width() -> float: return 0.0 if fitted("rocket") == 0 else blast() * 2.0 + float(part("rocket").apart)
func rocket_damage() -> float: return float(part("rocket").damage) * float(part("warhead").hard)      # one rocket's
func needs_launcher(slot: String) -> bool: return slot in ["warhead", "rack"] and not owns("rocket", 1)      # nothing to put them in yet
func add_rockets(n: int) -> int:      # as many as there is room for; returns how many went in
    n = clampi(n, 0, rack() - rockets_left())
    if n > 0: state.rockets = rockets_left() + n
    return n
func buy_rockets() -> void:      # the rack full, or as many as there is cash for
    var n := add_rockets(int(maxf(0.0, state.cash) / shot_price()))
    state.cash = float(state.cash) - n * shot_price()
    save_game()

# ---------- money
func fill_cost() -> Dictionary:
    var t: Dictionary = towns[state.at]
    var rounds: float = ammo_max() - float(state.ammo)
    var hp: float = ceilf(max_health() - float(state.health))
    if hp <= 0.0 and body_damaged():      # marks left on a car at full health: a token charge to clear them
        hp = 5.0
    return {"ammo": rounds / 100.0 * float(t.ammo), "repair": hp * repair_price(), "gas": (tank_gal() - float(state.gas)) * float(t.gas)}

func buy_ammo() -> void:
    var price: float = float(towns[state.at].ammo)
    var n: float = minf(ammo_max() - float(state.ammo), floorf(maxf(0.0, state.cash) / price * 100.0))
    state.ammo = float(state.ammo) + n
    state.cash = float(state.cash) - n / 100.0 * price
    save_game()

func repair() -> void:
    var missing: float = ceilf(max_health() - float(state.health))
    if missing <= 0.0 and body_damaged():
        missing = 5.0
    var n: float = minf(missing, floorf(maxf(0.0, state.cash) / repair_price()))
    state.health = minf(max_health(), float(state.health) + n)
    state.cash = float(state.cash) - n * repair_price()
    # the body work is fixed in step with the health you pay for: a full repair puts every panel and pane back
    var left: float = 0.0 if missing <= 0.0 or n >= missing else 1.0 - n / missing
    for z in state.dmg:
        state.dmg[z] = float(state.dmg[z]) * left
    for k in state.glass:
        state.glass[k] = float(state.glass[k]) * left
    if left <= 0.0:
        state.holed = false
    save_game()

# ---------- how a run ends
# Depots along a route with the mile mark where the run passes each one (the start is mark 0).
func route_depots(run: Dictionary) -> Array:
    var out := [{"town": run.stops[0], "at": 0.0}]
    var at := 0.0
    for leg in run.legs:
        if leg.has("road") and gate_closed(int(leg.road), leg.to): break      # nobody is towed past a closed gate
        at += float(leg.miles)
        if towns[leg.to].depot:
            out.append({"town": leg.to, "at": at})
    return out

# The last depot a run has gone past after this many miles, or where it started: where a tow takes the car.
func last_depot(run: Dictionary, driven: float) -> Dictionary:
    return route_depots(run).filter(func(d): return float(d.at) <= driven or float(d.at) == 0.0).back()

func finish_run(kind: String, info: Dictionary) -> Dictionary:
    var run := pending_run
    var driven: float = info.get("driven", 0.0)
    var sum := {"kind": kind, "to": run.to, "miles": run.miles, "driven": driven, "kills": info.get("kills", 0),
        "day0": state.day, "cash0": info.get("cash0", state.cash), "delivered": [], "parts": [], "lost": info.get("lost", []), "from": state.at,
        "events": info.get("events", []), "earned": []}
    Waiting.left()
    state.runs = int(state.runs) + 1
    state.stats.miles = float(state.stats.miles) + driven
    var depots := route_depots(run)
    if kind == "arrive":
        state.at = String(info.get("stop", run.to))      # any exit on the way can be taken (note N17)
        for d in depots:
            if d.town == state.at: driven = float(d.at)
        sum.driven = driven
        sum.to = state.at
        state.stats.miles = float(state.stats.miles) + driven - float(info.get("driven", driven))
        state.day = float(state.day) + run_days(driven)
        for j in state.cargo.duplicate():
            if j.dest != state.at:
                continue
            var late := days_late(j, float(state.day))
            var intact := cond_share(j)
            var net: float = roundf(float(j.pay) * late_share(j, float(state.day)) * intact)
            net = maxf(0.0, net - Early.paid(j))      # (part of it may have come on the way)
            state.cash = float(state.cash) + net
            if j.person != "":
                state.stats.passengers = int(state.stats.passengers) + 1
            sum.delivered.append({"name": j.name, "slot": j.slot, "pay": j.pay, "net": net, "late": late, "cond": j.cond, "cond_share": intact})
            state.cargo.erase(j)
        sum.parts = Early.pay_parts()
    elif kind == "wreck":
        # towed to the closest depot on the route; everything on board is lost
        var best: Dictionary = depots[0]
        for d in depots:
            if absf(float(d.at) - driven) < absf(float(best.at) - driven):
                best = d
        state.at = best.town
        state.day = float(state.day) + 0.5
        sum.aboard = state.cargo      # (what Save the load can bring back: scripts/save_load.gd)
        sum.passed = last_depot(run, driven).town
        for j in state.cargo:
            sum.lost.append({"name": j.name, "why": "lost in the wreck"})
        state.cargo = []
        state.cash = float(state.cash) - tow_fee()
        state.health = roundf(max_health() * float(CFG.wreck_health))
        wreck_damage()
    elif kind == "turn":      # turned round in front of a boss: back to the last depot on this side of his gate, with everything on board
        var last := last_depot(run, driven)
        state.at = last.town
        state.day = float(state.day) + run_days(driven + driven - float(last.at))
        state.gas = float(state.gas) - gallons_for(driven - float(last.at))
    else:   # out of gas, or called off ("quit", see quit_run in scripts/run.gd): towed back to the last depot already passed (or where the run started); cargo kept
        state.at = last_depot(run, driven).town
        state.day = float(state.day) + 0.5
        state.cash = float(state.cash) - tow_fee()
    sum.given_up = Waiting.days_pass()      # loads left at a depot for too long
    state.health = maxf(1.0, float(state.health))
    state.gas = maxf(0.0, float(state.gas))
    var broke: Dictionary = CFG.broke
    var patched: float = float(broke.health[regions.tier_of(state.at) - 1])      # dangerous country needs a whole car
    if float(state.cash) < float(broke.cash) and (float(state.ammo) < float(broke.ammo) or float(state.health) < max_health() * patched):
        state.ammo = maxf(float(state.ammo), float(broke.ammo))
        state.health = maxf(float(state.health), roundf(max_health() * patched))
        sum.events = sum.events + ["Short on cash: the depot patched you up and gave you some rounds"]
    for j in state.cargo:
        j.cond = minf(100.0, float(j.cond) + float(CFG.arrival_restore))
    sum.earned = check_liveries()
    sum.at = state.at
    state.trip = "" if kind == "wreck" or state.at == String(run.get("final", run.to)) or (plan_trip(String(run.get("final", run.to))).kind == "far" and held_by(String(run.get("final", run.to))) == "") else String(run.get("final", run.to))      # the rest of the trip stays planned, also when it leads to a gate
    sum.trip = state.trip
    state.free_used = []      # a new visit to a depot
    state.auto = AutoPick.fresh()
    Guide.run_over()
    refresh_board()
    save_game()
    last_summary = sum
    return sum

# ---------- save
const SAVE_VERSION := 3
const OLD_RESERVE := 600.0      # a full reserve until Dec 19, 2026, for saves without "ammo_full"
var SAVE_BACKUP: String:
    get: return "user://%s.bak" % save_name
var SAVE_TEMP: String:
    get: return "user://%s.tmp" % save_name
static func _save_name() -> String:
    for a in OS.get_cmdline_user_args(): if a.begins_with("--game="): return "save-" + a.trim_prefix("--game=").validate_filename()
    return "save"

# A brand-new save, before the car is filled up.
func _blank_state(start: String) -> Dictionary:
    var s := {"v": SAVE_VERSION, "cash": float(CFG.start_cash), "day": 1.0, "at": start, "ammo_full": float(CFG.ammo_max), "owned": {}, "fit": {}, "stance": 1,
        "car": Cars.FIRST, "parked": {},      # the car you drive, and the others you own (scripts/my_cars.gd)
        "shop": CarShop.fresh(), "waiting": [],      # are other cars on sale, and has he seen it (scripts/car_shop.gd); loads left at a depot (scripts/waiting.gd)
        "cargo": [], "board": [], "seq": 0, "runs": 0, "rockets": 0,
        "paint": 0, "paints": [], "cans": {}, "livery": "", "liveries": [], "nose": 0, "finish": CFG.finish,
        "extras": [], "extras_on": [], "gates": [], "gates_known": [], "trip": "", "free_used": [], "auto": AutoPick.fresh(), "hints": [], "guide": "", "pin": {},      # (guide: the step of the guided start, "" = over, which is also what a save from before it gets, scripts/guide.gd; auto: what auto-pick did on this visit, scripts/auto_pick.gd; hints: the first-time hints seen, scripts/hints.gd; pin: what is being saved for, scripts/savings.gd) (free_used: what an ad has filled on this visit to the depot) bolt-on extras owned and fitted, regions whose boss is beaten, guarded regions this save has met (_gates_arrive), where the planned trip ends
        "stats": {"miles": 0.0, "races_won": 0, "races_lost": 0, "passengers": 0},
        "dmg": {}, "glass": {}, "holed": false,
        "settings": {"sound": true, "music": true, "radio": "", "shake": true, "vibrate": true, "hit_size": 1.0, "gun_cam": 0, "hints": true, "auto_pick": true}}
    for i in range(CFG.paints.size()):
        if CFG.paints[i].region == "starter":
            s.paints.append(i)
    for slot in Cars.slots(Cars.of(Cars.FIRST)):
        s.owned[slot] = [0]
        s.fit[slot] = 0
    return s

# keep_settings: starting over from Settings keeps the switches and a remove-ads purchase.
# player: somebody is going to play this one. Only then auto-pick loads the car and the guided start shows; the tests and tools start their games without them and load by hand.
func new_game(start: String = "FLG", keep_settings := false, player := false) -> void:
    var settings: Dictionary = state.get("settings", {}) if keep_settings else {}
    state = _blank_state(start)
    state.settings.auto_pick = player or save_name != "save"      # (a second game beside the real one, --game=<name>, is somebody playing too)
    state.settings.merge(settings, true)
    if CFG.boss.gates: state.gates_known = regions.guarded()      # a new game meets every gate shut
    state.health = max_health()
    state.gas = tank_gal()
    state.ammo = ammo_max()
    MyCars.start()
    if TryShop.on: TryShop.fill()
    refresh_board()
    if player and not TryShop.on: Guide.begin()
    save_game()

# Written to a temporary file first and swapped in, with the save before it kept as a backup,
# so a crash or a kill half way through a write can never leave the player without a save. On a phone with no room left the new file comes out short: then the save before stays.
# (Until Dec 30 two saves on a full phone replaced both, and the game began anew.)
var test_room := -1      # tests: so many letters still fit on the phone
var hold_saves := false      # the phone's test ride plays on a car of its own (phone_test/ride.gd): nothing is written until it has put the player's game back
func save_game() -> void:
    if hold_saves: return
    var text := JSON.stringify(state)
    var f := FileAccess.open(SAVE_TEMP, FileAccess.WRITE)
    if f == null:
        return
    f.store_string(text if test_room < 0 else text.left(test_room))
    f.close()
    var dir := DirAccess.open("user://")
    if dir == null:
        return
    if FileAccess.get_file_as_bytes(SAVE_TEMP).size() != text.to_utf8_buffer().size():
        dir.remove(SAVE_TEMP)
        return
    if dir.file_exists(SAVE_PATH):
        if dir.file_exists(SAVE_BACKUP):
            dir.remove(SAVE_BACKUP)
        dir.rename(SAVE_PATH, SAVE_BACKUP)
    dir.rename(SAVE_TEMP, SAVE_PATH)

func load_game() -> bool:
    for path in [SAVE_PATH, SAVE_BACKUP, SAVE_TEMP]:      # newest first; the others only matter after a crash mid-save
        if _load_from(path):
            return true
    return false

func _load_from(path: String) -> bool:
    if not FileAccess.file_exists(path):
        return false
    var json := JSON.new()      # parse() reports a broken file by its return value instead of logging an error
    if json.parse(FileAccess.get_file_as_string(path)) != OK:
        return false
    var data = json.data
    _none_out(data)
    if typeof(data) != TYPE_DICTIONARY or not data.has("at"):
        return false
    if int(data.get("v", 1)) == 2:
        data = _from_v2(data)
    if int(data.get("v", 1)) != SAVE_VERSION:      # an older build's save: start fresh rather than guess at missing fields
        return false
    state = _repaired(data)
    _depot_dist = {}
    _gates_arrive()
    gates_changed()
    return true

# A number that is none stands in the file as "null". It counts as missing, and what is missing is filled in below: one of them, wherever it came
# from, would otherwise have cost the whole save.
static func _none_out(data) -> void:
    if not (data is Dictionary or data is Array): return
    var keys: Array = data.keys() if data is Dictionary else range(data.size() - 1, -1, -1)
    for k in keys:
        if data[k] == null or data[k] is float and not is_finite(data[k]):
            if data is Array: data.remove_at(k)
            else: data.erase(k)
        else: _none_out(data[k])

# Fills in anything a save is missing (fields added by newer builds, or lost to a bad write) and drops what no
# longer fits the world (a job to a town that is gone), so a damaged or old save loads instead of breaking a screen.
func _repaired(data: Dictionary) -> Dictionary:
    var fresh := _blank_state(start_town)
    # the reserve has grown since this was saved: it keeps its share of a full bar (saves from before Dec 19 do not say how big theirs was)
    var grown := float(CFG.ammo_max) / maxf(1.0, float(data.get("ammo_full", OLD_RESERVE)))
    if typeof(data.get("ammo")) in [TYPE_INT, TYPE_FLOAT]: data.ammo = float(data.ammo) * grown
    data.ammo_full = float(CFG.ammo_max)
    if typeof(data.get("hints")) != TYPE_ARRAY: data.hints = Hints.known(float(data.stats.get("miles", 0.0)) if typeof(data.get("stats")) == TYPE_DICTIONARY else 0.0)      # a save from before the hints knows the first ones already
    for key in fresh:
        if not data.has(key) or typeof(data[key]) != typeof(fresh[key]):
            if not (typeof(fresh[key]) in [TYPE_INT, TYPE_FLOAT] and typeof(data.get(key)) in [TYPE_INT, TYPE_FLOAT]):
                data[key] = fresh[key]
    if not data.settings.has("music"): data.settings.music = bool(data.settings.get("sound", true))      # (from before there was music: who plays without sound gets none)
    for group in ["stats", "settings"]:
        for key in fresh[group]:
            if not data[group].has(key):
                data[group][key] = fresh[group][key]
    MyCars.mend(data, grown)
    CarShop.mend(data)
    for slot in Cars.slots(Cars.of(data.car)):      # slots added by a newer build start at their first part
        if typeof(data.owned.get(slot)) != TYPE_ARRAY:
            data.owned[slot] = [0]
        if not data.fit.has(slot):
            data.fit[slot] = 0
    if not towns.has(data.at) or not towns[data.at].depot:
        data.at = start_town
    data.cargo = data.cargo.filter(_job_ok)
    data.board = data.board.filter(_job_ok)
    Waiting.mend(data)
    data.extras = data.extras.filter(func(id): return CFG.extras.has(id))
    data.extras_on = data.extras_on.filter(func(id): return data.extras.has(id))
    if data.trip != "" and not towns.has(data.trip): data.trip = ""
    if not data.guide in Guide.STEPS: data.guide = ""
    data.finish = String(CarPaint.of(data.finish).id)      # (one this build does not know)
    if not data.auto.has_all(fresh.auto.keys()) or typeof(data.auto.picked) != TYPE_ARRAY: data.auto = fresh.auto
    for j in data.cargo + data.board + data.waiting:
        for key in ["trailer", "person", "from", "special"]:
            if not j.has(key): j[key] = ""
        if not j.has("fragile"): j.fragile = false
        if not j.has("long"): j.long = false
        if not j.has("miles"): j.miles = 0.0
    state = data                                    # the sums below read the fitted parts from the save
    CarShop.look()
    Waiting.show()
    Spots.settle()
    Savings.tidy()
    data.health = clampf(float(data.get("health", max_health())), 1.0, max_health())
    data.gas = clampf(float(data.get("gas", tank_gal())), 0.0, tank_gal())
    data.ammo = clampf(float(data.get("ammo", ammo_max())), 0.0, ammo_max())
    return data

func _job_ok(j) -> bool:      # a saved job this build and this map can still carry
    if typeof(j) != TYPE_DICTIONARY or not j.has_all(["id", "name", "slot", "dest", "pay", "due", "cond"]):
        return false
    return Spots.known(j.slot) and towns.has(j.dest) and bool(towns[j.dest].depot)

# Milestone 2 saves had three upgrade tracks (armor, engine, gun belt). Turn them into owned parts so nothing bought is lost.
func _from_v2(d: Dictionary) -> Dictionary:
    var up: Dictionary = d.get("up", {})
    var armor_tier: int = [0, 1, 3][clampi(int(up.get("armor", 0)), 0, 2)]
    var engine_part: int = [0, 1, 3][clampi(int(up.get("engine", 0)), 0, 2)]
    var belt_part: int = clampi(int(up.get("gun", 0)), 0, 2)
    d.owned = {}
    d.fit = {}
    for slot in Cars.slots(Cars.of(Cars.FIRST)):
        var top := 0
        if slot in ["front", "plate", "win", "roof"]: top = armor_tier
        elif slot == "engine": top = engine_part
        elif slot == "belt": top = belt_part
        elif slot == "handgun": top = 1          # the driver always had his handgun before
        d.owned[slot] = range(top + 1)
        d.fit[slot] = top
    d.stance = 1
    d.erase("up")
    d.v = SAVE_VERSION
    return d
