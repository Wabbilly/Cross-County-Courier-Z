class_name BlocksCfg
extends RefCounted
# Every number of the closed exits and the lamps at the open ones (Game.CFG.blocks; note N25). scripts/run_blocks.gd reads it.

const DATA := {
    "see_ahead": 340.0,            # metres ahead of the car a blockade is stood up
    "grow": 3.0,                   # slack round what the cameras take to be its size, metres: the glow of a lamp, the bend of the road
    "apart": 2,                    # an exit never has the blockade of the last this many exits on its road, nor of the nearest ones round the town at either end
    # ---- the set. say = what is painted on the blockade itself. often = how likely it is in danger tier 1 to 4, anywhere.
    # in = looks of the country (CFG.scenery.looks) where it is more likely (its weight there, instead of "often"); only = nowhere else.
    # tint = the colour of what the country lends it: a colour, "rock", "ground" or "soil" of the look there, or a list to pick from.
    "set": {
        "jersey_wall": {"name": "Concrete and sandbags", "often": [1.0, 1.0, 0.8, 0.7]},
        "wrecks": {"name": "Burnt-out pile-up", "often": [0.8, 1.0, 1.1, 1.2]},
        "semi_over": {"name": "Truck on its side", "often": [0.9, 1.0, 1.0, 0.9]},
        "road_closed": {"name": "Road crew's barricade", "often": [1.2, 0.9, 0.5, 0.4], "tint": "ground"},
        "razor_fence": {"name": "Razor wire fence", "often": [0.5, 0.7, 0.9, 1.0]},
        "rubble": {"name": "Fallen overpass", "often": [0.5, 0.6, 0.7, 0.8], "in": {"city": 1.6, "rust": 1.5, "suburbs": 1.2, "sunbelt": 1.4, "strip": 1.2}},
        "raider_wall": {"name": "Raider wall", "often": [0.5, 0.8, 1.1, 1.4]},
        "army_post": {"name": "Army checkpoint", "often": [0.35, 0.5, 0.7, 0.9], "in": {"city": 2.2, "suburbs": 2.0, "sunbelt": 2.2, "strip": 2.0, "petro": 1.6, "rust": 1.4}},
        "bus_across": {"name": "Boarded-up bus", "often": [0.35, 0.4, 0.5, 0.5], "in": {"city": 1.5, "suburbs": 1.8, "sunbelt": 1.5, "strip": 1.2, "farm": 0.9}},
        # what the country itself puts in the way
        "hay_bales": {"name": "Cattle gate and hay bales", "only": true, "in": {"plains": 3.0, "farm": 2.4, "high_plains": 2.6, "bigsky": 2.4, "grassland": 1.6, "scrub": 1.4, "hill_country": 2.0, "valley": 1.6, "badlands": 1.2, "golden": 1.2}},
        "boat_ashore": {"name": "Stranded shrimp boat", "only": true, "in": {"swamp": 3.0, "lowcountry": 3.5, "florida": 3.5, "petro": 3.0, "coast": 4.0, "back_bay": 3.5, "boardwalk": 4.0}, "tint": ["d9dcd4", "b8ccc8", "d8c8a4"]},
        "tree_down": {"name": "Fallen cypress", "only": true, "in": {"swamp": 3.0, "lowcountry": 2.0, "florida": 1.2, "pines": 1.4, "woods": 1.0, "smoky": 1.0}},
        "snow_bank": {"name": "Snow bank", "only": true, "in": {"high_pass": 4.0, "mountain": 1.2}},
        "rockfall": {"name": "Rockfall", "only": true, "in": {"mountain": 2.4, "high_pass": 1.5, "smoky": 2.0, "red_rock": 2.0, "painted": 1.4, "columbia": 2.2, "badlands": 1.6, "golden": 1.0, "coast": 0.8}, "tint": "rock"},
        "log_spill": {"name": "Spilled logs", "only": true, "in": {"forest": 2.6, "northwoods": 2.4, "north": 1.6, "ponderosa": 2.0, "pines": 1.6, "pine_barrens": 1.6, "columbia": 1.0, "woods": 0.9, "smoky": 0.8}},
        "sand_drift": {"name": "Drifted sand", "only": true, "in": {"desert": 3.5, "mojave": 4.0, "dry_lake": 4.0, "high_desert": 2.4, "painted": 1.4, "scrub": 0.8, "boardwalk": 2.0}, "tint": "ground"},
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
