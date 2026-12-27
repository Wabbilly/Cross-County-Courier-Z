class_name BossCfg
extends RefCounted
# Every number of the gates and the boss fight (Game.CFG.boss; note N9). Which roads are shut and who holds them is in data/regions.json.
# Distances are metres, times seconds, speeds metres a second, unless it says otherwise.

const DATA := {
    "gates": true,                 # false: no road is shut anywhere (and no save is told about the gates)
    # what the map says about your chances (scripts/boss_ready.gd), 1 = a car should win. Two things, and the lower one counts:
    #   one: the guns' damage a second against his health, times what the car can take against how hard he hits (by danger);
    #   kill: the guns alone, so he goes down before the road runs out.
    # nose: how much of the headlight guns lands; front: how much of the front end's share of a ram counts. Set by playing 22 different cars.
    "odds": {"one": [60.0, 70.0, 80.0, 150.0], "kill": 70.0, "nose": 0.5, "front": 0.5},
    "nearly": 0.8,                 # this share of it counts as close
    # ---- the road to him. The trip gets extra road put in just before the state line, so the fight never runs into a depot; what is left of it
    # after the fight is taken out again beyond the haze. None of it counts as miles or burns gas.
    "road": {
        "lead": 760.0, "lead_depot": 980.0,      # road before the fight, from where the extra road starts and from the last depot, whichever is more
        "exit_before": 330.0,      # the last way off leaves the road this far before the fight
        "boards": [640.0, 470.0],  # hand-painted warnings this far before it
        "show": 420.0,             # his rig comes into sight this far before it
        "after": 1000.0,           # road that is always left ahead of the fight
        "fastest": 1.35,           # the fastest car for the length of the extra road, against world_speed (times Game.flat_out(), for the wheel pushed forward)
        "haze": 860.0,             # nothing nearer than this is moved when the rest is taken out
        "before_line": 40.0},      # the extra road goes in this far before the state line
    "patience": [130.0, 130.0, 135.0, 165.0],      # by danger tier: he has had enough after this long and pulls away (counts as turning back)
    "crowd": 0.12,                 # ordinary zombies during the fight, against the usual number
    "let_go": {"gap": 75.0, "secs": 2.5},      # hang back this far behind him for this long and he is gone: you turn round with your load
    # ---- by danger tier, 1 to 4: how much his parts take, how hard he hits, how often he attacks, what he pays
    "tier": {"tough": [0.7, 0.8, 1.0, 1.4], "hurt": [0.9, 1.15, 1.75, 1.8], "pace": [0.8, 0.9, 1.0, 1.2], "bounty": [400.0, 600.0, 900.0, 1500.0]},
    "with_car": [1.35, 3.1],       # all his health times this: against a stock car and against one with every upgrade (in between in step)
    # ---- how he drives
    "drive": {
        "gap": [9.0, 14.0],        # between your nose and his tail when nothing else is going on: it wanders between these
        "close": 13.0, "fall": 9.0, "accel": 13.0, "brakes": 13.0, "eager": 1.1,      # how fast he gains on the car and drops back, speeds up and brakes
        "least": 12.0, "top": 1.5, # he never goes slower than this; his top speed against your car's own
        "lateral": 2.6, "pull": 7.0, "weave": [2.6, 4.6],      # how fast he changes lanes, how hard he gets going, seconds between changes of mind
        "keep_in": 4.6,            # the middle of his rig stays this close to the middle of the road
        "sway": 0.05, "trail": 0.06},      # the trailer's own sway, and how far it trails a lane change, radians
    # ---- the parts that count. hp at tier 3 on a stock car; shuts = the attack that is over when it is gone; r = how big a target; icon on the bar
    "spots": {
        "Trailer_Door_L": {"says": "LEFT DOOR", "shuts": "zombies", "hp": 1400.0, "r": 0.8},
        "Trailer_Door_R": {"says": "RAMP DOOR", "shuts": "bikes", "hp": 1400.0, "r": 0.8},
        "Release_Hatch": {"says": "HATCH", "shuts": "gunmen", "hp": 1150.0, "r": 0.7},
        "Mine_Dropper": {"says": "MINE DROPPER", "shuts": "mines", "hp": 1250.0, "r": 0.7},
        "Wheel_T1L": {"says": "TIRE", "shuts": "swing", "hp": 540.0, "r": 0.65},
        "Wheel_T2L": {"says": "TIRE", "shuts": "swing", "hp": 540.0, "r": 0.65},
        "Wheel_T1R": {"says": "TIRE", "shuts": "swing", "hp": 540.0, "r": 0.65},
        "Wheel_T2R": {"says": "TIRE", "shuts": "swing", "hp": 540.0, "r": 0.65}},
    "open_hurt": 1.5,              # a door that stands open, or an arm that is busy, takes this many times the damage
    "aimed": [1.45, 2.4], "aimed_one": [1.0, 1.5],      # rounds you aim yourself, from the gunner's seat, do this many times as much to a part, and to the driver: with headlight guns on the car (one gun has to do for two there), and without
    "hurt_at": 0.5,                # below this share a part shows its damage
    "aim": {"tail": 1.5, "tire": [0.9, 3.2], "driver": 2.1},      # from the driver's seat and for the crew's own guns: how far to the side of a part at the tail the car may be, between which offsets from his middle a tire can be reached, and how far off the open side of the cab the driver can
    "driver": {"hp": 1700.0, "r": 0.6, "side": 1.5, "gun_off": [0.2, 5.6], "gun_near": 5.0},      # gun_off: from the gunner's seat he shows past the trailer once he is this far to the side for every metre ahead, and how far over the AI driver stays for that; side: the line to shoot him along runs this far beside the cab's middle, on the side the trailer is not
    "crumbs": {"ammo_below": 0.45, "every": 8.0, "spot": 0.75},      # below this share of ammo a pack turns up this often; breaking a part drops one if you have less than "spot"
    # ---- attacks. first: seconds until he starts; every: seconds between two (one at a time, mines besides); lead: his two favourites come this many times as often
    "attacks": {"first": 2.0, "every": [1.8, 3.0], "lead": 2.2},
    "mines": {
        "every": [2.8, 4.2], "wind": 1.0,          # seconds between drops, and how long the red ring shows where one is going to lie
        "rows": [[1, 1, 2], [1, 2, 2], [2, 2, 3]], # mines in a drop: with most of his parts left, with half gone, with few left (picked by chance)
        "most": 7,                 # on the road at once
        "slow": 20.0,              # how hard a mine brakes when it lands: it leaves at his speed
        "reach": 1.45, "arm": 0.25,# how close to its middle sets it off; seconds before it is live
        "hurt": 18.0, "cargo": 8.0, "keep": 0.72, "hop": 5.0, "shake": 0.95,      # what driving over one does: health, load, share of speed kept
        "flat": 2.6,               # seconds of a flat tire after it (as from caltrops)
        "size": 1.7},
    "zombies": {"open": 0.75, "stay": 2.6, "many": [4, 6], "big": 0.2, "gap": 0.28, "slow": 13.0, "wide": 4.2},      # opening the door; how long it stands open; how many come out, how many of them are big; seconds between two; how fast they stop rolling; how far aside they tumble
    "bikes": {"open": 1.25, "stay": 1.6, "many": [1, 2], "most": 2, "smg": 0.35},      # most = raider bikes about at once
    "gunmen": {"open": 0.9, "many": [1, 2], "most": 2, "stay": 13.0, "rise": 0.6,
        "people": [{"node": "", "role": "shooter", "name": "gunman", "hp": 120.0, "cover": 1.0, "open": "all", "share": 1.0, "thrown": 1.0, "bounty": 20.0}],
        "rifle": {"burst": 3, "rpm": 170.0, "ready": 0.8, "gap": 2.0, "hit_chance": 0.5, "swerve_dodge": 0.35, "round": 2.6, "cargo_per_hit": 0.5}},
    # he drops back beside you, and then the trailer comes over
    "swing": {"line": 4.4, "line_time": 5.0, "warn": 0.95, "along": -5.5, "angle": 0.46, "out": 0.38, "hold": 0.45, "back": 0.9, "hit": 18.0, "cargo": 9.0, "shove": 3.4},      # how far aside he lines up and how long he tries; the red strip shows this long; where his tail is then (metres past your nose); how far the trailer turns, and how fast
    "rub": {"hurt": 4.0, "every": 1.1, "cargo": 2.0, "tail": 7.0, "tail_keep": 0.8},      # trading paint with the rig, and running into the back of it
    # ---- the driver in the open: the trailer drags out to one side on its rims and is thrown over to the other, again and again
    "last": {"armor_gap": 0.4, "stand": -15.5, "angle": 0.5, "stay": [4.4, 6.2], "warn": 1.1, "over": 0.75, "hit": 20.0, "lateral": 2.2, "weave": 1.9,
        "gun_x": 2.6, "gun_stand": -9.5, "gun_stay": [1.2, 0.35]},      # with you on the gun: where across the road he drives and how far ahead; the trailer stays out on the gun side longer than on yours. stand: where his middle is otherwise
    # ---- how it ends for him
    "crash": {"slow_for": 1.5, "slow_to": 0.35, "brakes": 7.5, "car": 0.4, "aside": 5.0, "turn": 0.75, "bend": 1.05, "roll": 1.42, "roll_from": 0.35, "boom": 0.55, "camera": 3.4, "pay_at": 1.5},
    "camera": [1.6, 4.6],          # how far the chase camera pulls back: he is ahead; he is beside you, or his driver is in the open
    "gunner_back": 3.2}            # with you on the gun, the AI driver keeps him this far over on the gun side
