class_name ShopCfg
extends RefCounted
# Tuning for buying and changing cars (Game.CFG.shop; notes N58 and N59). What a car costs is in its own file (scripts/cars, "had"), what a part costs in CFG.slots.
# What reads it: scripts/car_shop.gd (when they go on sale), garage_cars.gd (the page), waiting.gd (loads left at a depot), boards.gd (jobs for the car you drive).

const DATA := {
    # The other cars go on sale, all at once, when this share of the first car's upgrades is owned: 44 of 58. Once on sale they stay on sale.
    "share": 0.75,
    # A new car comes bare, and it is the first upgrades that make it safe (claude/pickup-concept.md, "A new second car, late in the game"). first: so many of its own, without what the crew wears;
    # the page of its first parts goes that far, and until then the card before a drive speaks up. tier: from this danger on. keep: what the card in the shop says they cost, in dollars, about
    "bare": {"first": 12, "tier": 2, "keep": 3000.0},
    # A load the car you change into has no room for waits at that depot, for free, until so many days after it is due. Then it is gone, and what dropping it would have cost is due (CFG.drop).
    "gone_after": 4.0,
    # Every board has at least so many jobs the car you drive can take: the right spot, in reach. With more than one car there are now and then a few more that only another one of yours can take (least and most).
    "jobs": 3, "others": [0, 2],
    # The dials on a car's card: [sign, which of its shares, what it is (only for who has the screen read out)]. The same six for every car
    "dials": [["heart", "health", "Health"], ["speed", "speed", "Top speed"], ["pump", "range", "Miles on a tank"], ["wheel", "steer", "Steering"], ["shell", "ammo", "Ammo"], ["ram", "ram", "Ramming"]],
    # A new car rolls into the garage: seconds until the door is up, until it stands, and how long it is looked at before the question comes up; how far outside it starts (metres), how it sits on its springs when it stops (radians)
    "arrival": {"door": 0.9, "roll": 1.9, "rest": 0.35, "from": 11.0, "dip": 0.02}}
