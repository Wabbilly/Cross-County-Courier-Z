class_name RaiderBike
extends Raider
# Raider bike: paces beside the car. The pillion swings a bat or lobs a fire bottle. A handgun or a swerve into it ends it.

var at := 0.0
var bottle := false

func start(_opts: Dictionary) -> void:
    side = -1.0
    x = clampf(run.car_x + side * float(c.gap), -run.ROAD_HALF - 3.4, run.ROAD_HALF + 3.4)
    z = 34.0
    run._say("RAIDER BIKE · DRIVER SIDE", 2.4)

func camera() -> Vector2:
    return Vector2(0.5 * side, 0.0)

func about_to_hit() -> bool:
    return st == "wind"

func tick(dt: float, v: float) -> void:
    var want_x: float = run.car_x + side * float(c.gap)
    var want_z: float = 0.4 + sin(t * 0.9) * 1.1
    match st:
        "arrive":
            z = move_toward(z, 0.6, float(c.close_speed) * dt)
            if z <= 1.2:
                st = "pace"
                next = float(c.attack_every) * 0.6
        "pace":
            want_x += sin(t * 1.7) * 0.35
            next -= dt
            if t > float(c.stay):
                leave("Outlasted a raider bike")
                return
            if next <= 0.0:
                bottle = randf() < float(c.bottle_chance)
                st = "wind"
                at = 0.0
                if rig: rig.show_bottle(bottle)
        "wind":      # the pillion winds up; for the bat the bike closes right in
            at += dt
            if not bottle: want_x = run.car_x + side * float(c.reach)
            want_z = 0.3
            if rig: rig.swing(at / float(c.wind), 0.0)
            if at >= float(c.wind):
                st = "strike"
                at = 0.0
                if bottle:
                    ev.throw_bottle(Vector3(x - side * 0.3, 1.6, z + 0.5), Vector3(run.car_x + side * 0.7, 1.3, 0.2), c)
                elif absf(run.car_x - x) < float(c.reach) + 0.6 and absf(z) < 2.8:
                    run._hurt(float(c.bat), run._side_source(z), side)
                    Sfx.play("bat_hit", 0.08)
                    run._say("BAT ON THE DOOR · SWERVE INTO THE BIKE", 1.8)
        "strike":
            at += dt
            if not bottle: want_x = run.car_x + side * float(c.reach)
            if rig: rig.swing(1.0, at / 0.14)
            if at >= 0.4:
                st = "pace"
                next = float(c.attack_every)
                if rig:
                    rig.swing(0.0, 0.0)
                    rig.show_bottle(false)
    var was := x
    x = move_toward(x, clampf(want_x, -run.ROAD_HALF - 3.4, run.ROAD_HALF + 3.4), float(c.lateral) * dt)
    vx = (x - was) / maxf(dt, 0.0001)
    if st != "arrive": z = move_toward(z, want_z, 3.0 * dt)
    own = v
    if rig: rig.drive(dt, v * dt, clampf(vx * 0.2, -1.0, 1.0), clampf(vx * 0.05, -0.45, 0.45))
    # the car touches it: a hard swerve into the bike puts it down, anything gentler just shoulders it away
    if absf(z) < 3.0 and (x - run.car_x) * side < float(c.contact):
        if run.car_vx * side > float(Game.CFG.swerve_speed) * float(c.swerve_kill):
            run._hurt(float(c.swerve_cost), "shove", side)
            run._kill(tg)
        else:
            x = run.car_x + side * float(c.contact)
