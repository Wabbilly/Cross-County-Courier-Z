# How the optimizer (optimize_car.py) treats the pickup. Errors in metres: how far a surface may move while corners are taken out of it.
ONE_FLAT = True
HIDDEN = "_Skin$|^Body_Shell$"      # triangles that the part itself covers from all sides are taken out, but not on the sheets that dent (hidden.py)
KEEP_SEPARATE = {"paint", "paint2", "band", "glass", "crack"}      # the game recolours or fades these
AUTHORED = {"paint", "paint2", "band", "glass", "crack", "plate", "stencil", "guard1", "guard2", "guard3", "guard4", "cabFace"}      # these keep the picture where the page put it
FOLD = {"chrome", "chromeD", "primer", "tail", "lensD", "lensT", "rust", "canRed", "jerry", "wood", "woodD", "grille", "burlap", "canvas", "engineD"}      # given up for vertex colour
import numpy as np
def _grime(P): return np.stack([(P[:, 0] + P[:, 2] * 0.4 + 2.5) / 5.0, P[:, 1] / 1.95], 1)      # paintMap() in pickup.js, with SIZE.len and SIZE.high
PAINT_UV = {"paint": _grime, "paint2": _grime}
FOLD_AREA = 0.25      # square metres
TEX_SIZE = {"stencil": 512, "crack": 256, "plate": 128, "paint": 1024, "cabFace": 1024, "cabGlass": 512}
CELLS = [(m, r, (0, 0, 0)) for m in (0.0, 0.25, 0.5, 0.75, 0.9) for r in (0.3, 0.5, 0.7, 0.9)]      # how the first car's plain materials shine (flat_m50_r70 and so on)
RULES = [      # the skins that dent come out of prep.js with the corners they need and are not touched ("exact"); prefix (ends with _) or exact name, error, triangle floor, prune loose bits smaller than the error
    ("Cabin_", 0.0008, 0, False),      # (a hand's width from the driver's eyes)
    ("Hood_", 0.003, 0, False), ("Roof", 0.003, 300, False), ("Body_Shell", 0.003, 0, False), ("DoorHole_", 0.0, 0, False), ("Bumper_Rear", 0.005, 0, False), ("Fender_", 0.002, 0, False), ("Door_", 0.002, 0, False), ("Bed_Side_", 0.003, 0, False), ("Tailgate", 0.003, 0, False),
    ("Holes_", 0.0, 0, False), ("Glass_", 0.0, 0, False), ("Crack_", 0.0, 0, False), ("Front_Stock_Plate", 0.0, 0, False), ("Bumper_Rear_Plate", 0.0, 0, False),
    ("Engine_Bay", 0.006, 0, True), ("Engine_", 0.0055, 0, True), ("EngineTop_", 0.003, 0, False), ("Under_Tail", 0.004, 0, True), ("Under_", 0.0055, 0, True), ("Nose_", 0.002, 0, False),
    ("Front_T4", 0.0025, 0, False), ("Front_Stock", 0.0025, 0, False), ("Front_", 0.0035, 0, False), ("Plate_", 0.0035, 0, False), ("Win_", 0.002, 0, False), ("Ring_", 0.0042, 0, False), ("RingBase", 0.0072, 0, False), ("RingFloor", 0.0068, 0, False),
    ("Bed_Ammo", 0.0075, 0, True), ("FrontSeat_Crate", 0.004, 0, False), ("Fuel_", 0.0045, 0, False), ("TowHitch", 0.0045, 0, False), ("TowBall", 0.002, 0, False), ("Steering_Wheel", 0.002, 0, False), ("Wiper_", 0.002, 0, False),
    ("Wheel_", 0.0025, 0, False), ("Rim0_", 0.0042, 0, False), ("Rim1_", 0.002, 0, False), ("Rim2_", 0.005, 0, False), ("Axle_", 0.005, 0, False), ("Body", 0.006, 0, False),
]
# What comes from the first car's model, ready made (graft.py): [what, what it hangs on here, where, options]. Car space, or that of the part it hangs on
CAB = (0.07, 0.24, 0.36)      # how the two seats in the cab stand: further forward, higher and closer together than in the first car
GRAFT = [
    ("Crew_Driver", "Body", (CAB[0], CAB[1], -CAB[2]), {}), ("Crew_Driver_Arms", "Body", None, {}), ("Driver_Handgun", "Body", None, {}),
    ("Crew_Gunner", "Gun_Yaw", (-0.12, 0.995, 0.0), {"new": "Seat_Gunner_Track"}), ("Crew_Gunner_Arms", "Body", None, {}),
    ("BackSeat_Captive", "Body", CAB, {}), ("BackSeat_Captive_Arms", "Body", None, {}), ("BackSeat_Armed", "Body", CAB, {}), ("BackSeat_Armed_Arms", "Body", None, {}),
    ("Gun_Pitch", "Gun_Mount", (0, 0, 0), {}), ("HeadlightGun_R", "Body", (2.365, 0.92, 0.34), {}), ("HeadlightGun_L", "Body", (2.365, 0.92, -0.34), {}),
    ("Boost_Button", "Body", (0.668, 1.165, -0.08), {}), ("Window_Crank_FL", "Door_FL_Mesh", (0.38, 0.99, -0.735), {}),
]
