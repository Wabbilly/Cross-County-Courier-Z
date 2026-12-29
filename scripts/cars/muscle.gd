class_name CarMuscle
extends RefCounted
# The muscle car: everything the game has to know about this car and no other (note N58). A car is one file like this one, a folder of its own in assets/cars with its
# model and pictures, and a line in scripts/cars/cars.gd. No other script holds a number of a car. How to add one: claude/new-car-playbook.md, "How a car's file works".
# Car space: x forward, y up, z toward the gun side, metres, from the middle of the car on the road. A name that ends in _ stands for every part that begins with it.

const CAR := {
    "id": "muscle", "name": "Muscle car",
    "ready": true,                # false while it is being built: only the tests drive it, no player gets to see it
    "had": {"how": "start"},      # how it becomes yours: "start" (everybody has it), "cash" with a "price", or "store" with the App Store's "product"
    # its colours: paint = the one it comes in, {"name", "color"} ({} = the first of CFG.paints; every paint you own goes on every car, and who has this car owns the paint of that name as well);
    #   comes = stripes of its own that it comes with, yours from the start: [{"id", "name", "colors"}], or "like" and "stripe" as in CFG.liveries (the first one is on a new one, unless it says "off"); liveries = those of CFG.liveries its model has the stripes and signs for
    "paint": {}, "comes": [], "liveries": ["Stripes", "Bumblebee", "Taxi", "Police", "Surfline", "Nightrider", "Midnight", "Sunburst"],

    # ---------- pros and cons (scripts/game.gd, "derived numbers"). Each is a share of what the first car would have with the same parts on it, so here they are all 1
    #   speed = top speed; accel = speeding up; steer = changing lanes; shoulder = speed kept off the asphalt (never more than all of it); ram = what running into something costs it (more is worse); tank = its own, not the cans on the roof;
    #   ammo = rounds on board; rockets = shots in the rack; belt = rounds before a pause
    "share": {"health": 1.0, "speed": 1.0, "accel": 1.0, "steer": 1.0, "shoulder": 1.0, "ram": 1.0, "mpg": 1.0, "tank": 1.0, "ammo": 1.0, "rockets": 1.0, "belt": 1.0},

    # ---------- what can be bought for it: the slots on each page of Customize (CFG.groups). What the parts do and cost is in CFG.slots, once for all cars
    #   called = what this car calls a slot, where it is not what CFG.slots and GarageParts call it: {"roof": {"name": "Gun ring", "short": "Ring", "parts": ["Bare ring", ...]}}
    #   only = slots no other car has. They stand in "upgrades" too. What their parts say about "steer" and "bend" (the push in a bend) counts on top (Game.own)
    "upgrades": {"armor": ["front", "plate", "win", "roof"], "gun": ["gun", "ammo", "sight", "belt", "headgun"], "rockets": ["rocket", "warhead", "rack"], "engine": ["engine", "boost", "trans"],
        "wheels": ["wheels", "tank"], "crew": ["handgun", "gloves", "shades"]},
    "called": {}, "only": [],

    # ---------- its files
    "model": "res://assets/cars/muscle/road_runner_z.glb",      # tools/car_pipeline. What every part is called there is a promise: scripts/car_rig.gd shows and moves them by name
    "rig": "res://assets/cars/muscle/car_rig.json",             # what the model starts hidden (for the tools and the trip test)
    "pictures": "res://assets/cars/muscle/parts/",              # its own pegboard pictures, <slot>_<number>.webp. What is not in there is the common one in assets/ui/parts
    # the side view on the dash (scripts/run_hud.gd), drawn by tools/hud/make_hud_car.py, and which zones each of its three stretches stands for
    "hud": {"file": "res://assets/cars/muscle/hud_car.json", "zones": {"front": ["bumpF", "hood", "fenL", "fenR"], "cabin": ["dFL", "dRL", "dFR", "dRR", "roof"], "rear": ["qL", "qR", "lid", "bumpR"]},
        # the same car drawn by hand, nose to the right: in chalk on the board after a run (y 38 is where the wheels turn), and on the tiles of the Stance page (from the middle of the tile, y 4 is its underside)
        "chalk": {"rear": [[3, 22], [14, 17], [44, 15], [44, 37], [4, 37]], "cabin": [[44, 15], [56, 4], [84, 3], [97, 15], [97, 37], [44, 37]], "front": [[97, 15], [134, 19], [138, 25], [138, 37], [97, 37]], "wheels": [27.0, 112.0]},
        "tile": {"body": [[-42, 4], [-40, -5], [-20, -7], [-10, -18], [12, -18], [22, -7], [42, -4], [43, 4]], "wheels": [-24.0, 24.0]}},

    # ---------- the parts of the model (scripts/car_rig.gd)
    "parts": {
        "tiers": {"Front_": "front", "Plate_": "plate", "Roof_": "roof"},      # one model a tier, Front_Stock, Front_T1 and so on, by what is fitted in that slot
        "put": {"Window_FL_Mesh": Vector3.ZERO, "Window_RL_Mesh": Vector3.ZERO, "Window_R_Long_Mesh": Vector3.ZERO},      # parts that stand somewhere else than in the model: it was exported with the side windows a metre too low
        "through_hood": 3,      # from this engine tier on, it sticks out of the hood
        "roof_signs": {"parts": ["Livery_Taxi_RoofSign", "Livery_Police_Lightbar"], "lift": [0.0, 0.0, 0.17, 0.045, 0.095]},      # they sit on top of whatever roof armor is fitted, by its tier
        "stand": [[0.34, 0.27, -0.06], [0.36, 0.26, 0.0], [0.41, 0.32, 0.17]],      # how it stands in each of CFG.stances: its wheels' radius and width, how much higher the body sits
        "coats": {},      # materials painted in a colour of their own, whatever colour you pick: name -> colour
        "bands": {},      # stripes that are part of the panels: {"mat": their material, "livery": the livery of this car that shows them}. Without it they are painted like the rest
        "under": {}, "over": {},      # what is behind a panel and only shows once one of these zones is off, and what is hidden then: part -> zones
        # Only the big outside shapes cast shadows; small parts would cost a draw call each per shadow pass for nothing you can see.
        # ("Body", the sixteen pieces inside the shell, is left out on purpose: the shell throws the same shadow, and it cost 32 draw calls.)
        "shadows": ["Body_Shell", "Roof", "Bumper_Rear", "TrunkLid_Skin", "Door_", "Fender_", "Quarter_", "Hood_T", "Wheel_", "Front_", "Roof_T"],
        "grime": ["Plate_", "Front_", "Roof_T", "Win_T", "Bumper_Rear"],      # what gets dirty besides the paint: everything bolted on the outside (scripts/car_wear.gd)
        # who sees what (the layers in CarRig): from the bumper camera only these
        "nose": ["Front_", "HeadlightGun_", "Flash_HeadlightGun_"],
        # From the driver's seat: what is left out because his own head is there, because it is behind him, or because the cockpit has its own version of it
        # (the windscreen's glass and its crack, and the shutters, which are louvres he can see through). What is not listed is drawn if it is in the picture.
        "cabin_hides": ["Crew_Driver_Upper", "Glass_", "Crack_ws", "Crack_rw", "Crack_dq", "Roof_", "Bumper_Rear", "TowHitch", "Seat_Gunner_Track", "Crew_Gunner_Arms", "Plate_", "Window_RL", "Quarter_", "TrunkLid",
            "Fuel_", "Cargo_", "BackSeat_", "Win_T3_0", "Win_T3_1", "DoorHole_R", "Livery_Taxi_RoofSign", "Livery_Police_Lightbar", "Wheel_R", "Door_R", "Gun_", "Crack_dr", "Crack_pl", "HeadlightGun_", "Flash_HeadlightGun_"],
        # ... and of those, what the camera does see when it goes across the cabin to the gun
        "cross": ["Door_R", "DoorHole_R", "Gun_"],
        # From the gunner's seat (scripts/run_gunview.gd): the far side of the car and what is under it never get into the picture, whichever way the gun points. Found with
        # tools/playtest/gunner_views.tscn -- --probe : run it again when the cameras in gunner.views move. In the seat his own body goes too.
        "far_side": ["Boost_Button", "Bumper_Rear", "Crew_Driver", "DoorHole_FL", "DoorHole_RL", "Door_FL", "Door_RL", "Driver_Ha", "FX_BeltLoose", "Fender_FL", "Quarter_RL", "Rim", "Shifter", "Steering_Wheel", "TowHitch", "Wheel_", "Wiper_L"],
        "gun_hides": {"shoulder": [], "seat": ["Crew_Gunner_Upper", "Front_"]}},

    # ---------- how big it is on the road (scripts/car_size.gd). Everything a run measures against the car goes by the first two: what hits it, what hangs on it, how close a raider comes. Metres from its middle; along the road the front is minus
    #   wide, long = half its width, half its length from bumper to bumper; sides = along its side, where the front fender ends, the front door, the rear door (what hits there: "side_front", "side_mid_front", "side_mid_rear", "side_rear" in CFG.damage);
    #   ball = its tow ball; tires = how far out they stand, the front ones, the rear ones; tumble = half its width and height when it rolls over;
    #   hull = the boxes bodies land on (size, middle); trunk = where a raider lies who jumped on (aside, how high, how far back), lid = what he is thrown off; pipes = its tailpipes, lamps = its brake lights and their glow's size (both in car space, the gun side's);
    #   fire = where a raider's fire bottle burns on it (car space: at the driver's window)
    "size": {"wide": 1.0, "long": 2.9, "sides": [-1.0, 0.2, 1.2], "ball": 3.12, "tires": [0.84, -1.5, 1.45], "tumble": [0.95, 0.72],
        "hull": [[Vector3(1.9, 0.62, 5.2), Vector3(0, 0.66, 0)], [Vector3(1.5, 0.4, 2.0), Vector3(0, 1.17, 0.35)]], "trunk": [0.42, 1.12, 1.75], "lid": "trunk",
        "pipes": Vector3(-2.95, 0.34, 0.62), "lamps": {"at": Vector3(-2.83, 0.71, 0.5), "size": Vector2(0.75, 0.3)}, "fire": Vector3(-0.1, 1.25, -0.95)},

    # ---------- what it carries: its cargo spots, in the order the screens list them. The id is what a job calls the spot it rides in
    #   takes = what fits there: a "trailer", "goods", a "person"; opens = the lid that stands open in the garage while you look into it
    #   parts = every part of the model that lies there, shows = which of them for what is on board: goods ("item"), a passenger who needs help or one who shoots
    "spots": [
        {"id": "trailer", "name": "Trailer", "takes": ["trailer"]},
        {"id": "trunk", "name": "Trunk", "takes": ["goods"], "opens": "TrunkLid", "parts": ["Cargo_Trunk_Crate", "Cargo_Trunk_Duffel"], "shows": {"item": ["Cargo_Trunk_Crate"]}},
        {"id": "seat", "name": "Back seat", "takes": ["goods", "person"], "opens": "Door_RL", "parts": ["BackSeat_Item", "BackSeat_Captive", "BackSeat_Captive_Arms", "BackSeat_Armed", "BackSeat_Armed_Arms"],
            "shows": {"item": ["BackSeat_Item"], "helpless": ["BackSeat_Captive", "BackSeat_Captive_Arms"], "armed": ["BackSeat_Armed", "BackSeat_Armed_Arms"]}}],

    # ---------- damage: the zones a hit can land on, and the parts of the model each of them owns
    #   name, and hp = how much health-damage aimed at it takes it from new to torn off (bolt_on) or ripped
    #   pivot = hidden (and thrown) when a bolt-on part tears off; skin = the mesh that dents (%d = the engine tier); ajar = how a dented part sits
    #   at, out = where it is and which way it looks; seen = the same for a tap on it, where that differs
    #   on = what hangs on it and is gone with it: a slot's parts, or the livery's stripes
    "zones": {
        "bumpF": {"name": "Front bumper", "hp": 34.0, "bolt_on": true, "pivot": "Front_", "sag": -0.06, "sag_at": Vector3(2.85, 0.5, -0.9), "throw": Vector3(2.2, 1.8, 0), "at": Vector3(2.85, 0.5, 0), "out": Vector3.RIGHT, "on": ["front"]},
        "hood": {"name": "Hood", "hp": 30.0, "bolt_on": true, "pivot": "Hood", "skin": "Hood_T%d", "ajar": Vector3(0, 0, 0.035), "throw": Vector3(1.7, 3.2, 0), "at": Vector3(1.8, 0.98, 0), "out": Vector3.UP, "seen": Vector3(0.2, 1, 0), "on": ["engine", "livery"]},
        "fenL": {"name": "Driver fender", "hp": 26.0, "bolt_on": true, "pivot": "Fender_FL", "skin": "Fender_FL_Skin", "throw": Vector3(0, 2.6, -2.1), "at": Vector3(1.75, 0.75, -0.95), "out": Vector3.FORWARD, "on": ["plate", "livery"]},
        "fenR": {"name": "Gun-side fender", "hp": 26.0, "bolt_on": true, "pivot": "Fender_FR", "skin": "Fender_FR_Skin", "throw": Vector3(0, 2.6, 2.1), "at": Vector3(1.75, 0.75, 0.95), "out": Vector3.BACK, "on": ["plate", "livery"]},
        "lid": {"name": "Trunk lid", "hp": 26.0, "bolt_on": true, "pivot": "TrunkLid", "skin": "TrunkLid_Skin", "ajar": Vector3(0, 0, -0.07), "throw": Vector3(-1.7, 3.0, 0), "at": Vector3(-2.15, 1.0, 0), "out": Vector3.UP, "seen": Vector3(-0.2, 1, 0), "on": ["livery"]},
        "bumpR": {"name": "Rear bumper", "hp": 30.0, "bolt_on": true, "pivot": "Bumper_Rear", "skin": "Bumper_Rear", "sag": 0.06, "sag_at": Vector3(-2.85, 0.5, -0.9), "throw": Vector3(-2.2, 1.8, 0), "at": Vector3(-2.85, 0.5, 0), "out": Vector3.LEFT},
        "dFL": {"name": "Driver front door", "hp": 30.0, "bolt_on": false, "door": true, "pivot": "Door_FL", "skin": "Door_FL_Skin", "ajar": Vector3(0, -0.07, 0), "at": Vector3(0.35, 0.68, -1.0), "out": Vector3.FORWARD},      # driver doors hang slightly open when dented
        "dRL": {"name": "Driver rear door", "hp": 30.0, "bolt_on": false, "door": true, "pivot": "Door_RL", "skin": "Door_RL_Skin", "ajar": Vector3(0, -0.07, 0), "at": Vector3(-0.6, 0.68, -1.0), "out": Vector3.FORWARD},
        "dFR": {"name": "Gun-side front door", "hp": 30.0, "bolt_on": false, "door": true, "pivot": "Door_FR", "skin": "Door_FR_Skin", "at": Vector3(0.35, 0.68, 1.0), "out": Vector3.BACK},      # gun-side doors are welded shut: they never move
        "dRR": {"name": "Gun-side rear door", "hp": 30.0, "bolt_on": false, "door": true, "pivot": "Door_RR", "skin": "Door_RR_Skin", "at": Vector3(-0.6, 0.68, 1.0), "out": Vector3.BACK},
        "qL": {"name": "Driver rear quarter", "hp": 30.0, "bolt_on": false, "pivot": "Quarter_RL", "skin": "Quarter_RL_Skin", "at": Vector3(-1.85, 0.78, -0.95), "out": Vector3.FORWARD},
        "qR": {"name": "Gun-side rear quarter", "hp": 30.0, "bolt_on": false, "pivot": "Quarter_RR", "skin": "Quarter_RR_Skin", "at": Vector3(-1.85, 0.78, 0.95), "out": Vector3.BACK},
        "roof": {"name": "Roof", "hp": 40.0, "bolt_on": false, "pivot": "Roof", "skin": "Roof", "at": Vector3(-0.4, 1.4, 0), "out": Vector3.UP}},
    # the panes: which of the model's Glass_ and Crack_ parts each is
    "panes": {
        "ws": {"name": "Windshield", "hp": 26.0, "parts": ["ws"], "at": Vector3(0.7, 1.2, 0), "out": Vector3(1, 0.7, 0)}, "rw": {"name": "Back glass", "hp": 22.0, "parts": ["rw"], "at": Vector3(-1.2, 1.2, 0), "out": Vector3(-1, 0.7, 0)},
        "dw": {"name": "Driver windows", "hp": 18.0, "parts": ["df", "dr", "dq"], "at": Vector3(-0.2, 1.2, -0.78), "out": Vector3.FORWARD}, "gw": {"name": "Gun window", "hp": 22.0, "parts": ["pl"], "at": Vector3(-0.2, 1.2, 0.78), "out": Vector3.BACK}},
    # what swings open in the garage, as in the Dev Tool: its zone, how far (radians on its hinge), seconds to open and to shut; a door also goes past its stop and jumps when it slams.
    # The gun-side doors are welded shut and are not in here (note N2). behind = the body's skin that would close the doorway; light = the cabin light that comes on with it
    "lids": {"Hood": {"zone": "hood", "turn": Vector3(0, 0, 0.95), "secs": 0.45, "shut": 0.45}, "TrunkLid": {"zone": "lid", "turn": Vector3(0, 0, -1.1), "secs": 0.77, "shut": 0.77},
        "Door_RL": {"zone": "dRL", "turn": Vector3(0, -PI / 3.0, 0), "secs": 0.9, "shut": 0.72, "over": 0.8, "bounce": 0.035, "behind": "DoorHole_RL",
            "light": {"at": Vector3(-0.35, 1.3, -0.5), "turn": Vector3(-38, 90, 0), "color": "ffe2b0", "energy": 3.2, "angle": 62.0, "range": 1.7}}},
    "engine": {"lid": "Hood", "bay": "EngineBay", "seen": ["hood"], "dark": "", "smoke": Vector3(1.75, 1.02, 0.0), "fire": Vector3(1.75, 1.0, 0.0), "column": Vector3(1.5, 0.9, 0.0), "pitch": 1.0},      # what covers it, what is hidden with it while that is shut, the zones that show both once they are off, a dark sheet that is there while nothing does; where it smokes; of a wreck, where the fire is and the thick smoke; pitch = how high it sounds next to the recordings

    # ---------- guns
    # The machine gun: one model a tier (Gun_T1 to Gun_T4 on Gun_Pitch, their covers on Gun_FeedCover), all on the same carriage, pivots and grips.
    # kind = how it is mounted. "side": in the gun-side window, on a rail along the door; it reaches one side of the car, front and back, and what comes for the gunner comes to that side.
    # swing = how far it turns in your hands, from straight out (radians: back, and forward along the car); back = how far past straight out the AI gunner swings to the rear; cross = stowed, its line crosses the middle of the car's lane this far ahead;
    # from = where its rounds count as leaving (how far out, how high); rest = and how far along the road while it is stowed; rail = in your hands it slides this much with your aim, but no further forward and back than, and where it is with the gun straight out (metres along the road, front = minus); ends = where it is parked when it is empty;
    # brass = where it throws its cases out (how far out, how high, behind its mount)
    # grips = the two behind the pitch pivot (the gun side's, the other is its mirror image); pivot = how high that pivot is and how far out from the middle of the car; sink = how far the grips may come below their place when it aims down;
    # tip = its muzzle ahead of the pitch pivot; hot = where its barrel glows: middle, and how much thicker than the glow was made (a 0.64 m tube, 0.02 thin); flash = the flash's middle, ahead of the muzzle
    "gun": {"kind": "side", "tilt": [-0.25, 0.3], "swing": [-1.3, 1.5], "back": 1.35, "cross": 18.0, "from": [1.12, 1.18], "rest": -0.6, "rail": [0.75, -0.35, 1.0, 0.0], "ends": [-0.95, 0.6], "brass": [0.95, 1.12, 0.1],
        "grips": [-0.305, 0.005, 0.042], "pivot": [1.1, 1.04], "sink": -0.02,
        "tip": [0.0, 0.8, 0.88, 1.06, 0.96], "hot": [[0.0, 0.0], [0.54, 0.85], [0.54, 1.0], [0.64, 1.25], [0.6, 1.15]], "flash": 0.12},
    # The guns beside the headlights. run = how far the barrels slide, as exported (shut) to out; tip = each tier's muzzle ahead of the gun's own pivot; twin = half the gap between T4's two barrels;
    # glow = their light on the road, and muzzle = where rounds leave a car without the model, both on the gun side (the other is its mirror image)
    "headgun": {"run": 0.31, "tip": [0.0, 0.19, 0.225, 0.265, 0.275], "twin": 0.027, "glow": Vector3(4.3, 0.05, 0.5), "muzzle": Vector3(2.95, 0.74, 0.4)},
    # The rocket launcher under the nose (scripts/rocket_rig.gd, note N57), measured in claude/new-car-playbook.md, "Rockets". tip = its muzzles, just behind the bumper's front edge; long = the tubes;
    # top = the tops of the tubes, one number, or one for each front end; lip = the valance's lower edge, plate = the saddle plate on it; hangers and rail = what holds it (a middle, and how long); lamp = its light in the garage
    "rockets": {"at": Vector3(1.72, 0.36, 0.0), "tip": 2.86, "long": 1.0, "top": 0.285, "lip": 0.25, "plate": 2.581, "hangers": [2.14, 2.44], "rail": [2.32, 0.5], "lamp": Vector3(3.72, 0.24, 0.75)},

    # ---------- the people (scripts/crew_rig.gd). Every person is a part of the model with his chest, head and arms under it; a place on him is measured from that part, as he sits.
    # What is on the driver's side has a minus in front of its last number, or stands for the gun side and is mirrored
    "crew": {
        # their build, as the model has it (this car's two are shrunk to fit under the roof): upper arm and forearm, the hand, half the thickness of both halves of an arm (with a little to spare), the head in its cap; the shoulder; from the seat down to where the chest turns
        "arm": [0.30, 0.28], "hand": 0.075, "fat": [0.056, 0.046], "skull": 0.105, "shoulder": Vector3(-0.075, 1.05, 0.17), "hips": Vector3(0.1, -0.84, 0.0),
        "lap": Vector3(0.13, 0.948, 0.11),      # where idle hands lie
        "window_drop": 0.37,      # how far a side window goes down, metres
        # the driver: the steering wheel's radius, his thigh (the free hand), the holster (where, and which way his hand goes), the handle on the window's crank, and in car space where he holds his handgun out of the window
        "driver": {"rim": 0.15, "thigh": Vector3(0.16, 0.955, 0.12), "holster": [Vector3(0.03, 1.0, -0.215), Vector3(-0.2, -0.98, 0.0)], "crank": Vector3(0.058, 0, 0.105), "window": [0.2, 1.15, -0.98]},
        # the gunner: how his seat follows the gun along the car (this far behind it, further when it is swung round, on a track from and to), where he holds his handgun out of the window (from his seat, height, out),
        # and what he grabs when something big is about to hit (car space): the dash with his left hand, the window's ledge with his right
        "gunner": {"seat": {"behind": 0.05, "swung": 0.32, "track": [-0.8, 0.05]}, "window": [-0.02, 1.27, 1.1], "brace": [Vector3(0.555, 1.035, 0.3), Vector3(0.3, 1.08, 0.655)]},
        # a passenger who shoots: where he holds his handgun out (car space; the last number says which side he sits on), and the glass that goes down for it
        "armed": {"window": [-0.8, 1.17, -0.99], "glass": "Window_RL"},
        # what the gunner's arms go round, in car space: the top of his doors with the window down by distance from the middle of the car ([out, height]: the sill, the bar the glass comes out of, the skin rounding off), from where to where along
        # the car; the gun's rail (height, out) and its ends; its feet, and their size (from this far out, half as long, height); the front pillar and from where on it counts; no elbow higher than, no pistol hand lower than; when a hand counts as over the door (out, height)
        "door": {"top": [Vector2(0.68, 1.03), Vector2(0.775, 1.03), Vector2(0.78, 1.052), Vector2(0.825, 1.052), Vector2(0.83, 1.027), Vector2(0.9, 1.022), Vector2(0.95, 0.992), Vector2(0.98, 0.962), Vector2(1.005, 0.91)], "along": [-1.02, 0.92],
            "rail": Vector2(1.042, 1.035), "rail_ends": [-1.26, 0.82], "feet": [-1.14, -0.67, -0.2, 0.27, 0.74], "foot": [0.78, 0.07, 1.045], "pillar": [Vector3(0.2, 1.365, 0.785), Vector3(0.93, 1.01, 0.785)], "pillar_from": 0.1,
            "elbow": 1.14, "hand": 1.155, "over": [[0.5, 0.66], [0.98, 1.06]]}},

    # ---------- the cameras that ride on the car, by their name in CFG.run.cams: what is said here comes on top of what is said there (a tall car can lift a chase camera the same way).
    # at: car space (forward, up, toward the gun side); look: degrees up; fov: degrees across
    "cams": {
        "Bumper": {"at": [2.52, 1.04, 0.0], "look": -12.0, "fov": 78.0},
        "Driver": {"at": [0.1, 1.255, -0.4], "look": -12.5}},
    # the cockpit from the driver's eyes (scripts/run_cabin.gd)
    #   room = metres a hit can lift his head before it is in the roof; mirror_from = where the mirror looks back from (metres behind the middle of the car);
    #   mirror_back = the corners at the back of the mirror's shell; wiper = how far a blade sweeps (radians), its length; blood = the part of the windscreen it lands on: from and to along the bottom (from the driver's pillar), from and to up the glass
    #   pistol = where his hand is with his own handgun when you look through his eyes: inside, low in the front corner of his window, so that the barrel goes out over the door and under the pillar and touches neither; pistol_ahead = how far ahead he aims it at least
    #   (radians from straight out). He sits back to see it: CFG.cabin.head.back, or a "back" here where there is less room behind his head. The trip test looks at the picture that makes (--only=car_pistol)
    "cabin": {"room": 0.014, "pistol": [0.49, 1.01, -0.607], "pistol_ahead": 0.9, "mirror_from": 0.4, "mirror_back": Vector3(0.0483, 0.0143, -0.0125), "wiper": {"sweep": 1.5, "reach": 0.6}, "blood": [0.03, 0.8, 0.08, 0.72]},

    # ---------- the gunner's seat (scripts/run_gunview.gd)
    "gunner": {
        # his two views, in the order the eye button steps through them; the save remembers the number. Car space (forward, up, toward the gun side); pairs are [gun straight out, gun along the car]. look: how far the camera looks down.
        # lean: how the gunner sits for it: push = the gun run forward on its mount, behind = his hips behind its grips, y and z0 to z1 = where his hips are, fwd and out = how far his chest leans over the gun and out of the window (radians)
        "views": [
            {"id": "shoulder", "name": "Over the shoulder", "head": [0.36, 1.5, 0.86], "back": [0.5, 0.7], "up": [0.6, 0.36], "side": 0.24, "look": -0.24, "fov": 68.0, "near": 0.08, "brass": 0.8,
                "lean": {"push": 0.28, "behind": 0.29, "y": 0.93, "z0": 0.6, "z1": 0.84, "fwd": 0.3, "out": 0.4, "dip": 0.45}},
            {"id": "seat", "name": "In the seat", "back": 0.54, "y": 1.25, "z": [0.56, 0.95], "look": -0.05, "fov": 80.0, "near": 0.04, "brass": 0.5,
                "lean": {"push": 0.14, "behind": 0.34, "y": 0.91, "z0": 0.3, "z1": 0.86, "fwd": 0.12, "out": 0.15, "dip": 0.55}}],
        # the cloth under the roof, seen from the seat: along the car, height and the lowest it hangs under a beaten-in roof, half its width and that of the sheet above it, its panels and colours, and bars that cover gaps round it (from, to, half as thick)
        "liner": {"x": [-1.02, 0.2], "y": 1.333, "least": 1.27, "z": 0.742, "sheet": 0.75, "panels": 5, "cloth": "c2a982", "seam": "5a4c39", "seal": "1a1715",
            "trim": [[0.19, 1.368, 0.779, 0.93, 1.016, 0.779, 0.009], [0.176, 1.366, 0.792, 0.214, 1.36, 0.792, 0.013], [0.19, 1.33, 0.738, 0.925, 0.985, 0.738, 0.013]]},
        # changing seats: the camera's way between the driver's camera and the gunner's (RunGunView.way). Car space, metres, as [front, height, out to the gun side]; shares of the way.
        #   from outside the car: it swings this far "round" the gun side, is "level" with the window by then and at its height by "down"; "over" = how far above his arms it comes in when the gun points along the car
        #   from the driver's own eyes: "via" = out of the open window behind the gunner (ahead of him when he aims back), then up over his shoulder; "across" = to his eyes. "turn" = when it gets there, over the shoulder and
        #   in the seat; "leaves" = until when the cockpit is what is drawn. "secs" = how long the whole way takes, so the window is down first
        #   "sill" = the height it goes through the window at, between its frame and the door, if it is lower than "top"; "frame" = where the window is, and how far to either side that counts; "between" = how far out it swings from one of his views to the other
        "way": {"round": 2.6, "level": 0.75, "down": 0.85, "over": 0.5, "via": [[-0.55, 1.3, 1.2], [0.3, 1.3, 1.2]], "across": [-0.25, 1.19, 0.5], "turn": [0.55, 0.7], "leaves": [0.55, 0.94], "secs": 0.45, "sill": 1.23, "top": 1.4, "frame": [0.76, 0.2], "near": 0.03,
            "between": 0.55}},

    # ---------- what only one region sells (CFG.extras): those that fit this car, and where each is bolted on (scripts/car_extras.gd says what the numbers are for)
    #   lid = it stands on the trunk lid and lifts with it; zone = the panel it stands on and leaves with; ahead = seen over the hood from the driver's seat; view = the garage looks at the "nose" or the "flank" for it, else at the tail
    "lid": {"part": "TrunkLid", "at": Vector3(-1.47, 1.05, 0.0), "top": 1.054, "bow": 0.028, "from": -2.36, "roll": 0.9},      # its hinge, and its paint: how high in the middle, how much lower toward the sides, and how it rolls off toward the tail behind "from"
    "extras": {
        "skull": {"at": Vector3(-2.768, 0.87, 0.0)},
        "ducktail": {"at": Vector3(-2.33, 1.172, 0.62), "lid": true},
        "spare": {"at": Vector3(-1.87, 1.186, 0.0), "lid": true},
        "horns": {"at": Vector3(2.636, 1.01, 0.0), "lip": Vector3(2.602, 0.934, 0.0), "lip_out": Vector3(0.595, 0.804, 0.0), "ahead": true, "view": "nose"},
        "flaps": {"at": Vector3(-1.918, 0.25, 0.865), "view": "flank"},
        "toolbox": {"at": Vector3(-1.87, 1.16, -0.485), "lid": true},
        "locker": {"at": Vector3(-1.87, 1.165, 0.485), "lid": true},
        "sidepipes": {"at": Vector3(0.7, 0.26, 1.05), "to": -0.75, "clamps": [0.35, -0.1, -0.55], "view": "flank"},
        "airhorn": {"at": Vector3(1.5, 0.993, -0.918), "lie": Vector3(-0.1, 0, -0.04), "zone": "fenL", "ahead": true, "view": "nose"},
        "straps": {"at": Vector3(-2.17, 0.0, 0.54), "every": -0.1, "lid": true}},

    # ---------- the depot garage (scripts/garage.gd, garage_room.gd) and the board after a run
    "garage": {
        "box": [Vector3(-3.1, 0.0, -1.1), Vector3(5.7, 1.5, 2.3)],      # what the car fills, a corner and its size: placards stand clear of it
        "shade": Vector2(3.0, 6.6),      # the soft dark patch under it
        # the point on the car each placard's line goes to
        "pins": {"trailer": Vector3(-4.6, 1.0, 0.3), "trunk": Vector3(-2.0, 1.12, 0.0), "seat": Vector3(-0.75, 1.25, 0.0), "engine": Vector3(1.75, 1.0, 0.0), "paint": Vector3(-0.35, 1.45, 0.0), "gun": Vector3(0.45, 1.2, 0.9),
            "extras": Vector3(-1.9, 1.08, 0.0), "armor": Vector3(-0.6, 0.62, 1.05), "crew": Vector3(0.55, 1.2, -0.1), "wheels": Vector3(1.55, 0.4, 1.02), "rockets": Vector3(2.66, 0.3, 0.0)},
        # where the camera stands for a tab, a spot or a slot: [turn, height (both radians), distance, point it looks at]. Here the car's nose is toward -z
        "views": {
            "jobs": [0.656, 0.189, 9.76, Vector3(-0.25, 0.92, 0.7)],
            "trailer": [0.72, 0.15, 10.2, Vector3(-0.35, 1.1, 2.4)],      # with one on the hitch
            "trunk": [0.42, 0.42, 6.6, Vector3(0.0, 0.85, 1.35)], "trunk_towing": [0.86, 0.52, 6.2, Vector3(0.0, 0.85, 1.45)],      # (past the corner of a tall trailer)
            "seat": [-1.56, 0.2, 4.0, Vector3(-0.35, 0.85, 0.65)],      # both look into what stands open
            "custom": [2.62, 0.14, 6.9, Vector3(0.15, 0.62, -0.4)],
            "service": [2.62, 0.2, 8.0, Vector3(0.15, 0.62, -0.4)],
            "front": [2.62, 0.157, 7.2, Vector3(0.15, 0.62, -0.4)], "plate": [-1.95, 0.16, 7.4, Vector3(0, 0.7, 0.1)], "win": [-1.95, 0.2, 6.4, Vector3(0, 0.95, 0.1)],
            "roof": [2.5, 0.5, 7.4, Vector3(0, 0.95, 0.0)], "gun": [1.02, 0.3, 3.7, Vector3(0.9, 1.0, -0.72)], "engine": [2.75, 0.42, 5.8, Vector3(0, 0.85, -1.3)],
            "wheels": [2.2, 0.12, 6.6, Vector3(0.1, 0.6, -0.5)], "tank": [0.75, 0.24, 7.0, Vector3(0, 0.75, 1.2)], "paint": [2.45, 0.22, 7.8, Vector3(0, 0.7, 0.0)],
            "headgun": [2.72, 0.08, 3.3, Vector3(0.1, 0.72, -2.2)],
            "rocket": [2.46, 0.06, 2.9, Vector3(0.02, 0.25, -2.35)], "warhead": [2.36, 0.07, 1.9, Vector3(0.0, 0.2, -2.62)], "rack": [2.46, 0.06, 2.9, Vector3(0.02, 0.3, -2.35)],
            "tail": [0.42, 0.3, 5.6, Vector3(0.0, 0.75, 1.7)], "nose": [2.75, 0.24, 5.4, Vector3(0.1, 0.75, -1.6)], "flank": [0.95, 0.1, 6.8, Vector3(0.1, 0.55, 0.2)],      # the extras
            "crew": [2.82, 0.06, 5.6, Vector3(1.75, 1.0, -2.2)],
            "after": [2.62, 0.157, 7.4, Vector3(0.1, 0.85, -0.4)]},      # the board after a run
        # where the leads stand beside it in each view: [who, x, z, turned (degrees)]
        "people": {
            "jobs": [["seventies", 2.35, -1.6, 25]],
            "custom": [["seventies", -2.5, 0.6, 160]],
            "service": [["seventies", -2.5, 0.6, 160]],
            "crew": [["greaser", 2.2, -2.0, 140], ["seventies", 1.35, -2.5, 165]],
            "arrive": [["greaser", 2.45, 0.9, 150], ["seventies", -2.2, -1.1, 185]]}},
    # ---------- the title (scripts/title_drive.gd): the camera and what it looks at, from the car in metres; its headlights: across, how high, how far ahead; where its front wheels throw up dust
    "title": {"eye": [-2.35, 1.25, 4.75], "at": [0.02, 1.52, 1.2], "heads": [-0.80, -0.56, 0.56, 0.80], "high": 0.70, "ahead": -2.70, "dust": [0.9, 0.15, -1.6]},
}
