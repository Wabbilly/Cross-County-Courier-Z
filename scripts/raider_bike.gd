class_name RaiderBike
extends Raider
# Raider bike: paces beside the car. The pillion swings a bat or lobs a fire bottle. A handgun or a swerve into it ends it.
# Without his pillion the rider drops back, then comes in close and kicks the car. Without its rider the bike goes down.

var bottle := false
var fury_t := 0.0

func start(_opts: Dictionary) -> void:
    side = -1.0
    x = clampf(run.car_x + side * float(c.gap), -run.ROAD_HALF - 3.4, run.ROAD_HALF + 3.4)
    z = 34.0
    run._say("RAIDER BIKE · DRIVER SIDE", 2.4)

func camera() -> Vector2:
    return Vector2(0.5 * side, 0.0)

func about_to_hit() -> bool:
    return st in ["wind", "cut"]

func _rolling(dt: float) -> void:
    if rig: rig.drive(dt, own * dt, clampf(vx * 0.2, -1.0, 1.0), clampf(vx * 0.05, -0.45, 0.45))

# The car touches it: a hard swerve into the bike puts it down, anything gentler just shoulders it away.
func _touch() -> void:
    if absf(z) < 3.0 and (x - run.car_x) * side < float(c.contact):
        if run.car_vx * side > float(Game.CFG.swerve_speed) * float(c.swerve_kill):
            fall_how = "ram"
            run._hurt(float(c.swerve_cost), "shove", side)
            run._kill(tg)
        else:
            x = run.car_x + side * float(c.contact)
            vx = maxf(0.0, vx * side) * side

func come_back() -> void:
    go_to("return", 6.0)
    Sfx.play("bike_rev", 0.05, 0.0, 1.1, Vector3(x, 0.8, z))
    run._say("THE RIDER IS BACK · SWERVE INTO HIM", 2.2)

# Alone and angry: he keeps cutting in on the car and kicks whatever he passes.
func _fury(dt: float, v: float) -> void:
    var m: Dictionary = c.kick
    fury_t += dt
    if fury_t > float(m.stay) and st != "cut":
        leave("Outlasted a raider bike")
        return
    var beside: float = run.car_x + side * float(c.gap)
    var surge := v + 16.0
    match st:
        "return", "rest":
            var clear: bool = (x - run.car_x) * side > float(c.contact) + 0.4
            steer_to(beside + sin(t * 2.3) * 0.4, 8.0, dt, 45.0)
            drive_to(sin(t * 1.3) * 1.2 if clear or z < HALF_CAR + 1.5 else HALF_CAR + 2.0, 12.0, 9.0, surge, dt, v)
            if clear and absf(z) < 2.2 and at <= (5.0 if st == "return" else 0.0): go_to("cut", float(m.time))
        "cut":
            steer_to(run.car_x + side * float(m.reach), 9.0, dt, 60.0)
            drive_to(0.2, 5.0, 5.0, surge, dt, v)
            if absf(x - run.car_x) < float(m.reach) + 0.25 and absf(z) < 2.8:
                run._hurt(float(m.hit), run._side_source(z), side)
                Sfx.play("bat_hit", 0.1, 0.0, 0.85)
                run._say("KICKED · SWERVE INTO THE RIDER", 1.6)
                go_to("rest", randf_range(float(m.every[0]), float(m.every[1])))
            elif at <= 0.0: go_to("rest", randf_range(float(m.every[0]), float(m.every[1])))
    _touch()
    if not gone: _rolling(dt)

func tick(dt: float, v: float) -> void:
    if regrouping(dt, v):
        _rolling(dt)
        return
    if fury:
        _fury(dt, v)
        return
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
                go_to("wind", float(c.wind))
                if rig: rig.show_bottle(bottle)
        "wind":      # the pillion winds up; for the bat the bike closes right in
            if not bottle: want_x = run.car_x + side * float(c.reach)
            want_z = 0.3
            if rig: rig.swing(since / float(c.wind), 0.0)
            if at <= 0.0:
                go_to("strike", 0.4)
                if bottle:
                    ev.throw_bottle(Vector3(x - side * 0.3, 1.6, z + 0.5), Vector3(run.car_x + side * 0.7, 1.3, 0.2), c)
                elif absf(run.car_x - x) < float(c.reach) + 0.6 and absf(z) < 2.8:
                    run._hurt(float(c.bat), run._side_source(z), side)
                    Sfx.play("bat_hit", 0.08)
                    run._say("BAT ON THE DOOR · SWERVE INTO THE BIKE", 1.8)
        "strike":
            if not bottle: want_x = run.car_x + side * float(c.reach)
            if rig: rig.swing(1.0, since / 0.14)
            if at <= 0.0:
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
    _rolling(dt)
    _touch()
