extends RefCounted
# Every button, hit and effect of a run, once each. What a phone has to get ready the first time shows up here as long frames.
# The test ride plays them (scene "Everything once"); tools/playtest/first_run counts what of it is new to the graphics chip.

const ALL := ["fire", "rocket", "boost", "view1", "view2", "view3", "view4", "splat", "view0", "gun", "aim", "drive", "grab", "ram", "gunfire", "tear", "smoke", "noammo", "roadblock", "pickups", "race"]

# Does one of them. What goes on from then (the car smokes, the guns are empty) is written into held: call keep() every frame with it.
static func now(run: Node, what: String, held: Dictionary) -> void:
    match what:
        "fire": run.fire_held = true
        "rocket": run.rockets.fire()
        "boost": run._boost()
        "gun", "drive": run._swap_seat()
        "aim": run.aim_down = true
        "grab":
            run.aim_down = false
            for i in range(3):
                run._spawn(i == 2, "L" if i % 2 == 0 else "R")
                run.zs[-1].x = run.car_x + (-1.6 if i % 2 == 0 else 1.6)
                run.zs[-1].z = -3.0
        "ram":
            run._spawn(false, "F", 0.0, 0.0)
            run.zs[-1].x = run.car_x
            run.zs[-1].z = -12.0
        "splat": run.cams.ran_down(true)      # something bursts on the bumper in front of the driver
        "gunfire": for side in [-1.0, 1.0]: run._hurt(25.0, "gunfire", side)
        "tear":
            for i in range(3):
                Game.state.health = Game.max_health()      # (three of these would be the end of a light car)
                run._hurt(40.0, "ram_big", 0.0)
        "smoke": held.smoking = true
        "noammo": held.dry = true
        "roadblock": run.roadblock.at_miles = run.prog
        "pickups": for p in run.pickups.timers: run.pickups.timers[p] = 0.0
        "race":
            run.race.at_miles = run.prog
            run.race.stake = 60.0
        _: run.cam_view = int(what.right(1))

static func keep(run: Node, held: Dictionary) -> void:
    if held.get("smoking", false): Game.state.health = Game.max_health() * 0.2
    if held.get("dry", false): Game.state.ammo = 0.0
    if run.mode == "drive": run._ai_drive()
