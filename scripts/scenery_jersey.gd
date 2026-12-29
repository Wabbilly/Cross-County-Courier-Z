class_name SceneryJersey
extends RefCounted
# Southern New Jersey (note N62): three looks, what belongs to them and the sights along the two roads to Atlantic City, in a file of their own so that
# scenery_cfg.gd stays as it is. One line there calls add_to(). What each word means: the top of scripts/scenery_cfg.gd.
#   pine_barrens   white sand under short crooked pines, scrub oak gone red, blueberry fields, burnt stretches, swamps of dark cedar
#   back_bay       the salt marsh behind the islands: grass to the horizon, open water right beside the road, creeks under it, and the towers of the city far ahead
#   boardwalk      the city itself: sand, the boards, shut shops and the sea on the left, casinos on the right. The other half of the highway ends before it.
# The sea is always on the left, whichever way you drive, because every ramp leaves on the right. So a sight on the beach has "side": "sea" in data/world.json.
const PITCH := ["55694a", "4a5e44", "64754c", "5c6e50"]
const CEDAR := ["43563e", "4c6048"]
const SCRUB := ["8a5236", "9a6a3c", "7a6a40", "a0523a", "6c7444"]
const NEEDLES := ["c4b48a", "b8a478", "a8985e"]
const MARSH := ["9a9250", "888a48", "a89c5e", "7c844a"]
const BERRY := ["b0443a", "9a3c38", "bc5a42"]
const BUNGALOW := ["a8c0b8", "d8c8a8", "c8a898", "c0c8d0"]
const SLABS := ["ffffff", "f0e2d2", "d8dee0", "e4d8c4"]
const LOOKS := {
    "pine_barrens": {"name": "Pine Barrens", "ground": "8f8468", "shoulder": "a39985", "soil": ["9a8f72", "b0a58a", "767050"], "rock": "b0a68a", "rock2": "c0b69e", "kind": [0.46, 0.14, 0.0, 0.4], "patch": 19.0, "river": "4a3626", "boards": [3, 4, 5, 5, 7, 10, 11],
        "sky_top": "3670aa", "sky_middle": "84aec8", "sky_horizon": "ccd4cc", "fog": "bcc6bc", "fog_density": 0.0014, "sun": "fff0d6", "sun_energy": 1.0, "sun_high": 0.6, "shade": "9ab0c8", "ambient": 0.43, "glow": 0.35,
        "cloud_light": "ffffff", "cloud_dark": "9ca6b2", "clouds": ["scattered", 1.0], "horizon": ["woods", 0.25],
        "weather": {"rain": [0.25, 0.6], "mist": [0.35, 0.6]}, "site_gap": [150.0, 320.0],
        "land": {"roll": [3.0, 150.0], "twin": 1.0, "overpass": [700.0, 1900.0]},
        "road": {"asphalt": "6e6c6a", "cracked": 0.45, "dusty": 0.3, "fresh": 0.65},
        "base": [
            {"shape": "sapling", "n": 7.0, "x": [16.5, 40.0], "size": [0.26, 0.55], "tint": SCRUB},
            {"shape": "pitch_pine", "n": 28.0, "x": [17.0, 46.0], "side": 1.0, "size": [0.75, 1.3], "tint": PITCH}, {"shape": "pitch_pine", "n": 8.0, "x": [46.0, 70.0], "side": 1.0, "size": [0.9, 1.35], "tint": PITCH},
            {"shape": "pitch_pine", "n": 19.0, "x": [39.5, 66.0], "side": -1.0, "size": [0.75, 1.3], "tint": PITCH},
            {"shape": "pitch_pine", "n": 7.0, "x": [13.8, 16.4], "side": -1.0, "size": [0.6, 0.95], "thick": 90.0, "tint": PITCH},      # between the two halves of the highway, in groves
            {"shape": "grass_dry", "n": 90.0, "x": [9.2, 20.0], "size": [0.6, 1.1], "verge": true, "thick": 28.0, "tint": NEEDLES},
            {"shape": "grass_dry", "n": 30.0, "x": [9.4, 22.0], "size": [0.45, 0.75], "verge": true, "thick": 34.0, "tint": ["8a8c50", "a07a48"]}],
        "rows": [{"shape": "pinewall", "every": 58.0, "x": 72.0, "x_twin": 80.0, "far": true, "gaps": 0.1, "tint": PITCH}, {"shape": "pinewall", "every": 58.0, "x": 124.0, "shift": 29.0, "far": true, "gaps": 0.1, "tint": PITCH},
            {"shape": "guardrail", "every": 8.0, "x": 10.25, "stretch": 300.0, "share": 0.42, "verge": true, "tint": ["8a5a40"]}],
        "sets": {      # (a set begins only where the one before ends, so the forest itself is in "base")
            "pitch": {"props": [{"shape": "pitch_pine", "n": 7.0, "x": [17.0, 34.0], "size": [0.45, 0.75], "tint": PITCH}]},
            "scrub_oak": {"props": [{"shape": "sapling", "n": 9.0, "x": [18.0, 48.0], "size": [0.7, 1.05], "tint": SCRUB}, {"shape": "sapling", "n": 14.0, "x": [16.5, 34.0], "size": [0.3, 0.6], "tint": SCRUB}]},
            "burnt": {"props": [{"shape": "snag", "n": 17.0, "x": [16.5, 46.0], "size": [0.75, 1.3], "lean": 0.06, "tint": ["3a322c", "4a3c30", "2e2824"]}]},
            "cedar_swamp": {"props": [{"shape": "juniper", "n": 44.0, "x": [17.0, 46.0], "size": [1.6, 2.7], "tint": CEDAR}]}},
        "sites": [{"shape": "diner", "often": 2.0}, {"shape": "gas_old", "often": 2.5}, {"shape": "farmhouse", "often": 2.5}]},
    "back_bay": {"name": "Back bay marsh", "ground": "7a7a48", "shoulder": "a89f88", "soil": ["888448", "9c9252", "646c3c"], "rock": "948a6c", "rock2": "a89e80", "kind": [0.08, 0.84, 0.0, 0.08], "patch": 30.0, "river": "4e6a78", "boards": [0, 3, 4, 5, 6, 6],
        "sky_top": "3474ae", "sky_middle": "84b2cc", "sky_horizon": "d2dcd8", "fog": "c2cece", "fog_density": 0.0010, "sun": "fff2da", "sun_energy": 1.02, "sun_high": 0.58, "shade": "9cb4cc", "ambient": 0.44, "glow": 0.45,
        "cloud_light": "ffffff", "cloud_dark": "a0acb6", "clouds": ["streaks", 0.7], "horizon": ["coast", 0.1],
        "weather": {"mist": [0.4, 0.6], "rain": [0.25, 0.6]},
        "land": {"roll": [3.0, 46.0, 0.58], "twin": 1.0, "pond": -0.6, "overpass": [], "creeks": [190.0, 420.0], "walls": {"gap": [24.0, 80.0], "long": [80.0, 170.0], "high": [1.3, 2.4], "both": 0.5, "bank": 1.0, "steep": 0.9}},
        "road": {"asphalt": "74726e", "cracked": 0.4, "dusty": 0.1, "slabs": 0.5, "fresh": 0.7},
        "base": [
            {"shape": "grass_dry", "n": 44.0, "x": [16.0, 90.0], "size": [1.1, 2.1], "thick": 40.0, "in_water": true, "tint": MARSH},
            {"shape": "grass_dry", "n": 110.0, "x": [9.2, 20.0], "size": [0.6, 1.1], "verge": true, "thick": 28.0, "tint": ["c4bc6c", "b8b064", "a0a85a"]},
            {"shape": "marsh_island", "n": 15.0, "x": [25.0, 140.0], "size": [0.6, 1.7], "in_water": true, "sink": 0.1, "no_shade": true, "tint": MARSH},
            {"shape": "osprey", "n": 0.55, "x": [20.0, 60.0], "size": [0.9, 1.2], "in_water": true, "sink": 0.1, "no_shade": true, "tint": ["ffffff"]},
            {"shape": "billboard", "n": 0.5, "x": [18.5, 24.0], "size": [1.0, 1.2], "face": true, "turn": 6, "tint": ["ffffff"], "art": [6, 6, 0, 8]}],
        "rows": [{"shape": "pole", "every": 40.0, "x": 19.0, "side": 1.0, "same_way": true, "far": true, "stretch": 1200.0, "share": 0.55}, {"shape": "guardrail", "every": 8.0, "x": 10.25, "stretch": 260.0, "share": 0.7, "verge": true, "tint": ["b8a898"]},
            {"shape": "wheat_field", "every": 16.0, "x": 16.4, "x_twin": 39.6, "gaps": 0.08, "tint": MARSH}, {"shape": "wheat_field", "every": 16.0, "x": 27.0, "x_twin": 50.0, "shift": 7.0, "gaps": 0.14, "tint": MARSH}, {"shape": "wheat_field", "every": 16.0, "x": 39.0, "x_twin": 62.0, "shift": 3.0, "gaps": 0.2, "tint": MARSH}],
        "sites": [{"shape": "boat", "often": 4.0}, {"shape": "beach_house", "often": 6.0, "lift": -0.4, "tint": BUNGALOW}]},
    "boardwalk": {"name": "Boardwalk", "ground": "a89d80", "shoulder": "9c9484", "soil": ["b2a688", "9a9074", "beb296"], "rock": "a89c80", "rock2": "b4a88e", "kind": [0.88, 0.08, 0.0, 0.04], "patch": 24.0, "river": "4e6a78", "boards": [0, 0, 3, 4, 5, 6, 6],
        "sky_top": "3a6ea4", "sky_middle": "8cb0c6", "sky_horizon": "dcd6c4", "fog": "ccccc0", "fog_density": 0.0010, "sun": "ffeccc", "sun_energy": 1.02, "sun_high": 0.5, "shade": "a0b0c8", "ambient": 0.44, "glow": 0.55,
        "cloud_light": "fff6e8", "cloud_dark": "a4aab4", "clouds": ["streaks", 0.7], "horizon": ["coast", 0.1],
        "water": {"color": "3a6472", "side": -1, "from": 46.0},
        "land": {"roll": [0.0, 90.0], "twin": 0.0, "overpass": [], "creeks": []},
        "road": {"asphalt": "706e6a", "cracked": 0.6, "dusty": 0.4, "slabs": 0.7, "fresh": 0.55}, "site_gap": [38.0, 70.0],
        "base": [
            {"shape": "casino_back", "n": 1.3, "x": [165.0, 290.0], "side": 1.0, "size": [0.8, 1.35], "far": true, "face": true, "turn": 10, "no_shade": true, "tint": SLABS},
            {"shape": "grass_dry", "n": 26.0, "x": [9.4, 60.0], "side": 1.0, "size": [0.5, 0.95], "thick": 30.0, "tint": ["9a9450", "a89a58"]},
            {"shape": "dead_car", "n": 1.0, "x": [11.0, 40.0], "side": 1.0, "size": [0.97, 1.05], "turn": 60, "sink": 0.02, "tint": ["8a4a34", "6f7a80", "a89868", "3a322c"]},
            {"shape": "grass_dry", "n": 70.0, "x": [9.2, 15.4], "side": -1.0, "size": [0.7, 1.2], "verge": true, "thick": 18.0, "tint": ["c8bc88", "b0a878"]},
            {"shape": "litter", "n": 7.0, "x": [7.9, 16.0], "size": [0.8, 1.3], "verge": true, "tint": ["ffffff", "d8d0c0"]}],
        "rows": [{"shape": "boardwalk", "every": 12.0, "x": 18.6, "side": -1.0}, {"shape": "dune_fence", "every": 8.0, "x": 13.4, "side": -1.0, "stretch": 90.0, "share": 0.55}],
        "sites": [{"shape": "boardwalk_shops", "often": 14.0, "side": -1.0, "x": [5.2, 5.8], "clear": 1.0}]}
}
# The sights of data/world.json that stand only here. A part's side -1 with a landmark on the side "sea" is the beach.
const MARKS := {
    "toll_plaza": {"parts": [{"shape": "toll_plaza", "across": true, "clear": 64.0, "no_pad": true}]},
    "fire_tower": {"parts": [{"shape": "fire_tower", "x": [3.0, 6.0], "clear": 4.0}]},
    "berry_farm": {"parts": [{"shape": "berry_field", "x": [1.0, 2.0], "clear": 0.0, "tint": BERRY}, {"shape": "berry_field", "along": -46.0, "x": [1.0, 2.0], "clear": 0.0, "tint": BERRY}, {"shape": "berry_field", "along": 46.0, "x": [1.0, 2.0], "clear": 0.0, "tint": BERRY},
        {"shape": "berry_field", "side": -1.0, "along": 8.0, "x": [1.0, 2.0], "clear": 0.0, "tint": BERRY}, {"shape": "berry_field", "side": -1.0, "along": -38.0, "x": [1.0, 2.0], "clear": 0.0, "tint": BERRY}, {"shape": "barn", "middle": 62.0, "clear": 2.0}, {"shape": "farmhouse", "side": -1.0, "along": 44.0, "x": [4.0, 8.0], "clear": 2.0}]},
    "bay_bridge": {"raised": {"long": 150.0}},
    "lighthouse": {"parts": [{"shape": "lighthouse", "side": -1.0, "middle": 30.0, "clear": 3.0}]},
    "pier": {"parts": [{"shape": "pier", "side": -1.0, "x": [0.0, 0.0], "clear": 3.0, "no_pad": true, "on_water": true}]},
    "elephant": {"parts": [{"shape": "elephant", "side": -1.0, "middle": 29.0, "clear": 4.0}]},
    "boardwalk_casinos": {"parts": [      # the street along the right side, laid out by hand: low things near the road, the casinos behind them, plain towers behind those. (It ends 100 m after its mile: on the way out the water begins there.)
        {"shape": "casino_gull", "along": 22.0, "middle": 66.0, "clear": 0.0, "no_pad": true}, {"shape": "casino_moon", "along": 74.0, "middle": 69.0, "clear": 0.0, "no_pad": true}, {"shape": "casino_crown", "along": -28.0, "middle": 67.0, "clear": 0.0, "no_pad": true}, {"shape": "casino_back", "along": -84.0, "middle": 72.0, "clear": 0.0, "no_pad": true, "tint": SLABS},
        {"shape": "boardwalk_shops", "along": -128.0, "x": [4.0, 4.6], "clear": 1.0}, {"shape": "motel", "along": -96.0, "x": [2.0, 3.0], "clear": 1.0, "tint": BUNGALOW}, {"shape": "boardwalk_shops", "along": -65.0, "x": [6.0, 7.0], "clear": 1.0}, {"shape": "motel", "along": -33.0, "x": [2.0, 3.0], "clear": 1.0, "tint": BUNGALOW},
        {"shape": "boardwalk_shops", "along": -2.0, "x": [4.0, 4.6], "clear": 1.0}, {"shape": "boardwalk_shops", "along": 62.0, "x": [4.0, 4.6], "clear": 1.0},
        {"shape": "casino_back", "along": -4.0, "middle": 128.0, "clear": 0.0, "no_pad": true, "size": [1.2, 1.2], "tint": SLABS}, {"shape": "casino_back", "along": 52.0, "middle": 134.0, "clear": 0.0, "no_pad": true, "size": [1.05, 1.05], "tint": SLABS}, {"shape": "casino_back", "along": -58.0, "middle": 124.0, "clear": 0.0, "no_pad": true, "size": [0.95, 0.95], "tint": SLABS}]}
}

# What crosses the road in the pines, rarely (scripts/run_wings.gd): how many trips in a hundred, how many metres of pines a trip needs for it; how long it is seen,
# how far to the side it leaves the trees, how high it flies, how far ahead of the car it comes out and how much closer the car gets meanwhile, its wing beats a second,
# and how many metres before the toll plaza it stays away from it: in front of that nobody would make it out.
const WINGS := {"look": "pine_barrens", "odds": 0.14, "least": 450.0, "seconds": 3.4, "wide": 52.0, "low": 7.0, "high": 13.0, "ahead": 82.0, "closer": 42.0, "beats": 2.3, "clear": 330.0}

static func add_to(d: Dictionary) -> void:
    d.wings = WINGS
    d.looks.merge(LOOKS.duplicate(true))
    d.marks.merge(MARKS)
    d.metro_looks["ACY"] = ["boardwalk", "boardwalk"]
