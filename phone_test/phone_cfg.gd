extends RefCounted
# Every number of the phone test. It is kept apart from CFG in scripts/game.gd because none of it is in the normal game:
# the "iOS" export leaves the whole phone_test folder out, and only the "iOS Test" export carries the feature "phonetest".

const FEATURE := "phonetest"
const DIR := "user://perf"       # on the phone: the app's own Documents/perf. The double-click file on the Mac copies it off
const KEEP_FILES := 12            # older logs are thrown away
const PICTURES := "user://perf/pictures"      # one of every scene of a ride (pictures.gd)
const PICTURES_KEPT := 160
const PICTURE_SHARE := 0.5        # of the screen's pixels each way
const NO_GROUND := 0.003           # less of the picture than this is ground: something is wrong, and the table says so
const FAST_SCREENS := ["iPhone14,2", "iPhone14,3", "iPhone15,2", "iPhone15,3", "iPhone16,1", "iPhone16,2", "iPhone17,1", "iPhone17,2", "iPhone18,1", "iPhone18,2", "iPhone18,3", "iPhone18,4"]      # these can show 120: one that says 60 is in Low Power Mode
const RUNS_FILE := "log-runs.txt" # what happened in Billy's own runs (run_log.gd): one file that grows, never thrown away
const RUNS_KEPT := 200            # the last so many runs stay in it
const QUIET_FROM := 4.0           # quiet stretches of so many seconds are written down

const WORST_SECS := 5.0           # "worst" on the readout looks back this far
const SHOW_EVERY := 0.25          # seconds between updates of the readout
const SPIKE_MS := 25.0            # a frame longer than this is written down with what happened in it (watch.gd) ...
const SPIKE_TIMES := 1.3          # ... unless every frame around it is about as long: then the scene is slow, and the table says so
const AWAY_MS := 1500.0           # longer than this is not a slow frame: another app was in front. The scene is played again
const SPIKES_KEPT := 6            # the longest of a scene go into the table. The log has them all
const GOAL_FPS := 60.0            # normal driving
const FLOOR_FPS := 45.0           # never under this in the worst fight
const SLACK_MS := 1.5             # a frame may be this much late before it counts as a miss (the display's own jitter)
const HELD_MS := 3.0              # drawing took so much longer than it does at its quickest: the phone waited for the chip or the screen in there

const LOOK_NODES := 60            # nodes a frame while it looks for surfaces that were not got ready

const COVERED := 60               # frames a new run may be covered at most (scripts/run_warm.gd: three)
const START := 0.5                # seconds after a new screen is there in which the longest frame still counts as loading
const SETTLE := 2.0               # and then seconds that do not count: the ride has moved the car to its mile and put on the road what belongs to the scene
const CAR := 0.5                  # share of every upgrade the test car has, so armor, engine and guns are on it
const MAX_REDO := 2               # a scene cut off by a call or a message is played again at most this often

# One after another. Roads are "A:B@mile" from data/world.json (spots from tools/playtest/looks.gd).
#   same: stays on the road of the scene before, only the camera or the traffic changes
#   view: 0 chase, 1 close, 2 high, 3 bumper, 4 driver, -1 the gunner's seat
#   play: touch (every button, hit and effect once: what a phone has to get ready the first time shows up here as long frames), empty, full (zombies all round and a technical), pack (five bikes),
#         horde (one pack of zombies across the road after another, and rockets into them, note N57), boss
#   kit: this launcher, warhead and rack on the car, whatever else it has
#   car: not in the first car but in this one
#   tows: a trailer of this kind with this on it, "Box:Water barrels" (the most triangles of all of them)
#   press: from the map, by its button: what a player waits for when he presses Challenge (the boss of this region), and for an ordinary road that is about as long (P6, batch B14)
const SCENES := [
    {"id": "garage", "name": "Garage", "screen": "garage", "secs": 6.0},
    {"id": "map", "name": "Map", "screen": "map", "secs": 6.0},
    {"id": "touch", "name": "Everything once", "road": "PHX:TUS@30", "play": "touch", "secs": 17.0},
    {"id": "desert", "name": "Empty road, desert", "road": "PHX:TUS@70", "secs": 10.0},
    {"id": "woods", "name": "Empty road, woods", "road": "BNA:TYS@90", "secs": 10.0},
    {"id": "plains", "name": "Empty road, plains", "road": "DEN:SLN@300", "secs": 10.0},
    {"id": "rain", "name": "Rain, Northwest", "road": "PDX:SEA@90", "air": {"rain": 1.0}, "secs": 10.0},
    {"id": "pines", "name": "Pine Barrens", "road": "NYC:ACY@84", "secs": 8.0},
    {"id": "city", "name": "City", "road": "CHI:TOL@5", "secs": 10.0},
    {"id": "cam_close", "name": "City, Close camera", "same": true, "view": 1, "secs": 6.0},
    {"id": "cam_high", "name": "City, High camera", "same": true, "view": 2, "secs": 6.0},
    {"id": "cam_bumper", "name": "City, Bumper camera", "same": true, "view": 3, "secs": 6.0},
    {"id": "cam_driver", "name": "City, Driver camera", "same": true, "view": 4, "secs": 6.0},
    {"id": "cam_gunner", "name": "City, gunner's seat", "same": true, "view": -1, "secs": 6.0},
    {"id": "full", "name": "Full road", "road": "HOU:MSY@55", "play": "full", "secs": 14.0},
    {"id": "full_driver", "name": "Full road, Driver camera", "same": true, "play": "full", "view": 4, "secs": 8.0},
    {"id": "full_tow", "name": "Full road, with a trailer", "road": "HOU:MSY@55", "tows": "Box:Water barrels", "play": "full", "secs": 8.0},
    {"id": "full_gun", "name": "Full road, on the convertible's gun", "car": "convertible", "road": "HOU:MSY@55", "play": "full", "view": -1, "secs": 8.0},
    {"id": "pack", "name": "Pack of five bikes", "road": "ATL:CAE@110", "play": "pack", "secs": 14.0},
    {"id": "horde", "name": "Zombie packs, twin rockets", "road": "HOU:MSY@55", "play": "horde", "secs": 14.0},
    {"id": "horde_max", "name": "Largest packs, largest rockets", "same": true, "play": "horde", "kit": [4, 3, 3], "secs": 14.0},
    {"id": "horde_driver", "name": "The same, Driver camera", "same": true, "play": "horde", "kit": [4, 3, 3], "view": 4, "secs": 10.0},
    {"id": "boss", "name": "Boss fight", "boss": "heartland", "play": "boss", "secs": 24.0},
    {"id": "boss_driver", "name": "Boss fight, Driver camera", "boss": "heartland", "play": "boss", "view": 4, "secs": 16.0},
    {"id": "press_road", "name": "Drive, from the map", "press": "road", "region": "heartland", "secs": 4.0},
    {"id": "press_boss", "name": "Challenge, from the map", "press": "boss", "region": "heartland", "secs": 4.0},
    {"id": "desert_again", "name": "Desert again, phone warm", "road": "PHX:TUS@70", "secs": 10.0},
]

# What costs what: the full road again, with one thing changed at a time.
const PARTS_ROAD := {"id": "parts", "name": "As it is", "road": "HOU:MSY@55", "play": "full"}
const PARTS_SECS := 5.0
const PARTS_SETTLE := 0.6
const PARTS := [      # scale: the 3D picture at another size. but: and one of the others left out as well
    {"id": "as_is", "name": "As it is"},
    {"id": "no_shadow", "name": "No shadows"},
    {"id": "no_hud", "name": "No dash"},
    {"id": "no_scenery", "name": "No scenery"},
    {"id": "no_ground", "name": "No ground"},
    {"id": "no_car", "name": "No car"},
    {"id": "no_crowd", "name": "No zombies drawn"},
    {"id": "no_msaa", "name": "No edge smoothing"},
    {"id": "paint_matte", "name": "Only paint, matte", "finish": "matte"},      # nothing but the car's trunk lid on the screen, the most its paint can cost (note N54)
    {"id": "paint_gloss", "name": "Only paint, gloss", "finish": "gloss"},
    {"id": "paint_high", "name": "Only paint, high gloss", "finish": "high"},
    {"id": "as_is_again", "name": "As it is, again"},
    {"id": "scale_70", "name": "3D at 70% size", "scale": 0.7},
    {"id": "scale_50", "name": "3D at 50% size", "scale": 0.5},
    {"id": "scale_130", "name": "3D at 130% size", "scale": 1.3},
    {"id": "scale_160", "name": "3D at 160% size", "scale": 1.6},      # too much for it in Low Power Mode, both of these: that says how long the chip needs for one at 100% (Ride.chip)
    # What costs the chip. At 100% it is done in time with or without most things, and then nothing shows. At a size that is too much for it every millisecond does. Only played where 130% is too much
    {"id": "scale_130_no_ground", "name": "130% size, no ground", "scale": 1.3, "but": "no_ground"},
    {"id": "scale_130_no_shadow", "name": "130% size, no shadows", "scale": 1.3, "but": "no_shadow"},
    {"id": "scale_130_no_scenery", "name": "130% size, no scenery", "scale": 1.3, "but": "no_scenery"},      # (the road and the land too)
    {"id": "scale_130_no_road", "name": "130% size, no road", "scale": 1.3, "but": "no_road"},
    {"id": "scale_130_no_sky", "name": "130% size, no sky", "scale": 1.3, "but": "no_sky"},
    {"id": "scale_130_no_car", "name": "130% size, no car", "scale": 1.3, "but": "no_car"},
    {"id": "scale_130_no_crowd", "name": "130% size, no zombies", "scale": 1.3, "but": "no_crowd"},
    {"id": "scale_130_no_hud", "name": "130% size, no dash", "scale": 1.3, "but": "no_hud"},
    {"id": "scale_130_no_msaa", "name": "130% size, rough edges", "scale": 1.3, "but": "no_msaa"},
    {"id": "no_picture", "name": "Nothing drawn at all"},
]

# The ground check (note N50): each of these twice, first as every phone build drew it until Dec 26, with no ground, then as it is now. The same road, the same
# mile, the same dice. About a minute and a half; a picture and the frame times of each.
const GROUND := [
    {"id": "rockies", "name": "Rockies", "road": "GJT:DEN@120", "secs": 5.0},
    {"id": "swamp", "name": "Swamp", "road": "HOU:MSY@194", "secs": 5.0},
    {"id": "plains", "name": "Plains", "road": "DEN:SLN@300", "secs": 5.0},
    {"id": "ramp", "name": "Exit ramp", "road": "FLG:GAL@93", "secs": 1.0},
    {"id": "gunner", "name": "Gunner, sideways", "road": "GJT:DEN@120", "view": -1, "secs": 5.0},
]

# The 120 check: can the phone show more than 60 with this renderer, and what does each kind of scene cost then. Only the time that takes, about a minute and a half.
const FAST := ["map", "desert", "city", "full", "full_driver", "boss", "parts"]
const FAST_PARTS := ["as_is", "scale_50", "no_picture"]
const FAST_SHARE := 0.6           # of every scene's length
const FAST_FPS := 120.0

# The first launch check (first.gd): the app is opened so many times, and each time plays the first minutes by itself, about a minute and a half. These are what it plays after the
# title, garage and map: "everything once" in full, the others shorter. FIRST_PROOF: what the finished build has to pass, nothing over FIRST_MS that comes from something seen for the first time.
const FIRST_STARTS := [{"fresh": true, "way": "old"}, {"fresh": false, "way": "old"}, {"fresh": true, "way": "now"}, {"fresh": false, "way": "now"}]
const FIRST_PROOF := [{"fresh": true, "way": "now"}, {"fresh": true, "way": "now"}, {"fresh": true, "way": "now"}]
const FIRST_MENU := 3.0           # seconds a quick player looks at the title, the garage and the map
const FIRST := ["touch", "desert", "full", "full_driver", "pack", "horde", "boss"]
const FIRST_SHARE := 0.6
const FIRST_MS := 34.0
const FIRST_SAYS := 3.0           # seconds the words stand there before it closes itself

# The long drive, for heat and battery: these roads in turn until the time is up.
const LONG_MINUTES := 10.0
const LONG_ROADS := ["PHX:TUS@20", "BNA:TYS@40", "CHI:TOL@5", "HOU:MSY@55", "PDX:SEA@60"]
const LONG_SECS := 45.0           # on each road
