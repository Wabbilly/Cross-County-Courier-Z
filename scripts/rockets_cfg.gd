class_name RocketsCfg
# Every number of the rockets, of what blows up, and of the packs of zombies (note N57). In the game they are CFG.rockets, CFG.blast and CFG.packs.
# What can be bought, its prices and how hard it hits: CFG.slots.rocket, .warhead and .rack. Metres and seconds unless it says otherwise.

# scripts/run_rockets.gd
const ROCKETS := {
    "speed": 95.0, "reach": 85.0,      # how fast one flies over the road, and how far at most
    "arm": 11.0,                       # nothing nearer to the car than this counts as something to fire at; it goes off from "live" on
    "live": 7.5,
    "thick": 0.5,                      # it hits what is this close to its line
    "into": 0.4,                       # at a zombie it goes on for this share of its blast first, so it goes off inside a pack and not at its edge
    "edge": 0.5,                       # what is left of its damage at the edge of the blast
    "worth": 3,                        # so many zombies (a big one counts 3) make the button glow and the ring come up; a wreck or a raider always does
    "spread": 0.42,                    # the two of a pair leave side by side and are "apart" after this long
    "size": [1.0, 2.2, 0.3],           # its own size in the tube, then this much bigger after so many seconds: from behind the car nobody would see it on a phone
    "trail": {"step": 2.4, "secs": 0.75, "most": 80},      # a point of the smoke every so many metres, how long it hangs after the rocket is gone, pieces at once
    "burn_dps": 45.0,                  # thermite and fuel-air: what stands on the burning road loses so much a second
    "burn_share": 0.6,                 # and so much of the blast's reach burns
    "shock": 45.0,                     # fuel-air shakes off who hangs on the car when it goes off nearer than this
    "crate": 1,                        # an ammo crate on the road holds so many shots too
    "ammo_price": 45.0,                # what the parts call the price of a shot is the price where 100 rounds cost this much; elsewhere it goes with them
    "inset": 3.0,                      # a touch counts only this far inside the button you see, so nobody fires one without meaning to (Billy, Dec 27)
}

# What an explosion looks like (scripts/run_blast.gd): the rockets', the fuel's, the hauler's mines and his end. more = share of the puffs at each level of scripts/quality.gd
const BLAST := {
    "most": 64,                        # puffs in the air at once
    "clear": [7.0, 16.0],              # the smoke is gone this near to the car and all there from the second on: nobody drives blind
    "more": [1.0, 1.0, 1.0, 0.85, 0.7, 0.6],
    "marks": 6,                        # burnt patches on the road at once
}

# A pack of zombies right across the road (scripts/run_packs.gd). Only for who has a launcher, and a shot for it.
const PACKS := {
    "on": true,
    # ---- how often. one for every so many metres of road (at speed 1 the car does 30 a second), one at most on the stretch between two depots, and where on it
    "every": 4600.0, "most": 0.85, "at": [0.15, 0.85],
    "from": 240.0,                     # they are put on the road this far ahead: 8 seconds
    "needs": 14.0,                     # seconds of road one needs before the next depot's lane
    "sight": true,                     # never right behind a crest
    # ---- how many, by launcher (none, 1 to 4), and how many of those are big ones
    "size": [0, 26, 40, 60, 90], "big": [0, 1, 2, 4, 6],
    "phone": [1.0, 1.0, 0.8, 0.65, 0.5, 0.4],      # share of that at each level of scripts/quality.gd: a slower phone gets a smaller pack
    "room": 110,                       # and never more zombies on the road than this, all together
    "a_frame": 9,                      # so many are made in one frame
    # ---- how they stand: so many to a square metre, from edge to edge of the road, and one lane where there are fewer
    "dense": 0.42, "wide": 7.0, "thin": 0.35,
    "notice": 95.0,                    # nearer than this they all turn to the car
}
