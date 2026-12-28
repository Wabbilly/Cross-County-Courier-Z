class_name HazardsCfg
# Every number of what lies in the road (note N56, scripts/run_hazards.gd). In the game it is CFG.hazards.
# Metres of road unless it says otherwise. At speed 1 the car does 30 metres a second, so 1500 metres are 50 seconds.

const ROCKY := ["red_rock", "painted", "badlands", "mountain", "high_pass", "smoky", "columbia", "mojave", "golden", "ponderosa", "high_desert"]
const WOODED := ["ponderosa", "mountain", "woods", "smoky", "pines", "north", "northwoods", "forest", "columbia", "lowcountry", "golden", "hill_country", "swamp", "pine_barrens"]
const FARMED := ["farm", "plains", "bigsky", "high_plains", "grassland", "valley", "hill_country"]
const BUILT := ["city", "suburbs", "sunbelt", "strip", "rust", "petro", "coast", "florida", "boardwalk"]

const DATA := {
    "on": true,
    # ---- how often. gap = road between two, drawn anew every time, times "tier" for how dangerous the country is (1 to 4)
    # apart = never closer together than this. seen = they are put down this far ahead, far enough that nobody sees them appear. late = too late to put one down
    "big": {"gap": [900.0, 1800.0], "apart": 480.0, "seen": 560.0, "late": 230.0},
    "small": {"gap": [330.0, 900.0], "apart": 120.0, "seen": 300.0, "late": 130.0, "more": 0.4, "in_raid": 0.5},      # more = the chance of a second one near it (and of a third); in_raid = the share that still comes while raiders are about
    "tier": [1.0, 0.92, 0.85, 0.78],
    "first": 420.0, "after": 260.0,                  # none in the first metres of a run, and past a depot
    "before_exit": 380.0, "after_exit": 160.0,      # none from this far before a depot's exit leaves the road until this far after it: there you choose a lane
    "room": 60.0,                 # the car is this far past one before a road event may be due
    # a new player's first runs, by how many he has behind him: gaps times this (0 = none at all), and how many lanes one may shut. After these it is as above
    "new": [{"big": 1.5, "small": 1.2, "wide": 1}, {"big": 1.35, "small": 1.1, "wide": 1}, {"big": 1.15, "small": 1.0, "wide": 2}],
    "lanes": [0.55, 0.34, 0.11],      # how often one shuts one, two or three of the four lanes. One is always free, from side to side "clear" metres either way of its middle
    "clear": 1.5,
    "yours": 0.7,                 # this often the lane you are in is one of them
    "sight": 165.0,               # it has to be in sight from this far off: none right behind a crest
    # ---- what there is. lanes = how many it shuts, often = weight among those that shut as many, "there" instead in the country named under "in".
    # barrel, burnt, smoke, fire, crowd = chances: fuel standing in front of it, burnt out, still smoking, still burning, somebody waiting behind it
    "kinds": {
        "car": {"lanes": 1, "often": 5.0, "barrel": 0.25, "burnt": 0.3, "smoke": 0.35, "fire": 0.1, "crowd": 0.25},
        "loose": {"lanes": 1, "often": 2.2, "barrel": 0.25, "burnt": 0.1, "smoke": 0.0, "crowd": 0.25},
        "semi_up": {"lanes": 1, "often": 1.3, "barrel": 0.35, "burnt": 0.15, "smoke": 0.3, "crowd": 0.35},
        "works": {"lanes": 1, "often": 0.4, "there": 2.0, "in": BUILT, "barrel": 0.3, "crowd": 0.2},
        "rock": {"lanes": 1, "often": 0.0, "there": 2.2, "in": ROCKY, "barrel": 0.2},
        "bale": {"lanes": 1, "often": 0.0, "there": 1.8, "in": FARMED, "barrel": 0.15, "crowd": 0.2},
        "two": {"lanes": 2, "often": 4.0, "barrel": 0.45, "burnt": 0.3, "smoke": 0.6, "fire": 0.2, "crowd": 0.4},
        "rig": {"lanes": 2, "often": 2.4, "barrel": 0.45, "burnt": 0.15, "smoke": 0.3, "crowd": 0.35},
        "heli": {"lanes": 2, "often": 1.5, "barrel": 0.45, "burnt": 0.35, "smoke": 1.0, "fire": 0.45, "crowd": 0.4},
        "semi_side": {"lanes": 2, "often": 1.8, "barrel": 0.5, "burnt": 0.2, "smoke": 0.4, "crowd": 0.35},
        "bus": {"lanes": 2, "often": 1.6, "barrel": 0.45, "burnt": 0.2, "smoke": 0.3, "crowd": 0.7},
        "works2": {"lanes": 2, "often": 0.3, "there": 1.6, "in": BUILT, "barrel": 0.45, "crowd": 0.3},
        "logs": {"lanes": 2, "often": 0.0, "there": 1.6, "in": WOODED, "barrel": 0.35, "crowd": 0.2},
        "rockfall": {"lanes": 2, "often": 0.0, "there": 2.2, "in": ROCKY, "barrel": 0.35},
        "bales": {"lanes": 2, "often": 0.0, "there": 1.8, "in": FARMED, "barrel": 0.35, "crowd": 0.3},
        "pile": {"lanes": 3, "often": 2.4, "barrel": 0.65, "burnt": 0.35, "smoke": 0.8, "fire": 0.35, "crowd": 0.6},
        "semi_across": {"lanes": 3, "often": 2.0, "barrel": 0.65, "burnt": 0.15, "smoke": 0.4, "crowd": 0.5},
        "bus_across": {"lanes": 3, "often": 1.4, "barrel": 0.65, "burnt": 0.2, "smoke": 0.3, "crowd": 0.7},
        "tree": {"lanes": 3, "often": 0.0, "there": 2.2, "in": WOODED, "barrel": 0.5, "crowd": 0.3}},
    # the small stuff: weight, and "there" in the country named under "in"
    "bits": {
        "small_tyre": {"often": 3.0, "of": 5}, "small_crate": {"often": 2.2, "of": 4}, "small_junk": {"often": 2.6, "of": 5}, "small_part": {"often": 2.2, "of": 4},
        "small_cone": {"often": 1.2, "there": 3.0, "in": BUILT, "of": 6}, "small_rock": {"often": 0.6, "there": 3.0, "in": ROCKY + WOODED, "of": 4},
        "small_bale": {"often": 0.0, "there": 3.0, "in": FARMED, "of": 2}, "pothole": {"often": 1.3, "of": 2}},
    "litter": [0, 2],             # so many small things lie round a wreck
    # ---- what each thing is. weight: a car is 1, the heavier the less it moves. health and cargo: what hitting it head on at speed takes (cargo = condition of a load).
    # keep: share of speed left. of: what it is made of (sound, bits that fly). paint: one of "paints", or "rock" = the colour of the country's rock. smoke: where from
    "things": {
        "car_up": {"weight": 1.0, "health": 13.0, "cargo": 10.0, "keep": 0.45, "of": "metal", "paint": "car", "smoke": [0.0, 1.0, -1.7]},
        "car_side": {"weight": 1.0, "health": 13.0, "cargo": 10.0, "keep": 0.45, "of": "metal", "paint": "car", "smoke": [-0.2, 1.2, -1.7]},
        "car_roof": {"weight": 1.0, "health": 13.0, "cargo": 10.0, "keep": 0.45, "of": "metal", "paint": "car", "smoke": [0.0, 1.0, -1.6]},
        "loose_trailer": {"weight": 1.0, "health": 11.0, "cargo": 9.0, "keep": 0.5, "of": "metal", "paint": "trailer", "smoke": [0.0, 1.5, 0.0]},
        "semi_cab": {"weight": 2.2, "health": 16.0, "cargo": 13.0, "keep": 0.35, "of": "metal", "paint": "truck", "smoke": [0.0, 1.7, -2.4]},
        "semi_box": {"weight": 2.2, "health": 16.0, "cargo": 13.0, "keep": 0.35, "of": "metal", "paint": "box", "smoke": [0.0, 2.4, 0.0]},
        "bus_wreck": {"weight": 2.0, "health": 16.0, "cargo": 13.0, "keep": 0.35, "of": "metal", "paint": "bus", "smoke": [0.0, 1.6, -1.8]},
        "heli": {"weight": 1.5, "health": 15.0, "cargo": 11.0, "keep": 0.42, "of": "metal", "paint": "heli", "smoke": [0.0, 1.95, 0.6]},
        "boulder": {"weight": 2.4, "health": 16.0, "cargo": 13.0, "keep": 0.38, "of": "rock", "paint": "rock"},
        "tree_down": {"weight": 1.7, "health": 14.0, "cargo": 11.0, "keep": 0.45, "of": "wood", "paint": "plain"},
        "log_spill": {"weight": 1.6, "health": 14.0, "cargo": 11.0, "keep": 0.45, "of": "wood", "paint": "plain"},
        "hay": {"weight": 0.6, "health": 5.0, "cargo": 5.0, "keep": 0.68, "of": "straw", "paint": "plain"},
        "jersey": {"weight": 1.5, "health": 12.0, "cargo": 10.0, "keep": 0.5, "of": "rock", "paint": "plain"},
        # small: it hops off and costs little. up = how high it hops. low = the car goes over it if it lies between the wheels
        "small_tyre": {"weight": 0.2, "health": 0.8, "cargo": 1.0, "keep": 0.985, "of": "rubber", "paint": "plain", "up": 5.0},
        "small_crate": {"weight": 0.2, "health": 1.0, "cargo": 1.5, "keep": 0.98, "of": "wood", "paint": "plain", "up": 4.0},
        "small_cone": {"weight": 0.15, "health": 0.0, "cargo": 0.0, "keep": 0.995, "of": "plastic", "paint": "plain", "up": 5.5},
        "small_junk": {"weight": 0.35, "health": 2.2, "cargo": 2.5, "keep": 0.96, "of": "junk", "paint": "plain", "up": 3.2},
        "small_part": {"weight": 0.25, "health": 1.2, "cargo": 1.5, "keep": 0.98, "of": "metal", "paint": "car", "up": 3.6},
        "small_rock": {"weight": 0.5, "health": 2.8, "cargo": 3.5, "keep": 0.95, "of": "rock", "paint": "rock", "up": 2.6},
        "small_bale": {"weight": 0.3, "health": 0.6, "cargo": 1.0, "keep": 0.95, "of": "straw", "paint": "plain", "up": 3.0},
        "pothole": {"weight": 9.0, "health": 0.8, "cargo": 4.0, "keep": 0.98, "of": "hole", "paint": "plain", "low": true}},
    "paints": {"car": ["8a4a30", "5f6a6e", "9a8a5a", "6b3a2a", "4a5a66", "b0a890", "47604a", "7a2f2a"], "trailer": ["9a9284", "6f7f86", "8c3a2c", "5a6a50", "b09a62"], "truck": ["9a3a2c", "4f6c88", "a8a08c", "647258", "b07a30"],
        "box": ["b0aa9c", "8c4a3c", "7890a0", "c0b088", "647a6a"], "bus": ["c08a1e"], "heli": ["5a6048", "8c8a7c", "8a3a2a", "47545c"], "plain": ["ffffff"]},
    "black": [0.38, 0.75],        # how black a burnt one is, and one that a blast went through
    # ---- hitting them
    "hit": {"corner": 0.35, "slowest": 0.4,      # a corner just caught costs this share of a hit head on, and so much is left of any if you have braked right down
        "again": 0.15, "grace": 1.2,             # the next piece of the same wreck within so many seconds costs this share: one crash is one crash
        "slide": 0.5,                            # and so long after sliding along one (its cab may stand out further than its box)
        "glance": 0.5,                           # with less than this many metres of it before the nose the car slides along it instead
        "scrape": 1.1, "rub": 0.975,             # along the side of one: health, and share of the speed left, for every 0.09 seconds of it
        "trailer": 5.0,                          # a trailer in tow that catches one: condition of its load
        "gravity": 11.0, "drag": 9.0},           # how what was hit comes down and stops
    # ---- fuel in front of one. No sign, no word: shoot it and it takes the wreck behind it along. hp and the rest as in a roadblock (CFG.roadblock.fuel)
    "barrel": {"hp": 26.0, "before": 6.2, "reach": 7.0, "kills": 8.0, "hurts": 9.0, "near": 9.0},
    "blast": {"throw": [14.0, 8.5, -10.0], "chunks": 6},      # how a blast throws a car (metres a second: aside, up, on), and how many bits fly off each piece
    "chunks": 26,                 # most bits of one kind in the air at once
    "crowd": [1, 3],              # so many wait there. They are the next ones that were due anyway, never more
    "big_ones": 48.0,             # a big zombie keeps this far from one, so it never plugs the lane that is free
    # your crew at the wheel: how far ahead they steer clear of one, and how much they mind the small stuff (a big zombie counts 6). turn, across: getting to another
    # lane takes them so many seconds, and one more for every so many metres. hold: with somebody hanging on they mind one that is less than so many seconds off
    "ai": {"look": 150.0, "small": 3.0, "turn": 0.4, "across": 7.5, "hold": 1.7},
}
