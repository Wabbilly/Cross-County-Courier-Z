class_name BlocksCfg
extends RefCounted
# Every number of the closed exits and the lamps at the open ones (Game.CFG.blocks; note N25). scripts/run_blocks.gd reads it.

const DATA := {
    "see_ahead": 340.0,            # metres ahead of the car a blockade is stood up
    "apart": 2,                    # an exit never has the blockade of the last this many exits on its road, nor of the nearest ones round the town at either end
    # ---- the set. say = what is painted on the blockade itself. often = how likely it is in danger tier 1 to 4, anywhere.
    # in = looks of the country (CFG.scenery.looks) where it is more likely (its weight there, instead of "often"); only = nowhere else.
    # tint = the colour of what the country lends it: a colour, "rock", "ground" or "soil" of the look there, or a list to pick from.
    "set": {
        "jersey_wall": {"name": "Concrete and sandbags", "often": [1.0, 1.0, 0.8, 0.7]},
        "wrecks": {"name": "Burnt-out pile-up", "often": [0.8, 1.0, 1.1, 1.2]},
    },
    # ---- the boards on its signs: what they say in danger tier 1 to 4, and what was done to the sign
    "says": {"CLOSED": [1.0, 1.0, 0.8, 0.6], "NO EXIT": [0.8, 0.8, 0.6, 0.5], "INFECTED": [0.3, 0.5, 0.9, 1.3]},
    "sign": {"board": 1.0, "bent": 0.7, "burnt": 0.7, "crossed": 0.8},
    "paint": ["c8321f", "b8261c", "d4451f"], "plank": ["d2c7ac", "c4b698", "dcd4c0"],
    # ---- nothing that drives beside the car goes further out than this while it passes a blockade, metres from the middle to its near side
    "near": 9.4, "squeeze": [-30.0, 60.0],      # from this many metres before the ramp leaves the road to this many after
    # ---- the exits that are open: lamps down the lane, a beacon and flares in the fork
    "lamps": {"every": 16.0, "from": 22.0, "to": 78.0,      # posts this far apart, from this far into the lane's opening to this far past the nose
        "out": 1.0, "high": 4.0,                            # beside the ramp's outer edge, and how tall
        "bulb": "fff0c4", "halo": "ffa424", "size": 4.6, "small": 1.7, "post": "6e6250",      # the lamps, their glow, how wide that is on a post and on the wire between two, and the posts
        "string": 11, "flags": ["1f9a5a", "f2efe4"], "flag": 0.75,      # pieces the wire between two posts is cut in (a pennant on each, a small bulb on every second), the pennants' colours and how long they hang
        "beacon": "5dff8c", "beacon_at": 49.0, "beacon_high": 5.6, "beacon_size": 8.0,      # green = open, like the way through a roadblock
        "flares": [40.0, 44.0], "flare": "ffe0a0"},
}
