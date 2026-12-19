class_name SceneryCfg
extends RefCounted
# Every colour, prop, density and landmark of the roadside (Game.CFG.scenery). scripts/run_scenery.gd and scripts/run_land.gd read it.
#
# A "look" is what a stretch of road looks like. Which look a state gets is in "states"; a road in data/world.json can overrule it for a stretch ("biomes"),
# and a town with "metro" miles gets the metro look around it. Colours are written as you see them (sRGB).
#
# A look:
#   ground, shoulder, soil [three colours, in patches], rock, rock2 (steep ground), kind [shares of sand, grass, rock, litter], patch (metres), fields [planted squares]
#   sky_top, sky_middle, sky_horizon, fog, fog_density, sun, sun_energy, sun_high (radians up), shade + ambient (the light in the shadows), glow (round the sun),
#   clouds [kind, how much], horizon [the far land all round, how deep in the haze, tint]
#   land: roll [height, length of the hills, metres], twin (1 = the other half of the highway runs alongside), walls (cuts and banks: gap, long, high, steep, both, bank)
#   road: how it differs from "road" below        water: the sea on one side
#   base (props everywhere), rows, sites, sets {name: {props, rows, sites}}: see the top of scripts/run_scenery.gd
# A prop: shape (data/scenery_models.json), n (how many per 100 m of road, both sides together), x (metres from the middle, nearest to farthest), size, tint.
#   Optional: verge (only built close by: small things at the road's edge), far (built as far as the land), side, turn (degrees either way; left out = any way), face (its
#   front to the road), lean, lie (lies along a slope), clump [least, most, spread], thick (grows in thickets this far apart), sink, in_water, art (billboards to pick from).
# A row: shape, every (metres), x, side, stretch + share (comes and goes), x_twin (where it stands if the other roadway is there), lean.
# A site: shape, often, x [least, most] (metres beyond the level strip, or with verge: from the middle), side, turn, any_turn, tint, size, clear (metres kept free), wreck.

const RED := ["b47a5e", "c08c6c", "a86e54"]
const STONE := ["b98a62", "a87850", "c49a70"]
const SAGE := ["9aac8c", "a6b494", "8c9c80"]
const STRAW := ["c8b078", "b8a068", "d0ba86"]
const CARS := ["8a4a34", "6f7a80", "a89868", "5a6a5c", "7c3428", "b0aa98", "4a4c50", "c0b8a4"]
const BURNT := ["3a322c", "2e2a28", "4a382c"]

const WRECKS := [
    {"shape": "dead_car", "n": 0.9, "x": [10.8, 14.5], "size": [0.97, 1.05], "turn": 35, "sink": 0.02, "tint": CARS},
    {"shape": "dead_car", "n": 0.35, "x": [10.8, 15.0], "size": [0.97, 1.05], "tint": BURNT},
    {"shape": "litter", "n": 5.0, "x": [7.9, 14.0], "size": [0.8, 1.2], "verge": true, "tint": ["ffffff", "d8d0c0"]}]

static var DATA := {
    "states": {      # every state not listed here gets "fallback"
        "desert": ["AZ"], "high_desert": ["NM", "NV", "UT", "ID"], "coast": ["CA", "FL"], "city": ["NJ", "CT", "RI", "DE", "MD", "DC", "MA"],
        "forest": ["WA", "OR", "NH", "VT", "ME"], "woods": ["AR", "TN", "KY", "VA", "NC", "SC", "GA", "AL", "MS", "NY", "PA"],
        "mountain": ["CO", "MT", "WV"], "plains": ["TX", "OK", "KS", "NE", "SD", "ND", "WY"], "swamp": ["LA"]},
    "fallback": "farm", "metro_look": "city",
    "blend_metres": 90.0,        # a change of look is spread over this much road, centred on the line (about 3 seconds at full speed)
    "sky_steps": 12,             # the sky is repainted this many times during a change (ground, fog and sun change smoothly)
    "see_ahead": 780.0,          # metres of land, towers and buildings kept built ahead of the car (the haze hides where it ends)
    "see_ahead_near": 400.0,     # the same for bushes, trees and wrecks
    "see_ahead_verge": 130.0,    # and for the small things at the road's edge
    "see_behind": 40.0,
    "thin_from": 120.0,          # heavy models are drawn in their simple version beyond this
    "most_drawn": 32,            # no more models than this are ever in view at once (the trip test checks it)
    "row": 8.0,                  # the land is laid in rows this far apart
    "set_long": [230.0, 420.0],  # metres of road that one prop set lasts
    "site_gap": [90.0, 210.0],   # metres between two big things
    "tier_wreckage": 0.45,       # how much more wreckage each danger tier brings
    "relief": 2.2, "white": 2.6, "exposure": 1.0,
    "shades": 420, "shade_dark": 0.42,
    "tint_jitter": 0.08,         # each prop's colour is nudged lighter or darker by up to this share
    "sun_angle": [-0.95, 1.0],  # radians: down from the horizon, and round from straight ahead
    # the road itself: colour, and shares of cracks, blown sand, concrete joints, rain, paint left. The other colours are for the ramps (scripts/run_ramps.gd).
    "road": {"asphalt": "6c6a66", "line_left": "d9b23c", "line_right": "e8e6df", "dashes": "e8e6df", "cracked": 0.5, "dusty": 0.35, "slabs": 0.0, "wet": 0.0, "fresh": 0.7},
    "everywhere": WRECKS + [
        {"shape": "billboard", "n": 0.16, "x": [18.5, 24.0], "size": [0.95, 1.1], "face": true, "turn": 4, "tint": ["ffffff"], "art": [0, 2, 3, 4, 5, 6, 7, 11]},
        {"shape": "billboard_old", "n": 0.12, "x": [17.0, 21.0], "size": [0.95, 1.1], "face": true, "turn": 8, "tint": ["ffffff"], "art": [1, 2, 4, 5, 7, 10, 11]}],
    # big things that may turn up beside any road
    "sites": [
        {"shape": "semi", "often": 1.0, "verge": true, "x": [13.2, 15.0], "turn": 14, "wreck": true, "tint": ["c8c4b8", "a86a4a", "7a8a94", "b8b090"]},
        {"shape": "rig_over", "often": 0.6, "verge": true, "x": [14.5, 16.5], "turn": 16, "wreck": true, "tint": ["c8c4b8", "8a9aa0", "a88a5a"]},
        {"shape": "car_pile", "often": 0.5, "verge": true, "x": [13.0, 14.5], "turn": 12, "wreck": true},
        {"shape": "checkpoint", "often": 0.35, "verge": true, "x": [13.5, 15.0], "turn": 5, "wreck": true},
        {"shape": "gas_burnt", "often": 0.5}],
    # what a bridge is built of, piece by piece: the half on the gun side, and the same turned round (halves); beside = the other roadway's own; only = for rivers with that "over"
    "bridge": [
        {"shape": "deck", "every": 8.0, "halves": true},
        {"shape": "legs", "every": 24.0, "halves": true},
        {"shape": "deck_twin", "every": 8.0, "beside": true},
        {"shape": "legs", "every": 24.0, "halves": true, "beside": true, "wide": 0.45},
        {"shape": "truss", "every": 16.0, "only": true}, {"shape": "arch", "every": 0.0, "only": true}, {"shape": "suspension", "every": 0.0, "only": true}],
    "creeks": [420.0, 1300.0],   # metres between small rivers without a name, where a look does not say otherwise ("creeks" in "land"; [] = none)
    "creek": {"half": [9.0, 22.0], "deep": [5.5, 8.0]},
    "overpass": [520.0, 1500.0], # metres between roads crossing over the highway, the same way
    "overpass_high": 11.85, "overpass_out": [34.0, 43.0],      # its banks: how high, and where they begin and reach the top (metres from the middle of the road)
    "marks": {      # what each kind of landmark in data/world.json is made of
        "trading_post": {"parts": [{"shape": "trading_post", "x": [0.0, 2.0], "clear": 16.0}]},
        "wigwams": {"parts": [{"shape": "wigwams", "x": [0.0, 2.0], "clear": 14.0}]},
        "dinosaur": {"parts": [{"shape": "dinosaur", "x": [0.0, 2.0], "clear": 12.0, "turn": 25, "size": [1.1, 1.1]}]},
        "motel": {"parts": [{"shape": "motel", "x": [0.0, 2.0], "clear": 12.0, "tint": ["ffffff"]}]},
        "diner": {"parts": [{"shape": "diner", "x": [0.0, 2.0], "clear": 10.0}]},
        "cliffs": {"parts": [{"shape": "cliff", "middle": 52.0, "along": -124.0, "clear": 0.0, "no_pad": true}, {"shape": "cliff", "middle": 46.0, "along": -62.0, "clear": 0.0, "no_pad": true, "size": [1.1, 1.1]}, {"shape": "cliff", "middle": 44.0, "clear": 0.0, "no_pad": true, "size": [1.3, 1.3]}, {"shape": "cliff", "middle": 47.0, "along": 66.0, "clear": 0.0, "no_pad": true, "size": [1.1, 1.1]}, {"shape": "cliff", "side": -1.0, "middle": 58.0, "along": 30.0, "clear": 0.0, "no_pad": true, "size": [0.9, 0.9]}]},
        # rivers: half their width, how far down the water's bed is, what stands over the road
        "river": {"river": {"half": 26.0, "deep": 8.5}}, "big_river": {"river": {"half": 48.0, "deep": 9.5, "over": "truss", "tint": "8a9aa0"}}, "truss_river": {"river": {"half": 40.0, "deep": 9.0, "over": "truss", "tint": "a88a6a"}},
        "wide_river": {"river": {"half": 46.0, "deep": 9.0}}, "arch_river": {"river": {"half": 66.0, "deep": 11.0, "over": "arch", "tint": "a89078"}}, "great_truss": {"river": {"half": 80.0, "deep": 10.5, "over": "truss", "tint": "8f9a98"}},
        "great_river": {"river": {"half": 82.0, "deep": 10.5, "over": "arch", "tint": "9aa4a8"}}, "strait": {"river": {"half": 125.0, "deep": 12.0, "over": "suspension", "tint": "9aa6a0"}}, "red_strait": {"river": {"half": 125.0, "deep": 12.0, "over": "suspension", "tint": "a8604a"}},
        "causeway": {"raised": {"long": 520.0}}, "long_causeway": {"raised": {"long": 900.0}},
        "train": {"parts": [{"shape": "locomotive", "middle": 52.0, "face": false, "lift": 0.0, "clear": 2.0}]}},
    "looks": {
        "ponderosa": {"name": "High pine country", "ground": "8a7852", "shoulder": "8a8274", "soil": ["8f7a54", "7c7048", "a08a5c"], "rock": "7a6a5c", "rock2": "94806c", "kind": [0.25, 0.35, 0.0, 0.4], "patch": 26.0,
            "sky_top": "2c5c9c", "sky_middle": "6c9ac4", "sky_horizon": "bcc8cc", "fog": "b0bcc0", "fog_density": 0.0011, "sun": "ffeed8", "sun_energy": 1.0, "sun_high": 0.66, "shade": "90a8c8", "ambient": 0.4, "glow": 0.25,
            "cloud_light": "ffffff", "cloud_dark": "98a4b4", "clouds": ["scattered", 0.8], "horizon": ["peaks", 0.25],
            "land": {"roll": [12.0, 130.0], "twin": 1.0, "walls": {"gap": [160.0, 420.0], "long": [90.0, 190.0], "high": [3.0, 7.5], "both": 0.35, "bank": 0.3, "steep": 0.8}},
            "road": {"asphalt": "66686a", "cracked": 0.45, "dusty": 0.25},
            "base": [
                {"shape": "ponderosa", "n": 11.0, "x": [17.0, 95.0], "size": [0.7, 1.2], "lean": 0.02, "tint": ["76865a", "687850", "82905f"]},
                {"shape": "ponderosa", "n": 7.0, "x": [60.0, 170.0], "size": [0.85, 1.25], "far": true, "tint": ["6c7a56", "5e6e4c"]},
                {"shape": "grass_dry", "n": 150.0, "x": [9.3, 22.0], "size": [0.7, 1.2], "verge": true, "thick": 30.0, "tint": STRAW},
                {"shape": "grass_dry", "n": 9.0, "x": [18.0, 50.0], "size": [1.0, 1.7], "tint": STRAW},
                {"shape": "rocks", "n": 1.6, "x": [12.0, 50.0], "size": [0.6, 1.5], "sink": 0.1, "tint": ["8a7c70", "9a8a7a", "6a6260"]},
                {"shape": "snag", "n": 0.5, "x": [17.0, 70.0], "size": [0.9, 1.5], "lean": 0.08, "tint": ["ffffff"]}],
            "rows": [{"shape": "fence", "every": 16.0, "x": 17.4, "x_twin": 40.0, "stretch": 420.0, "share": 0.42}],
            "sets": {
                "timber": {"props": [{"shape": "ponderosa", "n": 8.0, "x": [17.0, 60.0], "size": [0.7, 1.2], "tint": ["728254", "66764e"]}, {"shape": "juniper", "n": 2.0, "x": [17.0, 40.0], "size": [0.6, 1.0], "tint": ["6a7a54"]}]},
                "meadow": {"props": [{"shape": "grass_dry", "n": 30.0, "x": [17.0, 60.0], "size": [1.2, 2.0], "tint": STRAW}, {"shape": "boulders", "n": 0.4, "x": [26.0, 60.0], "size": [0.5, 0.9], "tint": ["8a7c70", "74685e"]}], "sites": [{"shape": "shack", "often": 2.0}]},
                "burn": {"props": [{"shape": "snag", "n": 6.0, "x": [16.5, 80.0], "size": [1.0, 2.0], "lean": 0.06, "tint": ["4a4440", "3a3634", "6a6058"]}]}},
            "sites": [{"shape": "gas_old", "often": 0.7}, {"shape": "trailer_home", "often": 0.7, "turn": 20}, {"shape": "motel", "often": 0.4}]},
        "grassland": {"name": "High grassland", "ground": "a8905c", "shoulder": "8e8474", "soil": ["b09660", "9c8654", "b8885c"], "rock": "9a7a5a", "rock2": "b4906a", "kind": [0.4, 0.6, 0.0, 0.0], "patch": 40.0,
            "sky_top": "2b5d9e", "sky_middle": "74a0c6", "sky_horizon": "ccc6b8", "fog": "c4bcaa", "fog_density": 0.0009, "sun": "ffebd0", "sun_energy": 1.0, "sun_high": 0.6, "shade": "94aacc", "ambient": 0.38, "glow": 0.35,
            "cloud_light": "fffaf0", "cloud_dark": "a0a6b0", "clouds": ["scattered", 0.7], "horizon": ["mesas", 0.45, "e8dcd0"],
            "land": {"roll": [9.0, 190.0], "twin": 1.0, "walls": {"gap": [320.0, 700.0], "long": [70.0, 150.0], "high": [2.0, 4.5], "both": 0.3, "bank": 0.5, "steep": 1.1}},
            "road": {"asphalt": "726e68", "cracked": 0.5, "dusty": 0.45, "fresh": 0.6},
            "base": [
                {"shape": "grass_dry", "n": 190.0, "x": [9.2, 20.0], "size": [0.6, 1.1], "verge": true, "thick": 24.0, "tint": STRAW},
                {"shape": "grass_dry", "n": 16.0, "x": [16.0, 70.0], "size": [1.0, 1.8], "thick": 60.0, "tint": STRAW},
                {"shape": "sage", "n": 9.0, "x": [11.0, 70.0], "size": [0.6, 1.1], "thick": 80.0, "tint": SAGE},
                {"shape": "juniper", "n": 1.4, "x": [20.0, 120.0], "size": [0.8, 1.4], "thick": 130.0, "tint": ["66744c", "5a6a48"]},
                {"shape": "rocks", "n": 1.2, "x": [11.5, 60.0], "size": [0.5, 1.3], "sink": 0.1, "tint": STONE},
                {"shape": "tumble", "n": 1.2, "x": [8.6, 18.0], "size": [0.7, 1.2], "verge": true, "tint": ["c8b48c"]}],
            "rows": [{"shape": "fence", "every": 16.0, "x": 17.2, "x_twin": 40.0, "stretch": 700.0, "share": 0.3}, {"shape": "pole", "every": 40.0, "x": 25.0, "side": 1.0, "same_way": true, "far": true, "stretch": 1500.0, "share": 0.35}],
            "sets": {
                "ranch": {"sites": [{"shape": "windpump", "often": 3.0, "x": [2.0, 20.0]}, {"shape": "shack", "often": 1.5}]},
                "juniper": {"props": [{"shape": "juniper", "n": 4.5, "x": [17.0, 90.0], "size": [0.8, 1.5], "tint": ["66744c", "5a6a48", "74805a"]}, {"shape": "boulders", "n": 0.35, "x": [30.0, 80.0], "size": [0.5, 0.9], "tint": STONE}]},
                "railway": {"rows": [{"shape": "track", "every": 20.0, "x": 64.0, "side": 1.0, "far": true}]}},
            "sites": [{"shape": "trailer_home", "often": 1.0, "turn": 25}, {"shape": "gas_old", "often": 1.2}, {"shape": "diner", "often": 0.5}, {"shape": "water_tank", "often": 0.5, "x": [6.0, 20.0]}]},
        "painted": {"name": "Painted desert", "ground": "a87a60", "shoulder": "8e8076", "soil": ["b48a70", "9c7a72", "bca280"], "rock": "a4645a", "rock2": "c8aa9a", "kind": [0.9, 0.1, 0.0, 0.0], "patch": 34.0,
            "sky_top": "2a5a9a", "sky_middle": "78a0c4", "sky_horizon": "d0c2b6", "fog": "c8b8ac", "fog_density": 0.001, "sun": "ffe6c8", "sun_energy": 1.0, "sun_high": 0.54, "shade": "98a8cc", "ambient": 0.38, "glow": 0.4,
            "cloud_light": "fff6ea", "cloud_dark": "a8a4b0", "clouds": ["streaks", 0.75], "horizon": ["mesas", 0.25, "f0e0e0"],
            "land": {"roll": [11.0, 80.0], "twin": 1.0, "walls": {"gap": [160.0, 380.0], "long": [80.0, 190.0], "high": [4.0, 8.0], "both": 0.3, "bank": 0.25, "steep": 1.3}},
            "road": {"asphalt": "766e66", "cracked": 0.55, "dusty": 0.6, "fresh": 0.55},
            "base": [
                {"shape": "sage", "n": 12.0, "x": [10.0, 60.0], "size": [0.5, 0.9], "thick": 50.0, "tint": SAGE},
                {"shape": "grass_dry", "n": 110.0, "x": [9.2, 20.0], "size": [0.5, 1.0], "verge": true, "thick": 22.0, "tint": STRAW},
                {"shape": "rocks", "n": 4.0, "x": [11.0, 60.0], "size": [0.5, 1.7], "sink": 0.1, "tint": ["a8685a", "b88a74", "8a5a54"]},
                {"shape": "butte", "n": 0.14, "x": [130.0, 300.0], "size": [0.4, 0.8], "far": true, "no_shade": true, "tint": ["e0b0a8", "d8b8a8"]},
                {"shape": "tumble", "n": 1.5, "x": [8.6, 18.0], "size": [0.7, 1.2], "verge": true, "tint": ["c8b48c"]}],
            "rows": [{"shape": "fence", "every": 16.0, "x": 17.2, "x_twin": 40.0, "stretch": 600.0, "share": 0.55}, {"shape": "pole", "every": 40.0, "x": 25.0, "side": 1.0, "same_way": true, "far": true, "stretch": 1500.0, "share": 0.3}],
            "sets": {
                "badlands": {"props": [{"shape": "boulders", "n": 0.8, "x": [24.0, 70.0], "size": [0.5, 1.1], "tint": ["b0786a", "a0707a"]}]},
                "stone_trees": {"props": [{"shape": "rocks", "n": 5.0, "x": [14.0, 40.0], "size": [0.6, 1.3], "clump": [2, 5, 4.0], "sink": 0.1, "tint": ["c09078", "8a4a40", "d0b090"]}]},
                "railway": {"rows": [{"shape": "track", "every": 20.0, "x": 64.0, "side": 1.0, "far": true}]}},
            "sites": [{"shape": "trading_post", "often": 0.5}, {"shape": "trailer_home", "often": 0.8, "turn": 25}, {"shape": "adobe_ruin", "often": 0.8}, {"shape": "gas_old", "often": 1.0}, {"shape": "motel", "often": 0.5}]},
        "red_rock": {"name": "Red rock", "ground": "b48262", "shoulder": "8e7a6a", "soil": ["b88360", "ac7050", "b49868"], "rock": "a44c30", "rock2": "c88660", "kind": [0.8, 0.2, 0.0, 0.0], "patch": 30.0,
            "sky_top": "22559a", "sky_middle": "6496c2", "sky_horizon": "ccc2b4", "fog": "c8b6a6", "fog_density": 0.0009, "sun": "ffe8cc", "sun_energy": 1.02, "sun_high": 0.56, "shade": "90a4cc", "ambient": 0.38, "glow": 0.4,
            "cloud_light": "fffaf2", "cloud_dark": "9ca4b4", "clouds": ["scattered", 0.85], "horizon": ["mesas", 0.1],
            "land": {"roll": [10.0, 110.0], "twin": 1.0, "walls": {"gap": [110.0, 300.0], "long": [90.0, 220.0], "high": [4.0, 12.0], "both": 0.4, "bank": 0.2, "steep": 0.5}},
            "road": {"asphalt": "726a62", "cracked": 0.5, "dusty": 0.55, "fresh": 0.6},
            "base": [
                {"shape": "sage", "n": 15.0, "x": [10.5, 70.0], "size": [0.6, 1.1], "thick": 60.0, "tint": SAGE},
                {"shape": "grass_dry", "n": 130.0, "x": [9.2, 20.0], "size": [0.5, 1.0], "verge": true, "thick": 22.0, "tint": STRAW},
                {"shape": "juniper", "n": 2.6, "x": [17.0, 120.0], "size": [0.7, 1.4], "thick": 110.0, "tint": ["66744c", "58684a", "74805a"]},
                {"shape": "rocks", "n": 4.0, "x": [11.5, 60.0], "size": [0.5, 1.9], "sink": 0.1, "tint": RED},
                {"shape": "mesa", "n": 0.2, "x": [165.0, 330.0], "size": [0.6, 1.2], "far": true, "no_shade": true, "tint": ["ffffff", "f0dcd0"]},
                {"shape": "butte", "n": 0.12, "x": [110.0, 260.0], "size": [0.5, 1.1], "far": true, "no_shade": true, "tint": ["ffffff", "f0dcd0"]}],
            "rows": [{"shape": "fence", "every": 16.0, "x": 17.2, "x_twin": 40.0, "stretch": 600.0, "share": 0.5}, {"shape": "pole", "every": 40.0, "x": 25.0, "side": 1.0, "same_way": true, "far": true, "stretch": 1500.0, "share": 0.3}],
            "sets": {
                "cliffs": {"sites": [{"shape": "cliff", "often": 5.0, "x": [10.0, 30.0], "clear": 0.0, "no_pad": true, "size": [0.7, 1.15]}], "props": [{"shape": "boulders", "n": 0.9, "x": [24.0, 70.0], "size": [0.5, 1.1], "tint": RED}]},
                "spires": {"props": [{"shape": "spires", "n": 0.45, "x": [60.0, 190.0], "size": [0.5, 1.0], "far": true, "no_shade": true, "tint": ["ffffff"]}, {"shape": "yucca", "n": 5.0, "x": [10.5, 40.0], "size": [0.6, 1.0], "tint": ["a8b088"]}]},
                "malpais": {"props": [{"shape": "lava", "n": 3.6, "x": [17.0, 70.0], "size": [0.6, 1.2], "tint": ["4a4240", "3c3636", "564a44"]}, {"shape": "snag", "n": 0.8, "x": [18.0, 60.0], "size": [0.5, 0.8], "tint": ["ffffff"]}]},
                "railway": {"rows": [{"shape": "track", "every": 20.0, "x": 64.0, "side": 1.0, "far": true}]}},
            "sites": [{"shape": "adobe_ruin", "often": 1.2}, {"shape": "gas_old", "often": 0.8}, {"shape": "trading_post", "often": 0.5}, {"shape": "motel", "often": 0.5}, {"shape": "diner", "often": 0.4}, {"shape": "water_tank", "often": 0.5, "x": [4.0, 20.0]}]},
            "desert": {"name": "Desert", "ground": "6f5a3c", "shoulder": "504f4a", "sky_top": "4a6c92", "sky_horizon": "b9a888",
                "fog": "b0a184", "fog_density": 0.0045, "sun": "fff0dc", "sun_energy": 0.95, "ambient": 0.45,
                "base": [
                    {"shape": "bush", "n": 14.0, "x": [11.0, 60.0], "size": [0.7, 1.5], "tint": ["4f5740", "5d6144"]},
                    {"shape": "rock", "n": 5.0, "x": [11.0, 60.0], "size": [0.8, 2.0], "tint": ["5c4d3a", "6a5540"]},
                    {"shape": "saguaro", "n": 3.5, "x": [12.0, 50.0], "size": [0.8, 1.3], "tint": ["ffffff"]},
                    {"shape": "mesa", "n": 1.0, "x": [190.0, 340.0], "size": [0.4, 0.8], "far": true, "tint": ["c8a890", "d8b8a0"]}]},
            "high_desert": {"name": "High desert", "ground": "6a4c38", "shoulder": "544a44", "sky_top": "3f6aa0", "sky_horizon": "b0a090",
                "fog": "a89884", "fog_density": 0.0038, "sun": "fff0dc", "sun_energy": 0.95, "ambient": 0.45,
                "base": [
                    {"shape": "bush", "n": 16.0, "x": [11.0, 60.0], "size": [0.6, 1.3], "tint": ["5a6050", "666a56", "707058"]},
                    {"shape": "rock", "n": 6.0, "x": [11.0, 60.0], "size": [0.8, 2.4], "tint": ["6a4630", "7a5238"]},
                    {"shape": "joshua", "n": 3.0, "x": [12.0, 55.0], "size": [0.8, 1.4], "tint": ["ffffff", "e0dccc"]},
                    {"shape": "spire", "n": 0.6, "x": [80.0, 180.0], "size": [0.7, 1.5], "far": true, "tint": ["8a4a30", "7a4028"]},
                    {"shape": "mesa", "n": 1.2, "x": [200.0, 340.0], "size": [0.4, 0.9], "far": true, "tint": ["d8c0b0", "e8d0c0"]}]},
            "woods": {"name": "Woods", "ground": "36502a", "shoulder": "44483a", "sky_top": "4a78a8", "sky_horizon": "a4b8bc",
                "fog": "9cb0ac", "fog_density": 0.0045, "sun": "f4f2dc", "sun_energy": 0.9, "ambient": 0.5,
                "base": [
                    {"shape": "tree", "n": 22.0, "x": [11.5, 70.0], "size": [0.8, 1.5], "lean": 0.03, "tint": ["c8c8c8", "b4c0a0", "c4b890", "a0a888"]},
                    {"shape": "pine", "n": 3.0, "x": [12.0, 60.0], "size": [0.8, 1.2], "tint": ["c8c8c8", "b0b8a8"]},
                    {"shape": "bush", "n": 8.0, "x": [11.0, 40.0], "size": [0.7, 1.5], "tint": ["34582c", "406434"]},
                    {"shape": "deadtree", "n": 2.0, "x": [11.0, 50.0], "size": [0.8, 1.3], "tint": ["ffffff"]},
                    {"shape": "guardrail", "n": 1.5, "x": [9.75, 9.75], "size": [1.0, 1.0], "turn": 0, "tint": ["ffffff"]},
                    {"shape": "treeline", "n": 1.7, "x": [95.0, 125.0], "size": [0.9, 1.2], "turn": 0, "far": true, "tint": ["2e4a28", "365230"]},
                    {"shape": "hill", "n": 0.9, "x": [150.0, 240.0], "size": [0.9, 1.6], "far": true, "tint": ["30502c", "385a34"]}]},
            "coast": {"name": "Coast", "ground": "6a6048", "shoulder": "5a574c", "sky_top": "2b6496", "sky_horizon": "86b0c0",
                "fog": "88a4ae", "fog_density": 0.0032, "sun": "fff6e0", "sun_energy": 1.0, "ambient": 0.5,
                "water": {"color": "1b4658", "side": -1, "from": 52.0},      # open water on that side, starting this far from the centre line
                "base": [
                    {"shape": "palm", "n": 7.0, "x": [11.0, 44.0], "size": [0.9, 1.3], "lean": 0.08, "tint": ["c8c8c8", "b4ac98"]},
                    {"shape": "bush", "n": 6.0, "x": [11.0, 46.0], "size": [0.6, 1.2], "tint": ["4a5634", "56603a"]},
                    {"shape": "dune", "n": 3.0, "x": [22.0, 46.0], "size": [0.7, 1.3], "tint": ["74684c", "6a5e44"]},
                    {"shape": "rock", "n": 1.5, "x": [11.0, 46.0], "size": [0.7, 1.5], "tint": ["8a8272"]},
                    {"shape": "guardrail", "n": 1.5, "x": [9.75, 9.75], "size": [1.0, 1.0], "turn": 0, "tint": ["ffffff"]}]},
            "city": {"name": "City", "ground": "4c4a46", "shoulder": "44433f", "sky_top": "5a5f66", "sky_horizon": "9a9486",
                "fog": "8e897c", "fog_density": 0.006, "sun": "e8dcc8", "sun_energy": 0.75, "ambient": 0.5,
                "base": [
                    {"shape": "block", "n": 2.6, "x": [26.0, 72.0], "size": [0.7, 1.4], "turn": 6, "tint": ["5a5a58", "4c4a48", "66605a"]},
                    {"shape": "ruin_tower", "n": 2.2, "x": [80.0, 190.0], "size": [0.5, 1.3], "turn": 20, "far": true, "tint": ["4a4c50", "55524e", "3e4044"]},
                    {"shape": "rubble", "n": 5.0, "x": [11.0, 30.0], "size": [0.8, 1.8], "tint": ["6a6862", "5a5650"]},
                    {"shape": "dead_car", "n": 2.5, "x": [10.8, 22.0], "size": [0.95, 1.1], "turn": 60, "tint": ["7a4a32", "5c5850", "8a7a5a", "4a5560", "6b3a2a"]},
                    {"shape": "pole", "n": 2.0, "x": [12.5, 13.5], "size": [0.9, 1.1], "side": 1, "lean": 0.25, "tint": ["ffffff"]},
                    {"shape": "billboard", "n": 0.6, "x": [17.0, 24.0], "size": [0.8, 1.1], "turn": 10, "lean": 0.08, "tint": ["ffffff", "d8d0c0"]},
                    {"shape": "deadtree", "n": 1.0, "x": [11.0, 40.0], "size": [0.7, 1.1], "tint": ["ffffff"]},
                    {"shape": "lamp", "n": 3.0, "x": [10.4, 10.4], "size": [1.0, 1.0], "face": true, "lean": 0.05, "tint": ["ffffff"]},
                    {"shape": "barrier", "n": 3.0, "x": [9.7, 9.7], "size": [1.0, 1.0], "turn": 3, "tint": ["ffffff", "d8d4c8"]}]},
            "farm": {"name": "Farm country", "ground": "444b24", "shoulder": "4a4a3a", "sky_top": "36608f", "sky_horizon": "8a9ca6",
                "fog": "8e9c9e", "fog_density": 0.0034, "sun": "fff4d6", "sun_energy": 0.95, "ambient": 0.5,
                "base": [
                    {"shape": "crops", "n": 5.0, "x": [17.0, 70.0], "size": [1.0, 1.6], "turn": 4, "tint": ["4c5a1e", "6c6426", "3c5020"]},
                    {"shape": "barn", "n": 0.35, "x": [30.0, 70.0], "size": [0.9, 1.2], "tint": ["ffffff", "d9c8b8"]},
                    {"shape": "silo", "n": 0.4, "x": [28.0, 70.0], "size": [0.9, 1.3], "tint": ["ffffff"]},
                    {"shape": "fence", "n": 3.0, "x": [11.2, 11.8], "size": [1.0, 1.0], "turn": 2, "lean": 0.05, "tint": ["ffffff"]},
                    {"shape": "bush", "n": 3.0, "x": [14.0, 60.0], "size": [2.2, 3.8], "tint": ["2c4a22", "345228"]},
                    {"shape": "water_tower", "n": 0.12, "x": [30.0, 70.0], "size": [0.9, 1.1], "tint": ["ffffff"]},
                    {"shape": "hill", "n": 0.8, "x": [120.0, 220.0], "size": [0.7, 1.3], "far": true, "tint": ["3a4a22", "424e26"]},
                    {"shape": "grain_elevator", "n": 0.1, "x": [36.0, 70.0], "size": [0.9, 1.1], "tint": ["ffffff"]},
                    {"shape": "turbine", "n": 0.25, "x": [90.0, 200.0], "size": [0.8, 1.1], "turn": 25, "far": true, "tint": ["ffffff"]}]},
            "forest": {"name": "Forest", "ground": "2a4228", "shoulder": "3e4638", "sky_top": "5b7488", "sky_horizon": "a9b8b4",
                "fog": "9fb0a8", "fog_density": 0.0055, "sun": "e6efe0", "sun_energy": 0.8, "ambient": 0.5,
                "base": [
                    {"shape": "pine", "n": 30.0, "x": [11.0, 70.0], "size": [0.8, 1.4], "lean": 0.03, "tint": ["c8c8c8", "b0b8a8", "a0aa98"]},
                    {"shape": "bush", "n": 6.0, "x": [11.0, 40.0], "size": [0.7, 1.4], "tint": ["2f5a2c", "3a6432"]},
                    {"shape": "rock", "n": 2.0, "x": [11.0, 40.0], "size": [0.8, 1.8], "tint": ["5a5c58"]},
                    {"shape": "deadtree", "n": 2.0, "x": [11.0, 50.0], "size": [0.8, 1.3], "tint": ["ffffff"]},
                    {"shape": "hill", "n": 1.0, "x": [110.0, 220.0], "size": [0.8, 1.5], "far": true, "tint": ["2c4a30", "34543a"]},
                    {"shape": "treeline", "n": 1.7, "x": [95.0, 125.0], "size": [0.9, 1.2], "turn": 0, "far": true, "tint": ["24402a", "2c4830"]}]},
            "mountain": {"name": "Mountains", "ground": "3b4036", "shoulder": "46484a", "sky_top": "244f8f", "sky_horizon": "8aa2c0",
                "fog": "8496ac", "fog_density": 0.003, "sun": "ffffff", "sun_energy": 0.95, "ambient": 0.5,
                "base": [
                    {"shape": "peak", "n": 0.9, "x": [130.0, 260.0], "size": [0.7, 1.4], "far": true, "tint": ["aab4c4", "9aa6b8"]},
                    {"shape": "pine", "n": 7.0, "x": [12.0, 60.0], "size": [0.7, 1.2], "tint": ["ffffff", "d4dcd0"]},
                    {"shape": "rock", "n": 8.0, "x": [12.5, 50.0], "size": [1.0, 3.0], "tint": ["4a4c4e", "56524e"]},
                    {"shape": "bush", "n": 4.0, "x": [11.0, 50.0], "size": [0.6, 1.2], "tint": ["55603f"]},
                    {"shape": "guardrail", "n": 3.0, "x": [9.75, 9.75], "size": [1.0, 1.0], "turn": 0, "tint": ["ffffff"]}]},
            "plains": {"name": "Plains", "ground": "62542b", "shoulder": "56503c", "sky_top": "406b9a", "sky_horizon": "a0a392",
                "fog": "a8a48e", "fog_density": 0.0032, "sun": "fff2cc", "sun_energy": 0.95, "ambient": 0.5,
                "base": [
                    {"shape": "grass", "n": 16.0, "x": [10.6, 40.0], "size": [0.8, 1.6], "tint": ["6e5f30", "665828", "786a38"]},
                    {"shape": "fence", "n": 3.0, "x": [11.2, 11.8], "size": [1.0, 1.0], "turn": 2, "lean": 0.05, "tint": ["ffffff"]},
                    {"shape": "windmill", "n": 0.5, "x": [18.0, 60.0], "size": [0.9, 1.2], "lean": 0.04, "tint": ["ffffff"]},
                    {"shape": "water_tower", "n": 0.1, "x": [30.0, 70.0], "size": [0.9, 1.1], "tint": ["ffffff"]},
                    {"shape": "bush", "n": 1.5, "x": [11.0, 50.0], "size": [0.7, 1.3], "tint": ["8a8a4a"]},
                    {"shape": "hill", "n": 0.7, "x": [130.0, 240.0], "size": [0.8, 1.4], "far": true, "tint": ["5a4e28", "544824"]},
                    {"shape": "pumpjack", "n": 0.35, "x": [20.0, 60.0], "size": [0.9, 1.2], "tint": ["ffffff"]},
                    {"shape": "turbine", "n": 0.3, "x": [90.0, 200.0], "size": [0.8, 1.1], "turn": 25, "far": true, "tint": ["ffffff"]}]},
            "swamp": {"name": "Swamp", "ground": "3a4526", "shoulder": "3c4030", "sky_top": "5f7060", "sky_horizon": "a0aa88",
                "fog": "8f9c78", "fog_density": 0.0065, "sun": "e9e6c0", "sun_energy": 0.8, "ambient": 0.5,
                "base": [
                    {"shape": "cypress", "n": 12.0, "x": [11.0, 55.0], "size": [0.8, 1.3], "lean": 0.04, "tint": ["ffffff", "d8dcc8"]},
                    {"shape": "pond", "n": 5.0, "x": [22.0, 70.0], "size": [8.0, 22.0], "tint": ["2f4a46", "34504a"]},
                    {"shape": "reeds", "n": 14.0, "x": [10.6, 40.0], "size": [0.8, 1.5], "tint": ["7a8a48", "8a9450"]},
                    {"shape": "deadtree", "n": 4.0, "x": [11.0, 50.0], "size": [0.8, 1.3], "tint": ["ffffff"]},
                    {"shape": "guardrail", "n": 1.5, "x": [9.75, 9.75], "size": [1.0, 1.0], "turn": 0, "tint": ["ffffff"]},
                    {"shape": "treeline", "n": 1.5, "x": [95.0, 125.0], "size": [0.9, 1.2], "turn": 0, "far": true, "tint": ["33402a", "3a4830"]}]}
    },
    # Older stand-in shapes, built from boxes and cones by scripts/run_shapes.gd (the part kinds are explained at the top of that file).
    "shapes": {
            "bush": [["ball", [0, 0.45, 0], [0.9, 0.6, 0.9], "ffffff"]],
            "rock": [["box", [0, 0.4, 0], [1.6, 1.0, 1.3], "ffffff", [0, 20, 8]], ["box", [0.9, 0.25, 0.3], [0.8, 0.6, 0.9], "dcdcdc", [6, -15, 0]]],
            "mesa": [["cyl", [0, 5.5, 0], [16.0, 12.0, 11.0], "ffffff"], ["cyl", [0, 11.6, 0], [12.4, 11.8, 1.2], "d2d2d2"]],
            "saguaro": [["cyl", [0, 2.75, 0], [0.32, 0.28, 5.5], "4f6a3a"],
                ["box", [0.6, 2.6, 0], [1.1, 0.3, 0.3], "4f6a3a"], ["cyl", [1.1, 3.4, 0], [0.2, 0.18, 1.6], "557240"],
                ["box", [-0.55, 3.4, 0], [1.0, 0.28, 0.28], "4f6a3a"], ["cyl", [-1.0, 4.05, 0], [0.19, 0.17, 1.3], "557240"]],
            "palm": [["cyl", [0, 4.0, 0], [0.24, 0.16, 8.0], "8a7355"],
                ["ring", 5, "y", [0, 7.7, 0], ["box", [1.5, 0, 0], [3.2, 0.08, 0.75], "4f7a3a", [0, 0, -24]]]],
            "pine": [["cyl", [0, 1.2, 0], [0.25, 0.22, 2.4], "5a4632"], ["cyl", [0, 4.2, 0], [2.4, 0.0, 5.0], "2f4f34"],
                ["cyl", [0, 6.8, 0], [1.8, 0.0, 4.0], "35593a"], ["cyl", [0, 9.0, 0], [1.1, 0.0, 3.0], "3b6340"]],
            "deadtree": [["cyl", [0, 3.0, 0], [0.3, 0.12, 6.0], "6b6258"], ["box", [0.8, 4.2, 0], [2.2, 0.14, 0.14], "6b6258", [0, 0, 35]],
                ["box", [-0.7, 5.0, 0.2], [1.8, 0.12, 0.12], "5f574e", [0, 0, -40]], ["box", [0.2, 5.6, -0.5], [1.2, 0.1, 0.1], "5f574e", [0, 70, 30]]],
            "cypress": [["cyl", [0, 2.5, 0], [0.9, 0.3, 5.0], "5e5446"], ["ball", [0, 6.2, 0], [3.2, 1.6, 3.2], "3f5a34"],
                ["ring", 3, "y", [0, 4.9, 0], ["box", [2.2, 0, 0], [0.15, 1.8, 0.5], "7d8a6a"]]],
            "reeds": [["box", [0.2, 0.8, 0], [0.1, 1.6, 0.1], "ffffff", [0, 0, -8]], ["box", [-0.2, 0.7, 0.1], [0.1, 1.4, 0.1], "eeeeee", [6, 0, 9]]],
            "grass": [["box", [0, 0.45, 0], [0.9, 0.9, 0.06], "ffffff"], ["box", [0, 0.45, 0], [0.06, 0.9, 0.9], "eeeeee"]],
            "pond": [["box", [0, -0.02, 0], [1.0, 0.06, 1.0], "ffffff"]],
            "dune": [["ball", [0, 0, 0], [9.0, 1.8, 7.0], "ffffff"]],
            "hill": [["ball", [0, 0, 0], [60.0, 14.0, 45.0], "ffffff"]],
            "peak": [["cyl", [0, 31.0, 0], [70.0, 0.0, 62.0], "5a5a5a"], ["cyl", [0, 51.5, 0], [24.5, 0.0, 21.5], "ffffff"]],
            "crops": [["box", [-4, 0.35, 0], [0.5, 0.7, 14.0], "ffffff"], ["box", [-2, 0.35, 0], [0.5, 0.7, 14.0], "f0f0f0"], ["box", [0, 0.35, 0], [0.5, 0.7, 14.0], "ffffff"],
                ["box", [2, 0.35, 0], [0.5, 0.7, 14.0], "f0f0f0"], ["box", [4, 0.35, 0], [0.5, 0.7, 14.0], "ffffff"]],
            "barn": [["box", [0, 2.5, 0], [9.0, 5.0, 12.0], "5a2018"], ["roof", [0, 6.5, 0], [9.6, 3.0, 12.4], "34343a"], ["box", [0, 1.8, 6.05], [3.0, 3.6, 0.2], "3a1410"]],
            "silo": [["cyl", [0, 4.5, 0], [1.8, 1.8, 9.0], "6e6c64"], ["cyl", [0, 9.8, 0], [1.9, 0.3, 1.6], "56544e"]],
            "water_tower": [["cyl", [0, 14.0, 0], [2.6, 2.6, 3.0], "6e6a60"], ["cyl", [0, 16.1, 0], [2.7, 0.3, 1.2], "56524a"],
                ["ring", 4, "y", [0, 6.25, 0], ["box", [2.0, 0, 0], [0.25, 12.5, 0.25], "6a665c", [0, 0, 4]]]],
            "windmill": [["cyl", [0, 4.5, 0], [0.5, 0.15, 9.0], "6a665c"],
                ["ring", 6, "z", [0, 9.3, 0.4], ["box", [0, 1.2, 0], [0.5, 2.0, 0.05], "9a968a"]], ["box", [0, 9.3, -0.9], [0.05, 0.7, 1.6], "8a867a"]],
            "fence": [["box", [0, 0.65, -6.0], [0.14, 1.3, 0.14], "6d5d4a"], ["box", [0, 0.65, 0], [0.14, 1.3, 0.14], "6d5d4a"], ["box", [0, 0.65, 6.0], [0.14, 1.3, 0.14], "6d5d4a"],
                ["box", [0, 1.1, 0], [0.06, 0.1, 16.0], "7a6a56"], ["box", [0, 0.6, 0], [0.06, 0.1, 16.0], "7a6a56"]],
            "pole": [["cyl", [0, 4.5, 0], [0.18, 0.14, 9.0], "4f4438"], ["box", [0, 8.3, 0], [2.4, 0.14, 0.14], "4f4438"], ["box", [0, 7.6, 0], [1.8, 0.12, 0.12], "4f4438"]],
            "billboard": [["cyl", [-3.0, 3.5, 0], [0.22, 0.2, 7.0], "55504a"], ["cyl", [3.0, 3.5, 0], [0.22, 0.2, 7.0], "55504a"],
                ["box", [0, 8.2, 0], [10.0, 4.2, 0.3], "9a9484"], ["box", [-2.0, 8.4, 0.18], [4.0, 2.4, 0.05], "7a4a34"], ["box", [2.6, 7.6, 0.18], [2.6, 1.2, 0.05], "4a6068"]],
            "dead_car": [["box", [0, 0.65, 0], [1.8, 0.7, 4.4], "ffffff"], ["box", [0, 1.3, 0.3], [1.6, 0.6, 2.1], "c8c8c8"], ["box", [0, 1.36, 0.3], [1.64, 0.34, 1.7], "30343a"],
                ["box", [0, 0.32, -1.4], [1.95, 0.64, 0.7], "1c1c1c"], ["box", [0, 0.32, 1.4], [1.95, 0.64, 0.7], "1c1c1c"]],
            "block": [["box", [0, 4.5, 0], [22.0, 9.0, 16.0], "b0b0b0"], ["box", [0, 6.0, 0], [22.2, 1.4, 16.2], "5e5e5e"], ["box", [5.0, 10.0, 0], [5.0, 2.0, 4.0], "8a8a8a"]],
            "ruin_tower": [["box", [0, 30.0, 0], [14.0, 60.0, 14.0], "b0b0b0"], ["box", [0, 12.0, 0], [14.3, 1.2, 14.3], "6a6a6a"], ["box", [0, 24.0, 0], [14.3, 1.2, 14.3], "6a6a6a"],
                ["box", [0, 36.0, 0], [14.3, 1.2, 14.3], "6a6a6a"], ["box", [0, 48.0, 0], [14.3, 1.2, 14.3], "6a6a6a"], ["box", [-3.0, 62.0, 2.0], [8.0, 8.0, 9.0], "a0a0a0", [0, 0, 6]]],
            "tree": [["cyl", [0, 1.6, 0], [0.3, 0.22, 3.2], "5a4a38"], ["ball", [0, 5.0, 0], [2.6, 2.2, 2.6], "3f6a30"], ["ball", [0.9, 6.3, 0.4], [1.8, 1.6, 1.8], "4a7636"]],
            "joshua": [["cyl", [0, 1.5, 0], [0.28, 0.2, 3.0], "6a5a44"], ["box", [0.5, 3.3, 0], [0.24, 1.4, 0.24], "6a5a44", [0, 0, -38]], ["box", [-0.45, 3.2, 0.1], [0.22, 1.2, 0.22], "6a5a44", [0, 0, 35]],
                ["box", [1.0, 4.0, 0], [0.8, 0.8, 0.8], "56683a", [20, 30, 15]], ["box", [-0.85, 3.8, 0.1], [0.7, 0.7, 0.7], "56683a", [10, 50, 25]], ["box", [0, 3.4, 0], [0.7, 0.7, 0.7], "607040", [30, 10, 40]]],
            "spire": [["cyl", [0, 11.0, 0], [3.5, 1.6, 22.0], "ffffff"], ["cyl", [0, 2.0, 0], [6.0, 3.6, 4.0], "e0e0e0"]],
            "treeline": [["box", [0, 4.5, 0], [6.0, 9.0, 120.0], "ffffff"], ["cyl", [0, 12.5, -50], [8.0, 0.0, 9.0], "f0f0f0"], ["cyl", [0, 13.0, -28], [9.0, 0.0, 10.0], "ffffff"],
                ["cyl", [0, 12.0, -8], [8.0, 0.0, 8.0], "ececec"], ["cyl", [0, 13.5, 14], [9.0, 0.0, 11.0], "ffffff"], ["cyl", [0, 12.5, 36], [8.0, 0.0, 9.0], "f0f0f0"], ["cyl", [0, 12.0, 54], [7.0, 0.0, 8.0], "ececec"]],
            "guardrail": [["box", [0, 0.4, -7.0], [0.12, 0.8, 0.12], "5a5c5e"], ["box", [0, 0.4, 0], [0.12, 0.8, 0.12], "5a5c5e"], ["box", [0, 0.4, 7.0], [0.12, 0.8, 0.12], "5a5c5e"], ["box", [-0.08, 0.62, 0], [0.08, 0.3, 16.0], "8a8c8e"]],
            "barrier": [["box", [0, 0.45, 0], [0.6, 0.9, 8.0], "7a7870"]],
            "lamp": [["cyl", [0, 5.0, 0], [0.16, 0.12, 10.0], "5a5c5e"], ["box", [-1.5, 9.9, 0], [3.0, 0.14, 0.14], "5a5c5e"], ["box", [-3.0, 9.8, 0], [1.0, 0.2, 0.5], "3a3c3e"]],
            "overpass": [["box", [0, 8.4, 0], [72.0, 1.3, 10.0], "7a7870"], ["box", [0, 9.5, 4.9], [72.0, 0.9, 0.3], "5e5c56"], ["box", [0, 9.5, -4.9], [72.0, 0.9, 0.3], "5e5c56"],
                ["box", [10.8, 3.9, 0], [1.4, 7.8, 6.0], "6a6860"], ["box", [-10.8, 3.9, 0], [1.4, 7.8, 6.0], "6a6860"], ["box", [38.0, 3.85, 0], [30.0, 7.7, 12.0], "4c4a44"], ["box", [-38.0, 3.85, 0], [30.0, 7.7, 12.0], "4c4a44"]],
            "semi": [["box", [0, 1.9, 4.2], [2.4, 2.6, 2.4], "ffffff"], ["box", [0.9, 2.3, -2.6], [2.5, 2.8, 10.0], "c0c0c0", [0, 14, 0]], ["box", [0, 0.5, 4.2], [2.5, 1.0, 1.0], "1c1c1c"],
                ["box", [1.6, 0.5, -5.6], [2.6, 1.0, 2.2], "1c1c1c", [0, 14, 0]], ["box", [0, 3.0, 4.6], [2.2, 0.9, 1.4], "30343a"]],
            "gas_station": [["box", [-5.0, 5.0, 0], [9.0, 0.6, 12.0], "7a3226"], ["box", [-5.0, 5.0, 0], [9.2, 0.25, 12.2], "b0aca0"],
                ["ring", 4, "y", [-5.0, 2.5, 0], ["box", [3.4, 0, 3.4], [0.35, 5.0, 0.35], "6a6860"]], ["box", [3.5, 1.9, 0], [7.0, 3.8, 11.0], "7a7468"], ["box", [-0.02, 1.5, 0], [0.1, 2.2, 5.0], "2a2c30"],
                ["box", [-5.0, 0.7, 0], [0.7, 1.4, 1.6], "5a2a20"], ["cyl", [-11.0, 4.5, 7.0], [0.2, 0.18, 9.0], "5a5c5e"], ["box", [-11.0, 8.6, 7.0], [0.3, 2.2, 3.2], "8a6a2a"]],
            "pumpjack": [["box", [0, 0.25, 0], [6.0, 0.5, 2.0], "3a3a3a"], ["box", [0.6, 2.6, 0], [0.35, 5.0, 0.35], "5a3220", [0, 0, 14]], ["box", [-0.6, 2.6, 0], [0.35, 5.0, 0.35], "5a3220", [0, 0, -14]],
                ["box", [0.4, 5.1, 0], [7.5, 0.5, 0.5], "2a2a2a", [0, 0, 12]], ["box", [4.0, 5.3, 0], [1.0, 2.4, 0.7], "2a2a2a", [0, 0, 12]], ["box", [-3.0, 3.6, 0], [1.6, 1.6, 0.9], "5a3220"]],
            "turbine": [["cyl", [0, 35.0, 0], [2.0, 1.0, 70.0], "9a9a96"], ["box", [0, 70.0, 0], [3.0, 3.0, 7.0], "8a8a86"],
                ["ring", 3, "z", [0, 70.0, 3.8], ["box", [0, 15.0, 0], [1.6, 30.0, 0.4], "a4a4a0"]]],
            "grain_elevator": [["box", [0, 13.0, 0], [9.0, 26.0, 9.0], "6a685e"], ["box", [0, 29.0, 0], [5.0, 6.0, 5.0], "5a584e"],
                ["cyl", [8.0, 10.0, 0], [3.5, 3.5, 20.0], "74726a"], ["cyl", [15.0, 10.0, 0], [3.5, 3.5, 20.0], "74726a"], ["cyl", [22.0, 10.0, 0], [3.5, 3.5, 20.0], "6c6a62"]],
            "rubble": [["box", [0, 0.3, 0], [1.6, 0.6, 1.2], "ffffff", [8, 25, 5]], ["box", [0.9, 0.2, 0.5], [1.0, 0.4, 0.8], "dcdcdc", [0, -30, 12]], ["box", [-0.6, 0.5, -0.3], [0.5, 1.0, 0.4], "c8c8c8", [20, 10, 30]]]
    }}
