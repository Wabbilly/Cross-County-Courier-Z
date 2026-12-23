class_name DirectorCfg
# Every number of the road director (note N42, scripts/run_director.gd). In the game it is CFG.director.
# Seconds unless it says otherwise. "Quiet" = no hit, kill, shot or swerve of yours (see crew_counts).

const DATA := {
    "on": true,
    # ---- a stretch that runs clearly long
    # What it brings needs 5 to 8 seconds to get to the car, so it cannot wait until a stretch IS too long: it looks at what is on the road ahead and what is due,
    # and works out how long this one is going to be.
    "long": [6.5, 10.0],          # a stretch that is going to be quiet for this long is too long. Drawn anew every time, so it never comes like clockwork
    # does it count when your crew shoots by itself, while you drive and do not press FIRE? Measured Dec 22 over runs of four minutes: if it does, the gunner's
    # potshots at the roadside keep the clock at zero, nothing after the first 11 seconds is ever over 9, and the director has nothing to do. If it does not, there
    # are stretches of up to 18 seconds in which nothing happens to you. So it does not.
    "crew_counts": false,
    "least": 2.5,                  # and it has to have been quiet for so long already
    "lets_be": 0.3,               # and this often it plays out anyway; then it is looked at again after another "long"
    "apart": 10.0,                 # at least this long between two times it steps in
    "again": 5.5,                  # but if the same stretch is still quiet this long after a pickup or something to look at, zombies or the next event may follow
    "reach": 45.0,                 # only what was due within this long is brought forward
    "end": 20.0,                   # nothing in the last seconds before a depot's lane opens (raiders have their own 16 on top of the way in)
    # ---- what it brings. how often each is picked, out of those there are right now
    "odds": {"look": 0.7, "pickup": 0.9, "zombies": 1.5, "event": 1.0},      # event = the raider, race or roadblock this stretch has coming next
    "zombies": [1, 2],             # so many small ones, the first in your lane; as many of the next ones stay away in return, so more than this only makes a hole later
    "landmark": 260.0,             # a landmark coming up within so many metres is something to look at: nothing else is brought
    # a burnt car rolling along the shoulder, out of reach. x = metres from the middle of the road, from = metres ahead, own = its speed (m/s) and what it slows to,
    # burnt = how black it is, brake = m/s lost a second, drift = metres a second it wanders off the road, spare = how far the ground beside it has to be clear
    "wreck": {"x": [10.7, 11.4], "from": 210.0, "own": [10.0, 14.0], "brake": 1.1, "drift": 0.12, "spare": 2.6, "smoke": 2.8, "burns": 0.75, "burnt": 0.45, "tints": ["8a4a30", "5f6a6e", "6b3a2a", "4a5a66"]},
    # ---- after a rough patch
    "rough": {"secs": 9.0, "share": 0.16},      # this share of full health lost within so many seconds
    "breather": 7.0,               # no new zombies for this long, and an event that was due waits for its end
    "breather_apart": 40.0,        # at least this long between two
    "repay": 0.35,                 # the zombies held back come later, this much thicker than usual until they have all come
}
