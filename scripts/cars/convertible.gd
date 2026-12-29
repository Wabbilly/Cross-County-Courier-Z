class_name CarConvertible
extends RefCounted
# The convertible: the third car (note N58). Everything the game has to know about it and about no other. It is not on the list in scripts/cars/cars.gd yet: it gets there when all it needs is in the game.
# Its design is a page in the Dev Tool (Car tab, Convertible); tools/car_pipeline/convertible turns that page into the model. What each field means stands in scripts/cars/muscle.gd, only what is different here is explained.
# Car space: x forward, y up, z toward his partner's side, metres, from the middle of the car on the road. A name that ends in _ stands for every part that begins with it.

const CAR := {
    "id": "convertible", "name": "Convertible",
    "ready": true,
    "had": {"how": "cash", "price": 25000.0},
    "paint": {"name": "Taxi yellow", "color": "#efbd2c"},
    "comes": [{"id": "Black stripes", "name": "Black stripes", "like": "Stripes", "stripe": "#17181a", "off": true}, {"id": "White stripes", "name": "White stripes", "like": "Stripes", "stripe": "#e4e1d8"},
        {"id": "Red stripes", "name": "Red stripes", "like": "Stripes", "stripe": "#8f1d17"}],      # (a pair over the whole car, in three colours. Off on a new one)
    "liveries": ["Surfline", "Midnight"],      # (those that are the same pair in another colour)

    # the fast, fragile one: claude/convertible-concept.md, "Pros and cons"
    "share": {"health": 0.75, "speed": 1.15, "accel": 1.25, "steer": 1.2, "shoulder": 0.75, "ram": 1.25, "mpg": 1.0, "tank": 1.0, "ammo": 1.0, "rockets": 1.0, "belt": 0.75},

    "feel": {"lean": 1.3},      # how much further than the first car it leans when it changes lanes

    "upgrades": {"armor": ["front", "plate", "win", "roof"], "gun": ["gun", "ammo", "sight", "belt", "headgun"], "rockets": ["rocket", "warhead", "rack"], "engine": ["engine", "boost", "trans"],
        "wheels": ["wheels", "tank", "wing"], "crew": ["handgun", "gloves", "shades"]},
    "called": {
        "roof": {"name": "Roll cage", "short": "Cage", "parts": ["No cage", "Rusty hoop", "Tube cage", "Plated cage", "Composite bar"]},
        "gun": {"name": "His rifle", "short": "Rifle", "parts": ["Salvaged 7.62", "Rebuilt carbine", "Heavy drum", "Belt-fed"]},
        "belt": {"name": "Magazines", "short": "Mags", "parts": ["30 rounds", "50 rounds", "70 rounds", "100 rounds"]},
        "wheels": {"name": "Wheels", "short": "Wheels", "parts": ["Worn alloys", "Five-spoke mags", "Beadlocks"]}},
    "only": ["wing"], "nothing": ["roof", "wing"],      # (nothing = as it comes there is no such part on it)

    "model": "res://assets/cars/convertible/convertible.glb",
    "rig": "res://assets/cars/convertible/car_rig.json",
    "pictures": "res://assets/cars/convertible/parts/",
    "hud": {"file": "res://assets/cars/convertible/hud_car.json", "without": ["gun", "glass"], "zones": {"front": ["bumpF", "hood", "fenL", "fenR"], "cabin": ["dFL", "dFR"], "rear": ["qL", "qR", "lid", "bumpR"]},
        "chalk": {"rear": [[7, 21], [11, 17], [38, 16], [50, 18], [50, 37], [8, 37]], "cabin": [[50, 18], [66, 18], [68, 7], [72, 7], [89, 19], [89, 37], [50, 37]], "front": [[89, 19], [112, 22], [129, 26], [135, 31], [134, 37], [89, 37]], "wheels": [35.0, 109.0]},
        "tile": {"body": [[-42, 4], [-42, -7], [-38, -10], [-15, -10], [-4, -9], [-2, -16], [0.5, -16], [12.5, -9], [28, -7], [38, -4], [42, 0], [41, 4]], "wheels": [-23.5, 25.5]}},

    # ---------- the parts of the model. Its nose is the car's own skin and stays under every front end (Nose), what sticks out of the hood is a part of its own (EngineTop_T3, EngineTop_T4)
    #   noses = it comes with two: a part whose name ends in _Pop is the pop-up headlights' version of the one without, only one of the two shows (look.nose)
    #   with = parts that are there as soon as anything is in a slot
    "parts": {
        "tiers": {"Front_": "front", "Plate_": "plate", "Cage_": "roof", "Wing_": "wing"},
        "noses": "_Pop", "with": {"Nose_Pods": "headgun", "Under_Guns": "headgun"},
        "put": {}, "through_hood": 9,
        "roof_signs": {"parts": [], "lift": [0.0, 0.0, 0.0, 0.0, 0.0]},
        "stand": [[0.335, 0.262, -0.05, 0.35, 0.305], [0.355, 0.262, 0.0, 0.372, 0.305], [0.388, 0.282, 0.115, 0.402, 0.325]],      # (the last two: its rear wheels, which are bigger)
        "coats": {}, "bands": {},
        "under": {"Under_Fender_FL": ["fenL"], "Under_Fender_FR": ["fenR"], "Under_Lamp_L": ["bumpF", "fenL"], "Under_Lamp_R": ["bumpF", "fenR"], "Under_Nose": ["bumpF"], "Under_Guns": ["bumpF"], "Under_Tail": ["bumpR"], "Trunk": ["lid"]}, "over": {},
        "shadows": ["Body_Shell", "Nose_Skin", "Bumper_Rear_Skin", "TrunkLid_Skin", "Door_", "Fender_", "Quarter_", "Hood_T", "EngineTop_T", "Wheel_", "Front_T", "Cage_T", "Wing_T", "Windshield", "Crew_Gunner_Legs", "Crew_Gunner_Upper", "Crew_Gunner_Head", "Gun_T"],
        "grime": ["Plate_", "Front_T", "Cage_T", "Win_T", "Wing_T", "Nose_Mesh", "Bumper_Rear_Mesh"],
        "nose": ["Front_T", "HeadlightGun_", "Flash_HeadlightGun_"],
        "cabin_hides": ["Crew_Driver_Upper", "Seat_Driver", "Bumper_Rear", "TowHitch", "Body_Shell", "Quarter_", "TrunkLid", "Trunk", "Cargo_", "Cage_", "Fuel_", "Wheel_R", "DoorHole_", "Glass_ws", "Crack_ws", "Win_T3_ws", "HeadlightGun_", "Flash_HeadlightGun_"],
        "cross": ["Body_Shell", "Quarter_", "Cage_"],
        # he turns all the way round, so only what is under the car never gets into his picture
        "far_side": ["TowHitch", "Shifter"],
        "gun_hides": {"shoulder": [], "seat": ["Crew_Gunner_Upper", "Crew_Gunner_Legs", "Safety_"]}},

    "size": {"wide": 0.957, "long": 2.482, "sides": [-0.655, 0.69, 1.07], "ball": 2.745, "tires": [0.83, -1.4, 1.47], "tumble": [0.92, 0.62],
        "hull": [[Vector3(1.86, 0.5, 4.7), Vector3(0, 0.62, 0)], [Vector3(1.5, 0.4, 0.8), Vector3(0, 1.08, -0.27)]], "trunk": [0.42, 1.08, 1.94], "lid": "trunk",
        "pipes": Vector3(-2.44, 0.322, 0.23), "lamps": {"at": Vector3(-2.42, 0.772, 0.62), "size": Vector2(0.55, 0.26)}, "fire": Vector3(-1.15, 1.06, -0.45)},

    "spots": [
        {"id": "trailer", "name": "Trailer", "takes": ["trailer"]},
        {"id": "trunk", "name": "Trunk", "takes": ["goods"], "opens": "TrunkLid", "parts": ["Cargo_Trunk_Crate", "Cargo_Trunk_Duffel"], "shows": {"item": ["Cargo_Trunk_Crate"]}}],

    # ---------- damage: claude/convertible-concept.md, "Damage". What each part takes is the first car's number times this car's share of health
    #   with = more parts that leave with it; keep = no dents nearer than so many metres to these places (a lamp, a scoop)
    "zones": {
        "bumpF": {"name": "Nose", "hp": 25.5, "bolt_on": true, "pivot": "Nose", "with": ["Front_"], "skin": "Nose_Skin", "sag": -0.03, "sag_at": Vector3(1.95, 0.55, -0.88), "throw": Vector3(2.2, 1.8, 0), "at": Vector3(2.35, 0.48, 0), "out": Vector3.RIGHT, "on": ["front", "livery", "nose"]},
        "hood": {"name": "Hood", "hp": 22.5, "bolt_on": true, "pivot": "Hood", "skin": "Hood_T%d", "ajar": Vector3(0, 0, 0.03), "throw": Vector3(1.7, 3.2, 0), "at": Vector3(1.42, 0.84, 0), "out": Vector3.UP, "seen": Vector3(0.2, 1, 0), "on": ["engine", "livery"]},
        "fenL": {"name": "Driver fender", "hp": 19.5, "bolt_on": true, "pivot": "Fender_FL", "skin": "Fender_FL_Skin", "throw": Vector3(0, 2.6, -2.1), "at": Vector3(1.3, 0.62, -0.94), "out": Vector3.FORWARD, "on": ["plate"]},
        "fenR": {"name": "Partner's fender", "hp": 19.5, "bolt_on": true, "pivot": "Fender_FR", "skin": "Fender_FR_Skin", "throw": Vector3(0, 2.6, 2.1), "at": Vector3(1.3, 0.62, 0.94), "out": Vector3.BACK, "on": ["plate"]},
        "lid": {"name": "Trunk lid", "hp": 19.5, "bolt_on": true, "pivot": "TrunkLid", "skin": "TrunkLid_Skin", "ajar": Vector3(0, 0, -0.055), "throw": Vector3(-1.7, 3.0, 0), "at": Vector3(-1.86, 0.99, 0), "out": Vector3.UP, "seen": Vector3(-0.2, 1, 0), "on": ["wing", "livery"]},
        "bumpR": {"name": "Tail", "hp": 22.5, "bolt_on": true, "pivot": "Bumper_Rear", "skin": "Bumper_Rear_Skin", "sag": 0.026, "sag_at": Vector3(-2.05, 0.62, -0.88), "throw": Vector3(-2.2, 1.8, 0), "at": Vector3(-2.42, 0.62, 0), "out": Vector3.LEFT, "on": ["livery"]},
        "dFL": {"name": "Driver door", "hp": 22.5, "bolt_on": false, "door": true, "pivot": "Door_FL", "skin": "Door_FL_Skin", "ajar": Vector3(0, -0.06, 0), "at": Vector3(0, 0.6, -0.93), "out": Vector3.FORWARD},
        "dFR": {"name": "Partner's door", "hp": 22.5, "bolt_on": false, "door": true, "pivot": "Door_FR", "skin": "Door_FR_Skin", "at": Vector3(0, 0.6, 0.93), "out": Vector3.BACK},
        "qL": {"name": "Driver rear side", "hp": 22.5, "bolt_on": false, "pivot": "Quarter_RL", "skin": "Quarter_RL_Skin", "at": Vector3(-1.62, 0.72, -0.98), "out": Vector3.FORWARD},
        "qR": {"name": "Partner's rear side", "hp": 22.5, "bolt_on": false, "pivot": "Quarter_RR", "skin": "Quarter_RR_Skin", "at": Vector3(-1.62, 0.72, 0.98), "out": Vector3.BACK}},
    "instead": {"dRL": "qL", "dRR": "qR", "roof": "lid"},
    "panes": {"ws": {"name": "Windshield", "hp": 19.5, "parts": ["ws"], "at": Vector3(0.3, 1.1, 0), "out": Vector3(1, 0.7, 0)}},      # it has no other glass
    "lids": {"Hood": {"zone": "hood", "turn": Vector3(0, 0, 0.95), "secs": 0.45, "shut": 0.45}, "TrunkLid": {"zone": "lid", "turn": Vector3(0, 0, -1.1), "secs": 0.77, "shut": 0.77},
        "Headlamp_L": {"zone": "bumpF", "turn": Vector3(0, 0, 0.628), "secs": 0.55, "shut": 0.45}, "Headlamp_R": {"zone": "bumpF", "turn": Vector3(0, 0, 0.628), "secs": 0.55, "shut": 0.45}},      # (the pop-up headlights: down by day, up where the lights are on)
    "engine": {"lid": "Hood", "bay": "EngineBay", "seen": ["hood", "fenL", "fenR", "bumpF"], "dark": "Hood_Dark", "smoke": Vector3(1.25, 0.92, 0.0), "fire": Vector3(1.3, 0.85, 0.0), "column": Vector3(1.2, 0.8, 0.0), "pitch": 1.1},

    # ---------- guns
    # his partner is the gun: he stands where the passenger seat was and turns all the way round, a rifle in his hands (scripts/partner_rig.gd)
    "gun": {"kind": "partner", "turns": [9.0, 4.0],      # radians a second: by himself, under your finger. If he turns out too strong, this is the first number to lower
        "swing": [-PI, PI], "tilt": [-0.75, 0.42], "cross": 18.0,      # in your hands he turns round and round, and aims this far down and up; FIRE from the driver's seat: his line crosses the middle of the lane this far ahead
        "rounds": [30, 50, 70, 100], "idle_change": 1.6,      # what a magazine holds, by the magazines fitted; with a half empty one and nobody near he changes it after so many seconds without a shot
        "back": PI, "from": [0.395, 1.77], "rest": 0.57, "rail": [0.0, 0.0, 0.0, 0.0], "ends": [0.0, 0.0], "brass": [0.5, 1.7, 0.6], "grips": [0.0, 0.0, 0.0], "pivot": [1.77, 0.395], "sink": 0.0,      # (what a gun on a rail in a window has. The rest of the game may ask)
        "throw": 45.0,                       # sideways, m/s2: a turn this hard throws him all the way
        "tip": [0.0, 0.656, 0.592, 0.792, 0.716], "hot": [[0.0, 0.0], [0.3, 0.0], [0.3, 0.0], [0.3, 0.0], [0.3, 0.0]], "flash": 0.1,
        "table": "res://assets/cars/convertible/partner.json",      # how low he can aim over what is on the car (tools/car_pipeline/convertible/partner_tables.py)
        "stand": [-0.57, 0.395], "plate": 0.262, "high": 1.77,      # the spot he turns on (forward, to his side), the plate under his boots, and about how high the rifle is when he is up
        "frame": [[-0.058, 1.304, 0.235], [0.86, -0.5, 0.06], [-0.5, -0.86, 0.0]], "frame_head": 12.0,      # what his left hand rests on: the top bar of the windshield; which way hand and palm lie on it; and which way he faces then
        "park": [Vector3(-0.6, 0.27, 0.42), 0.44],      # without him: where the butt of the rifle stands, and how far back it leans, against the wall behind the seats
        "duck": 64.0, "duck_less": 0.8,      # where there is room to go down for a fresh magazine, and how far down he goes with a guard on his door
        "close": 3.4,                        # nearer than this he gets up and shoots down at it
        # his four rifles, each in its own space: forward along the barrel, up, to the right, from the back of the receiver
        #   mag = where its magazine sits; butt, grip and the way the grip goes, guard = the front grip (hold = how his hand lies there, when that is not the plain cradle from below); rest, tuck = a little to the side when it rests or is under his arm;
        #   grab = where his hand takes the magazine; sight = the line he looks along; muzzle; eject = where cases fly out
        "rifles": [
            {"mag": [0.186, -0.05, 0.0], "butt": [-0.229, -0.066], "grip": [0.031, -0.084], "grip_dir": [0.925, -0.38], "guard": [0.345, -0.0145], "rest": [-0.018, 0.03, 0.0], "tuck": [0.0, 0.0, 0.0], "grab": [0.052, -0.112, 0.0], "sight": 0.0605, "muzzle": 0.656, "eject": [0.165, 0.01, 0.022]},
            {"mag": [0.139, -0.058, 0.0], "butt": [-0.262, -0.061], "grip": [0.014, -0.094], "grip_dir": [0.935, -0.355], "guard": [0.3, -0.01], "rest": [-0.036, 0.06, 0.0], "tuck": [0.0, 0.0, 0.0], "grab": [0.046, -0.104, -0.012], "sight": 0.0665, "muzzle": 0.592, "eject": [0.112, 0.01, 0.022]},
            {"mag": [0.186, -0.05, 0.0], "butt": [-0.255, -0.064], "grip": [0.031, -0.085], "grip_dir": [0.925, -0.38], "guard": [0.352, -0.0165], "rest": [-0.025, 0.073, 0.0], "tuck": [-0.028, 0.005, -0.012], "grab": [0.088, -0.118, -0.006], "sight": 0.0625, "muzzle": 0.792, "eject": [0.165, 0.01, 0.024]},
            {"mag": [0.165, -0.048, 0.0], "butt": [-0.263, -0.033], "grip": [0.014, -0.091], "grip_dir": [0.935, -0.355], "guard": [0.362, -0.084], "hold": [[0.93, -0.24, 0.28], [-0.29, -0.02, 0.957]], "rest": [0.0, 0.0, 0.0], "tuck": [-0.006, 0.0, -0.004], "grab": [0.082, -0.07, -0.006], "sight": 0.0935, "muzzle": 0.716, "eject": [0.2, 0.01, 0.03]}]},
    # The headlight guns look out of two blisters on the nose. The model has them a little smaller than the first car's, so their own numbers are the same
    "headgun": {"run": 0.31, "tip": [0.0, 0.19, 0.225, 0.265, 0.275], "twin": 0.027, "glow": Vector3(3.8, 0.05, 0.45), "muzzle": Vector3(2.38, 0.672, 0.362)},
    "rockets": {"at": Vector3(1.4, 0.35, 0.0), "tip": 2.385, "long": 0.96, "top": 0.278, "lip": 0.27, "plate": 2.12, "hangers": [1.68, 1.98], "rail": [1.86, 0.5], "lamp": Vector3(3.3, 0.24, 0.75)},

    # ---------- the people: full size, there is no roof to duck under. The driver sits low, his legs stretched out. His partner is not in here: he is the gun
    "crew": {
        "arm": [0.30, 0.28], "hand": 0.075, "fat": [0.062, 0.050], "skull": 0.125, "shoulder": Vector3(-0.012, 0.515, 0.185), "hips": Vector3(0.012, -0.02, 0.0),
        "lap": Vector3(0.24, 0.13, 0.11),
        "window_drop": 0.0,
        "driver": {"rim": 0.165, "thigh": Vector3(0.26, 0.14, 0.12), "holster": [Vector3(0.03, 0.1, -0.215), Vector3(-0.2, -0.98, 0.0)], "crank": Vector3.ZERO, "window": [-0.12, 1.12, -1.02]},
        "gunner": {"seat": {"behind": 0.0, "swung": 0.0, "track": [-0.57, -0.57]}, "window": [-0.02, 1.5, 1.0], "brace": [Vector3(-0.058, 1.304, 0.235), Vector3(-0.058, 1.304, 0.45)]},
        "armed": {"window": [-0.6, 1.2, 1.0], "glass": ""},      # (nobody ever rides along, there is no seat)
        "door": {}},

    # ---------- cameras
    "cams": {
        "Bumper": {"at": [2.02, 0.86, 0.0], "look": -10.0, "fov": 78.0},
        "Driver": {"at": [-0.535, 1.165, -0.385], "look": -9.0, "cabin": 0.25}},      # (cabin = how far the world outside is shut out: there is no roof)
    "cabin": {"room": 0.08, "pistol": [-0.145, 0.92, -0.592], "pistol_ahead": 0.95, "mirror_from": 0.9, "mirror_back": Vector3(0.1256, 0.0372, -0.0325), "wiper": {"sweep": 1.5, "reach": 0.68}, "blood": [0.03, 0.74, 0.06, 0.5]},
    # his two views go round with him: how far behind and over the rifle the camera is, seen from the rifle (back along the barrel, up, to his right), and how far down it looks
    "gunner": {
        "views": [
            {"id": "shoulder", "name": "Over the shoulder", "ride": [0.95, 0.33, 0.38], "look": -0.1, "fov": 68.0, "near": 0.05, "brass": 0.8},
            {"id": "seat", "name": "In the seat", "ride": [0.105, 0.046, 0.0], "look": -0.1, "fov": 72.0, "near": 0.03, "brass": 0.5}],
        "liner": {},
        "way": {"round": 2.2, "level": 0.6, "down": 0.8, "over": 0.35, "via": [[-0.9, 1.7, 0.2], [-0.9, 1.7, 0.2]], "across": [-0.5, 1.45, 0.0], "turn": [0.55, 0.7], "leaves": [0.4, 0.8], "secs": 0.4, "sill": 0.0, "top": 9.0, "frame": [9.0, 0.0], "near": 0.03,
            "between": 0.0}},

    # ---------- the regional bolt-ons are made for the first car's body and stay on it
    "lid": {"part": "TrunkLid", "at": Vector3(-1.43, 0.985, 0.0), "top": 1.008, "bow": 0.03, "from": -2.2, "roll": 0.9},
    "extras": {},

    # ---------- the depot garage and the board after a run
    "garage": {
        "box": [Vector3(-2.75, 0.0, -1.05), Vector3(5.25, 1.35, 2.1)],
        "shade": Vector2(2.9, 5.7),
        "pins": {"trailer": Vector3(-4.2, 1.0, 0.3), "trunk": Vector3(-1.86, 1.08, 0.0), "engine": Vector3(1.4, 0.88, 0.0), "paint": Vector3(-1.0, 1.05, 0.0), "gun": Vector3(-0.57, 1.45, 0.395),
            "extras": Vector3(-1.9, 1.02, 0.0), "armor": Vector3(-0.1, 0.6, 0.98), "crew": Vector3(-0.35, 1.1, -0.385), "wheels": Vector3(1.4, 0.38, 0.98), "rockets": Vector3(2.3, 0.28, 0.0)},
        "views": {
            "jobs": [0.656, 0.189, 9.1, Vector3(-0.25, 0.95, 0.6)],
            "trailer": [0.72, 0.15, 9.9, Vector3(-0.35, 1.1, 2.2)],
            "trunk": [0.42, 0.42, 5.9, Vector3(0.0, 0.8, 1.15)], "trunk_towing": [0.86, 0.52, 5.6, Vector3(0.0, 0.8, 1.25)],
            "custom": [2.62, 0.14, 6.4, Vector3(0.1, 0.72, -0.3)],
            "service": [2.62, 0.2, 7.4, Vector3(0.1, 0.72, -0.3)],
            "front": [2.62, 0.157, 6.2, Vector3(0.1, 0.6, -0.5)], "plate": [-1.95, 0.16, 6.6, Vector3(0, 0.7, 0.1)], "win": [-1.95, 0.24, 5.4, Vector3(0, 0.95, 0.0)],
            "roof": [0.6, 0.42, 5.6, Vector3(0, 1.05, 0.7)], "gun": [2.05, 0.12, 3.4, Vector3(0.4, 1.5, 0.35)], "engine": [2.75, 0.42, 5.0, Vector3(0, 0.8, -1.0)],
            "wheels": [2.2, 0.12, 5.8, Vector3(0.1, 0.55, -0.4)], "tank": [-0.75, 0.3, 5.6, Vector3(0, 0.8, 1.0)], "wing": [0.5, 0.26, 5.4, Vector3(0, 0.95, 1.5)], "paint": [2.45, 0.22, 7.0, Vector3(0, 0.75, 0.0)],
            "headgun": [2.72, 0.14, 3.0, Vector3(0.1, 0.62, -1.9)],
            "rocket": [2.46, 0.06, 2.8, Vector3(0.02, 0.25, -1.95)], "warhead": [2.36, 0.07, 1.8, Vector3(0.0, 0.2, -2.2)], "rack": [2.46, 0.06, 2.8, Vector3(0.02, 0.3, -1.95)],
            "tail": [0.42, 0.3, 5.0, Vector3(0.0, 0.72, 1.45)], "nose": [2.75, 0.24, 4.8, Vector3(0.1, 0.68, -1.4)], "flank": [0.95, 0.1, 6.0, Vector3(0.1, 0.55, 0.2)],
            "crew": [2.6, 0.1, 4.6, Vector3(0.1, 1.2, 0.3)],
            "after": [2.62, 0.157, 6.9, Vector3(0.1, 0.92, -0.3)]},
        "aboard": {"gun": ["Crew_Gunner"], "ammo": ["Crew_Gunner"], "sight": ["Crew_Gunner"], "belt": ["Crew_Gunner"]},      # on these pages he is in the car, his rifle in his hands
        "people": {
            "jobs": [["seventies", 2.25, -1.4, 25]],
            "custom": [["seventies", -2.4, 0.5, 160]],
            "service": [["seventies", -2.4, 0.5, 160]],
            "crew": [["greaser", 2.2, -1.8, 140], ["seventies", 1.35, -2.3, 165]],
            "arrive": [["greaser", 2.35, 0.8, 150], ["seventies", -2.1, -1.0, 185]]}},
    "title": {"eye": [-2.35, 1.25, 4.4], "at": [0.02, 1.45, 1.0], "heads": [-0.72, -0.61, 0.61, 0.72], "high": 0.62, "ahead": -2.3, "pop": {"heads": [-0.69, -0.59, 0.59, 0.69], "high": 0.69, "ahead": -2.14}, "dust": [0.9, 0.15, -1.45]},
}
