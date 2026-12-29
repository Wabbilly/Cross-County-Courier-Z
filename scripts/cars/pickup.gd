class_name CarPickup
extends RefCounted
# The pickup (notes N58 and N60): the second car. A gunner in the bed whose gun turns all the way round, two loads instead of three.
# What every key means is written in muscle.gd. Here is only what is different about this car. It is drawn in the Dev Tool (Car tab, Pickup); how its model gets from there into the game: tools/car_pipeline/README.md.
# Car space: x forward, y up, z toward the passenger's side, metres, from the middle of the car on the road.

const RING := Vector3(-1.42, 0.0, 0.0)      # the middle of the ring in the bed

const CAR := {
    "id": "pickup", "name": "Pickup",
    "ready": true,
    "had": {"how": "cash", "price": 15000},
    "paint": {"name": "Barn red", "color": "#7a1d18"}, "comes": [{"id": "Side stripes", "name": "Side stripes", "colors": ["#d8a03a", "#c9602a", "#7e2a22"]}], "liveries": [],

    # ---------- pros and cons (claude/pickup-concept.md, "Pros and cons")
    "share": {"health": 0.8, "speed": 0.92, "accel": 1.0, "steer": 1.0, "shoulder": 1.2, "ram": 1.3, "mpg": 28.0 / 22.0, "tank": 1.0, "ammo": 1.5, "rockets": 1.5, "belt": 1.5},

    # ---------- what can be bought for it. The Roof slot is the ring round the gunner: the gun swings over this roof, so nothing may stand on it
    "upgrades": {"armor": ["front", "plate", "win", "roof"], "gun": ["gun", "ammo", "sight", "belt", "headgun"], "rockets": ["rocket", "warhead", "rack"], "engine": ["engine", "boost", "trans"],
        "wheels": ["wheels", "tank"], "crew": ["handgun", "gloves", "shades"]},
    "called": {"roof": {"name": "Gun ring", "short": "Ring", "parts": ["Bare ring", "Rusted tub", "Tube cage", "Riveted tub", "Composite tub"]},
        "rack": {"name": "Rocket rack", "short": "Rack", "parts": ["Loose pair", "Ammo crate", "Side rack", "Bed magazine"]}},
    "only": [],

    # ---------- its files
    "model": "res://assets/cars/pickup/pickup.glb",
    "rig": "res://assets/cars/pickup/car_rig.json",
    "pictures": "res://assets/cars/pickup/parts/",
    "hud": {"file": "res://assets/cars/pickup/hud_car.json", "zones": {"front": ["bumpF", "hood", "fenL", "fenR"], "cabin": ["dFL", "dFR", "roof"], "rear": ["qL", "qR", "lid", "bumpR"]},
        "chalk": {"rear": [[6, 17], [15, 17], [18, 6], [47, 6], [50, 17], [55, 17], [55, 37], [7, 37]], "cabin": [[55, 17], [58, 2], [84, 2], [95, 17], [95, 37], [55, 37]], "front": [[95, 17], [130, 19], [134, 23], [134, 37], [95, 37]], "wheels": [34.0, 110.0]},
        "tile": {"body": [[-42, 4], [-42, -8], [-37, -8], [-35, -14], [-16, -14], [-14, -8], [-9.5, -8], [-8, -20], [9, -20], [16.5, -8.5], [40, -7], [42, -3], [42, 4]], "wheels": [-23.5, 26.5]}},

    # ---------- the parts of the model
    "parts": {
        "tiers": {"Front_": "front", "Plate_": "plate", "Ring_": "roof"},
        "put": {},
        "through_hood": 9,      # no engine as such: what of the two big ones comes through the hood is a part of its own (EngineTop_T3, EngineTop_T4)
        "roof_signs": {"parts": [], "lift": [0.0, 0.0, 0.0, 0.0, 0.0]},
        "stand": [[0.355, 0.25, -0.06], [0.385, 0.27, 0.0], [0.445, 0.31, 0.13]],
        "coats": {"paint2": "e4e1d8"},      # bone white below the crease, whatever is above it
        "bands": {"mat": "band", "livery": "Side stripes"},
        "sides": 0.4,      # how much of the sky its flat sides mirror: all of it lay on them like a pale film (scripts/car_paint.gd)
        "under": {"Under_Front": ["bumpF"], "Nose_Beaten": ["bumpF"], "Under_Rear": ["bumpR"], "Under_Tail": ["lid"], "Under_Fender_FL": ["fenL"], "Under_Fender_FR": ["fenR"]},
        "over": {"Nose_Bars": ["bumpF"], "Nose_Lamp": ["bumpF"], "Fender_Back_L": ["fenL"], "Fender_Back_R": ["fenR"]},
        "shadows": ["Body_Shell", "Roof", "Bumper_Rear", "Tailgate_Skin", "Door_", "Fender_F", "Bed_Side_", "Hood_T", "Wheel_", "Front_", "RingFloor", "Ring_T"],
        "grime": ["Plate_", "Front_", "Ring_T", "Win_T", "Bumper_Rear"],
        "nose": ["Front_", "HeadlightGun_", "Flash_HeadlightGun_"],
        "cabin_hides": ["Crew_Driver_Upper", "Crew_Gunner", "Glass_", "Crack_ws", "Crack_rw", "Crack_dp", "Ring", "Gun_", "Bumper_Rear", "TowHitch", "Tailgate", "Bed_", "Seat_Gunner_Track", "Plate_", "Fuel_", "FrontSeat_", "BackSeat_",
            "Win_T3_ws", "Win_T1_rw", "Win_T2_rw", "Win_T3_rw", "Win_T4_rw", "Wheel_R", "Axle_", "Under_", "HeadlightGun_", "Flash_HeadlightGun_"],
        "cross": [],
        "far_side": ["Boost_Button", "Steering_Wheel", "Crew_Driver", "Driver_Ha", "Under_Front", "Nose_"],
        "gun_hides": {      # (gunner_views.tscn -- --probe, all the way round, whole and with every panel gone, at every tier)
            "shoulder": ["Axle_F", "Wheel_F", "Fender_FL_Mesh", "Fender_FR_Mesh", "Front_Stock", "Front_T3", "Front_T4", "Under_Fender_FR", "Under_Rear", "Wiper_", "Win_T1_ws", "Win_T3_ws", "Win_T4_rw"],
            "seat": ["Crew_Gunner_Upper", "Axle_", "Wheel_", "Flare_", "Fender_Back_", "Fender_FL_Mesh", "Fender_FR_Mesh", "Front_Stock", "Front_T3", "Front_T4", "Fuel_", "Bumper_Rear", "TowHitch", "Tailgate_Mesh", "DoorHole_FR", "Door_FR_Skin",
                "Engine_T", "Hood_Dark", "Plate_T1_Cab", "Plate_T2_", "Plate_T3_", "Plate_T4_", "Under_Fender_", "Under_Rear", "Window_Crank_FL", "Wiper_", "Win_T1_ws", "Win_T1_df", "Win_T2_ws", "Win_T3_ws", "Win_T3_df", "Win_T3_dp", "Win_T4_"]}},

    # ---------- how big it is on the road
    "size": {"wide": 0.9, "long": 2.52, "sides": [-0.97, 0.17, 0.55], "ball": 2.72, "tires": [0.735, -1.55, 1.37], "tumble": [0.88, 0.92],
        "hull": [[Vector3(1.72, 0.68, 2.95), Vector3(0, 0.84, -0.93)], [Vector3(1.72, 0.32, 1.85), Vector3(0, 0.66, 1.48)], [Vector3(1.4, 0.6, 1.25), Vector3(0, 1.49, -0.08)]], "trunk": [0.52, 1.29, 2.55], "lid": "tailgate",
        "pipes": Vector3(-2.31, 0.40, 0.86), "lamps": {"at": Vector3(-2.43, 1.0, 0.785), "size": Vector2(0.34, 0.5)}, "fire": Vector3(0.3, 1.42, -0.86)},

    # ---------- what it carries: something on the hitch, and one thing or one person beside the driver
    "spots": [
        {"id": "trailer", "name": "Trailer", "takes": ["trailer"]},
        {"id": "seat", "name": "Front seat", "takes": ["goods", "person"], "opens": "Door_FR", "parts": ["FrontSeat_Crate", "BackSeat_Captive", "BackSeat_Captive_Arms", "BackSeat_Armed", "BackSeat_Armed_Arms"],
            "shows": {"item": ["FrontSeat_Crate"], "helpless": ["BackSeat_Captive", "BackSeat_Captive_Arms"], "armed": ["BackSeat_Armed", "BackSeat_Armed_Arms"]}}],

    # ---------- damage: the same places as on the first car, by the same names, so the table of hits fits. "lid" is the tailgate, "q" a side of the bed. hp: the first car's times 0.8, its share of health
    "zones": {
        "bumpF": {"name": "Front bumper", "hp": 27.2, "bolt_on": true, "pivot": "Front_", "sag": -0.06, "sag_at": Vector3(2.44, 0.6, -0.8), "throw": Vector3(2.2, 1.8, 0), "at": Vector3(2.44, 0.6, 0), "out": Vector3.RIGHT, "on": ["front"]},
        "hood": {"name": "Hood", "hp": 24.0, "bolt_on": true, "pivot": "Hood", "skin": "Hood_T%d", "ajar": Vector3(0, 0, 0.035), "throw": Vector3(1.7, 3.2, 0), "at": Vector3(1.66, 1.16, 0), "out": Vector3.UP, "seen": Vector3(0.2, 1, 0), "on": ["engine"]},
        "fenL": {"name": "Driver fender", "hp": 20.8, "bolt_on": true, "pivot": "Fender_FL", "skin": "Fender_FL_Skin", "throw": Vector3(0, 2.6, -2.1), "at": Vector3(1.62, 0.98, -0.86), "out": Vector3.FORWARD, "on": ["plate", "livery"]},
        "fenR": {"name": "Passenger fender", "hp": 20.8, "bolt_on": true, "pivot": "Fender_FR", "skin": "Fender_FR_Skin", "throw": Vector3(0, 2.6, 2.1), "at": Vector3(1.62, 0.98, 0.86), "out": Vector3.BACK, "on": ["plate", "livery"]},
        "lid": {"name": "Tailgate", "hp": 20.8, "bolt_on": true, "pivot": "Tailgate", "skin": "Tailgate_Skin", "ajar": Vector3(0, 0, 0.13), "throw": Vector3(-1.7, 3.0, 0), "at": Vector3(-2.43, 0.985, 0), "out": Vector3.LEFT},
        "bumpR": {"name": "Rear bumper", "hp": 24.0, "bolt_on": true, "pivot": "Bumper_Rear", "skin": "Bumper_Rear", "sag": 0.055, "sag_at": Vector3(-2.46, 0.6, -0.8), "throw": Vector3(-2.2, 1.8, 0), "at": Vector3(-2.54, 0.6, 0), "out": Vector3.LEFT},
        "dFL": {"name": "Driver door", "hp": 24.0, "bolt_on": false, "door": true, "pivot": "Door_FL", "skin": "Door_FL_Skin", "ajar": Vector3(0, -0.07, 0), "at": Vector3(0.4, 0.92, -0.88), "out": Vector3.FORWARD, "on": ["livery"]},
        "dFR": {"name": "Passenger door", "hp": 24.0, "bolt_on": false, "door": true, "pivot": "Door_FR", "skin": "Door_FR_Skin", "ajar": Vector3(0, 0.07, 0), "at": Vector3(0.4, 0.92, 0.88), "out": Vector3.BACK, "on": ["livery"]},
        "qL": {"name": "Driver side of the bed", "hp": 24.0, "bolt_on": false, "pivot": "Bed_Side_L", "skin": "Bed_Side_L_Skin", "at": Vector3(-1.48, 1.0, -0.88), "out": Vector3.FORWARD, "on": ["livery"]},
        "qR": {"name": "Passenger side of the bed", "hp": 24.0, "bolt_on": false, "pivot": "Bed_Side_R", "skin": "Bed_Side_R_Skin", "at": Vector3(-1.48, 1.0, 0.88), "out": Vector3.BACK, "on": ["livery"]},
        "roof": {"name": "Cab roof", "hp": 32.0, "bolt_on": false, "pivot": "Roof", "skin": "Roof", "at": Vector3(0.03, 1.8, 0), "out": Vector3.UP}},
    "instead": {"dRL": "qL", "dRR": "qR"},      # it has no rear doors: what would hit them hits the side of the bed
    "panes": {
        "ws": {"name": "Windshield", "hp": 20.8, "parts": ["ws"], "at": Vector3(0.75, 1.46, 0), "out": Vector3(1, 0.7, 0)}, "rw": {"name": "Rear window", "hp": 17.6, "parts": ["rw"], "at": Vector3(-0.5, 1.44, 0), "out": Vector3(-1, 0.2, 0)},
        "dw": {"name": "Driver window", "hp": 14.4, "parts": ["df"], "at": Vector3(0.25, 1.42, -0.74), "out": Vector3.FORWARD}, "gw": {"name": "Passenger window", "hp": 14.4, "parts": ["dp"], "at": Vector3(0.25, 1.42, 0.74), "out": Vector3.BACK}},
    "lids": {"Hood": {"zone": "hood", "turn": Vector3(0, 0, 0.95), "secs": 0.45, "shut": 0.45},
        "Door_FR": {"zone": "dFR", "turn": Vector3(0, PI / 2.9, 0), "secs": 0.9, "shut": 0.72, "over": 0.8, "bounce": 0.035, "behind": "DoorHole_FR",
            "light": {"at": Vector3(0.5, 1.62, 0.36), "turn": Vector3(-58, 90, 0), "color": "ffe2b0", "energy": 3.0, "angle": 62.0, "range": 1.7}}},
    "engine": {"lid": "Hood", "bay": "Engine_Bay", "seen": ["hood", "fenL", "fenR"], "dark": "Hood_Dark", "smoke": Vector3(1.7, 1.2, 0.0), "fire": Vector3(1.66, 1.14, 0.0), "column": Vector3(1.45, 1.06, 0.0), "pitch": 0.9},

    # ---------- guns
    # kind "ring": on a ring in the bed. Floor, seat, man, gun and shield turn as one round "ring" (car space); it reaches all the way round, and over the cab it lifts itself clear of the roof
    #   arm = how far the pitch pivot is from the middle of the ring; high = and how high; turns = radians a second it turns by itself, and at most under your finger; tilt = as far down and up as the mount goes;
    #   clear = how far the barrel stays above what is in "over": boxes in car space, [from x, to x, from z, to z, top]; pistol = where he holds his handgun once the belts are empty: ahead of the
    #   middle of the ring, and above the gun; brass = where the empty cases come out, from the pitch pivot
    "gun": {"kind": "ring", "ring": RING, "arm": 0.62, "high": 2.075, "turns": [6.0, 3.0], "tilt": [-0.5236, 0.7854], "clear": 0.085,
        "over": [[-0.48, 0.585, -0.72, 0.72, 1.82], [0.98, 2.34, -0.85, 0.85, 1.20], [-0.71, -0.58, -0.70, 0.70, 1.775], [-2.38, -0.59, 0.755, 0.89, 1.195], [-2.38, -0.59, -0.89, -0.755, 1.195], [-2.44, -2.38, -0.86, 0.86, 1.175]],
        "pistol": [0.46, 0.21],
        "swing": [-PI, PI], "back": PI, "cross": 18.0, "from": [0.0, 2.075], "rest": 1.42, "rail": [0.0, 0.0, 0.0, 0.0], "ends": [0.0, 0.0], "brass": [0.02, 0.03, 0.05],
        "grips": [-0.305, 0.005, 0.042], "pivot": [2.075, 0.62], "sink": -0.02,
        "tip": [0.0, 0.8, 0.88, 1.06, 0.96], "hot": [[0.0, 0.0], [0.54, 0.85], [0.54, 1.0], [0.64, 1.25], [0.6, 1.15]], "flash": 0.12},
    "headgun": {"run": 0.31, "tip": [0.0, 0.19, 0.225, 0.265, 0.275], "twin": 0.027, "glow": Vector3(3.95, 0.05, 0.45), "muzzle": Vector3(2.62, 0.92, 0.34)},
    "rockets": {"at": Vector3(1.65, 0.55, 0.0), "tip": 2.47, "long": 0.71, "top": [0.5275, 0.51, 0.525, 0.384, 0.396], "lip": 0.50, "plate": 2.27, "hangers": [1.94, 2.16], "rail": [2.06, 0.37], "lamp": Vector3(3.3, 0.34, 0.7)},

    # ---------- the people. The two in the cab sit further forward, higher and closer together than in the first car; the gunner sits in the ring and turns with it
    "crew": {
        "arm": [0.30, 0.28], "hand": 0.075, "fat": [0.056, 0.046], "skull": 0.105, "shoulder": Vector3(-0.075, 1.05, 0.17), "hips": Vector3(0.1, -0.84, 0.0),
        "lap": Vector3(0.13, 0.948, 0.11),
        "window_drop": 0.45,
        "driver": {"rim": 0.165, "thigh": Vector3(0.16, 0.955, 0.12), "holster": [Vector3(0.03, 1.0, -0.215), Vector3(-0.2, -0.98, 0.0)], "crank": Vector3(0.058, 0, 0.105), "window": [0.24, 1.36, -0.94]},
        "gunner": {"seat": {"behind": 0.05, "swung": 0.0, "track": [-0.8, 0.05]}, "window": [0.42, 2.17, 0.0], "brace": [Vector3(0.60, 1.86, -0.24), Vector3(0.60, 1.86, 0.24)],
            "over": [0.55, 0.5]},      # how far he bends ahead over his gun, and up, for every radian it points down
        "armed": {"window": [0.2, 1.36, 0.94], "glass": "Window_FR"},
        "door": {}},      # (nothing near him that his arms would have to go round)

    # ---------- the cameras that ride on the car
    "cams": {
        "Close": {"y": 4.6, "back": 7.6, "look_y": -1.9},
        "Bumper": {"at": [2.14, 1.27, 0.0], "look": -12.0, "fov": 78.0},
        "Driver": {"at": [0.12, 1.495, -0.36], "look": -12.5}},
    "cabin": {"room": 0.06, "pistol": [0.46, 1.24, -0.55], "pistol_ahead": 0.95, "mirror_from": 0.4, "mirror_back": Vector3(0.0488, 0.015, -0.0097), "wiper": {"sweep": 1.5, "reach": 0.55}, "blood": [0.05, 0.85, 0.06, 0.55]},

    # ---------- the gunner's seat (scripts/run_gunview.gd)
    # "at": where the camera is, from the middle of the ring: along the barrel, above the road (as the car stands in the middle stance) and to his left. It turns with him.
    # "over": how far it goes ahead and up for every radian the gun points down, so that neither the gun nor its shield hides what he shoots at
    "gunner": {
        "views": [
            {"id": "shoulder", "name": "Over the shoulder", "at": [-1.1, 2.82, -0.12], "over": [0.0, 1.3], "look": -0.2, "fov": 68.0, "near": 0.08, "brass": 0.8, "lean": {}},
            {"id": "seat", "name": "In the seat", "at": [-0.21, 2.405, 0.0], "over": [0.55, 0.5], "look": -0.16, "fov": 80.0, "near": 0.04, "brass": 0.5, "lean": {}}],
        "liner": {},
        "way": {"over": 0.9, "via": [[-0.05, 1.5, -1.2], [-0.05, 1.5, -1.2]], "turn": [0.35, 0.35], "leaves": [0.35, 0.35], "secs": 0.5, "near": 0.03, "between": 0.0,
            "round": 0.0, "level": 0.0, "down": 0.0, "across": [0.0, 0.0, 0.0], "sill": 0.0, "top": 0.0, "frame": [0.0, 0.0]}},      # (the rest is for a gunner in a window)

    "lid": {}, "extras": {},

    # ---------- the depot garage and the board after a run
    "garage": {
        "box": [Vector3(-2.75, 0.0, -1.0), Vector3(5.3, 2.4, 2.0)],
        "shade": Vector2(2.7, 5.9),
        "pins": {"trailer": Vector3(-4.2, 1.0, 0.3), "seat": Vector3(0.1, 1.45, 0.4), "engine": Vector3(1.7, 1.18, 0.0), "paint": Vector3(0.0, 1.78, 0.0), "gun": Vector3(-0.8, 2.15, 0.2),
            "extras": Vector3(-1.9, 1.2, 0.0), "armor": Vector3(-1.0, 0.95, 0.9), "crew": Vector3(0.3, 1.5, -0.1), "wheels": Vector3(1.55, 0.4, 0.92), "rockets": Vector3(2.4, 0.5, 0.0)},
        "views": {
            "jobs": [0.656, 0.189, 9.76, Vector3(-0.25, 1.05, 0.5)],
            "trailer": [0.72, 0.15, 10.2, Vector3(-0.35, 1.15, 2.2)],
            "seat": [1.62, 0.2, 4.4, Vector3(0.35, 1.05, -0.2)],
            "custom": [2.62, 0.14, 6.9, Vector3(0.15, 0.95, -0.2)],
            "service": [2.62, 0.2, 8.0, Vector3(0.15, 0.95, -0.2)],
            "front": [2.62, 0.157, 6.6, Vector3(0.15, 0.75, -0.6)], "plate": [-1.95, 0.16, 7.0, Vector3(0, 0.85, 0.1)], "win": [-1.95, 0.2, 6.2, Vector3(0, 1.2, -0.1)],
            "roof": [2.36, 0.34, 5.6, Vector3(0, 1.6, 1.1)], "gun": [1.2, 0.26, 4.0, Vector3(0.1, 1.95, 0.9)], "engine": [2.75, 0.42, 5.6, Vector3(0, 1.05, -1.3)],
            "wheels": [2.2, 0.12, 6.2, Vector3(0.1, 0.6, -0.5)], "tank": [-0.9, 0.24, 6.0, Vector3(0, 0.9, 0.9)], "paint": [2.45, 0.22, 7.6, Vector3(0, 0.9, 0.0)],
            "headgun": [2.72, 0.08, 3.1, Vector3(0.1, 0.86, -2.0)],
            "rocket": [2.46, 0.06, 2.9, Vector3(0.02, 0.45, -2.1)], "warhead": [2.36, 0.07, 1.9, Vector3(0.0, 0.42, -2.3)], "rack": [2.46, 0.06, 2.9, Vector3(0.02, 0.5, -2.1)],
            "tail": [0.42, 0.3, 5.6, Vector3(0.0, 0.95, 1.5)], "nose": [2.75, 0.24, 5.4, Vector3(0.1, 0.9, -1.5)], "flank": [0.95, 0.1, 6.6, Vector3(0.1, 0.75, 0.2)],
            "crew": [2.82, 0.06, 5.6, Vector3(1.75, 1.0, -2.2)],
            "after": [2.62, 0.157, 7.4, Vector3(0.1, 1.1, -0.2)]},
        "people": {
            "jobs": [["seventies", 2.2, -1.5, 25]],
            "custom": [["seventies", -2.4, 0.6, 160]],
            "service": [["seventies", -2.4, 0.6, 160]],
            "crew": [["greaser", 2.1, -2.0, 140], ["seventies", 1.3, -2.5, 165]],
            "arrive": [["greaser", 2.3, 0.9, 150], ["seventies", -2.1, -1.1, 185]]}},
    "title": {"eye": [-2.35, 1.35, 4.6], "at": [0.02, 1.7, 1.2], "heads": [-0.575, 0.575], "high": 0.925, "ahead": -2.40, "dust": [0.8, 0.15, -1.6]},
}
