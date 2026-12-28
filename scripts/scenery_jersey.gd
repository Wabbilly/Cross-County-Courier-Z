class_name SceneryJersey
extends RefCounted
# Southern New Jersey (note N62): three looks and what belongs to them, in a file of their own so that scenery_cfg.gd stays as it is. One line there calls
# add_to(). What each word means: the top of scripts/scenery_cfg.gd.
const PITCH := ["5a6c44", "4e613c", "68784c"]
const CEDAR := ["4c5f42", "566a48"]
const SCRUB := ["8a7040", "7a7c46", "9c6238", "6c7a42"]
const MARSH := ["b4a85c", "a29a52", "c0b26a", "8f9650"]
const BUNGALOW := ["a8c0b8", "d8c8a8", "c8a898"]
const LOOKS := {
    "pine_barrens": {"name": "Pine Barrens", "ground": "8c8463", "shoulder": "aea48c", "soil": ["87815d", "bcb092", "74774f"], "rock": "b6a988", "rock2": "cabea0", "kind": [0.45, 0.25, 0.0, 0.3], "patch": 22.0, "river": "4c3a2a", "boards": [1, 4, 5, 7, 8, 9, 11],
        "sky_top": "3670aa", "sky_middle": "84aec8", "sky_horizon": "ccd4cc", "fog": "bcc6bc", "fog_density": 0.0014, "sun": "fff0d6", "sun_energy": 1.0, "sun_high": 0.6, "shade": "9ab0c8", "ambient": 0.43, "glow": 0.35,
        "cloud_light": "ffffff", "cloud_dark": "9ca6b2", "clouds": ["scattered", 1.0], "horizon": ["woods", 0.25],
        "weather": {"rain": [0.25, 0.6], "mist": [0.35, 0.6]},
        "land": {"roll": [3.5, 150.0], "twin": 1.0, "overpass": [700.0, 1900.0]},
        "road": {"asphalt": "6e6c6a", "cracked": 0.45, "dusty": 0.3, "fresh": 0.65},
        "base": [
            {"shape": "pine_south", "n": 34.0, "x": [17.0, 60.0], "size": [0.38, 0.72], "lean": 0.05, "tint": PITCH},
            {"shape": "juniper", "n": 5.0, "x": [17.0, 46.0], "size": [0.9, 1.5], "tint": CEDAR},
            {"shape": "sapling", "n": 9.0, "x": [16.5, 34.0], "size": [0.28, 0.55], "tint": SCRUB},
            {"shape": "grass_dry", "n": 110.0, "x": [9.2, 20.0], "size": [0.6, 1.1], "verge": true, "thick": 28.0, "tint": ["c0b084", "b4a878", "a8a468"]},
            {"shape": "weeds", "n": 40.0, "x": [9.4, 20.0], "size": [0.7, 1.1], "verge": true, "thick": 34.0, "tint": ["8a8c50", "a08a50"]}],
        "rows": [{"shape": "pinewall", "every": 58.0, "x": 66.0, "x_twin": 74.0, "far": true, "gaps": 0.1, "tint": PITCH}, {"shape": "pinewall", "every": 58.0, "x": 120.0, "shift": 29.0, "far": true, "gaps": 0.1, "tint": PITCH}],
        "sets": {
            "blueberries": {"rows": [{"shape": "vines", "every": 16.0, "x": 22.0, "x_twin": 44.0, "tint": ["9a4a3a", "8a5238"]}, {"shape": "vines", "every": 16.0, "x": 26.0, "x_twin": 48.0, "tint": ["9a4a3a", "8a5238"]}, {"shape": "vines", "every": 16.0, "x": 30.0, "x_twin": 52.0, "tint": ["9a4a3a", "8a5238"]}], "sites": [{"shape": "farmhouse", "often": 1.5}, {"shape": "barn", "often": 1.0, "x": [2.0, 14.0], "tint": ["c0a890"]}]},
            "burnt": {"props": [{"shape": "snag", "n": 9.0, "x": [16.5, 60.0], "size": [0.7, 1.2], "lean": 0.05, "tint": ["3a322c", "4a3c30"]}]},
            "cedar_swamp": {"props": [{"shape": "juniper", "n": 16.0, "x": [17.0, 44.0], "size": [1.3, 2.0], "tint": CEDAR}]}},
        "sites": [{"shape": "diner", "often": 0.8}, {"shape": "gas_old", "often": 0.9}, {"shape": "farmhouse", "often": 0.8}, {"shape": "motel", "often": 0.6}, {"shape": "shack", "often": 0.5}, {"shape": "tower_water", "often": 0.5, "x": [10.0, 36.0]}]},
    "back_bay": {"name": "Back bay marsh", "ground": "848650", "shoulder": "a09a86", "soil": ["8c8c52", "a09c5c", "70784a"], "rock": "948a6c", "rock2": "a89e80", "kind": [0.12, 0.78, 0.0, 0.1], "patch": 30.0, "river": "46585a", "boards": [0, 4, 6, 6, 8, 10],
        "sky_top": "3474ae", "sky_middle": "84b2cc", "sky_horizon": "d2dcd8", "fog": "c2cece", "fog_density": 0.0011, "sun": "fff2da", "sun_energy": 1.02, "sun_high": 0.58, "shade": "9cb4cc", "ambient": 0.44, "glow": 0.45,
        "cloud_light": "ffffff", "cloud_dark": "a0acb6", "clouds": ["streaks", 0.7], "horizon": ["coast", 0.1],
        "weather": {"mist": [0.5, 0.7], "rain": [0.25, 0.6]},
        "land": {"roll": [3.0, 60.0, 0.62], "twin": 1.0, "pond": -0.6, "overpass": []},
        "road": {"asphalt": "74726e", "cracked": 0.4, "dusty": 0.1, "slabs": 0.5, "fresh": 0.7},
        "base": [
            {"shape": "reeds", "n": 60.0, "x": [17.0, 90.0], "size": [0.55, 0.95], "in_water": true, "tint": MARSH},
            {"shape": "grass_dry", "n": 30.0, "x": [16.0, 80.0], "size": [1.0, 1.7], "thick": 60.0, "tint": MARSH},
            {"shape": "grass_green", "n": 130.0, "x": [9.2, 20.0], "size": [0.6, 1.1], "verge": true, "thick": 28.0, "tint": ["a8a258", "b0a860", "8c9a50"]},
            {"shape": "towers", "n": 0.35, "x": [230.0, 300.0], "size": [0.7, 1.1], "turn": 12, "far": true, "no_shade": true, "tint": ["ffffff", "e8d8c8", "c8d4dc"]},
            {"shape": "billboard", "n": 0.5, "x": [18.5, 24.0], "size": [1.0, 1.2], "face": true, "turn": 6, "tint": ["ffffff"], "art": [6, 6, 0, 8]}],
        "rows": [{"shape": "pole", "every": 40.0, "x": 19.0, "side": 1.0, "same_way": true, "far": true, "stretch": 1200.0, "share": 0.6}, {"shape": "guardrail", "every": 8.0, "x": 9.75, "stretch": 260.0, "share": 0.5, "verge": true}],
        "sets": {
            "bay_houses": {"sites": [{"shape": "beach_house", "often": 3.0, "lift": -0.4, "tint": BUNGALOW}, {"shape": "boat", "often": 2.0}]}},
        "sites": [{"shape": "boat", "often": 0.8}, {"shape": "beach_house", "often": 0.8, "lift": -0.4, "tint": BUNGALOW}, {"shape": "gas_old", "often": 0.4}]},
    "boardwalk": {"name": "Boardwalk", "ground": "b4a686", "shoulder": "9c9484", "soil": ["baac8e", "a89c80", "c8bc9e"], "rock": "a89878", "rock2": "bcae90", "kind": [0.88, 0.02, 0.0, 0.1], "patch": 24.0, "river": "46585a", "boards": [0, 4, 6, 6, 6, 8, 10],
        "sky_top": "3a6ea4", "sky_middle": "8cb0c6", "sky_horizon": "dcd6c4", "fog": "ccccc0", "fog_density": 0.0011, "sun": "ffeccc", "sun_energy": 1.02, "sun_high": 0.5, "shade": "a0b0c8", "ambient": 0.44, "glow": 0.55,
        "cloud_light": "fff6e8", "cloud_dark": "a4aab4", "clouds": ["streaks", 0.7], "horizon": ["coast", 0.1],
        "water": {"color": "34545e", "side": -1, "from": 62.0},
        "land": {"roll": [0.0, 90.0], "twin": 1.0, "overpass": [], "creeks": []},
        "road": {"asphalt": "706e6a", "cracked": 0.6, "dusty": 0.4, "slabs": 0.7, "fresh": 0.55}, "site_gap": [44.0, 100.0],
        "base": [
            {"shape": "casino", "n": 0.8, "x": [70.0, 150.0], "side": 1.0, "size": [1.0, 1.5], "far": true, "face": true, "turn": 10, "no_shade": true, "tint": ["ffffff", "f0dcd0"]},
            {"shape": "towers", "n": 0.8, "x": [110.0, 260.0], "side": 1.0, "size": [0.6, 1.1], "turn": 12, "far": true, "no_shade": true, "tint": ["ffffff", "e8d8c8", "c8d4dc"]},
            {"shape": "midrise", "n": 0.6, "x": [64.0, 110.0], "side": 1.0, "size": [0.8, 1.2], "turn": 0, "face": true, "far": true, "no_shade": true, "tint": ["ffffff", "e8d0c0", "c8d8d8"]},
            {"shape": "dead_car", "n": 1.8, "x": [10.8, 16.0], "size": [0.97, 1.05], "turn": 60, "sink": 0.02, "tint": ["8a4a34", "6f7a80", "a89868", "3a322c"]},
            {"shape": "grass_dry", "n": 50.0, "x": [9.2, 20.0], "size": [0.6, 1.0], "verge": true, "thick": 26.0, "tint": ["c8bc88", "b0a878"]},
            {"shape": "litter", "n": 7.0, "x": [7.9, 16.0], "size": [0.8, 1.3], "verge": true, "tint": ["ffffff", "d8d0c0"]}],
        "rows": [{"shape": "lamp", "every": 46.0, "x": 10.4, "side": 1.0, "lean": 0.03, "gaps": 0.15}, {"shape": "beach_house", "every": 19.0, "x": 50.0, "side": -1.0, "gaps": 0.25, "tint": ["a8c0b8", "d8c8a8", "c8a898", "c0c8d0"]}],
        "sets": {
            "casinos": {"sites": [{"shape": "casino", "often": 6.0, "side": 1.0, "x": [2.0, 10.0], "clear": 2.0}]},
            "motels": {"sites": [{"shape": "motel", "often": 4.0, "side": 1.0}, {"shape": "stripmall", "often": 2.0, "side": 1.0}, {"shape": "diner", "often": 1.0, "side": 1.0}]}},
        "sites": [{"shape": "casino", "often": 1.6, "side": 1.0, "x": [2.0, 14.0], "clear": 2.0}, {"shape": "motel", "often": 1.2, "side": 1.0}, {"shape": "stripmall", "often": 0.8, "side": 1.0}]}
}

static func add_to(d: Dictionary) -> void:
    d.looks.merge(LOOKS)
    d.metro_looks["ACY"] = ["boardwalk", "back_bay"]
