class_name MessagesCfg
# The messages of a run (note N45, scripts/run_msg.gd). Seconds, and pixels of a 390 wide screen. In the game it is Game.CFG.messages.

const DATA := {
    "most": 3,                # lines at once
    "stay": 2.2,              # an ordinary one stays at least this long
    "danger_more": 1.0,       # a danger this much longer than it asks for
    "goes_on": 0.45,          # one that is said again every frame ("SWERVE" while something hangs on) goes this long after it was last said; a shorter time than this means just that
    "quick": 1.1,             # shorter than this is a count (3, 2, 1): it keeps its own time and the next number takes its place
    "only_one": ["eye", "note"],      # signs of which only the newest line stands: changing cameras, changing stations
    "fade": 0.35, "come": 0.1, "slide": 0.07,      # going, coming, and moving up a row
    "size": [19, 16, 13],     # letters of the newest, of the older ones, and the smallest a long one may get
    "dim": 0.72,              # how strong the older ones are
    "row": 21.0, "edge": 6,   # height of a row, dark edge of the letters
    "under": 4.0,             # below the gauges or the lowest bar
    "side": 48.0,             # kept free on either side for the raider badges
    # by camera. low: they stay above this share of the screen's height, which is sky from there. Without it (no sky to spare) they stand this far over the
    # wheel, and so they do when a race offer takes the sky. squeeze: a last line that lacks no more than this share of a row still counts
    "views": {"Chase": {"low": 0.31}, "Close": {"low": 0.31}, "High": {}, "Bumper": {"low": 0.33}, "Driver": {}, "gun": {"low": 0.31}},
    "over_wheel": 52.0, "squeeze": 0.15,
}
