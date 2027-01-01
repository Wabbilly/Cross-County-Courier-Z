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
#   weather {rain, snow, dust, mist: [chance that a trip has it, how strong]}
#   boards: which billboards stand here (pictures in the sheets ads_0 to ads_5)
#   land: roll [height, length of the hills, metres, how much of it lies low (0.25 if left out)], pond (the hollows are filled with water up to this height), twin (1 = the other half of the highway runs alongside), walls (cuts and banks: gap, long, high, steep, both, bank)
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
const LEAF := ["78894e", "6a7e46", "86925a", "727c46"]
const AUTUMN := ["b8683a", "c08a40", "8c8c48", "a05234", "c8a048", "949048"]
const FIR := ["566c4e", "4a6046", "627656"]
const PINES := ["64794e", "586e46", "728458"]
const MEADOW := ["7c8a4c", "6e7e44", "8a9454"]
const CARS := ["8a4a34", "6f7a80", "a89868", "5a6a5c", "7c3428", "b0aa98", "4a4c50", "c0b8a4"]
const BURNT := ["3a322c", "2e2a28", "4a382c"]

const WRECKS := [      # (wreck: there is more of it where the danger is higher)
    {"shape": "dead_car", "wreck": true, "n": 0.9, "x": [10.8, 14.5], "size": [0.97, 1.05], "turn": 35, "sink": 0.02, "tint": CARS},
    {"shape": "dead_car", "wreck": true, "n": 0.35, "x": [10.8, 15.0], "size": [0.97, 1.05], "tint": BURNT},
    {"shape": "litter", "n": 5.0, "x": [7.9, 14.0], "size": [0.8, 1.2], "verge": true, "tint": ["ffffff", "d8d0c0"]}]

static func _static_init() -> void: SceneryJersey.add_to(DATA)      # (southern New Jersey has a file of its own)

static var DATA := {
    "states": {      # what a state looks like where data/world.json says nothing ("biomes" of a road); every state not listed gets "fallback"
        "desert": ["AZ"], "high_desert": ["NV", "UT", "ID"], "grassland": ["NM"], "coast": ["CA"], "florida": ["FL"], "suburbs": ["NJ", "CT", "RI", "DE", "MD", "DC", "MA"],
        "forest": ["WA", "OR"], "north": ["NH", "VT", "ME", "NY"], "northwoods": ["MN", "WI", "MI"], "woods": ["AR", "TN", "KY", "VA", "PA"], "pines": ["NC", "SC", "GA", "AL", "MS"], "smoky": ["WV"],
        "mountain": ["CO"], "bigsky": ["MT"], "high_plains": ["WY"], "scrub": ["TX"], "plains": ["OK", "KS", "NE", "SD", "ND"], "rust": ["OH"], "swamp": ["LA"]},
    "fallback": "farm",
    # round a big town ("metro" miles in data/world.json): the look of its middle, the look of its edge, and what share of those miles is middle
    "metro_looks": {"other": ["city", "suburbs"], "LAX": ["sunbelt", "sunbelt"], "SAN": ["sunbelt", "sunbelt"], "PHX": ["sunbelt", "sunbelt"], "LAS": ["strip", "sunbelt"], "SAC": ["sunbelt", "valley"], "SAT": ["sunbelt", "sunbelt"], "AUS": ["sunbelt", "suburbs"],
        "MIA": ["sunbelt", "florida"], "ORL": ["sunbelt", "florida"], "HOU": ["city", "petro"], "MSY": ["city", "swamp"], "SLC": ["city", "suburbs"], "DTW": ["city", "rust"], "CLE": ["city", "rust"], "PIT": ["city", "rust"], "CHI": ["city", "rust"]},
    "metro_middle": 0.55,
    "blend_metres": 90.0,        # a change of look is spread over this much road, centred on the line (about 3 seconds at full speed)
    "sky_steps": 12,             # the sky is repainted this many times during a change (ground, fog and sun change smoothly)
    "see_ahead": 700.0,          # metres of land, towers and buildings kept built ahead of the car (the haze hides where it ends)
    "haze_end": 12.0,            # the haze is complete this many metres before that
    "haze_at": 300.0,            # and this far off it is as thick as the look's fog_density says
    "see_ahead_near": 400.0,     # the same for bushes, trees and wrecks
    "see_ahead_verge": 130.0,    # and for the small things at the road's edge
    "see_behind": 40.0,
    "land_behind": 100.0,        # the land itself goes on further back: the gunner looks behind the car, and it must not end before what stands on it (keep_behind)
    "keep_behind": 70.0,         # what has been passed stays standing this far back (the gunner's view and the mirror look back)
    "mirror_from": 1.6,      # metres: anything lower is left out of the driver's mirror (too small to see there)
    "thin_from": 120.0,          # heavy models are drawn in their simple version beyond this ...
    "swap": [106.0, 134.0],      # ... and change over between these two distances, both drawn, one melting into the other
    "rise": [45.0, 110.0, 30.0], # over how many metres things come up out of the ground at the end of their layer: at the road's edge, near, far (there the haze hides it)
    # Big things reach into the ground: a skirt of this share of their height (metres at most), for whatever is taller than "from". Not what stands on the road's own level.
    "skirt": {"share": 0.1, "most": 5.0, "from": 12.0, "never": ["overpass", "truss", "arch", "suspension", "deck", "legs", "deck_twin", "pylon", "pole"]},
    # Tall far things (taller than that): only their foot is in the haze of the land, up to "clear" metres, and they dissolve this many metres before the land ends.
    "clear": 16.0, "dissolve": [150.0, 15.0],
    "seat": [2.5, 8.0],          # things wider than this (half their size, metres) are put on the lowest ground under them, looked up every so many metres
    "drape": ["grove", "pinewall"],      # walls of trees, 60 m long: every corner of them is laid on the ground by itself
    "drape_down": [1.0, 4.0],    # and so many metres into it: at least, and at most where the ground dips between two corners. Deeper, or steeper than "drape_steep" (metres up for each across), that piece is left out
    "drape_steep": 1.5,
    "low": {"cliff": 0.3},       # these stand no higher than this over the lowest ground along their front (what lies at a cliff's foot would hang in the air), and not all of their lower edge is level:
    "uneven": {"cliff": 0.9},    # so far up from its lowest corner it still is the foot, and goes down with the skirt
    "bury": 0.25,                # where that would take them down by more than this share of their height, they are left out
    "most_triangles": 70000,    # nor more triangles than this, all models together (also checked)
    "most_drawn": 36,            # no more models than this are ever in view at once (the trip test checks it)
    "level_rows": ["orchard", "vines", "corn", "wheat_field", "houses", "rowhouses", "soundwall", "palm_fan", "palm"],      # rows of these are left out where the land is not level
    "row": 8.0,                  # the land is laid in rows this far apart
    "places": 4.0,               # places kept ready for a kind of thing: as many as there are on average, and so many times more what the dice can swing. Too few, and one that is still in sight gives its place away
    "set_long": [230.0, 420.0],  # metres of road that one prop set lasts
    "site_gap": [90.0, 210.0],   # metres between two big things
    "tier_wreckage": 0.45,       # how much more wreckage each danger tier brings
    "relief": 2.2, "white": 2.6, "exposure": 1.0,
    "off_road": [7.6, 9.8],      # nothing solid beside the road comes closer to its middle than this: flat things (litter), and all others, rails and lamps too. The asphalt ends at 7.4, the car can use half of the gravel, and beside a car in the outer lane a raider's truck needs the rest (CFG.raiders.squeeze)
    "apart": ["dead_car", "tractor_old", "rocks", "boulders", "lava", "bales", "drums", "turbine", "billboard", "billboard_old"],      # these never stand in one another, nor in a big thing. A rail, a fence or a lamp gives way to them
    "buildings": ["houses", "rowhouses", "midrise", "towers", "casino_back"],      # nor do these, and no wall or fence runs through one
    "railway": ["track", "boxcar", "hopper"],      # and this has no gaps
    "shades": 800, "shade_dark": 0.42, "shade_boxy": ["dead_car", "bus", "semi", "rig_over", "car_pile", "tank"], "shade_boxy_dark": 0.82,      # the soft dark patches under things: at most 667 of them are needed at once, in the whole country
    # rain, snow, dust and mist: how many squares of each there are at most, how many metres a shower lasts, how much of it is left in a lull;
    # what rain does to the road, the haze and the sun (shares)
    "air": {"drops": 1100, "dust": 60, "mist": 30, "shower": 420.0, "lull": 0.45, "wets": 0.9, "haze": 0.35, "dims": 0.14},
    # the hour of a trip: [how often, how much lower the sun stands, how much warmer the light, what it turns towards]. Never dark: the dead and the signs have to be seen.
    "hours": [{"name": "day", "often": 0.62, "sun": 1.0, "warm": 0.0, "tone": "ffffff"}, {"name": "late", "often": 0.25, "sun": 0.62, "warm": 0.3, "tone": "ffc890"}, {"name": "early", "often": 0.13, "sun": 0.7, "warm": 0.2, "tone": "ffd8c8"}],
    "tint_jitter": 0.08,         # each prop's colour is nudged lighter or darker by up to this share
    # the sun's shadows from behind the car and from inside it: how many metres from the lens they end (behind: as far as zombies throw one, CFG.zombies.shadow_far), and how far
    # they are held off what throws them (Godot's normal bias: with less, flat panels like the hood and the roof draw rings of shadow on themselves; with more, the sun
    # leaks into the cabin). off: Godot's plain bias. fade: from this share of the way on they fade. near: this close to the car's middle the lens is inside
    "sun_shadow": {"behind": [50.0, 5.0], "inside": [28.0, 2.0], "off": 0.1, "fade": 0.9, "near": 5.0},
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
        {"shape": "gas_burnt", "often": 0.5, "wreck": true},
        {"shape": "bus", "often": 0.5, "verge": true, "x": [13.4, 14.6], "turn": 40, "wreck": true, "tint": ["d8a838", "c8b48c", "9aa4a0"]},
        {"shape": "pole_down", "often": 0.5, "verge": true, "x": [14.6, 15.4], "turn": 8, "wreck": true},
        {"shape": "camp", "often": 0.2, "x": [1.0, 5.0], "wreck": true}, {"shape": "chopper", "often": 0.14, "x": [1.0, 6.0], "any_turn": true, "wreck": true, "tint": ["7c7c5c", "a8a090"]}, {"shape": "tank", "often": 0.14, "verge": true, "x": [13.5, 14.5], "turn": 50, "wreck": true, "tint": ["8c8a68", "a09878"]}],
    # what a bridge is built of, piece by piece: the half on the gun side, and the same turned round (halves); beside = the other roadway's own; only = for rivers with that "over"
    "bridge": [
        {"shape": "deck", "every": 8.0, "halves": true},
        {"shape": "legs", "every": 24.0, "halves": true},
        {"shape": "deck_twin", "every": 8.0, "beside": true},
        {"shape": "legs", "every": 24.0, "halves": true, "beside": true, "wide": 0.45},
        {"shape": "truss", "every": 16.0, "only": true}, {"shape": "arch", "every": 0.0, "only": true}, {"shape": "suspension", "every": 0.0, "only": true}],
    "creeks": [420.0, 1300.0],   # metres between small rivers without a name, where a look does not say otherwise ("creeks" in "land"; [] = none)
    "creek": {"half": [9.0, 22.0], "deep": [5.5, 8.0]},
    "overpass": [520.0, 1500.0],  # metres between roads crossing over the highway, the same way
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
        "train": {"parts": [{"shape": "locomotive", "middle": 52.0, "face": false, "lift": 0.0, "clear": 2.0}, {"shape": "boxcar", "middle": 52.0, "along": 18.0, "face": false, "clear": 1.0, "tint": ["8a4e3a"]}, {"shape": "hopper", "middle": 52.0, "along": 34.0, "face": false, "clear": 1.0, "tint": ["7a7470"]}, {"shape": "boxcar", "middle": 53.0, "along": 51.0, "face": false, "turn": 9, "clear": 1.0, "tint": ["6c7264"]}, {"shape": "hopper", "middle": 56.0, "along": 69.0, "face": false, "turn": 24, "clear": 1.0, "tint": ["8a6a54"]}]},
        # what is left of the end of the world
        "plane_crash": {"parts": [{"shape": "airliner", "x": [3.0, 6.0], "turn": 8, "face": false, "clear": 8.0}, {"shape": "camp", "side": -1.0, "x": [2.0, 5.0], "clear": 4.0}]},
        "boneyard": {"parts": [{"shape": "airliner", "x": [4.0, 6.0], "turn": 6, "face": false, "clear": 4.0}, {"shape": "airliner", "along": 78.0, "x": [14.0, 18.0], "turn": 20, "face": false, "clear": 4.0}, {"shape": "chopper", "along": -48.0, "x": [2.0, 5.0], "any_turn": true, "clear": 3.0, "tint": ["8a8a6a"]}, {"shape": "chopper", "along": -70.0, "x": [2.0, 8.0], "any_turn": true, "clear": 3.0, "tint": ["9a8a6c"]}]},
        "last_stand": {"parts": [{"shape": "checkpoint", "verge": true, "x": [13.5, 14.5], "turn": 4, "clear": 3.0}, {"shape": "tank", "along": 24.0, "verge": true, "x": [13.5, 14.5], "turn": 50, "clear": 3.0, "tint": ["8c8a68"]}, {"shape": "tank", "along": 10.0, "side": -1.0, "verge": true, "x": [13.5, 14.5], "turn": 50, "clear": 3.0, "tint": ["8c8a68"]}, {"shape": "chopper", "along": -34.0, "x": [1.0, 4.0], "any_turn": true, "clear": 3.0, "tint": ["7c7c5c"]}, {"shape": "camp", "along": 66.0, "x": [2.0, 4.0], "clear": 3.0}]},
        "camp": {"parts": [{"shape": "camp", "x": [1.0, 4.0], "clear": 4.0}, {"shape": "bus", "along": -32.0, "verge": true, "x": [13.4, 14.6], "turn": 40, "clear": 3.0, "tint": ["d8a838"]}, {"shape": "bus", "along": 34.0, "verge": true, "x": [13.4, 14.6], "turn": 25, "clear": 3.0, "tint": ["d8a838"]}]},
        "pileup": {"parts": [{"shape": "rig_over", "verge": true, "x": [14.6, 15.4], "turn": 12, "clear": 2.0, "tint": ["c8c4b8"]}, {"shape": "semi", "along": 25.0, "verge": true, "x": [13.8, 14.6], "turn": 24, "clear": 2.0, "tint": ["a86a4a"]}, {"shape": "car_pile", "along": -20.0, "verge": true, "x": [13.4, 14.4], "turn": 14, "clear": 2.0}, {"shape": "car_pile", "along": 12.0, "side": -1.0, "verge": true, "x": [13.4, 14.4], "turn": 14, "clear": 2.0}, {"shape": "bus", "along": -14.0, "side": -1.0, "verge": true, "x": [13.6, 14.4], "turn": 40, "clear": 2.0, "tint": ["d8a838"]}]},
        "helicopter": {"parts": [{"shape": "chopper", "x": [1.0, 4.0], "any_turn": true, "clear": 5.0, "tint": ["7c7c5c"]}]},
        "burnt_motel": {"parts": [{"shape": "motel", "x": [0.0, 2.0], "clear": 10.0, "tint": ["4a4440"]}, {"shape": "gas_burnt", "side": -1.0, "x": [0.0, 4.0], "clear": 6.0}]},
        # what people built
        "ghost_town": {"parts": [{"shape": "church", "x": [4.0, 8.0], "clear": 3.0}, {"shape": "shack", "along": -26.0, "x": [1.0, 4.0], "clear": 3.0, "turn": 12}, {"shape": "shack", "along": 24.0, "x": [2.0, 6.0], "clear": 3.0, "turn": 12}, {"shape": "adobe_ruin", "along": 42.0, "x": [1.0, 5.0], "clear": 3.0}, {"shape": "water_tank", "along": -44.0, "x": [4.0, 8.0], "clear": 3.0}, {"shape": "headframe", "along": 8.0, "side": -1.0, "x": [10.0, 20.0], "clear": 3.0}]},
        "mine": {"parts": [{"shape": "headframe", "x": [4.0, 10.0], "clear": 6.0}, {"shape": "shack", "along": -30.0, "x": [1.0, 4.0], "clear": 3.0}]},
        "casino_row": {"parts": [{"shape": "casino", "x": [3.0, 5.0], "clear": 4.0}, {"shape": "casino", "along": 72.0, "x": [10.0, 16.0], "clear": 4.0}, {"shape": "casino", "along": 30.0, "side": -1.0, "x": [4.0, 8.0], "clear": 4.0}, {"shape": "motel", "along": -56.0, "x": [1.0, 3.0], "clear": 4.0}]},
        "refineries": {"parts": [{"shape": "refinery", "x": [2.0, 4.0], "clear": 2.0}, {"shape": "refinery", "along": 112.0, "x": [8.0, 12.0], "clear": 2.0, "tint": ["d8c8b0"]}, {"shape": "refinery", "along": 50.0, "side": -1.0, "x": [4.0, 8.0], "clear": 2.0}, {"shape": "stack", "along": -70.0, "x": [30.0, 40.0], "clear": 2.0}]},
        "power_plant": {"parts": [{"shape": "cooling", "x": [34.0, 40.0], "clear": 2.0}, {"shape": "cooling", "along": 52.0, "x": [40.0, 46.0], "clear": 2.0}, {"shape": "stack", "along": 92.0, "x": [40.0, 44.0], "clear": 2.0}, {"shape": "coal", "along": 22.0, "x": [2.0, 6.0], "clear": 2.0}]},
        "steelworks": {"parts": [{"shape": "furnace", "x": [3.0, 6.0], "clear": 2.0}, {"shape": "furnace", "along": 66.0, "x": [8.0, 12.0], "clear": 2.0}, {"shape": "factory", "along": -60.0, "x": [2.0, 4.0], "clear": 2.0}, {"shape": "stack", "along": 34.0, "x": [40.0, 46.0], "clear": 1.0}, {"shape": "coal", "along": 20.0, "side": -1.0, "x": [2.0, 5.0], "clear": 2.0}, {"shape": "warehouse", "along": -20.0, "side": -1.0, "x": [2.0, 5.0], "clear": 2.0}]},
        "grain_town": {"parts": [{"shape": "elevator", "x": [16.0, 20.0], "clear": 3.0}, {"shape": "elevator", "along": 40.0, "x": [18.0, 22.0], "clear": 3.0, "tint": ["e8dcc4"]}, {"shape": "tower_water", "along": -34.0, "x": [10.0, 16.0], "clear": 3.0}, {"shape": "church", "along": -10.0, "side": -1.0, "x": [2.0, 6.0], "clear": 3.0}, {"shape": "farmhouse", "along": 20.0, "side": -1.0, "x": [2.0, 6.0], "clear": 3.0}]},
        "oil_town": {"parts": [{"shape": "oil_tanks", "x": [1.0, 3.0], "clear": 3.0}, {"shape": "pumpjack", "along": -22.0, "x": [2.0, 6.0], "clear": 3.0}, {"shape": "pumpjack", "along": 24.0, "x": [4.0, 8.0], "clear": 3.0}, {"shape": "pumpjack", "along": 42.0, "x": [2.0, 10.0], "clear": 3.0}, {"shape": "pumpjack", "along": 6.0, "side": -1.0, "x": [2.0, 10.0], "clear": 3.0}, {"shape": "oil_tanks", "along": 34.0, "side": -1.0, "x": [2.0, 10.0], "clear": 3.0}]},
        "wind_farm": {"parts": [{"shape": "turbine", "middle": 62.0, "clear": 0.0, "turn": 12}, {"shape": "turbine", "along": 80.0, "middle": 88.0, "clear": 0.0, "turn": 12}, {"shape": "turbine", "along": 160.0, "middle": 64.0, "clear": 0.0, "turn": 12}, {"shape": "turbine", "along": 40.0, "side": -1.0, "middle": 92.0, "clear": 0.0, "turn": 12}, {"shape": "turbine", "along": 120.0, "side": -1.0, "middle": 96.0, "clear": 0.0, "turn": 12}]},
        "fishing_camp": {"parts": [{"shape": "beach_house", "x": [2.0, 5.0], "clear": 3.0, "tint": ["a8c0b8"]}, {"shape": "beach_house", "along": 18.0, "x": [3.0, 7.0], "clear": 3.0, "tint": ["d8c8a8"]}, {"shape": "boat", "along": -20.0, "x": [1.0, 4.0], "any_turn": true, "clear": 3.0}, {"shape": "boat", "along": 36.0, "x": [1.0, 4.0], "any_turn": true, "clear": 3.0}]},
        "ski_town": {"parts": [{"shape": "chalet", "x": [1.0, 4.0], "clear": 3.0}, {"shape": "chalet", "along": 20.0, "x": [5.0, 9.0], "clear": 3.0}, {"shape": "chalet", "along": -19.0, "x": [4.0, 8.0], "clear": 3.0}, {"shape": "motel", "along": 52.0, "x": [2.0, 4.0], "clear": 3.0}]},
        "lumber_mill": {"parts": [{"shape": "logs", "x": [1.0, 3.0], "clear": 2.0}, {"shape": "logs", "along": 16.0, "x": [2.0, 5.0], "clear": 2.0}, {"shape": "logs", "along": -16.0, "x": [2.0, 5.0], "clear": 2.0}, {"shape": "warehouse", "along": 40.0, "x": [3.0, 6.0], "clear": 3.0}, {"shape": "stack", "along": 58.0, "x": [20.0, 24.0], "clear": 2.0, "size": [0.6, 0.6]}]},
        "church": {"parts": [{"shape": "church", "x": [1.0, 4.0], "clear": 10.0}]},
        "gas_station": {"parts": [{"shape": "gas_old", "x": [0.0, 2.0], "clear": 10.0}]}},
    # A small town round a depot or an exit: things on both sides of the road, spread over "along" metres before it. By look; "other" for the rest.
    "towns": {"along": [-250.0, 60.0],
        "other": ["tower_water", "church", "houses", "stripmall", "houses", "gas_old", "motel", "houses", "diner"],
        "west": ["water_tank", "motel", "gas_old", "trailer_home", "diner", "adobe_ruin", "trading_post", "trailer_home"],
        "farm": ["elevator", "tower_water", "church", "farmhouse", "houses", "silo", "gas_old", "houses", "stripmall"],
        "works": ["factory", "stack", "warehouse", "rowhouses", "tower_water", "houses", "stripmall", "gas_old"],
        "mountain": ["chalet", "motel", "chalet", "gas_old", "church", "logs", "chalet", "diner"],
        "kinds": {"west": ["desert", "mojave", "high_desert", "red_rock", "painted", "grassland", "scrub", "badlands", "dry_lake", "high_plains"], "farm": ["farm", "plains", "valley", "bigsky"], "works": ["rust", "petro"], "mountain": ["mountain", "high_pass", "ponderosa", "forest", "northwoods"]},
        "exit": ["gas_old", "motel", "diner", "stripmall", "houses", "church"], "exit_things": 2},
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
        "grassland": {"name": "High grassland", "ground": "a08c63", "shoulder": "8e8474", "soil": ["a79267", "94835b", "af8865"], "rock": "9a7a5a", "rock2": "b4906a", "kind": [0.4, 0.6, 0.0, 0.0], "patch": 40.0,
            "sky_top": "2b5d9e", "sky_middle": "74a0c6", "sky_horizon": "ccc6b8", "fog": "c4bcaa", "fog_density": 0.0009, "sun": "ffebd0", "sun_energy": 1.0, "sun_high": 0.6, "shade": "94aacc", "ambient": 0.38, "glow": 0.35,
            "cloud_light": "fffaf0", "cloud_dark": "a0a6b0", "clouds": ["scattered", 0.7], "horizon": ["mesas", 0.45, "e8dcd0"],
            "weather": {"dust": [0.4, 0.5]},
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
            "weather": {"dust": [0.5, 0.6]},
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
            "weather": {"dust": [0.35, 0.5]},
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
        # ---------- the dry west
        "desert": {"name": "Saguaro desert", "ground": "a58b6a", "shoulder": "948474", "soil": ["a98f6e", "9a8062", "b39c7d"], "rock": "80604c", "rock2": "9c7658", "kind": [0.68, 0.05, 0.0, 0.27], "patch": 28.0, "river": "5c7064", "boards": [0, 2, 3, 5, 6, 10],
            "sky_top": "2762a6", "sky_middle": "78a6ca", "sky_horizon": "d6ccb6", "fog": "cabca4", "fog_density": 0.001, "sun": "ffeccc", "sun_energy": 1.04, "sun_high": 0.64, "shade": "98aed0", "ambient": 0.4, "glow": 0.4,
            "cloud_light": "fffaf0", "cloud_dark": "a8a8b4", "clouds": ["streaks", 0.55], "horizon": ["range", 0.2, "f0dccc"],
            "weather": {"dust": [0.5, 0.6]},
            "land": {"roll": [8.0, 110.0], "twin": 1.0, "walls": {"gap": [260.0, 620.0], "long": [70.0, 170.0], "high": [3.0, 8.0], "both": 0.3, "bank": 0.3, "steep": 0.7}},
            "road": {"asphalt": "76706a", "cracked": 0.45, "dusty": 0.5, "fresh": 0.65},
            "base": [
                {"shape": "saguaro", "n": 2.0, "x": [16.5, 90.0], "size": [0.75, 1.3], "thick": 120.0, "tint": ["ffffff", "e8ecd8"]},
                {"shape": "creosote", "n": 15.0, "x": [10.5, 80.0], "size": [0.7, 1.3], "thick": 70.0, "tint": ["8c9660", "7e8a56", "98a06c"]},
                {"shape": "sapling", "n": 1.6, "x": [17.0, 70.0], "size": [0.5, 0.85], "tint": ["a0a458", "8e9850"]},
                {"shape": "ocotillo", "n": 1.0, "x": [14.0, 60.0], "size": [0.8, 1.4], "tint": ["a08a64", "b08a60"]},
                {"shape": "rocks", "n": 3.0, "x": [11.0, 55.0], "size": [0.5, 1.6], "sink": 0.1, "tint": ["9c7658", "8a6850", "b08a68"]},
                {"shape": "grass_dry", "n": 60.0, "x": [9.2, 18.0], "size": [0.5, 0.9], "verge": true, "thick": 22.0, "tint": STRAW}],
            "rows": [{"shape": "pole", "every": 40.0, "x": 25.0, "side": 1.0, "same_way": true, "far": true, "stretch": 1500.0, "share": 0.45}, {"shape": "fence", "every": 16.0, "x": 17.4, "x_twin": 40.0, "stretch": 600.0, "share": 0.55}],
            "sets": {
                "cactus": {"props": [{"shape": "saguaro", "n": 3.6, "x": [16.5, 110.0], "size": [0.8, 1.4], "tint": ["ffffff", "e8ecd8"]}, {"shape": "yucca", "n": 3.0, "x": [11.0, 50.0], "size": [0.6, 1.0], "tint": ["a0a878"]}]},
                "wash": {"props": [{"shape": "sapling", "n": 5.0, "x": [17.0, 70.0], "size": [0.6, 1.0], "clump": [1, 3, 5.0], "tint": ["9ca054", "84904c", "b0ac64"]}, {"shape": "boulders", "n": 0.5, "x": [26.0, 70.0], "size": [0.5, 1.0], "tint": ["9c7658", "8a6850"]}]},
                "ranch": {"sites": [{"shape": "windpump", "often": 2.0, "x": [2.0, 18.0]}, {"shape": "shack", "often": 1.5}, {"shape": "adobe_ruin", "often": 1.5}]}},
            "sites": [{"shape": "trailer_home", "often": 1.2, "turn": 25}, {"shape": "gas_old", "often": 0.9}, {"shape": "motel", "often": 0.6}, {"shape": "diner", "often": 0.4}, {"shape": "adobe_ruin", "often": 0.6}, {"shape": "water_tank", "often": 0.4, "x": [4.0, 18.0]}]},
        "mojave": {"name": "Mojave", "ground": "a29277", "shoulder": "9a8e7c", "soil": ["a6967b", "97866e", "b4a78f"], "rock": "6e5a50", "rock2": "8c7262", "kind": [0.72, 0.0, 0.0, 0.28], "patch": 36.0, "river": "4c6a6c", "boards": [0, 2, 3, 4, 6, 6, 8, 11],
            "sky_top": "1f5aa4", "sky_middle": "6c9ecb", "sky_horizon": "d8cfbc", "fog": "cfc2ac", "fog_density": 0.0008, "sun": "fff0d4", "sun_energy": 1.06, "sun_high": 0.6, "shade": "96acd2", "ambient": 0.4, "glow": 0.5,
            "cloud_light": "ffffff", "cloud_dark": "b0b0bc", "clouds": ["streaks", 0.35], "horizon": ["range", 0.1, "e8d0c8"],
            "weather": {"dust": [0.6, 0.8]},
            "land": {"roll": [7.0, 170.0], "twin": 1.0, "creeks": [], "walls": {"gap": [280.0, 700.0], "long": [80.0, 190.0], "high": [4.0, 10.0], "both": 0.35, "bank": 0.3, "steep": 0.75}},
            "road": {"asphalt": "7c766e", "cracked": 0.5, "dusty": 0.65, "fresh": 0.55},
            "base": [
                {"shape": "joshua", "n": 2.6, "x": [16.5, 130.0], "size": [0.7, 1.4], "thick": 170.0, "tint": ["8c9468", "7e8a5e", "9c9c72"]},
                {"shape": "creosote", "n": 17.0, "x": [10.2, 80.0], "size": [0.6, 1.1], "thick": 90.0, "tint": ["868a58", "949466", "787e50"]},
                {"shape": "yucca", "n": 2.0, "x": [11.0, 60.0], "size": [0.5, 0.9], "tint": ["9ca078"]},
                {"shape": "rocks", "n": 3.5, "x": [11.0, 60.0], "size": [0.5, 1.6], "sink": 0.1, "tint": ["806a5c", "947c68", "6c5a50"]},
                {"shape": "grass_dry", "n": 45.0, "x": [9.2, 18.0], "size": [0.5, 0.9], "verge": true, "thick": 26.0, "tint": STRAW},
                {"shape": "tumble", "n": 2.0, "x": [8.6, 20.0], "size": [0.7, 1.3], "verge": true, "tint": ["c8b48c", "b8a078"]}],
            "rows": [{"shape": "pole", "every": 40.0, "x": 25.0, "side": 1.0, "same_way": true, "far": true, "stretch": 1500.0, "share": 0.5}, {"shape": "pylon", "every": 90.0, "x": 88.0, "side": -1.0, "same_way": true, "far": true, "stretch": 2600.0, "share": 0.5}],
            "sets": {
                "joshua": {"props": [{"shape": "joshua", "n": 4.5, "x": [16.5, 120.0], "size": [0.8, 1.5], "tint": ["8c9468", "7e8a5e"]}]},
                "cinders": {"props": [{"shape": "lava", "n": 2.6, "x": [17.0, 80.0], "size": [0.6, 1.3], "tint": ["4a4240", "3e3836", "5a4a44"]}]},
                "dry_lake": {"props": [{"shape": "tumble", "n": 5.0, "x": [8.6, 40.0], "size": [0.8, 1.4], "tint": ["c8b48c"]}], "sites": [{"shape": "trailer_home", "often": 2.0, "any_turn": true}]},
                "mine": {"sites": [{"shape": "headframe", "often": 3.0, "x": [8.0, 30.0]}, {"shape": "shack", "often": 1.5}], "props": [{"shape": "boulders", "n": 0.7, "x": [24.0, 80.0], "size": [0.6, 1.2], "tint": ["8c7262", "7c6658"]}]}},
            "sites": [{"shape": "gas_old", "often": 1.2}, {"shape": "motel", "often": 0.9}, {"shape": "diner", "often": 0.7}, {"shape": "trailer_home", "often": 0.8, "turn": 25}, {"shape": "water_tank", "often": 0.6, "x": [4.0, 20.0]}, {"shape": "shack", "often": 0.5}]},
        "high_desert": {"name": "Sagebrush basin", "ground": "958a6e", "shoulder": "908676", "soil": ["9b9072", "8a8062", "a79a7e"], "rock": "6c5e54", "rock2": "86746a", "kind": [0.5, 0.2, 0.0, 0.3], "patch": 34.0, "river": "566a62", "boards": [0, 3, 4, 5, 6, 8, 10],
            "sky_top": "2a60a2", "sky_middle": "78a2c8", "sky_horizon": "d0ccc0", "fog": "c0bcb0", "fog_density": 0.0008, "sun": "fff0da", "sun_energy": 1.02, "sun_high": 0.58, "shade": "98aed0", "ambient": 0.4, "glow": 0.35,
            "cloud_light": "ffffff", "cloud_dark": "a0a8b8", "clouds": ["scattered", 0.7], "horizon": ["range", 0.12],
            "land": {"roll": [10.0, 180.0], "twin": 1.0, "walls": {"gap": [240.0, 560.0], "long": [80.0, 190.0], "high": [3.0, 9.0], "both": 0.35, "bank": 0.35, "steep": 0.6}},
            "road": {"asphalt": "72706c", "cracked": 0.55, "dusty": 0.35, "fresh": 0.6},
            "base": [
                {"shape": "sage", "n": 34.0, "x": [10.0, 80.0], "size": [0.6, 1.2], "thick": 120.0, "tint": SAGE},
                {"shape": "grass_dry", "n": 110.0, "x": [9.2, 20.0], "size": [0.6, 1.0], "verge": true, "thick": 26.0, "tint": STRAW},
                {"shape": "grass_dry", "n": 8.0, "x": [16.0, 60.0], "size": [1.0, 1.6], "tint": STRAW},
                {"shape": "rocks", "n": 2.4, "x": [11.0, 60.0], "size": [0.5, 1.5], "sink": 0.1, "tint": ["806e62", "94847a", "6a5c52"]},
                {"shape": "tumble", "n": 1.6, "x": [8.6, 20.0], "size": [0.7, 1.3], "verge": true, "tint": ["c8b48c"]}],
            "rows": [{"shape": "fence", "every": 16.0, "x": 17.4, "x_twin": 40.0, "stretch": 700.0, "share": 0.4}, {"shape": "pole", "every": 40.0, "x": 25.0, "side": 1.0, "same_way": true, "far": true, "stretch": 1500.0, "share": 0.5}],
            "sets": {
                "juniper": {"props": [{"shape": "juniper", "n": 5.0, "x": [17.0, 120.0], "size": [0.7, 1.4], "tint": ["66744c", "5a6a48", "74805a"]}, {"shape": "boulders", "n": 0.4, "x": [26.0, 80.0], "size": [0.5, 1.0], "tint": ["8a7a6c", "6e6056"]}]},
                "ranch": {"sites": [{"shape": "windpump", "often": 2.0, "x": [2.0, 20.0]}, {"shape": "barn", "often": 1.0, "x": [4.0, 24.0], "tint": ["b8a890", "c8b8a0"]}], "props": [{"shape": "bales", "n": 1.2, "x": [20.0, 60.0], "size": [0.9, 1.1], "tint": ["ffffff"]}]},
                "railway": {"rows": [{"shape": "track", "every": 20.0, "x": 64.0, "side": 1.0, "far": true}]},
                "mine": {"sites": [{"shape": "headframe", "often": 3.0, "x": [8.0, 30.0]}]}},
            "sites": [{"shape": "trailer_home", "often": 1.0, "turn": 25}, {"shape": "gas_old", "often": 0.8}, {"shape": "shack", "often": 0.8}, {"shape": "motel", "often": 0.5}, {"shape": "water_tank", "often": 0.5, "x": [4.0, 20.0]}]},
        "scrub": {"name": "Oil country", "ground": "9b8567", "shoulder": "94846e", "soil": ["9e8768", "90795c", "a99578"], "rock": "a88c6c", "rock2": "c4ac88", "kind": [0.5, 0.25, 0.0, 0.25], "patch": 30.0, "river": "6c6450", "boards": [1, 4, 5, 7, 8, 10, 11],
            "sky_top": "3a6ca4", "sky_middle": "8cacc4", "sky_horizon": "d6ccb4", "fog": "ccbea0", "fog_density": 0.0011, "sun": "ffeecc", "sun_energy": 1.03, "sun_high": 0.62, "shade": "a0b0c8", "ambient": 0.4, "glow": 0.5,
            "cloud_light": "fffaf0", "cloud_dark": "acacb0", "clouds": ["streaks", 0.6], "horizon": ["plains", 0.35, "f0dcc0"],
            "weather": {"dust": [0.6, 0.9]},
            "land": {"roll": [5.0, 160.0], "twin": 1.0, "walls": {"gap": [260.0, 640.0], "long": [70.0, 160.0], "high": [2.5, 6.0], "both": 0.4, "bank": 0.35, "steep": 0.6}},
            "road": {"asphalt": "78726a", "cracked": 0.55, "dusty": 0.55, "fresh": 0.6},
            "base": [
                {"shape": "pumpjack", "n": 0.45, "x": [22.0, 95.0], "size": [0.9, 1.15], "turn": 40, "thick": 260.0, "tint": ["ffffff", "d8c8b0", "b8c0b8"]},
                {"shape": "sapling", "n": 4.0, "x": [17.0, 90.0], "size": [0.4, 0.8], "thick": 120.0, "tint": ["7c8450", "8a8c58", "6e7848"]},
                {"shape": "creosote", "n": 9.0, "x": [10.5, 70.0], "size": [0.6, 1.1], "thick": 60.0, "tint": ["868a58", "787e50"]},
                {"shape": "yucca", "n": 2.4, "x": [11.0, 60.0], "size": [0.6, 1.0], "tint": ["a0a47c"]},
                {"shape": "grass_dry", "n": 130.0, "x": [9.2, 20.0], "size": [0.6, 1.1], "verge": true, "thick": 26.0, "tint": STRAW},
                {"shape": "grass_dry", "n": 10.0, "x": [16.0, 70.0], "size": [1.0, 1.7], "thick": 60.0, "tint": STRAW},
                {"shape": "tumble", "n": 1.6, "x": [8.6, 20.0], "size": [0.7, 1.3], "verge": true, "tint": ["c8b48c"]}],
            "rows": [{"shape": "fence", "every": 16.0, "x": 17.2, "x_twin": 40.0, "stretch": 800.0, "share": 0.25}, {"shape": "pole", "every": 40.0, "x": 25.0, "side": 1.0, "same_way": true, "far": true, "stretch": 1500.0, "share": 0.3}],
            "sets": {
                "oil_field": {"props": [{"shape": "pumpjack", "n": 0.9, "x": [22.0, 110.0], "size": [0.9, 1.15], "turn": 40, "far": true, "tint": ["ffffff", "d8c8b0", "b8c0b8"]}], "sites": [{"shape": "oil_tanks", "often": 4.0}]},
                "wind_farm": {"props": [{"shape": "turbine", "n": 0.55, "x": [110.0, 330.0], "size": [0.75, 0.95], "turn": 22, "far": true, "no_shade": true, "tint": ["ffffff"]}]},
                "ranch": {"sites": [{"shape": "windpump", "often": 2.5, "x": [2.0, 20.0]}, {"shape": "shack", "often": 1.0}]},
                "railway": {"rows": [{"shape": "track", "every": 20.0, "x": 64.0, "side": 1.0, "far": true}]}},
            "sites": [{"shape": "oil_tanks", "often": 1.4}, {"shape": "gas_old", "often": 0.9}, {"shape": "trailer_home", "often": 1.0, "turn": 25}, {"shape": "motel", "often": 0.4}, {"shape": "water_tank", "often": 0.5, "x": [4.0, 20.0]}, {"shape": "tower_water", "often": 0.3, "x": [12.0, 40.0]}]},
        "hill_country": {"name": "Hill country", "ground": "8b855f", "shoulder": "9a927e", "soil": ["8e8862", "817e55", "a29a7d"], "rock": "b8aa8c", "rock2": "d4c8aa", "kind": [0.2, 0.55, 0.0, 0.25], "patch": 24.0, "river": "4c6c62", "boards": [1, 4, 5, 7, 8, 10, 11],
            "sky_top": "2e66a6", "sky_middle": "80a8c8", "sky_horizon": "ccd0c4", "fog": "bcc2b4", "fog_density": 0.0011, "sun": "fff0d6", "sun_energy": 1.02, "sun_high": 0.64, "shade": "98aecc", "ambient": 0.42, "glow": 0.35,
            "cloud_light": "ffffff", "cloud_dark": "a0a8b4", "clouds": ["scattered", 0.8], "horizon": ["hills", 0.25],
            "land": {"roll": [17.0, 130.0], "twin": 1.0, "walls": {"gap": [90.0, 280.0], "long": [80.0, 200.0], "high": [4.0, 11.0], "both": 0.55, "bank": 0.2, "steep": 0.3}},
            "road": {"asphalt": "74726c", "cracked": 0.4, "dusty": 0.25, "fresh": 0.7},
            "base": [
                {"shape": "juniper", "n": 7.0, "x": [17.0, 120.0], "size": [0.8, 1.5], "tint": ["5e6e48", "687850", "546444"]},
                {"shape": "live_oak", "n": 1.5, "x": [26.0, 100.0], "size": [0.55, 0.85], "tint": ["72804c", "647444"]},
                {"shape": "grass_dry", "n": 150.0, "x": [9.2, 20.0], "size": [0.6, 1.2], "verge": true, "thick": 26.0, "tint": ["c4b478", "a8a464", "d0ba86"]},
                {"shape": "grass_dry", "n": 10.0, "x": [16.0, 60.0], "size": [1.0, 1.7], "tint": ["c4b478", "a8a464"]},
                {"shape": "rocks", "n": 3.0, "x": [11.0, 60.0], "size": [0.5, 1.6], "sink": 0.12, "tint": ["c8bca0", "b4a88c"]},
                {"shape": "yucca", "n": 1.6, "x": [11.0, 40.0], "size": [0.5, 0.9], "tint": ["98a074"]}],
            "rows": [{"shape": "fence", "every": 16.0, "x": 17.2, "x_twin": 40.0, "stretch": 700.0, "share": 0.3}, {"shape": "grove", "every": 58.0, "x": 130.0, "far": true, "gaps": 0.45, "tint": ["66744c", "5c6a46"]}],
            "sets": {
                "oaks": {"props": [{"shape": "live_oak", "n": 2.4, "x": [26.0, 90.0], "size": [0.6, 0.95], "tint": ["72804c", "647444"]}]},
                "cedar": {"props": [{"shape": "juniper", "n": 9.0, "x": [17.0, 90.0], "size": [0.9, 1.6], "tint": ["5e6e48", "546444"]}]},
                "ranch": {"sites": [{"shape": "windpump", "often": 2.0, "x": [2.0, 20.0]}, {"shape": "barn", "often": 1.0, "x": [4.0, 24.0], "tint": ["c8b8a0"]}], "props": [{"shape": "bales", "n": 1.5, "x": [20.0, 70.0], "size": [0.9, 1.1], "tint": ["ffffff"]}]}},
            "sites": [{"shape": "gas_old", "often": 0.9}, {"shape": "farmhouse", "often": 0.7}, {"shape": "motel", "often": 0.5}, {"shape": "church", "often": 0.4}, {"shape": "trailer_home", "often": 0.6, "turn": 20}, {"shape": "tower_water", "often": 0.4, "x": [12.0, 40.0]}]},
        "dry_lake": {"name": "Salt flats", "ground": "b6b3aa", "shoulder": "a8a298", "soil": ["bbb8af", "aea99e", "c2bfb8"], "rock": "7c7068", "rock2": "988c82", "kind": [0.95, 0.0, 0.0, 0.05], "patch": 60.0, "river": "8c9c98", "boards": [0, 4, 6, 8, 11],
            "sky_top": "2260a8", "sky_middle": "74a6d0", "sky_horizon": "dce0dc", "fog": "d4d6d0", "fog_density": 0.0008, "sun": "fff4e0", "sun_energy": 1.02, "sun_high": 0.62, "shade": "a0b4d4", "ambient": 0.42, "glow": 0.5,
            "cloud_light": "ffffff", "cloud_dark": "b4bcc8", "clouds": ["streaks", 0.4], "horizon": ["range", 0.25, "dcdce8"],
            "weather": {"dust": [0.8, 1.0]},
            "land": {"roll": [0.6, 200.0], "twin": 1.0, "creeks": [], "overpass": []},
            "road": {"asphalt": "7c7a74", "cracked": 0.5, "dusty": 0.6, "fresh": 0.55},
            "base": [
                {"shape": "creosote", "n": 2.0, "x": [9.8, 30.0], "size": [0.4, 0.8], "thick": 120.0, "tint": ["949878", "868a6c"]},
                {"shape": "tumble", "n": 3.0, "x": [8.6, 40.0], "size": [0.7, 1.3], "tint": ["c8b48c"]},
                {"shape": "grass_dry", "n": 24.0, "x": [9.2, 15.0], "size": [0.4, 0.8], "verge": true, "thick": 40.0, "tint": ["ccc0a0"]}],
            "rows": [{"shape": "pole", "every": 40.0, "x": 25.0, "side": 1.0, "same_way": true, "far": true}, {"shape": "track", "every": 20.0, "x": 64.0, "side": 1.0, "far": true}],
            "sets": {"wrecks": {"props": [{"shape": "dead_car", "n": 1.2, "x": [18.0, 90.0], "size": [0.97, 1.05], "sink": 0.1, "tint": CARS + BURNT}]}, "empty": {}},
            "sites": [{"shape": "trailer_home", "often": 0.6, "any_turn": true}, {"shape": "billboard_old", "often": 0.4, "x": [0.0, 4.0]}]},
        "badlands": {"name": "Badlands", "ground": "ab9e87", "shoulder": "989080", "soil": ["afa28a", "9e9177", "bcae9d"], "rock": "c0a898", "rock2": "a87a68", "kind": [0.6, 0.4, 0.0, 0.0], "patch": 26.0, "river": "8c8470", "boards": [1, 4, 5, 8, 10, 11],
            "sky_top": "2c60a0", "sky_middle": "7aa2c6", "sky_horizon": "d0cabc", "fog": "c4bcac", "fog_density": 0.0009, "sun": "ffecd2", "sun_energy": 1.02, "sun_high": 0.54, "shade": "9aacce", "ambient": 0.4, "glow": 0.35,
            "cloud_light": "fffaf4", "cloud_dark": "a4a8b4", "clouds": ["scattered", 0.75], "horizon": ["mesas", 0.3, "ffffff"],
            "weather": {"dust": [0.3, 0.5]},
            "land": {"roll": [15.0, 60.0], "twin": 1.0, "walls": {"gap": [100.0, 280.0], "long": [90.0, 200.0], "high": [4.0, 11.0], "both": 0.4, "bank": 0.25, "steep": 0.8}},
            "road": {"asphalt": "78746c", "cracked": 0.5, "dusty": 0.45, "fresh": 0.6},
            "base": [
                {"shape": "grass_dry", "n": 170.0, "x": [9.2, 20.0], "size": [0.6, 1.2], "verge": true, "thick": 24.0, "tint": STRAW},
                {"shape": "grass_dry", "n": 14.0, "x": [16.0, 70.0], "size": [1.0, 1.8], "thick": 50.0, "tint": STRAW},
                {"shape": "spires", "n": 0.3, "x": [70.0, 210.0], "size": [0.4, 0.8], "far": true, "no_shade": true, "tint": ["f0dcd0", "e4d4cc"]},
                {"shape": "butte", "n": 0.16, "x": [120.0, 280.0], "size": [0.4, 0.8], "far": true, "no_shade": true, "tint": ["f4e0d6", "e8dcd4"]},
                {"shape": "sage", "n": 7.0, "x": [11.0, 60.0], "size": [0.5, 0.9], "thick": 60.0, "tint": SAGE},
                {"shape": "juniper", "n": 1.0, "x": [20.0, 100.0], "size": [0.6, 1.1], "tint": ["5e6e48"]}],
            "rows": [{"shape": "fence", "every": 16.0, "x": 17.2, "x_twin": 40.0, "stretch": 700.0, "share": 0.35}, {"shape": "pole", "every": 40.0, "x": 25.0, "side": 1.0, "same_way": true, "far": true, "stretch": 1500.0, "share": 0.5}],
            "sets": {
                "spires": {"props": [{"shape": "spires", "n": 0.5, "x": [60.0, 160.0], "size": [0.4, 0.8], "far": true, "no_shade": true, "tint": ["f0dcd0"]}, {"shape": "boulders", "n": 0.6, "x": [24.0, 70.0], "size": [0.5, 1.0], "tint": ["c8b4a4", "b8988a"]}]},
                "prairie": {"props": [{"shape": "grass_dry", "n": 24.0, "x": [17.0, 90.0], "size": [1.2, 2.0], "tint": STRAW}, {"shape": "bales", "n": 1.0, "x": [20.0, 60.0], "size": [0.9, 1.1], "tint": ["ffffff"]}], "sites": [{"shape": "windpump", "often": 2.0, "x": [2.0, 20.0]}]}},
            "sites": [{"shape": "dinosaur", "often": 0.5, "turn": 25}, {"shape": "trading_post", "often": 0.8}, {"shape": "motel", "often": 0.6}, {"shape": "shack", "often": 0.8}, {"shape": "church", "often": 0.4}, {"shape": "gas_old", "often": 0.8}]},
        "high_plains": {"name": "High plains", "ground": "978b67", "shoulder": "928a78", "soil": ["9a8f6a", "8c8259", "a49679"], "rock": "8c7662", "rock2": "a89078", "kind": [0.35, 0.6, 0.0, 0.05], "patch": 44.0, "river": "5c6c60", "boards": [0, 4, 5, 8, 10, 11],
            "sky_top": "2a60a4", "sky_middle": "78a4ca", "sky_horizon": "d0d0c4", "fog": "c2c2b4", "fog_density": 0.0008, "sun": "fff0d8", "sun_energy": 1.02, "sun_high": 0.56, "shade": "98aed0", "ambient": 0.4, "glow": 0.3,
            "cloud_light": "ffffff", "cloud_dark": "98a4b6", "clouds": ["scattered", 0.9], "horizon": ["range", 0.5, "c8d0dc"],
            "weather": {"dust": [0.4, 0.5]},
            "land": {"roll": [9.0, 240.0], "twin": 1.0, "walls": {"gap": [240.0, 600.0], "long": [80.0, 190.0], "high": [2.5, 7.0], "both": 0.4, "bank": 0.4, "steep": 0.9}},
            "road": {"asphalt": "74726e", "cracked": 0.6, "dusty": 0.25, "fresh": 0.55},
            "base": [
                {"shape": "grass_dry", "n": 190.0, "x": [9.2, 20.0], "size": [0.6, 1.1], "verge": true, "thick": 26.0, "tint": STRAW},
                {"shape": "grass_dry", "n": 18.0, "x": [16.0, 80.0], "size": [1.0, 1.8], "thick": 70.0, "tint": STRAW},
                {"shape": "sage", "n": 12.0, "x": [11.0, 80.0], "size": [0.5, 1.0], "thick": 90.0, "tint": SAGE},
                {"shape": "rocks", "n": 1.0, "x": [11.0, 60.0], "size": [0.5, 1.3], "sink": 0.1, "tint": ["948270", "7c6c5e"]},
                {"shape": "tumble", "n": 2.0, "x": [8.6, 20.0], "size": [0.7, 1.3], "verge": true, "tint": ["c8b48c"]}],
            "rows": [{"shape": "fence", "every": 16.0, "x": 17.2, "x_twin": 40.0, "stretch": 900.0, "share": 0.2}, {"shape": "pole", "every": 40.0, "x": 25.0, "side": 1.0, "same_way": true, "far": true, "stretch": 1500.0, "share": 0.4}],
            "sets": {
                "wind_farm": {"props": [{"shape": "turbine", "n": 0.55, "x": [110.0, 330.0], "size": [0.75, 0.95], "turn": 22, "far": true, "no_shade": true, "tint": ["ffffff"]}]},
                "ranch": {"sites": [{"shape": "windpump", "often": 2.0, "x": [2.0, 20.0]}, {"shape": "barn", "often": 1.2, "x": [4.0, 24.0], "tint": ["c0b098", "b09c84"]}], "props": [{"shape": "bales", "n": 1.6, "x": [20.0, 70.0], "size": [0.9, 1.1], "tint": ["ffffff"]}]},
                "outcrops": {"props": [{"shape": "boulders", "n": 0.9, "x": [24.0, 90.0], "size": [0.5, 1.2], "tint": ["a08a74", "8c7862"]}, {"shape": "juniper", "n": 2.0, "x": [18.0, 90.0], "size": [0.6, 1.1], "tint": ["5e6e48"]}]},
                "railway": {"rows": [{"shape": "track", "every": 20.0, "x": 64.0, "side": 1.0, "far": true}]}},
            "sites": [{"shape": "shack", "often": 1.0}, {"shape": "trailer_home", "often": 0.9, "turn": 25}, {"shape": "gas_old", "often": 0.9}, {"shape": "motel", "often": 0.4}, {"shape": "oil_tanks", "often": 0.5}, {"shape": "water_tank", "often": 0.4, "x": [4.0, 20.0]}]},
        # ---------- mountains
        "mountain": {"name": "Rockies", "ground": "74744e", "shoulder": "8a867e", "soil": ["787a50", "84785a", "666c46"], "rock": "78726c", "rock2": "948e88", "kind": [0.1, 0.5, 0.1, 0.3], "patch": 22.0, "river": "4a6a6c", "boards": [0, 4, 5, 8, 9, 11],
            "sky_top": "1f569c", "sky_middle": "5e92c4", "sky_horizon": "b8c8d4", "fog": "a8b8c4", "fog_density": 0.001, "sun": "fff2e0", "sun_energy": 1.02, "sun_high": 0.6, "shade": "8ca6cc", "ambient": 0.42, "glow": 0.25,
            "cloud_light": "ffffff", "cloud_dark": "94a2b6", "clouds": ["scattered", 0.8], "horizon": ["peaks", 0.05],
            "weather": {"snow": [0.2, 0.35]},
            "land": {"roll": [26.0, 110.0], "twin": 1.0, "overpass": [900.0, 2200.0], "walls": {"gap": [60.0, 190.0], "long": [90.0, 240.0], "high": [6.0, 16.0], "both": 0.45, "bank": 0.25, "steep": 0.4}},
            "road": {"asphalt": "66686a", "cracked": 0.5, "dusty": 0.15, "fresh": 0.65},
            "base": [
                {"shape": "spruce", "n": 18.0, "x": [16.8, 80.0], "size": [0.6, 1.15], "lean": 0.02, "tint": FIR},
                {"shape": "spruce", "n": 9.0, "x": [60.0, 190.0], "size": [0.8, 1.2], "far": true, "tint": FIR},
                {"shape": "birch", "n": 2.0, "x": [17.0, 70.0], "size": [0.7, 1.1], "thick": 90.0, "tint": ["c8a040", "b89848", "90984c"]},
                {"shape": "rocks", "n": 4.0, "x": [11.0, 50.0], "size": [0.6, 2.0], "sink": 0.12, "tint": ["8a8680", "76726c", "9a948c"]},
                {"shape": "grass_dry", "n": 90.0, "x": [9.2, 20.0], "size": [0.6, 1.1], "verge": true, "thick": 26.0, "tint": ["a8a468", "c0b078"]},
                {"shape": "boulders", "n": 0.5, "x": [24.0, 60.0], "size": [0.5, 1.1], "tint": ["8a8680", "76726c"]}],
            "rows": [{"shape": "guardrail", "every": 8.0, "x": 10.25, "stretch": 260.0, "share": 0.55, "verge": true}, {"shape": "pinewall", "every": 58.0, "x": 130.0, "far": true, "gaps": 0.3, "tint": ["4e6248", "566a50"]}],
            "sets": {
                "aspens": {"props": [{"shape": "birch", "n": 9.0, "x": [17.0, 80.0], "size": [0.7, 1.2], "clump": [1, 3, 4.0], "tint": ["d0a844", "c09a48", "b0a04c"]}]},
                "burn": {"props": [{"shape": "snag", "n": 8.0, "x": [16.5, 90.0], "size": [1.0, 2.0], "lean": 0.06, "tint": ["4a4440", "3a3634", "6a6058"]}]},
                "rockfall": {"props": [{"shape": "boulders", "n": 1.4, "x": [20.0, 60.0], "size": [0.5, 1.2], "tint": ["8a8680", "76726c"]}, {"shape": "rocks", "n": 6.0, "x": [9.8, 24.0], "size": [0.4, 1.1], "sink": 0.1, "tint": ["8a8680", "9a948c"]}]},
                "mine": {"sites": [{"shape": "headframe", "often": 3.0, "x": [6.0, 20.0]}]}},
            "sites": [{"shape": "chalet", "often": 1.4}, {"shape": "gas_old", "often": 0.6}, {"shape": "motel", "often": 0.5}, {"shape": "logs", "often": 0.8, "x": [1.0, 10.0]}, {"shape": "shack", "often": 0.5}]},
        "high_pass": {"name": "Snowy pass", "ground": "a9afb6", "shoulder": "9a9ca0", "soil": ["afb6bd", "9ba2a9", "86867f"], "rock": "6a6868", "rock2": "8a8a8c", "kind": [0.7, 0.0, 0.1, 0.2], "patch": 26.0, "river": "4c6470", "boards": [5, 8, 9, 11],
            "sky_top": "4a6c94", "sky_middle": "88a2b8", "sky_horizon": "ccd6de", "fog": "c0ccd6", "fog_density": 0.0016, "sun": "f4f4f4", "sun_energy": 0.82, "sun_high": 0.5, "shade": "9cb2d0", "ambient": 0.5, "glow": 0.2,
            "cloud_light": "f4f6fa", "cloud_dark": "94a0b0", "clouds": ["overcast", 0.75], "horizon": ["peaks", 0.15, "ffffff"], "weather": {"snow": [0.85, 0.9]},
            "land": {"roll": [28.0, 110.0], "twin": 1.0, "creeks": [], "overpass": [], "walls": {"gap": [50.0, 170.0], "long": [90.0, 240.0], "high": [6.0, 16.0], "both": 0.5, "bank": 0.2, "steep": 0.45}},
            "road": {"asphalt": "5c6064", "cracked": 0.6, "dusty": 0.45, "wet": 0.35, "fresh": 0.5},
            "base": [
                {"shape": "spruce", "n": 18.0, "x": [16.8, 80.0], "size": [0.6, 1.15], "lean": 0.02, "tint": ["8c9c98", "7c8e8a", "a4b0b0"]},
                {"shape": "spruce", "n": 9.0, "x": [60.0, 190.0], "size": [0.8, 1.2], "far": true, "tint": ["8c9c98", "a4b0b0"]},
                {"shape": "rocks", "n": 4.0, "x": [11.0, 50.0], "size": [0.6, 2.0], "sink": 0.2, "tint": ["a8aab0", "888a8e", "c0c4ca"]},
                {"shape": "snag", "n": 0.8, "x": [17.0, 60.0], "size": [0.8, 1.4], "lean": 0.06, "tint": ["ffffff"]}],
            "rows": [{"shape": "guardrail", "every": 8.0, "x": 10.25, "stretch": 260.0, "share": 0.45, "verge": true}, {"shape": "pinewall", "every": 58.0, "x": 130.0, "far": true, "gaps": 0.35, "tint": ["8494a0", "78889a"]}],
            "sets": {
                "timber": {"props": [{"shape": "spruce", "n": 8.0, "x": [17.0, 70.0], "size": [0.7, 1.2], "tint": ["8c9c98", "a4b0b0"]}]},
                "rockfall": {"props": [{"shape": "boulders", "n": 1.2, "x": [22.0, 60.0], "size": [0.5, 1.2], "tint": ["a8aab0", "888a8e"]}]}},
            "sites": [{"shape": "chalet", "often": 2.0, "tint": ["e0e4e8"]}, {"shape": "logs", "often": 0.6, "x": [1.0, 10.0]}, {"shape": "gas_old", "often": 0.4}]},
        "bigsky": {"name": "Ranch valleys", "ground": "88855d", "shoulder": "8e8878", "soil": ["8c895d", "7d7d54", "9c906d"], "rock": "7c6e60", "rock2": "988874", "kind": [0.15, 0.8, 0.0, 0.05], "patch": 44.0, "river": "4e6e70", "boards": [0, 4, 5, 8, 10, 11],
            "sky_top": "1e58a2", "sky_middle": "6298ca", "sky_horizon": "c4d0d4", "fog": "b4c0c4", "fog_density": 0.0008, "sun": "fff0da", "sun_energy": 1.03, "sun_high": 0.58, "shade": "90aad0", "ambient": 0.4, "glow": 0.25,
            "cloud_light": "ffffff", "cloud_dark": "94a4b8", "clouds": ["scattered", 1.0], "horizon": ["peaks", 0.3],
            "land": {"roll": [13.0, 200.0], "twin": 1.0, "walls": {"gap": [220.0, 560.0], "long": [80.0, 190.0], "high": [2.5, 8.0], "both": 0.35, "bank": 0.4, "steep": 0.8}},
            "road": {"asphalt": "706e6c", "cracked": 0.5, "dusty": 0.2, "fresh": 0.6},
            "base": [
                {"shape": "grass_dry", "n": 190.0, "x": [9.2, 20.0], "size": [0.7, 1.2], "verge": true, "thick": 28.0, "tint": ["c4b478", "b0a868", "d0ba86"]},
                {"shape": "grass_dry", "n": 16.0, "x": [16.0, 80.0], "size": [1.0, 1.8], "thick": 70.0, "tint": ["c4b478", "b0a868"]},
                {"shape": "ponderosa", "n": 2.4, "x": [20.0, 130.0], "size": [0.6, 1.0], "thick": 160.0, "tint": ["66784e", "5c6e48"]},
                {"shape": "sage", "n": 5.0, "x": [11.0, 70.0], "size": [0.5, 0.9], "thick": 80.0, "tint": SAGE},
                {"shape": "rocks", "n": 0.8, "x": [11.0, 50.0], "size": [0.5, 1.2], "sink": 0.1, "tint": ["8a7c70"]}],
            "rows": [{"shape": "fence", "every": 16.0, "x": 17.2, "x_twin": 40.0, "stretch": 900.0, "share": 0.15}, {"shape": "pole", "every": 40.0, "x": 25.0, "side": 1.0, "same_way": true, "far": true, "stretch": 1500.0, "share": 0.4}],
            "sets": {
                "hay": {"props": [{"shape": "bales", "n": 4.0, "x": [18.0, 80.0], "size": [0.9, 1.1], "tint": ["ffffff"]}], "sites": [{"shape": "barn", "often": 2.0, "x": [4.0, 24.0]}]},
                "cottonwoods": {"props": [{"shape": "oak", "n": 3.0, "x": [24.0, 90.0], "size": [0.8, 1.2], "clump": [1, 3, 7.0], "tint": ["a8a04c", "8c944e", "c0a448"]}]},
                "pines": {"props": [{"shape": "ponderosa", "n": 7.0, "x": [17.0, 100.0], "size": [0.6, 1.1], "tint": ["66784e", "5c6e48"]}]},
                "railway": {"rows": [{"shape": "track", "every": 20.0, "x": 64.0, "side": 1.0, "far": true}]}},
            "sites": [{"shape": "barn", "often": 1.0, "x": [4.0, 24.0]}, {"shape": "farmhouse", "often": 0.7}, {"shape": "church", "often": 0.5}, {"shape": "shack", "often": 0.7}, {"shape": "gas_old", "often": 0.8}, {"shape": "motel", "often": 0.4}]},
        # ---------- the plains and the corn belt
        "plains": {"name": "Wheat plains", "ground": "978a62", "shoulder": "948a74", "soil": ["9b8e64", "8c8058", "a29673"], "rock": "8e7858", "rock2": "a89070", "kind": [0.25, 0.75, 0.0, 0.0], "patch": 50.0, "fields": ["ad9a66", "978558", "838156", "907a60"], "river": "66685a", "boards": [1, 4, 5, 7, 8, 10, 11],
            "sky_top": "2c64a8", "sky_middle": "7ca8cc", "sky_horizon": "d0d2c2", "fog": "c4c4ae", "fog_density": 0.0009, "sun": "fff0d0", "sun_energy": 1.04, "sun_high": 0.6, "shade": "9ab0ce", "ambient": 0.4, "glow": 0.35,
            "cloud_light": "ffffff", "cloud_dark": "98a2b2", "clouds": ["scattered", 1.0], "horizon": ["plains", 0.3],
            "weather": {"dust": [0.45, 0.6]},
            "land": {"roll": [3.5, 260.0], "twin": 1.0, "walls": {"gap": [420.0, 900.0], "long": [80.0, 160.0], "high": [2.0, 4.0], "both": 0.5, "bank": 0.6, "steep": 1.4}},
            "road": {"asphalt": "78746c", "cracked": 0.55, "dusty": 0.3, "slabs": 0.5, "fresh": 0.6},
            "base": [
                {"shape": "grass_dry", "n": 200.0, "x": [9.2, 20.0], "size": [0.7, 1.3], "verge": true, "thick": 30.0, "tint": STRAW},
                {"shape": "grass_dry", "n": 12.0, "x": [16.0, 24.0], "size": [1.0, 1.7], "tint": STRAW},
                {"shape": "oak", "n": 0.6, "x": [34.0, 140.0], "size": [0.6, 1.0], "clump": [1, 3, 6.0], "tint": ["7c8848", "8c9050"]},
                {"shape": "tumble", "n": 1.4, "x": [8.6, 20.0], "size": [0.7, 1.3], "verge": true, "tint": ["c8b48c"]}],
            "rows": [{"shape": "fence", "every": 16.0, "x": 17.2, "x_twin": 40.0, "stretch": 1200.0, "share": 0.2}, {"shape": "pole", "every": 40.0, "x": 25.0, "side": 1.0, "same_way": true, "far": true, "stretch": 1500.0, "share": 0.3},
                {"shape": "wheat_field", "every": 16.0, "x": 25.0, "x_twin": 42.0, "stretch": 520.0, "share": 0.5, "tint": ["c8ac5c", "bca054"]}],
            "sets": {
                "wheat": {"rows": [{"shape": "wheat_field", "every": 16.0, "x": 25.0, "x_twin": 42.0, "shift": 8.0, "tint": ["c8ac5c", "bca054"]}], "sites": [{"shape": "elevator", "often": 3.0, "x": [14.0, 50.0], "tint": ["ffffff", "e8e0d0"]}]},
                "wind_farm": {"props": [{"shape": "turbine", "n": 0.6, "x": [110.0, 340.0], "size": [0.75, 0.95], "turn": 22, "far": true, "no_shade": true, "tint": ["ffffff"]}]},
                "pasture": {"props": [{"shape": "bales", "n": 2.6, "x": [18.0, 80.0], "size": [0.9, 1.1], "tint": ["ffffff"]}], "sites": [{"shape": "windpump", "often": 2.5, "x": [2.0, 20.0]}]},
                "railway": {"rows": [{"shape": "track", "every": 20.0, "x": 64.0, "side": 1.0, "far": true}], "sites": [{"shape": "elevator", "often": 3.0, "side": 1.0, "middle": 88.0}]}},
            "sites": [{"shape": "elevator", "often": 1.2, "x": [14.0, 60.0], "tint": ["ffffff", "e8e0d0"]}, {"shape": "farmhouse", "often": 0.9}, {"shape": "barn", "often": 0.7, "x": [4.0, 30.0]}, {"shape": "silo", "often": 0.6, "x": [6.0, 30.0]}, {"shape": "pivot", "often": 0.7, "x": [10.0, 40.0], "turn": 12}, {"shape": "tower_water", "often": 0.5, "x": [12.0, 50.0]}, {"shape": "church", "often": 0.4}, {"shape": "gas_old", "often": 0.6}]},
        "farm": {"name": "Corn belt", "ground": "6d7144", "shoulder": "8a8674", "soil": ["707546", "636a3e", "807a53"], "rock": "7c6a50", "rock2": "94826a", "kind": [0.1, 0.9, 0.0, 0.0], "patch": 40.0, "fields": ["69733c", "827c47", "5d6c38", "958657"], "river": "5a6450", "boards": [1, 4, 5, 7, 8, 10, 11],
            "sky_top": "2f66a6", "sky_middle": "7ca6c8", "sky_horizon": "c8d0c8", "fog": "b8c0b4", "fog_density": 0.0011, "sun": "fff0d4", "sun_energy": 1.0, "sun_high": 0.6, "shade": "98aecc", "ambient": 0.42, "glow": 0.3,
            "cloud_light": "ffffff", "cloud_dark": "98a2b0", "clouds": ["scattered", 1.0], "horizon": ["farms", 0.25],
            "weather": {"rain": [0.15, 0.7]},
            "land": {"roll": [5.0, 210.0], "twin": 1.0, "walls": {"gap": [360.0, 800.0], "long": [80.0, 160.0], "high": [2.0, 4.5], "both": 0.5, "bank": 0.5, "steep": 1.3}},
            "road": {"asphalt": "74726c", "cracked": 0.55, "dusty": 0.15, "slabs": 0.6, "fresh": 0.65},
            "base": [
                {"shape": "grass_green", "n": 190.0, "x": [9.2, 20.0], "size": [0.7, 1.2], "verge": true, "thick": 30.0, "tint": MEADOW},
                {"shape": "weeds", "n": 40.0, "x": [9.4, 19.0], "size": [0.6, 1.1], "verge": true, "thick": 40.0, "tint": ["8a9452", "a09a5c"]},
                {"shape": "oak", "n": 1.6, "x": [30.0, 130.0], "size": [0.7, 1.15], "thick": 140.0, "clump": [1, 3, 8.0], "tint": LEAF},
                {"shape": "corn", "n": 3.0, "x": [23.0, 60.0], "size": [0.9, 1.1], "turn": 0, "thick": 240.0, "no_shade": true, "tint": ["9c9850", "b0a060", "8a9048"]}],
            "rows": [{"shape": "corn", "every": 16.0, "x": 21.0, "x_twin": 42.0, "stretch": 460.0, "share": 0.45, "tint": ["a09a50", "8e9248", "b4a260"]}, {"shape": "pole", "every": 40.0, "x": 18.6, "side": 1.0, "same_way": true, "far": true, "stretch": 1500.0, "share": 0.45},
                {"shape": "grove", "every": 58.0, "x": 190.0, "far": true, "gaps": 0.35, "tint": LEAF}],
            "sets": {
                "corn": {"rows": [{"shape": "corn", "every": 16.0, "x": 27.0, "x_twin": 48.0, "tint": ["a09a50", "8e9248"]}], "sites": [{"shape": "silo", "often": 2.0, "x": [6.0, 30.0]}]},
                "farmstead": {"sites": [{"shape": "barn", "often": 2.0, "x": [4.0, 30.0]}, {"shape": "farmhouse", "often": 2.0}, {"shape": "silo", "often": 1.5, "x": [4.0, 30.0]}], "props": [{"shape": "tractor_old", "n": 0.4, "x": [17.0, 40.0], "size": [1.0, 1.0], "tint": ["b04a34", "5a7a44", "c8a848"]}, {"shape": "bales", "n": 1.2, "x": [18.0, 60.0], "size": [0.9, 1.1], "tint": ["ffffff"]}]},
                "woodlot": {"props": [{"shape": "oak", "n": 5.0, "x": [20.0, 80.0], "size": [0.8, 1.2], "tint": LEAF}, {"shape": "maple", "n": 3.0, "x": [20.0, 80.0], "size": [0.7, 1.1], "tint": LEAF}]},
                "wind_farm": {"props": [{"shape": "turbine", "n": 0.5, "x": [120.0, 340.0], "size": [0.75, 0.95], "turn": 22, "far": true, "no_shade": true, "tint": ["ffffff"]}]}},
            "sites": [{"shape": "barn", "often": 1.2, "x": [4.0, 30.0]}, {"shape": "farmhouse", "often": 1.2}, {"shape": "silo", "often": 0.9, "x": [6.0, 30.0]}, {"shape": "elevator", "often": 0.7, "x": [14.0, 60.0], "tint": ["ffffff", "e8e0d0"]}, {"shape": "church", "often": 0.6}, {"shape": "tower_water", "often": 0.6, "x": [12.0, 50.0]}, {"shape": "gas_old", "often": 0.6}, {"shape": "motel", "often": 0.3}]},
        "rust": {"name": "Rust belt", "ground": "78745a", "shoulder": "86827a", "soil": ["7c785c", "6c6a52", "8c8068"], "rock": "6c6258", "rock2": "847a6e", "kind": [0.2, 0.45, 0.0, 0.35], "patch": 26.0, "river": "545a50", "boards": [1, 4, 5, 7, 8, 9, 11],
            "sky_top": "5a7a98", "sky_middle": "94a6b0", "sky_horizon": "c4c2b4", "fog": "b4b0a2", "fog_density": 0.0016, "sun": "f8e8d0", "sun_energy": 0.9, "sun_high": 0.52, "shade": "a4b0c0", "ambient": 0.46, "glow": 0.35,
            "cloud_light": "eeece6", "cloud_dark": "8e949c", "clouds": ["overcast", 0.6], "horizon": ["works", 0.1],
            "weather": {"rain": [0.3, 0.6]},
            "land": {"roll": [7.0, 130.0], "twin": 1.0, "overpass": [260.0, 760.0], "walls": {"gap": [260.0, 620.0], "long": [70.0, 150.0], "high": [2.5, 6.0], "both": 0.5, "bank": 0.5, "steep": 0.8}},
            "road": {"asphalt": "6c6a68", "cracked": 0.75, "dusty": 0.2, "slabs": 0.8, "fresh": 0.45},
            "base": [
                {"shape": "weeds", "n": 110.0, "x": [9.2, 20.0], "size": [0.7, 1.3], "verge": true, "thick": 30.0, "tint": ["8a8c58", "a09468", "76804e"]},
                {"shape": "grass_dry", "n": 70.0, "x": [9.2, 20.0], "size": [0.7, 1.2], "verge": true, "thick": 26.0, "tint": ["b0a474", "9c9868"]},
                {"shape": "oak", "n": 1.6, "x": [22.0, 110.0], "size": [0.6, 1.0], "clump": [1, 3, 7.0], "thick": 110.0, "tint": ["78804e", "6a7448", "8c8650"]},
                {"shape": "birch", "n": 1.4, "x": [17.0, 60.0], "size": [0.6, 1.0], "thick": 70.0, "tint": ["8c9050", "a09450"]},
                {"shape": "drums", "n": 0.8, "x": [10.5, 20.0], "size": [0.9, 1.1], "tint": ["ffffff"]}],
            "rows": [{"shape": "chainfence", "every": 8.0, "x": 17.0, "x_twin": 40.0, "stretch": 320.0, "share": 0.5, "near": true}, {"shape": "pylon", "every": 90.0, "x": 76.0, "side": 1.0, "same_way": true, "far": true, "stretch": 2600.0, "share": 0.35}, {"shape": "pole", "every": 40.0, "x": 19.0, "side": 1.0, "same_way": true, "far": true, "stretch": 1200.0, "share": 0.5}],
            "sets": {
                "steel": {"sites": [{"shape": "furnace", "often": 4.0, "x": [6.0, 24.0], "clear": 4.0}, {"shape": "stack", "often": 2.0, "x": [20.0, 60.0]}, {"shape": "coal", "often": 2.0, "x": [6.0, 30.0]}]},
                "rail_yard": {"rows": [{"shape": "track", "every": 20.0, "x": 56.0, "side": 1.0, "far": true}, {"shape": "track", "every": 20.0, "x": 62.0, "side": 1.0, "far": true}, {"shape": "hopper", "every": 15.0, "x": 62.0, "side": 1.0, "far": true, "share": 0.4, "stretch": 160.0, "lift": 0.0, "tint": ["8a6a54", "7a7470", "6a5a50"]}, {"shape": "boxcar", "every": 17.0, "x": 56.0, "side": 1.0, "far": true, "share": 0.5, "stretch": 170.0, "tint": ["8a4e3a", "6c7264", "a0805a"]}]},
                "mills": {"sites": [{"shape": "factory", "often": 4.0, "x": [4.0, 20.0], "clear": 4.0}, {"shape": "warehouse", "often": 3.0}]},
                "back_lots": {"props": [{"shape": "birch", "n": 5.0, "x": [17.0, 60.0], "size": [0.6, 1.0], "clump": [1, 3, 4.0], "tint": ["8c9050", "a09450"]}], "sites": [{"shape": "rowhouses", "often": 2.0}, {"shape": "houses", "often": 2.0}]}},
            "sites": [{"shape": "factory", "often": 1.4, "x": [4.0, 24.0], "clear": 4.0}, {"shape": "warehouse", "often": 1.2}, {"shape": "stack", "often": 0.6, "x": [20.0, 70.0]}, {"shape": "coal", "often": 0.6, "x": [6.0, 30.0]}, {"shape": "cooling", "often": 0.4, "x": [60.0, 130.0], "no_pad": true}, {"shape": "stripmall", "often": 0.5}, {"shape": "gas_old", "often": 0.4}, {"shape": "oil_tanks", "often": 0.5}]},
        # ---------- woods and the south
        "woods": {"name": "Hardwood hills", "ground": "6b6c45", "shoulder": "86826e", "soil": ["6f7249", "61653f", "7f7551"], "rock": "7c7468", "rock2": "968e80", "kind": [0.05, 0.6, 0.0, 0.35], "patch": 22.0, "river": "505e4c", "boards": [1, 4, 5, 7, 8, 9, 11],
            "sky_top": "3068a4", "sky_middle": "7ea4c2", "sky_horizon": "c4cec8", "fog": "b0bcb4", "fog_density": 0.0013, "sun": "fff0d8", "sun_energy": 0.98, "sun_high": 0.6, "shade": "94acc8", "ambient": 0.43, "glow": 0.3,
            "cloud_light": "ffffff", "cloud_dark": "98a2ae", "clouds": ["scattered", 0.9], "horizon": ["ridges", 0.2],
            "weather": {"rain": [0.2, 0.6], "mist": [0.4, 0.6]},
            "land": {"roll": [20.0, 130.0], "twin": 1.0, "walls": {"gap": [80.0, 250.0], "long": [80.0, 200.0], "high": [4.0, 12.0], "both": 0.45, "bank": 0.25, "steep": 0.4}},
            "road": {"asphalt": "6a6a68", "cracked": 0.5, "dusty": 0.1, "fresh": 0.65},
            "base": [
                {"shape": "oak", "n": 11.0, "x": [17.5, 62.0], "size": [0.75, 1.15], "lean": 0.02, "tint": LEAF},
                {"shape": "maple", "n": 10.0, "x": [17.5, 60.0], "size": [0.75, 1.1], "lean": 0.02, "tint": ["7a8648", "8c8c4a", "6c7c44", "a08c46"]},
                {"shape": "sapling", "n": 5.0, "x": [16.5, 30.0], "size": [0.4, 0.8], "tint": LEAF},
                {"shape": "grass_green", "n": 130.0, "x": [9.2, 20.0], "size": [0.6, 1.1], "verge": true, "thick": 28.0, "tint": MEADOW},
                {"shape": "weeds", "n": 70.0, "x": [9.4, 20.0], "size": [0.7, 1.2], "verge": true, "thick": 34.0, "tint": ["7e8c4c", "949454"]},
                {"shape": "rocks", "n": 1.2, "x": [11.0, 40.0], "size": [0.5, 1.4], "sink": 0.1, "tint": ["8c8478", "7a7266"]}],
            "rows": [{"shape": "grove", "every": 58.0, "x": 62.0, "x_twin": 72.0, "far": true, "gaps": 0.1, "tint": LEAF}, {"shape": "grove", "every": 58.0, "x": 118.0, "shift": 29.0, "far": true, "gaps": 0.1, "tint": LEAF}, {"shape": "guardrail", "every": 8.0, "x": 10.25, "stretch": 260.0, "share": 0.68, "verge": true}],
            "sets": {
                "mixed": {"props": [{"shape": "pine_south", "n": 4.0, "x": [17.0, 70.0], "size": [0.6, 0.9], "tint": PINES}]},
                "clearing": {"props": [{"shape": "grass_green", "n": 22.0, "x": [16.0, 50.0], "size": [1.1, 1.8], "tint": MEADOW}, {"shape": "bales", "n": 1.2, "x": [18.0, 50.0], "size": [0.9, 1.1], "tint": ["ffffff"]}], "sites": [{"shape": "barn", "often": 1.5, "x": [2.0, 14.0], "tint": ["c0a890", "ffffff"]}, {"shape": "farmhouse", "often": 1.5}]},
                "storm": {"props": [{"shape": "snag", "n": 4.0, "x": [16.5, 60.0], "size": [0.9, 1.6], "lean": 0.25, "tint": ["ffffff", "a09484"]}]}},
            "sites": [{"shape": "church", "often": 0.7}, {"shape": "farmhouse", "often": 0.9}, {"shape": "trailer_home", "often": 0.8, "turn": 20}, {"shape": "gas_old", "often": 0.9}, {"shape": "motel", "often": 0.6}, {"shape": "diner", "often": 0.4}, {"shape": "tower_water", "often": 0.4, "x": [10.0, 36.0]}]},
        "smoky": {"name": "Misty mountains", "ground": "666c42", "shoulder": "827e70", "soil": ["6a7044", "5c643c", "7c724c"], "rock": "6e685e", "rock2": "8a8276", "kind": [0.05, 0.5, 0.05, 0.4], "patch": 20.0, "river": "4c5c50", "boards": [1, 4, 5, 7, 8, 9, 11],
            "sky_top": "4a789e", "sky_middle": "90aebc", "sky_horizon": "c8d2d0", "fog": "b2c0c4", "fog_density": 0.0019, "sun": "f8f0dc", "sun_energy": 0.92, "sun_high": 0.55, "shade": "98b0c8", "ambient": 0.46, "glow": 0.3,
            "cloud_light": "f8faf8", "cloud_dark": "98a6b0", "clouds": ["overcast", 0.55], "horizon": ["ridges", 0.0], "weather": {"mist": [1.0, 1.0], "rain": [0.25, 0.5]},
            "land": {"roll": [38.0, 120.0], "twin": 1.0, "overpass": [900.0, 2200.0], "walls": {"gap": [50.0, 170.0], "long": [100.0, 260.0], "high": [7.0, 18.0], "both": 0.45, "bank": 0.2, "steep": 0.35}},
            "road": {"asphalt": "66686a", "cracked": 0.55, "dusty": 0.05, "wet": 0.2, "fresh": 0.6},
            "base": [
                {"shape": "oak", "n": 11.0, "x": [17.5, 62.0], "size": [0.75, 1.1], "lean": 0.03, "tint": LEAF},
                {"shape": "maple", "n": 10.0, "x": [17.5, 60.0], "size": [0.75, 1.1], "lean": 0.03, "tint": ["74824a", "888a4a", "667844", "a88a44"]},
                {"shape": "spruce", "n": 3.0, "x": [18.0, 110.0], "size": [0.6, 1.0], "tint": FIR},
                {"shape": "weeds", "n": 100.0, "x": [9.4, 20.0], "size": [0.7, 1.2], "verge": true, "thick": 34.0, "tint": ["74864a", "889050"]},
                {"shape": "rocks", "n": 3.0, "x": [11.0, 40.0], "size": [0.5, 1.7], "sink": 0.1, "tint": ["847c70", "726a60"]}],
            "rows": [{"shape": "grove", "every": 58.0, "x": 62.0, "x_twin": 72.0, "far": true, "gaps": 0.05, "tint": LEAF}, {"shape": "grove", "every": 58.0, "x": 120.0, "shift": 29.0, "far": true, "gaps": 0.05, "tint": LEAF}, {"shape": "guardrail", "every": 8.0, "x": 10.25, "stretch": 260.0, "share": 0.4, "verge": true}],
            "sets": {
                "hollow": {"sites": [{"shape": "shack", "often": 2.0}, {"shape": "church", "often": 1.2}, {"shape": "trailer_home", "often": 1.2, "turn": 20}]},
                "coal": {"sites": [{"shape": "headframe", "often": 2.0, "x": [4.0, 18.0]}, {"shape": "coal", "often": 2.5, "x": [4.0, 18.0]}], "rows": [{"shape": "track", "every": 20.0, "x": 50.0, "side": 1.0, "far": true}]},
                "rockfall": {"props": [{"shape": "boulders", "n": 1.1, "x": [20.0, 50.0], "size": [0.5, 1.1], "tint": ["847c70", "726a60"]}]}},
            "sites": [{"shape": "chalet", "often": 0.8}, {"shape": "gas_old", "often": 0.8}, {"shape": "motel", "often": 0.6}, {"shape": "farmhouse", "often": 0.5}]},
        "pines": {"name": "Red clay and pines", "ground": "7a704e", "shoulder": "8e7c64", "soil": ["76764d", "986c4c", "696a44"], "rock": "a8623e", "rock2": "c07c54", "kind": [0.3, 0.45, 0.0, 0.25], "patch": 24.0, "river": "7c6044", "boards": [1, 4, 5, 7, 7, 7, 8, 9, 11],
            "sky_top": "3068a6", "sky_middle": "80a8c6", "sky_horizon": "ccd0c4", "fog": "bcc0b0", "fog_density": 0.0013, "sun": "fff0d4", "sun_energy": 1.0, "sun_high": 0.64, "shade": "98aec8", "ambient": 0.43, "glow": 0.35,
            "cloud_light": "ffffff", "cloud_dark": "9ca4b0", "clouds": ["scattered", 1.0], "horizon": ["woods", 0.25],
            "weather": {"rain": [0.25, 0.7]},
            "land": {"roll": [10.0, 130.0], "twin": 1.0, "walls": {"gap": [130.0, 360.0], "long": [80.0, 180.0], "high": [3.0, 8.0], "both": 0.5, "bank": 0.35, "steep": 0.8}},
            "road": {"asphalt": "6e6a66", "cracked": 0.5, "dusty": 0.2, "fresh": 0.65},
            "base": [
                {"shape": "pine_south", "n": 26.0, "x": [17.0, 60.0], "size": [0.65, 1.05], "lean": 0.02, "tint": PINES},
                {"shape": "oak", "n": 2.5, "x": [19.0, 70.0], "size": [0.6, 1.0], "tint": LEAF},
                {"shape": "sapling", "n": 5.0, "x": [16.5, 30.0], "size": [0.4, 0.8], "tint": LEAF},
                {"shape": "kudzu", "n": 0.8, "x": [23.0, 50.0], "size": [0.5, 0.9], "thick": 160.0, "tint": ["7a9448", "6c8840"]},
                {"shape": "grass_green", "n": 120.0, "x": [9.2, 20.0], "size": [0.6, 1.1], "verge": true, "thick": 28.0, "tint": ["9ca258", "b0a868", "8c9a50"]},
                {"shape": "weeds", "n": 50.0, "x": [9.4, 20.0], "size": [0.7, 1.2], "verge": true, "thick": 34.0, "tint": ["7e8c4c", "949454"]}],
            "rows": [{"shape": "pinewall", "every": 58.0, "x": 66.0, "x_twin": 74.0, "far": true, "gaps": 0.1, "tint": PINES}, {"shape": "pinewall", "every": 58.0, "x": 120.0, "shift": 29.0, "far": true, "gaps": 0.1, "tint": PINES}],
            "sets": {
                "kudzu": {"props": [{"shape": "kudzu", "n": 3.6, "x": [22.0, 60.0], "size": [0.6, 1.15], "tint": ["7a9448", "6c8840", "86a050"]}]},
                "plantation": {"props": [{"shape": "pine_south", "n": 12.0, "x": [17.0, 50.0], "size": [0.6, 0.8], "tint": PINES}], "sites": [{"shape": "logs", "often": 2.0, "x": [1.0, 10.0]}]},
                "peach_orchard": {"rows": [{"shape": "orchard", "every": 7.0, "x": 21.0, "x_twin": 43.0, "tint": ["7c9048", "889850"]}, {"shape": "orchard", "every": 7.0, "x": 28.0, "x_twin": 50.0, "tint": ["7c9048", "889850"]}], "sites": [{"shape": "farmhouse", "often": 2.0}]},
                "red_fields": {"props": [{"shape": "grass_dry", "n": 14.0, "x": [17.0, 60.0], "size": [1.0, 1.7], "tint": STRAW}], "sites": [{"shape": "barn", "often": 1.5, "x": [2.0, 14.0], "tint": ["c0a890"]}, {"shape": "church", "often": 1.0}]}},
            "sites": [{"shape": "church", "often": 1.0}, {"shape": "trailer_home", "often": 1.0, "turn": 20}, {"shape": "gas_old", "often": 0.9}, {"shape": "farmhouse", "often": 0.7}, {"shape": "stripmall", "often": 0.4}, {"shape": "motel", "often": 0.6}, {"shape": "tower_water", "often": 0.5, "x": [10.0, 36.0]}]},
        "lowcountry": {"name": "Low country", "ground": "74744a", "shoulder": "928a74", "soil": ["787a4c", "6a6e44", "96885e"], "rock": "84745a", "rock2": "988868", "kind": [0.2, 0.65, 0.0, 0.15], "patch": 26.0, "river": "565c48", "boards": [1, 4, 5, 7, 7, 8, 9, 11],
            "sky_top": "4078a8", "sky_middle": "8cb0c4", "sky_horizon": "ccd4c8", "fog": "bcc6b8", "fog_density": 0.0016, "sun": "fff0d0", "sun_energy": 0.98, "sun_high": 0.6, "shade": "9cb2c8", "ambient": 0.45, "glow": 0.45,
            "cloud_light": "ffffff", "cloud_dark": "9ca8b0", "clouds": ["scattered", 1.0], "horizon": ["woods", 0.35],
            "weather": {"rain": [0.25, 0.7], "mist": [0.6, 0.7]},
            "land": {"roll": [5.0, 70.0, 0.5], "twin": 1.0, "pond": -0.75, "overpass": [520.0, 1500.0]},
            "road": {"asphalt": "72706a", "cracked": 0.5, "dusty": 0.15, "slabs": 0.3, "fresh": 0.65},
            "base": [
                {"shape": "pine_south", "n": 8.0, "x": [17.0, 80.0], "size": [0.7, 1.05], "lean": 0.02, "thick": 120.0, "tint": PINES},
                {"shape": "live_oak", "n": 2.2, "x": [26.0, 80.0], "size": [0.6, 1.0], "tint": ["6c7c48", "607242"]},
                {"shape": "palmetto", "n": 18.0, "x": [11.0, 50.0], "size": [0.7, 1.4], "thick": 50.0, "tint": ["7c9050", "6e8448"]},
                {"shape": "reeds", "n": 22.0, "x": [20.0, 90.0], "size": [0.6, 1.0], "thick": 60.0, "in_water": true, "tint": ["a8a45c", "949a54", "b8ac68"]},
                {"shape": "grass_green", "n": 120.0, "x": [9.2, 20.0], "size": [0.6, 1.1], "verge": true, "thick": 28.0, "tint": ["9ca258", "b0a868", "8c9a50"]}],
            "rows": [{"shape": "pinewall", "every": 58.0, "x": 124.0, "far": true, "gaps": 0.2, "tint": PINES}, {"shape": "pole", "every": 40.0, "x": 19.0, "side": 1.0, "same_way": true, "far": true, "stretch": 1200.0, "share": 0.6}],
            "sets": {
                "marsh": {"props": [{"shape": "reeds", "n": 34.0, "x": [18.0, 90.0], "size": [0.6, 1.0], "in_water": true, "tint": ["a8a45c", "949a54", "b8ac68"]}], "sites": [{"shape": "beach_house", "often": 2.0, "lift": -0.4, "tint": ["a8c0b8", "d8c8a8", "c8a898"]}, {"shape": "boat", "often": 1.5}]},
                "oaks": {"props": [{"shape": "live_oak", "n": 3.4, "x": [25.0, 80.0], "size": [0.7, 1.05], "tint": ["6c7c48", "607242"]}], "sites": [{"shape": "farmhouse", "often": 2.0}, {"shape": "church", "often": 1.0}]},
                "pinewoods": {"props": [{"shape": "pine_south", "n": 12.0, "x": [17.0, 70.0], "size": [0.7, 1.05], "tint": PINES}]}},
            "sites": [{"shape": "motel", "often": 1.0}, {"shape": "gas_old", "often": 0.9}, {"shape": "trailer_home", "often": 0.8, "turn": 20}, {"shape": "stripmall", "often": 0.4}, {"shape": "diner", "often": 0.4}, {"shape": "tower_water", "often": 0.4, "x": [10.0, 36.0]}]},
        "swamp": {"name": "Bayou", "ground": "62683e", "shoulder": "86806a", "soil": ["666e42", "585f3a", "74704a"], "rock": "6a6048", "rock2": "7c7054", "kind": [0.1, 0.6, 0.0, 0.3], "patch": 24.0, "river": "4c5640", "boards": [1, 4, 5, 8, 9, 11],
            "sky_top": "5c8098", "sky_middle": "9cb0ac", "sky_horizon": "ccd0b8", "fog": "b8c0a6", "fog_density": 0.0022, "sun": "f8ecc8", "sun_energy": 0.9, "sun_high": 0.52, "shade": "a4b6bc", "ambient": 0.48, "glow": 0.55,
            "cloud_light": "f8f6ea", "cloud_dark": "98a4a0", "clouds": ["overcast", 0.6], "horizon": ["swamp", 0.3], "weather": {"mist": [1.0, 0.9], "rain": [0.3, 0.8]},
            "land": {"roll": [6.0, 60.0, 0.62], "twin": 1.0, "pond": -0.7, "overpass": [700.0, 1700.0]},
            "road": {"asphalt": "6c6c64", "cracked": 0.6, "dusty": 0.1, "slabs": 0.8, "wet": 0.25, "fresh": 0.55},
            "base": [
                {"shape": "cypress", "n": 12.0, "x": [19.0, 70.0], "size": [0.65, 1.05], "lean": 0.03, "in_water": true, "tint": ["74824c", "687844", "82885a"]},
                {"shape": "cypress", "n": 6.0, "x": [60.0, 170.0], "size": [0.8, 1.15], "far": true, "in_water": true, "tint": ["6c7a4a", "7a8254"]},
                {"shape": "reeds", "n": 18.0, "x": [15.0, 70.0], "size": [0.6, 1.0], "thick": 50.0, "in_water": true, "tint": ["8c9450", "a09c5c", "7c8848"]},
                {"shape": "palmetto", "n": 12.0, "x": [11.0, 40.0], "size": [0.7, 1.3], "thick": 40.0, "tint": ["6e8846", "7c904e"]},
                {"shape": "weeds", "n": 110.0, "x": [9.2, 20.0], "size": [0.7, 1.3], "verge": true, "thick": 30.0, "tint": ["74884a", "8a9452"]}],
            "rows": [{"shape": "pole", "every": 40.0, "x": 19.0, "side": 1.0, "same_way": true, "far": true, "stretch": 1200.0, "share": 0.45, "lean": 0.06}, {"shape": "guardrail", "every": 8.0, "x": 10.25, "stretch": 260.0, "share": 0.5, "verge": true}],
            "sets": {
                "cypress": {"props": [{"shape": "cypress", "n": 7.0, "x": [19.0, 80.0], "size": [0.7, 1.1], "in_water": true, "tint": ["74824c", "687844"]}]},
                "cane": {"rows": [{"shape": "corn", "every": 16.0, "x": 21.0, "x_twin": 43.0, "tint": ["8a9c4c", "7c9044"]}, {"shape": "corn", "every": 16.0, "x": 28.5, "x_twin": 50.0, "tint": ["8a9c4c", "7c9044"]}], "sites": [{"shape": "farmhouse", "often": 1.5}]},
                "shrimpers": {"sites": [{"shape": "boat", "often": 4.0, "any_turn": true}, {"shape": "beach_house", "often": 3.0, "lift": -0.4, "tint": ["a8c0b8", "d8c8a8", "c8a898"]}]},
                "oaks": {"props": [{"shape": "live_oak", "n": 2.6, "x": [25.0, 80.0], "size": [0.6, 1.0], "tint": ["647644", "586c3e"]}]}},
            "sites": [{"shape": "beach_house", "often": 1.2, "lift": -0.4, "tint": ["a8c0b8", "d8c8a8", "c8a898"]}, {"shape": "boat", "often": 0.9, "any_turn": true}, {"shape": "shack", "often": 1.0}, {"shape": "gas_old", "often": 0.8}, {"shape": "trailer_home", "often": 0.8, "turn": 20}, {"shape": "motel", "often": 0.3}]},
        "petro": {"name": "Refinery row", "ground": "76724e", "shoulder": "868072", "soil": ["7a7650", "6a6846", "8c8260"], "rock": "6a6048", "rock2": "7c7054", "kind": [0.25, 0.5, 0.0, 0.25], "patch": 26.0, "river": "545a48", "boards": [1, 4, 5, 7, 8, 9, 10, 11],
            "sky_top": "647f92", "sky_middle": "a2a89c", "sky_horizon": "d0c4a4", "fog": "c0b696", "fog_density": 0.0021, "sun": "fce4bc", "sun_energy": 0.94, "sun_high": 0.5, "shade": "a8b0b8", "ambient": 0.47, "glow": 0.6,
            "cloud_light": "f4ead8", "cloud_dark": "98968e", "clouds": ["overcast", 0.6], "horizon": ["works", 0.05, "f0e4cc"],
            "weather": {"rain": [0.2, 0.6], "mist": [0.5, 0.5]},
            "land": {"roll": [3.0, 90.0, 0.35], "twin": 1.0, "pond": -0.8, "overpass": [300.0, 900.0]},
            "road": {"asphalt": "6a6862", "cracked": 0.65, "dusty": 0.15, "slabs": 0.9, "fresh": 0.55},
            "base": [
                {"shape": "refinery", "n": 0.16, "x": [100.0, 230.0], "size": [0.8, 1.2], "far": true, "turn": 20, "no_shade": true, "tint": ["ffffff", "e0d4c0"]},
                {"shape": "stack", "n": 0.12, "x": [90.0, 240.0], "size": [0.7, 1.3], "far": true, "tint": ["ffffff"]},
                {"shape": "weeds", "n": 100.0, "x": [9.2, 20.0], "size": [0.7, 1.3], "verge": true, "thick": 30.0, "tint": ["8a8c58", "a09468"]},
                {"shape": "reeds", "n": 8.0, "x": [16.0, 70.0], "size": [0.6, 1.0], "thick": 60.0, "in_water": true, "tint": ["a8a45c", "949a54"]},
                {"shape": "oak", "n": 0.9, "x": [26.0, 110.0], "size": [0.6, 0.9], "clump": [1, 3, 6.0], "tint": ["6c7848", "788050"]}],
            "rows": [{"shape": "pylon", "every": 90.0, "x": 70.0, "side": -1.0, "same_way": true, "far": true}, {"shape": "chainfence", "every": 8.0, "x": 17.0, "x_twin": 40.0, "stretch": 320.0, "share": 0.4}, {"shape": "lamp", "every": 46.0, "x": 10.9, "side": 1.0, "stretch": 700.0, "share": 0.5}],
            "sets": {
                "refinery": {"sites": [{"shape": "refinery", "often": 5.0, "x": [2.0, 10.0], "clear": 0.0, "tint": ["ffffff", "e0d4c0"]}]},
                "tank_farm": {"sites": [{"shape": "oil_tanks", "often": 4.0}, {"shape": "warehouse", "often": 1.0}]},
                "rail_yard": {"rows": [{"shape": "track", "every": 20.0, "x": 56.0, "side": 1.0, "far": true}, {"shape": "hopper", "every": 15.0, "x": 56.0, "side": 1.0, "far": true, "share": 0.4, "stretch": 160.0, "tint": ["8a6a54", "7a7470", "6a5a50"]}]}},
            "sites": [{"shape": "oil_tanks", "often": 1.5}, {"shape": "refinery", "often": 0.9, "x": [2.0, 14.0], "clear": 0.0}, {"shape": "stripmall", "often": 0.6}, {"shape": "motel", "often": 0.5}, {"shape": "warehouse", "often": 0.6}, {"shape": "gas_old", "often": 0.6}]},
        "florida": {"name": "Florida", "ground": "787b4b", "shoulder": "a09880", "soil": ["7c8051", "6d7345", "a49a77"], "rock": "a89c7c", "rock2": "b8ac8c", "kind": [0.3, 0.7, 0.0, 0.0], "patch": 28.0, "river": "4a5c50", "boards": [0, 4, 5, 7, 7, 8, 9, 11],
            "sky_top": "2068b0", "sky_middle": "6ca8d0", "sky_horizon": "ccdad8", "fog": "bccccc", "fog_density": 0.0012, "sun": "fff4dc", "sun_energy": 1.05, "sun_high": 0.74, "shade": "98b4d0", "ambient": 0.44, "glow": 0.35,
            "cloud_light": "ffffff", "cloud_dark": "98a8bc", "clouds": ["scattered", 1.0], "horizon": ["woods", 0.3],
            "weather": {"rain": [0.35, 1.0]},
            "land": {"roll": [3.0, 80.0, 0.42], "twin": 1.0, "pond": -0.8},
            "road": {"asphalt": "74726c", "cracked": 0.4, "dusty": 0.15, "fresh": 0.75},
            "base": [
                {"shape": "pine_south", "n": 6.0, "x": [17.0, 90.0], "size": [0.6, 0.95], "lean": 0.03, "thick": 120.0, "tint": PINES},
                {"shape": "palm", "n": 2.6, "x": [17.0, 70.0], "size": [0.7, 1.15], "thick": 90.0, "tint": ["8a9c52", "7c9048"]},
                {"shape": "palmetto", "n": 34.0, "x": [11.0, 60.0], "size": [0.7, 1.4], "thick": 60.0, "tint": ["84985a", "74904c"]},
                {"shape": "grass_green", "n": 160.0, "x": [9.2, 20.0], "size": [0.6, 1.1], "verge": true, "thick": 28.0, "tint": ["9cac58", "aeae68", "88a04e"]},
                {"shape": "reeds", "n": 8.0, "x": [18.0, 80.0], "size": [0.6, 1.0], "thick": 60.0, "in_water": true, "tint": ["949a54", "a8a45c"]}],
            "rows": [{"shape": "pinewall", "every": 58.0, "x": 130.0, "far": true, "gaps": 0.35, "tint": PINES}, {"shape": "lamp", "every": 46.0, "x": 10.9, "side": 1.0, "stretch": 900.0, "share": 0.65}],
            "sets": {
                "palms": {"rows": [{"shape": "palm", "every": 14.0, "x": 17.6, "x_twin": 40.5, "gaps": 0.15, "lean": 0.08, "tint": ["8a9c52", "7c9048"]}], "sites": [{"shape": "motel", "often": 2.0}, {"shape": "stripmall", "often": 1.0}]},
                "flatwoods": {"props": [{"shape": "pine_south", "n": 10.0, "x": [17.0, 70.0], "size": [0.6, 0.95], "tint": PINES}]},
                "groves": {"rows": [{"shape": "orchard", "every": 7.0, "x": 21.0, "x_twin": 43.0, "tint": ["6c8840", "78904a"]}, {"shape": "orchard", "every": 7.0, "x": 28.0, "x_twin": 50.0, "tint": ["6c8840", "78904a"]}], "sites": [{"shape": "warehouse", "often": 1.5}]},
                "sawgrass": {"props": [{"shape": "reeds", "n": 30.0, "x": [18.0, 90.0], "size": [0.6, 1.0], "in_water": true, "tint": ["b0a860", "9ca058"]}], "sites": [{"shape": "boat", "often": 1.0, "any_turn": true}]}},
            "sites": [{"shape": "motel", "often": 1.1}, {"shape": "stripmall", "often": 0.9}, {"shape": "houses", "often": 1.0}, {"shape": "beach_house", "often": 0.6, "tint": ["a8c8c0", "e0c8a0", "d8a8a0"]}, {"shape": "gas_old", "often": 0.6}, {"shape": "tower_water", "often": 0.5, "x": [10.0, 40.0]}, {"shape": "boat", "often": 0.4, "any_turn": true}, {"shape": "diner", "often": 0.4}]},
        # ---------- the north
        "north": {"name": "Maple country", "ground": "74704a", "shoulder": "86827a", "soil": ["787850", "8a6c44", "66683e"], "rock": "72706e", "rock2": "908c88", "kind": [0.05, 0.45, 0.05, 0.45], "patch": 20.0, "river": "46585a", "boards": [1, 4, 5, 8, 9, 11],
            "sky_top": "2e64a4", "sky_middle": "7aa2c6", "sky_horizon": "c8d0d4", "fog": "b4bec2", "fog_density": 0.0012, "sun": "fff0d8", "sun_energy": 0.98, "sun_high": 0.5, "shade": "94aaca", "ambient": 0.42, "glow": 0.3,
            "cloud_light": "ffffff", "cloud_dark": "98a2b2", "clouds": ["scattered", 0.9], "horizon": ["ridges", 0.3, "f0dcc8"],
            "weather": {"rain": [0.2, 0.6], "mist": [0.4, 0.5]},
            "land": {"roll": [18.0, 120.0], "twin": 1.0, "walls": {"gap": [80.0, 250.0], "long": [70.0, 180.0], "high": [4.0, 11.0], "both": 0.5, "bank": 0.2, "steep": 0.28}},
            "road": {"asphalt": "646668", "cracked": 0.65, "dusty": 0.05, "fresh": 0.55},
            "base": [
                {"shape": "maple", "n": 12.0, "x": [17.5, 60.0], "size": [0.65, 1.05], "lean": 0.02, "tint": AUTUMN},
                {"shape": "birch", "n": 5.0, "x": [17.0, 60.0], "size": [0.7, 1.15], "thick": 70.0, "tint": ["c8a848", "b89c4c", "a09c50"]},
                {"shape": "spruce", "n": 10.0, "x": [17.0, 60.0], "size": [0.5, 0.9], "thick": 90.0, "tint": FIR},
                {"shape": "sapling", "n": 5.0, "x": [16.5, 30.0], "size": [0.4, 0.8], "tint": AUTUMN},
                {"shape": "grass_dry", "n": 110.0, "x": [9.2, 20.0], "size": [0.6, 1.1], "verge": true, "thick": 28.0, "tint": ["b8a868", "a8a060"]},
                {"shape": "rocks", "n": 2.6, "x": [11.0, 40.0], "size": [0.5, 1.7], "sink": 0.15, "tint": ["8a8886", "787674"]}],
            "rows": [{"shape": "grove", "every": 58.0, "x": 64.0, "x_twin": 74.0, "far": true, "gaps": 0.12, "tint": ["a07c48", "8c8048", "a86a40"]}, {"shape": "pinewall", "every": 58.0, "x": 120.0, "shift": 29.0, "far": true, "gaps": 0.1, "tint": ["566a50", "5e6e50"]}, {"shape": "guardrail", "every": 8.0, "x": 10.25, "stretch": 260.0, "share": 0.6, "verge": true}],
            "sets": {
                "spruce": {"props": [{"shape": "spruce", "n": 9.0, "x": [17.0, 70.0], "size": [0.6, 1.0], "tint": FIR}]},
                "village": {"sites": [{"shape": "church", "often": 2.0}, {"shape": "farmhouse", "often": 2.0}, {"shape": "barn", "often": 1.5, "x": [2.0, 14.0]}], "props": [{"shape": "grass_green", "n": 20.0, "x": [16.0, 50.0], "size": [1.0, 1.6], "tint": MEADOW}]},
                "timber": {"sites": [{"shape": "logs", "often": 3.0, "x": [1.0, 10.0]}], "props": [{"shape": "snag", "n": 3.0, "x": [16.5, 50.0], "size": [0.5, 0.9], "lean": 0.08, "tint": ["ffffff"]}]}},
            "sites": [{"shape": "farmhouse", "often": 1.0}, {"shape": "barn", "often": 0.8, "x": [2.0, 14.0]}, {"shape": "church", "often": 0.7}, {"shape": "chalet", "often": 0.7}, {"shape": "diner", "often": 0.6}, {"shape": "motel", "often": 0.6}, {"shape": "gas_old", "often": 0.6}]},
        "northwoods": {"name": "North woods", "ground": "656746", "shoulder": "827e74", "soil": ["696c4a", "5a5f3f", "7d7253"], "rock": "62605e", "rock2": "7e7a76", "kind": [0.05, 0.5, 0.0, 0.45], "patch": 22.0, "river": "3e5056", "boards": [4, 5, 8, 9, 10, 11],
            "sky_top": "3468a2", "sky_middle": "84a6c0", "sky_horizon": "c8d0d0", "fog": "b4c0c2", "fog_density": 0.0013, "sun": "fcf0dc", "sun_energy": 0.95, "sun_high": 0.48, "shade": "98aeca", "ambient": 0.44, "glow": 0.3,
            "cloud_light": "fafcff", "cloud_dark": "98a4b2", "clouds": ["scattered", 1.0], "horizon": ["conifers", 0.25],
            "weather": {"rain": [0.2, 0.6], "mist": [0.6, 0.6]},
            "land": {"roll": [7.0, 80.0, 0.45], "twin": 1.0, "pond": -0.9, "walls": {"gap": [240.0, 560.0], "long": [70.0, 150.0], "high": [2.5, 6.0], "both": 0.5, "bank": 0.2, "steep": 0.35}},
            "road": {"asphalt": "66686a", "cracked": 0.7, "dusty": 0.05, "fresh": 0.55},
            "base": [
                {"shape": "spruce", "n": 18.0, "x": [17.0, 60.0], "size": [0.5, 0.95], "lean": 0.02, "tint": FIR},
                {"shape": "birch", "n": 7.0, "x": [17.0, 70.0], "size": [0.7, 1.15], "thick": 80.0, "clump": [1, 2, 3.0], "tint": ["c0a448", "a89c4e", "8c944e"]},
                {"shape": "reeds", "n": 8.0, "x": [18.0, 70.0], "size": [0.6, 0.9], "thick": 60.0, "in_water": true, "tint": ["a8a060", "94945a"]},
                {"shape": "grass_dry", "n": 120.0, "x": [9.2, 20.0], "size": [0.6, 1.1], "verge": true, "thick": 28.0, "tint": ["b8a868", "a0a05c"]},
                {"shape": "rocks", "n": 1.6, "x": [11.0, 40.0], "size": [0.5, 1.5], "sink": 0.15, "tint": ["7a7876", "686664"]}],
            "rows": [{"shape": "pinewall", "every": 58.0, "x": 70.0, "x_twin": 78.0, "far": true, "gaps": 0.25, "tint": ["54684e", "5e7054"]}, {"shape": "pinewall", "every": 58.0, "x": 126.0, "shift": 29.0, "far": true, "gaps": 0.1, "tint": ["54684e", "5e7054"]}],
            "sets": {
                "birches": {"props": [{"shape": "birch", "n": 8.0, "x": [17.0, 70.0], "size": [0.8, 1.2], "tint": ["c0a448", "a89c4e"]}]},
                "lakes": {"sites": [{"shape": "chalet", "often": 2.5}, {"shape": "boat", "often": 0.6, "any_turn": true}], "props": [{"shape": "reeds", "n": 16.0, "x": [18.0, 80.0], "size": [0.6, 0.9], "in_water": true, "tint": ["a8a060"]}]},
                "logging": {"sites": [{"shape": "logs", "often": 4.0, "x": [1.0, 10.0]}]}},
            "sites": [{"shape": "chalet", "often": 1.2}, {"shape": "logs", "often": 0.8, "x": [1.0, 10.0]}, {"shape": "gas_old", "often": 0.8}, {"shape": "motel", "often": 0.6}, {"shape": "diner", "often": 0.5}, {"shape": "tower_water", "often": 0.4, "x": [10.0, 36.0]}]},
        # ---------- the far west
        "forest": {"name": "Rain forest", "ground": "565e3a", "shoulder": "74746c", "soil": ["5a633c", "4c5634", "6c6444"], "rock": "565650", "rock2": "6e6e66", "kind": [0.0, 0.5, 0.05, 0.45], "patch": 18.0, "river": "465854", "boards": [4, 5, 8, 9, 11],
            "sky_top": "6a7c8a", "sky_middle": "98a6ac", "sky_horizon": "bcc6c6", "fog": "a8b6b8", "fog_density": 0.0024, "sun": "e8ecec", "sun_energy": 0.74, "sun_high": 0.6, "shade": "a4b6c4", "ambient": 0.56, "glow": 0.15,
            "cloud_light": "dce2e4", "cloud_dark": "88949c", "clouds": ["overcast", 0.95], "horizon": ["conifers", 0.2], "weather": {"rain": [0.8, 0.9], "mist": [1.0, 0.8]},
            "land": {"roll": [20.0, 120.0], "twin": 1.0, "walls": {"gap": [90.0, 280.0], "long": [80.0, 200.0], "high": [4.0, 12.0], "both": 0.45, "bank": 0.3, "steep": 0.45}},
            "road": {"asphalt": "545a5e", "cracked": 0.5, "dusty": 0.0, "wet": 0.85, "fresh": 0.65},
            "base": [
                {"shape": "fir", "n": 28.0, "x": [17.0, 60.0], "size": [0.75, 1.45], "lean": 0.02, "tint": FIR},
                {"shape": "maple", "n": 1.6, "x": [18.0, 50.0], "size": [0.6, 0.9], "tint": ["74864a", "88904c"]},
                {"shape": "weeds", "n": 150.0, "x": [9.2, 20.0], "size": [0.8, 1.4], "verge": true, "thick": 30.0, "tint": ["6a8448", "5e7a42", "7c8c50"]},
                {"shape": "sapling", "n": 4.0, "x": [16.5, 30.0], "size": [0.35, 0.7], "tint": ["6a8046", "7a8a4c"]},
                {"shape": "rocks", "n": 1.6, "x": [11.0, 40.0], "size": [0.5, 1.6], "sink": 0.15, "tint": ["66685e", "565850"]}],
            "rows": [{"shape": "pinewall", "every": 58.0, "x": 64.0, "x_twin": 74.0, "far": true, "gaps": 0.05, "tint": ["4c6248", "54684e"]}, {"shape": "pinewall", "every": 58.0, "x": 116.0, "shift": 29.0, "far": true, "gaps": 0.05, "tint": ["4c6248", "54684e"]}, {"shape": "guardrail", "every": 8.0, "x": 10.25, "stretch": 260.0, "share": 0.6, "verge": true}],
            "sets": {
                "old_growth": {"props": [{"shape": "fir", "n": 8.0, "x": [17.0, 60.0], "size": [1.4, 2.0], "tint": ["4a5e44", "52684a"]}]},
                "clearcut": {"props": [{"shape": "snag", "n": 4.0, "x": [16.5, 70.0], "size": [0.3, 0.6], "lean": 0.1, "tint": ["ffffff"]}], "sites": [{"shape": "logs", "often": 4.0, "x": [1.0, 10.0]}]},
                "alders": {"props": [{"shape": "birch", "n": 7.0, "x": [17.0, 60.0], "size": [0.7, 1.1], "tint": ["7c8c4a", "8c9450"]}]}},
            "sites": [{"shape": "logs", "often": 1.2, "x": [1.0, 10.0]}, {"shape": "chalet", "often": 0.9}, {"shape": "gas_old", "often": 0.8}, {"shape": "motel", "often": 0.6}, {"shape": "diner", "often": 0.5}, {"shape": "trailer_home", "often": 0.6, "turn": 20}]},
        "columbia": {"name": "River gorge", "ground": "938560", "shoulder": "8a8272", "soil": ["998a64", "8a7d56", "a49472"], "rock": "54483e", "rock2": "72624e", "kind": [0.2, 0.65, 0.0, 0.15], "patch": 30.0, "river": "48666c", "boards": [0, 4, 5, 8, 10, 11],
            "sky_top": "2a60a0", "sky_middle": "76a0c4", "sky_horizon": "ccd0c8", "fog": "bcc2bc", "fog_density": 0.001, "sun": "fff0d6", "sun_energy": 1.02, "sun_high": 0.55, "shade": "96accc", "ambient": 0.41, "glow": 0.35,
            "cloud_light": "ffffff", "cloud_dark": "9ca6b4", "clouds": ["streaks", 0.8], "horizon": ["hills", 0.1, "f0dca8"],
            "water": {"color": "48666c", "side": -1, "from": 50.0},
            "land": {"roll": [44.0, 170.0], "twin": 1.0, "creeks": [], "overpass": [], "walls": {"gap": [60.0, 200.0], "long": [110.0, 280.0], "high": [7.0, 18.0], "both": 0.0, "bank": 0.0, "steep": 0.35}},
            "road": {"asphalt": "6c6a68", "cracked": 0.5, "dusty": 0.25, "fresh": 0.6},
            "base": [
                {"shape": "grass_dry", "n": 170.0, "x": [9.2, 20.0], "size": [0.6, 1.1], "verge": true, "thick": 26.0, "tint": STRAW},
                {"shape": "grass_dry", "n": 16.0, "x": [16.0, 80.0], "size": [1.0, 1.8], "tint": STRAW},
                {"shape": "sage", "n": 9.0, "x": [11.0, 80.0], "size": [0.6, 1.1], "thick": 80.0, "tint": SAGE},
                {"shape": "rocks", "n": 4.0, "x": [11.0, 50.0], "size": [0.6, 2.0], "sink": 0.1, "tint": ["6c5e50", "5a4e44"]},
                {"shape": "boulders", "n": 0.5, "x": [24.0, 60.0], "size": [0.5, 1.0], "tint": ["6c5e50", "5a4e44"]}],
            "rows": [{"shape": "pole", "every": 40.0, "x": 25.0, "side": 1.0, "same_way": true, "far": true, "stretch": 1500.0, "share": 0.5}, {"shape": "track", "every": 20.0, "x": 44.5, "side": -1.0, "far": true, "stretch": 3000.0, "share": 0.4}],
            "sets": {
                "wind_farm": {"props": [{"shape": "turbine", "n": 0.5, "x": [120.0, 300.0], "side": 1.0, "size": [0.7, 0.9], "turn": 22, "far": true, "no_shade": true, "tint": ["ffffff"]}]},
                "pines": {"props": [{"shape": "ponderosa", "n": 5.0, "x": [17.0, 90.0], "size": [0.6, 1.0], "tint": ["66784e", "5c6e48"]}]},
                "orchard": {"rows": [{"shape": "orchard", "every": 7.0, "x": 22.0, "side": 1.0, "tint": ["7c8c4a", "8c9450"]}, {"shape": "orchard", "every": 7.0, "x": 29.0, "side": 1.0, "tint": ["7c8c4a", "8c9450"]}]}},
            "sites": [{"shape": "gas_old", "often": 0.8, "side": 1.0}, {"shape": "shack", "often": 0.7, "side": 1.0}, {"shape": "motel", "often": 0.4, "side": 1.0}, {"shape": "warehouse", "often": 0.4, "side": 1.0}]},
        "coast": {"name": "California coast", "ground": "9a8e65", "shoulder": "9a9078", "soil": ["a09267", "8d8359", "ab9f7a"], "rock": "a88c64", "rock2": "c0a47c", "kind": [0.3, 0.6, 0.0, 0.1], "patch": 26.0, "river": "4a6c74", "boards": [0, 4, 5, 6, 8, 10, 11],
            "sky_top": "1f66aa", "sky_middle": "6ca6cc", "sky_horizon": "d0dad8", "fog": "c0ced0", "fog_density": 0.0011, "sun": "fff2d8", "sun_energy": 1.04, "sun_high": 0.6, "shade": "98b2d0", "ambient": 0.42, "glow": 0.45,
            "cloud_light": "ffffff", "cloud_dark": "a4b0bc", "clouds": ["streaks", 0.6], "horizon": ["coast", 0.1],
            "water": {"color": "2c5c74", "side": -1, "from": 50.0},      # open water on that side, starting this far from the centre line
            "weather": {"mist": [0.4, 0.6]},
            "land": {"roll": [22.0, 140.0], "twin": 1.0, "creeks": [700.0, 1600.0], "overpass": [], "walls": {"gap": [120.0, 340.0], "long": [80.0, 200.0], "high": [4.0, 12.0], "both": 0.0, "bank": 0.0, "steep": 0.6}},
            "road": {"asphalt": "72706c", "cracked": 0.4, "dusty": 0.2, "slabs": 0.4, "fresh": 0.7},
            "base": [
                {"shape": "sage", "n": 22.0, "x": [10.5, 80.0], "size": [0.7, 1.3], "thick": 70.0, "tint": ["848e5c", "788452", "96986c"]},
                {"shape": "palm_fan", "n": 0.9, "x": [17.0, 60.0], "size": [0.7, 1.05], "thick": 200.0, "tint": ["7c8c4c", "8a9454"]},
                {"shape": "live_oak", "n": 0.7, "x": [26.0, 100.0], "side": 1.0, "size": [0.5, 0.8], "tint": ["6c7a48", "606e42"]},
                {"shape": "grass_dry", "n": 150.0, "x": [9.2, 20.0], "size": [0.6, 1.2], "verge": true, "thick": 26.0, "tint": STRAW},
                {"shape": "yucca", "n": 2.0, "x": [11.0, 40.0], "size": [0.6, 1.0], "tint": ["9ca470"]},
                {"shape": "rocks", "n": 1.6, "x": [11.0, 50.0], "size": [0.5, 1.6], "sink": 0.1, "tint": ["b09870", "988260"]}],
            "rows": [{"shape": "pole", "every": 40.0, "x": 25.0, "side": 1.0, "same_way": true, "far": true, "stretch": 1200.0, "share": 0.45}, {"shape": "track", "every": 20.0, "x": 44.0, "side": -1.0, "far": true, "stretch": 2400.0, "share": 0.5}],
            "sets": {
                "palms": {"rows": [{"shape": "palm_fan", "every": 16.0, "x": 18.0, "x_twin": 40.5, "gaps": 0.2, "lean": 0.04, "tint": ["7c8c4c", "8a9454"]}], "sites": [{"shape": "motel", "often": 2.0, "side": 1.0}, {"shape": "diner", "often": 1.5, "side": 1.0}]},
                "beach": {"sites": [{"shape": "beach_house", "often": 3.0, "lift": -0.3, "tint": ["a8c0b8", "d8c8a8", "c8a898"]}, {"shape": "boat", "often": 1.0, "any_turn": true}]},
                "chaparral": {"props": [{"shape": "sage", "n": 22.0, "x": [16.0, 90.0], "size": [1.0, 1.7], "tint": ["788452", "6c7a4a"]}]}},
            "sites": [{"shape": "motel", "often": 0.9, "side": 1.0}, {"shape": "gas_old", "often": 0.8, "side": 1.0}, {"shape": "diner", "often": 0.6, "side": 1.0}, {"shape": "houses", "often": 0.9, "side": 1.0}, {"shape": "stripmall", "often": 0.5, "side": 1.0}]},
        "golden": {"name": "Golden hills", "ground": "a29266", "shoulder": "968c76", "soil": ["a69569", "97875b", "a99c78"], "rock": "967c58", "rock2": "b09670", "kind": [0.2, 0.8, 0.0, 0.0], "patch": 40.0, "river": "4c6460", "boards": [0, 4, 5, 8, 9, 10, 11],
            "sky_top": "2662a6", "sky_middle": "76a4ca", "sky_horizon": "d4d2c0", "fog": "c8c4b0", "fog_density": 0.0009, "sun": "fff0d0", "sun_energy": 1.05, "sun_high": 0.6, "shade": "9ab0d0", "ambient": 0.4, "glow": 0.45,
            "cloud_light": "ffffff", "cloud_dark": "a4acb8", "clouds": ["streaks", 0.45], "horizon": ["hills", 0.15, "ffe8a8"],
            "land": {"roll": [26.0, 150.0], "twin": 1.0, "walls": {"gap": [110.0, 320.0], "long": [80.0, 210.0], "high": [4.0, 12.0], "both": 0.4, "bank": 0.3, "steep": 1.0}},
            "road": {"asphalt": "72706c", "cracked": 0.45, "dusty": 0.25, "slabs": 0.4, "fresh": 0.65},
            "base": [
                {"shape": "grass_dry", "n": 200.0, "x": [9.2, 20.0], "size": [0.6, 1.2], "verge": true, "thick": 28.0, "tint": ["d4ba78", "c4a868"]},
                {"shape": "grass_dry", "n": 14.0, "x": [16.0, 80.0], "size": [1.0, 1.7], "tint": ["d4ba78", "c4a868"]},
                {"shape": "live_oak", "n": 1.8, "x": [26.0, 140.0], "size": [0.5, 0.95], "thick": 160.0, "tint": ["646f40", "58663a", "707a48"]},
                {"shape": "sage", "n": 5.0, "x": [11.0, 70.0], "size": [0.7, 1.2], "thick": 80.0, "tint": ["848e5c", "788452"]}],
            "rows": [{"shape": "fence", "every": 16.0, "x": 17.2, "x_twin": 40.0, "stretch": 800.0, "share": 0.3}, {"shape": "pylon", "every": 90.0, "x": 84.0, "side": 1.0, "same_way": true, "far": true, "stretch": 2600.0, "share": 0.55}],
            "sets": {
                "oaks": {"props": [{"shape": "live_oak", "n": 2.6, "x": [26.0, 110.0], "size": [0.6, 1.0], "tint": ["646f40", "58663a"]}]},
                "wind_farm": {"props": [{"shape": "turbine", "n": 0.6, "x": [110.0, 300.0], "size": [0.5, 0.75], "turn": 22, "far": true, "no_shade": true, "tint": ["ffffff"]}]},
                "burn": {"props": [{"shape": "snag", "n": 3.0, "x": [18.0, 90.0], "size": [0.8, 1.5], "lean": 0.06, "tint": ["3a3634", "4a4440"]}]}},
            "sites": [{"shape": "gas_old", "often": 0.8}, {"shape": "barn", "often": 0.7, "x": [4.0, 24.0], "tint": ["c0a890"]}, {"shape": "motel", "often": 0.5}, {"shape": "water_tank", "often": 0.5, "x": [4.0, 20.0]}, {"shape": "trailer_home", "often": 0.5, "turn": 20}]},
        "valley": {"name": "Orchard valley", "ground": "93835d", "shoulder": "948a74", "soil": ["978661", "887955", "9e916e"], "rock": "8e7858", "rock2": "a89070", "kind": [0.55, 0.45, 0.0, 0.0], "patch": 40.0, "fields": ["907d58", "7e8454", "a6976c", "747f4d"], "river": "506864", "boards": [0, 4, 5, 8, 9, 10, 11],
            "sky_top": "4878a6", "sky_middle": "98b0bc", "sky_horizon": "d8d0b4", "fog": "ccc2a4", "fog_density": 0.0016, "sun": "ffecc8", "sun_energy": 1.0, "sun_high": 0.56, "shade": "a4b2c4", "ambient": 0.43, "glow": 0.55,
            "cloud_light": "fff8ea", "cloud_dark": "b0aca4", "clouds": ["streaks", 0.4], "horizon": ["hills", 0.6, "f0dcb8"],
            "weather": {"dust": [0.4, 0.4]},
            "land": {"roll": [2.5, 240.0], "twin": 1.0},
            "road": {"asphalt": "74706a", "cracked": 0.5, "dusty": 0.35, "slabs": 0.6, "fresh": 0.6},
            "base": [
                {"shape": "grass_dry", "n": 130.0, "x": [9.2, 20.0], "size": [0.6, 1.1], "verge": true, "thick": 28.0, "tint": STRAW},
                {"shape": "tumble", "n": 1.4, "x": [8.6, 20.0], "size": [0.7, 1.3], "verge": true, "tint": ["c8b48c"]},
                {"shape": "palm_fan", "n": 0.3, "x": [26.0, 90.0], "size": [0.8, 1.1], "clump": [1, 4, 8.0], "tint": ["7c8c4c"]}],
            "rows": [{"shape": "orchard", "every": 7.0, "x": 23.0, "x_twin": 44.0, "stretch": 560.0, "share": 0.45, "tint": ["768a46", "6a8040", "84944e"]}, {"shape": "orchard", "every": 7.0, "x": 30.0, "x_twin": 51.0, "shift": 3.5, "stretch": 560.0, "share": 0.45, "tint": ["768a46", "6a8040", "84944e"]},
                {"shape": "pole", "every": 40.0, "x": 18.6, "side": 1.0, "same_way": true, "far": true, "stretch": 1500.0, "share": 0.4}],
            "sets": {
                "almonds": {"rows": [{"shape": "orchard", "every": 7.0, "x": 37.0, "x_twin": 58.0, "tint": ["768a46", "84944e"]}, {"shape": "orchard", "every": 7.0, "x": 44.0, "x_twin": 65.0, "shift": 3.5, "tint": ["768a46", "84944e"]}]},
                "dead_orchard": {"props": [{"shape": "snag", "n": 9.0, "x": [20.0, 70.0], "size": [0.35, 0.5], "tint": ["8a7c70", "ffffff"]}]},
                "vines": {"rows": [{"shape": "vines", "every": 16.0, "x": 21.0, "x_twin": 42.0, "tint": ["7c9048", "8c984e"]}, {"shape": "vines", "every": 16.0, "x": 24.5, "x_twin": 45.5, "tint": ["7c9048", "8c984e"]}, {"shape": "vines", "every": 16.0, "x": 28.0, "x_twin": 49.0, "tint": ["7c9048", "8c984e"]}]},
                "works": {"sites": [{"shape": "warehouse", "often": 2.0}, {"shape": "oil_tanks", "often": 1.5}, {"shape": "silo", "often": 1.5}]}},
            "sites": [{"shape": "warehouse", "often": 0.8}, {"shape": "farmhouse", "often": 0.8}, {"shape": "barn", "often": 0.6, "x": [4.0, 24.0], "tint": ["c0a890"]}, {"shape": "gas_old", "often": 0.8}, {"shape": "motel", "often": 0.5}, {"shape": "pivot", "often": 0.5, "x": [10.0, 40.0], "turn": 12}, {"shape": "tower_water", "often": 0.6, "x": [12.0, 50.0]}, {"shape": "diner", "often": 0.4}]},
        # ---------- where people lived
        "suburbs": {"name": "Suburbs", "ground": "6e7050", "shoulder": "8a867c", "soil": ["737654", "65684a", "837d64"], "rock": "7a7468", "rock2": "8e887c", "kind": [0.1, 0.7, 0.0, 0.2], "patch": 24.0, "river": "505c54", "boards": [1, 4, 5, 7, 8, 9, 11],
            "sky_top": "48749e", "sky_middle": "90aaba", "sky_horizon": "ccccc0", "fog": "bcbcb0", "fog_density": 0.0015, "sun": "fff0d8", "sun_energy": 0.95, "sun_high": 0.56, "shade": "a0b0c6", "ambient": 0.45, "glow": 0.35,
            "cloud_light": "f8f8f4", "cloud_dark": "98a0aa", "clouds": ["scattered", 1.0], "horizon": ["skyline", 0.45],
            "land": {"roll": [6.0, 130.0], "twin": 1.0, "overpass": [220.0, 620.0], "creeks": [900.0, 2400.0], "walls": {"gap": [300.0, 700.0], "long": [70.0, 150.0], "high": [2.5, 5.5], "both": 0.5, "bank": 0.4, "steep": 0.7}},
            "road": {"asphalt": "6e6c6a", "cracked": 0.6, "dusty": 0.1, "slabs": 0.7, "fresh": 0.65}, "site_gap": [70.0, 170.0],
            "base": [
                {"shape": "maple", "n": 2.6, "x": [24.0, 80.0], "size": [0.6, 0.95], "tint": ["7a8648", "8c8c4a", "a08c46"]},
                {"shape": "oak", "n": 2.4, "x": [24.0, 80.0], "size": [0.6, 0.95], "tint": LEAF},
                {"shape": "houses", "n": 2.4, "x": [62.0, 130.0], "size": [0.95, 1.1], "turn": 14, "far": true, "tint": ["ffffff", "e8e0d4", "d8dcd8"]},
                {"shape": "weeds", "n": 70.0, "x": [9.4, 20.0], "size": [0.7, 1.2], "verge": true, "thick": 30.0, "tint": ["84904e", "949454"]},
                {"shape": "grass_green", "n": 90.0, "x": [9.2, 20.0], "size": [0.6, 1.1], "verge": true, "thick": 28.0, "tint": MEADOW},
                {"shape": "dead_car", "n": 1.0, "x": [10.8, 15.0], "size": [0.97, 1.05], "turn": 40, "sink": 0.02, "tint": CARS}],
            "rows": [{"shape": "houses", "every": 21.0, "x": 32.0, "x_twin": 49.0, "stretch": 360.0, "share": 0.45, "gaps": 0.12, "far": true, "tint": ["ffffff", "e8e0d4", "d8dcd8", "e0d0c0"]}, {"shape": "soundwall", "every": 12.0, "x": 18.4, "x_twin": 40.4, "stretch": 300.0, "share": 0.52, "tint": ["ffffff", "e4dccc"]}, {"shape": "lamp", "every": 46.0, "x": 10.9, "side": 1.0, "stretch": 900.0, "share": 0.35},
                {"shape": "grove", "every": 58.0, "x": 150.0, "far": true, "gaps": 0.3, "tint": LEAF}],
            "sets": {
                "shops": {"sites": [{"shape": "stripmall", "often": 4.0}, {"shape": "gas_old", "often": 1.0}, {"shape": "diner", "often": 1.0}]},
                "leafy": {"props": [{"shape": "oak", "n": 4.0, "x": [20.0, 70.0], "size": [0.7, 1.05], "tint": LEAF}, {"shape": "maple", "n": 3.0, "x": [20.0, 70.0], "size": [0.7, 1.0], "tint": ["a08c46", "8c8c4a"]}]},
                "offices": {"sites": [{"shape": "midrise", "often": 3.0, "x": [4.0, 24.0], "tint": ["ffffff", "e0d8cc"]}, {"shape": "warehouse", "often": 1.5}]}},
            "sites": [{"shape": "stripmall", "often": 1.4}, {"shape": "midrise", "often": 0.8, "x": [4.0, 30.0]}, {"shape": "warehouse", "often": 0.7}, {"shape": "church", "often": 0.5}, {"shape": "tower_water", "often": 0.6, "x": [10.0, 40.0]}, {"shape": "motel", "often": 0.4}, {"shape": "gas_old", "often": 0.6}]},
        "city": {"name": "City", "ground": "7c786e", "shoulder": "84827c", "soil": ["807c72", "706c64", "8a8478"], "rock": "76726a", "rock2": "8a867e", "kind": [0.3, 0.05, 0.0, 0.65], "patch": 20.0, "river": "505856", "boards": [1, 4, 5, 7, 8, 9, 10, 11],
            "sky_top": "5c7a94", "sky_middle": "98a4a8", "sky_horizon": "c8c0ac", "fog": "b8b0a0", "fog_density": 0.0017, "sun": "fce8cc", "sun_energy": 0.9, "sun_high": 0.5, "shade": "a4aebe", "ambient": 0.46, "glow": 0.45,
            "cloud_light": "f0ece2", "cloud_dark": "90949a", "clouds": ["overcast", 0.55], "horizon": ["skyline", 0.1],
            "land": {"roll": [0.0, 90.0], "twin": 1.0, "overpass": [160.0, 460.0], "creeks": []},
            "road": {"asphalt": "6a6866", "cracked": 0.75, "dusty": 0.15, "slabs": 0.9, "fresh": 0.55}, "site_gap": [60.0, 150.0],
            "base": [
                {"shape": "towers", "n": 1.1, "x": [95.0, 260.0], "size": [0.6, 1.15], "turn": 12, "far": true, "no_shade": true, "tint": ["ffffff", "d8d0c8", "c8ccd0"]},
                {"shape": "midrise", "n": 0.9, "x": [62.0, 110.0], "size": [0.8, 1.2], "turn": 0, "face": true, "far": true, "no_shade": true, "tint": ["ffffff", "e0d8cc", "d0d0d0"]},
                {"shape": "dead_car", "n": 2.2, "x": [10.8, 16.0], "size": [0.97, 1.05], "turn": 60, "sink": 0.02, "tint": CARS + BURNT},
                {"shape": "drums", "n": 1.0, "x": [10.5, 20.0], "size": [0.9, 1.1], "tint": ["ffffff"]},
                {"shape": "weeds", "n": 60.0, "x": [9.2, 20.0], "size": [0.6, 1.1], "verge": true, "thick": 26.0, "tint": ["8a8c58", "a09468"]},
                {"shape": "litter", "n": 8.0, "x": [7.9, 16.0], "size": [0.8, 1.3], "verge": true, "tint": ["ffffff", "d8d0c0"]}],
            "rows": [{"shape": "lamp", "every": 46.0, "x": 10.9, "side": 1.0, "lean": 0.03, "gaps": 0.15}, {"shape": "barrier", "every": 4.0, "x": 10.2, "stretch": 130.0, "share": 0.55, "verge": true}, {"shape": "soundwall", "every": 12.0, "x": 18.4, "x_twin": 40.4, "stretch": 260.0, "share": 0.65, "tint": ["ffffff", "d8ccb8"]},
                {"shape": "rowhouses", "every": 31.0, "x": 24.0, "x_twin": 42.0, "stretch": 300.0, "share": 0.5, "far": true, "gaps": 0.1}],
            "sets": {
                "blocks": {"sites": [{"shape": "midrise", "often": 5.0, "x": [2.0, 8.0], "clear": 2.0, "tint": ["ffffff", "e0d8cc"]}]},
                "warehouses": {"sites": [{"shape": "warehouse", "often": 4.0, "clear": 3.0}, {"shape": "factory", "often": 1.5, "x": [2.0, 12.0], "clear": 3.0}], "rows": [{"shape": "chainfence", "every": 8.0, "x": 17.0, "x_twin": 40.0, "stretch": 200.0, "share": 0.4}]},
                "ruins": {"sites": [{"shape": "car_pile", "often": 2.0, "verge": true, "x": [13.0, 14.5], "turn": 12}, {"shape": "checkpoint", "often": 2.0, "verge": true, "x": [13.5, 15.0], "turn": 5}, {"shape": "gas_burnt", "often": 1.5}]}},
            "sites": [{"shape": "midrise", "often": 2.0, "x": [2.0, 10.0], "clear": 2.0}, {"shape": "warehouse", "often": 1.0}, {"shape": "stripmall", "often": 1.0}, {"shape": "gas_old", "often": 0.5}, {"shape": "stack", "often": 0.3, "x": [20.0, 60.0]}]},
        "sunbelt": {"name": "Sun belt city", "ground": "a89878", "shoulder": "989080", "soil": ["ac9c7a", "9a8c6c", "b4a68a"], "rock": "8c7c66", "rock2": "a4947c", "kind": [0.6, 0.05, 0.0, 0.35], "patch": 22.0, "river": "6c7468", "boards": [0, 4, 5, 6, 8, 9, 10, 11],
            "sky_top": "3c70a6", "sky_middle": "90aebe", "sky_horizon": "d8ccb0", "fog": "ccbea2", "fog_density": 0.0015, "sun": "ffeac4", "sun_energy": 1.0, "sun_high": 0.56, "shade": "a4b0c6", "ambient": 0.42, "glow": 0.6,
            "cloud_light": "fff8ea", "cloud_dark": "b0aaa4", "clouds": ["streaks", 0.5], "horizon": ["skyline", 0.3, "f4e8d4"],
            "land": {"roll": [2.0, 120.0], "twin": 1.0, "overpass": [160.0, 460.0], "creeks": []},
            "road": {"asphalt": "74706a", "cracked": 0.6, "dusty": 0.3, "slabs": 0.8, "fresh": 0.6}, "site_gap": [60.0, 150.0],
            "base": [
                {"shape": "towers", "n": 0.5, "x": [110.0, 280.0], "size": [0.55, 1.05], "turn": 12, "far": true, "no_shade": true, "tint": ["ffffff", "e8dcc8", "dcdcd8"]},
                {"shape": "houses", "n": 2.6, "x": [60.0, 130.0], "size": [0.9, 1.05], "turn": 14, "far": true, "tint": ["f0dcc0", "e4ccac", "ffffff"]},
                {"shape": "palm_fan", "n": 2.0, "x": [18.0, 90.0], "size": [0.8, 1.15], "lean": 0.03, "tint": ["7c8c4c", "8a9454"]},
                {"shape": "dead_car", "n": 1.8, "x": [10.8, 16.0], "size": [0.97, 1.05], "turn": 60, "sink": 0.02, "tint": CARS + BURNT},
                {"shape": "grass_dry", "n": 60.0, "x": [9.2, 20.0], "size": [0.6, 1.0], "verge": true, "thick": 26.0, "tint": STRAW},
                {"shape": "litter", "n": 6.0, "x": [7.9, 16.0], "size": [0.8, 1.3], "verge": true, "tint": ["ffffff", "d8d0c0"]}],
            "rows": [{"shape": "lamp", "every": 46.0, "x": 10.9, "side": 1.0, "lean": 0.03, "gaps": 0.15}, {"shape": "palm_fan", "every": 17.0, "x": 20.6, "x_twin": 41.0, "stretch": 340.0, "share": 0.5, "gaps": 0.15, "lean": 0.03, "tint": ["7c8c4c", "8a9454"]}, {"shape": "soundwall", "every": 12.0, "x": 18.4, "x_twin": 40.4, "stretch": 280.0, "share": 0.5, "tint": ["f4e0c4", "e8d4b4"]}],
            "sets": {
                "shops": {"sites": [{"shape": "stripmall", "often": 4.0, "clear": 3.0}, {"shape": "motel", "often": 1.5}, {"shape": "diner", "often": 1.0}]},
                "offices": {"sites": [{"shape": "midrise", "often": 5.0, "x": [2.0, 12.0], "clear": 3.0, "tint": ["fff4e4", "e8dcc8"]}]},
                "ruins": {"sites": [{"shape": "car_pile", "often": 2.0, "verge": true, "x": [13.0, 14.5], "turn": 12}, {"shape": "checkpoint", "often": 2.0, "verge": true, "x": [13.5, 15.0], "turn": 5}, {"shape": "gas_burnt", "often": 1.5}]}},
            "sites": [{"shape": "stripmall", "often": 1.6}, {"shape": "midrise", "often": 1.2, "x": [2.0, 14.0], "clear": 3.0, "tint": ["fff4e4"]}, {"shape": "warehouse", "often": 0.7}, {"shape": "motel", "often": 0.8}, {"shape": "gas_old", "often": 0.6}]},
        "strip": {"name": "Casino strip", "ground": "a8906a", "shoulder": "988c78", "soil": ["ac946e", "988060", "b8a27e"], "rock": "7c6654", "rock2": "947a62", "kind": [0.6, 0.0, 0.0, 0.4], "patch": 22.0, "river": "6c7468", "boards": [0, 4, 6, 6, 6, 6, 8, 10],
            "sky_top": "2c62a4", "sky_middle": "84a6c2", "sky_horizon": "dcc8a8", "fog": "cebc9e", "fog_density": 0.0012, "sun": "ffe6bc", "sun_energy": 1.0, "sun_high": 0.46, "shade": "a0accc", "ambient": 0.42, "glow": 0.7,
            "cloud_light": "fff0dc", "cloud_dark": "b4a4a4", "clouds": ["evening", 0.6], "horizon": ["range", 0.2, "e8d0c0"],
            "land": {"roll": [2.0, 120.0], "twin": 1.0, "overpass": [200.0, 520.0], "creeks": []},
            "road": {"asphalt": "76706a", "cracked": 0.5, "dusty": 0.5, "fresh": 0.6}, "site_gap": [50.0, 120.0],
            "base": [
                {"shape": "casino", "n": 0.35, "x": [80.0, 190.0], "size": [0.9, 1.3], "far": true, "face": true, "turn": 10, "no_shade": true, "tint": ["ffffff"]},
                {"shape": "towers", "n": 0.35, "x": [130.0, 280.0], "size": [0.6, 1.1], "turn": 12, "far": true, "no_shade": true, "tint": ["f0dcc0", "ffffff"]},
                {"shape": "palm_fan", "n": 2.6, "x": [18.0, 80.0], "size": [0.7, 1.0], "lean": 0.03, "tint": ["7c8c4c", "8a9454"]},
                {"shape": "dead_car", "n": 1.8, "x": [10.8, 16.0], "size": [0.97, 1.05], "turn": 60, "sink": 0.02, "tint": CARS + BURNT},
                {"shape": "billboard", "n": 0.7, "x": [18.5, 24.0], "size": [1.0, 1.25], "face": true, "turn": 6, "tint": ["ffffff"], "art": [6, 6, 0, 8]},
                {"shape": "litter", "n": 6.0, "x": [7.9, 16.0], "size": [0.8, 1.3], "verge": true, "tint": ["ffffff", "d8d0c0"]}],
            "rows": [{"shape": "lamp", "every": 46.0, "x": 10.9, "side": 1.0, "lean": 0.03, "gaps": 0.15}, {"shape": "palm_fan", "every": 13.0, "x": 18.2, "x_twin": 40.6, "gaps": 0.2, "lean": 0.03, "tint": ["7c8c4c", "8a9454"]}],
            "sets": {
                "casinos": {"sites": [{"shape": "casino", "often": 6.0, "x": [2.0, 10.0], "clear": 2.0}]},
                "motels": {"sites": [{"shape": "motel", "often": 4.0}, {"shape": "stripmall", "often": 2.0}, {"shape": "diner", "often": 1.0}]}},
            "sites": [{"shape": "casino", "often": 1.6, "x": [2.0, 14.0], "clear": 2.0}, {"shape": "motel", "often": 1.2}, {"shape": "stripmall", "often": 0.8}, {"shape": "gas_old", "often": 0.5}]}
    }
}
