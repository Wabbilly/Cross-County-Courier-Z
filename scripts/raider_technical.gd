class_name RaiderTechnical
extends Raider
# Raider technical: paces the gun side and fires bursts. Shoot it (the gunner does on his own), or swerve to spoil its aim.
# Kill the man on the gun and the shooting is over: the driver drops back, then comes again and rams, from whichever side he likes.
# Kill the driver through his side window and the truck crashes.

var shots := 0
var shot_t := 0.0
var fury_t := 0.0              # seconds since the driver came back angry
var rams := 0                  # times he has landed one (tests)

func start(_opts: Dictionary) -> void:
    side = 1.0
    x = minf(run.car_x + float(c.gap), run.ROAD_HALF + 3.6)
    z = 40.0
    run._say("RAIDER TECHNICAL · GUN SIDE", 2.4)

func camera() -> Vector2:
    if z > HALF_CAR + 3.0: return Vector2(0.0, float(c.camera_back))
    return Vector2(1.3 * signf(x - run.car_x), 1.5)

func bracing() -> bool: return fury and st == "lunge"
func about_to_hit() -> bool: return fury and st in ["line", "lunge"]
func ai_brakes() -> bool: return fury and st == "lunge"

func tick(dt: float, v: float) -> void:
    if regrouping(dt, v):
        _rolling(dt)
        return
    if fury:
        _fury(dt, v)
        return
    var want_x: float = minf(run.car_x + float(c.gap), run.ROAD_HALF + 3.6)
    if st == "arrive":
        z = move_toward(z, 1.5, float(c.close_speed) * dt)
        if z <= 2.2:
            st = "pace"
            next = 1.0
    else:
        if t > float(c.stay):
            leave("Outlasted a raider technical")
            return
        z = move_toward(z, 1.0 + sin(t * 0.5) * 2.0, 2.5 * dt)
        next -= dt
        if next <= 0.0 and shots <= 0:
            shots = int(c.burst)
            shot_t = 0.0
            next = float(c.burst_gap) + float(c.burst) * 60.0 / float(c.rpm)
    var was := x
    x = move_toward(x, want_x, float(c.lateral) * dt)
    vx = (x - was) / maxf(dt, 0.0001)
    own = v
    var muzzle := Vector3(x - 1.0, 1.8, z + 1.2)
    if rig:
        rig.drive(dt, v * dt, clampf(vx * 0.25, -1.0, 1.0))
        muzzle = rig.aim_gun(Vector3(run.car_x + 0.4, 1.05, 0.2))
    if st == "pace" and shots > 0 and shooters_left() > 0:
        shot_t -= dt
        if shot_t <= 0.0: _shoot(muzzle)
    # trading paint: it costs both, and costs the truck more
    if absf(z) < 4.3 and (x - run.car_x) * side < float(c.contact):
        x = run.car_x + side * float(c.contact)
        if swipe_t <= 0.0:
            swipe_t = 1.0
            run._hurt(float(c.swipe), "shove", side)
            Sfx.play("ram_metal", 0.06)
            run._say("TRADING PAINT WITH THE TECHNICAL", 1.4)
            hurt_self(float(c.swipe_self))

func _rolling(dt: float) -> void:
    if rig == null: return
    rig.drive(dt, own * dt, clampf(vx * 0.2, -1.0, 1.0))
    rig.rotation.y = lerp_angle(rig.rotation.y, -atan2(vx, maxf(own, 9.0)) * 0.8, minf(1.0, dt * 8.0))

# ---------- angry: side rams until he is killed, wrecked or out of time
func come_back() -> void:
    side = 1.0 if randf() < float(c.ram.gun_side) or run.mode == "gun" else -1.0
    if absf(run.car_x + side * float(c.gap)) > run.ROAD_HALF + 1.8: side = -side
    go_to("return", 8.0)
    Sfx.play("horn", 0.05, 0.0, 0.92, Vector3(x, 1.0, z))
    run._say("THE TRUCK IS COMING BACK TO RAM YOU", 2.2)

func _fury(dt: float, v: float) -> void:
    var m: Dictionary = c.ram
    fury_t += dt
    if fury_t > float(m.stay) and st != "lunge":
        leave("Outlasted a raider technical")
        return
    var beside: float = run.car_x + side * float(m.gap)
    var surge := v + 14.0
    match st:
        "return":      # out to its side first, then up alongside
            var clear: bool = absf(x - run.car_x) > float(c.contact) + 0.5 and signf(x - run.car_x) == side
            steer_to(beside, 6.0, dt)
            drive_to(0.4 if clear or z < back_of_car() + 2.0 else maxf(0.4, back_of_car() + 3.2), 12.0, 8.0, surge, dt, v)
            if clear and absf(z - 0.4) < 1.6 and absf(x - beside) < 0.8: go_to("line", randf_range(float(m.wind[0]), float(m.wind[1])))
            elif at <= 0.0: go_to("line", 0.6)
        "line":      # he leans away first: that is the warning
            run._say("RAM COMING · SWERVE OR BRAKE", 0.3)
            steer_to(beside + side * 0.8, 5.0, dt)
            drive_to(0.4, 6.0, 6.0, surge, dt, v)
            if at <= 0.0:
                if absf(z) > HALF_CAR + 2.4: go_to("return", 6.0)      # the car is not there any more
                else: go_to("lunge", float(m.reach) / float(m.speed))
        "lunge":
            vx = move_toward(vx, -side * float(m.speed), 70.0 * dt)
            x += vx * dt
            drive_to(0.4, 3.0, 3.0, top_speed(), dt, v)
            if absf(z) < HALF_CAR + 2.2 and (x - run.car_x) * side < float(c.contact):
                x = run.car_x + side * float(c.contact)
                rams += 1
                run._hurt(float(m.hit), "shove", side)
                run._hurt_cargo(float(m.cargo), float(m.cargo))
                run.car_tx = clampf(run.car_x - side * float(m.shove), -run.ROAD_HALF - 0.6, run.ROAD_HALF + 0.6)
                run._say("RAMMED BY THE TRUCK", 1.4)
                Sfx.play("ram_metal", 0.05, 0.0, 0.95)
                Fx.sparks(run, run.bend.point(Vector3((x + run.car_x) * 0.5, 1.0, 1.2)), v)
                vx = side * 4.0
                swipe_t = 1.0
                go_to("rest", randf_range(float(m.every[0]), float(m.every[1])))
                hurt_self(float(m.self))
                if gone: return
            elif at <= 0.0: go_to("rest", randf_range(float(m.every[0]), float(m.every[1])))
        "rest":      # crowding the car until the next one
            steer_to(beside, 4.5, dt)
            drive_to(1.0 + sin(t * 0.9) * 1.5, 5.0, 8.0, surge, dt, v)
            if at <= 0.0: go_to("return", 6.0)
    # solid, and steering into him costs him more than you
    if st != "lunge" and absf(z) < HALF_CAR + 2.2 and absf(x - run.car_x) < float(c.contact):
        var away := signf(x - run.car_x) if x != run.car_x else side
        x = run.car_x + away * float(c.contact)
        if swipe_t <= 0.0:
            swipe_t = 1.0
            run._hurt(float(c.swipe), "shove", away)
            Sfx.play("ram_metal", 0.06)
            hurt_self(float(c.swipe_self))
            if gone: return
    _rolling(dt)

func _shoot(muzzle: Vector3) -> void:
    shot_t = 60.0 / float(c.rpm)
    shots -= 1
    if rig: rig.shot()
    Sfx.play("raider_mg", 0.04, 0.0, 1.0, muzzle)
    var swerving: bool = absf(run.car_vx) > float(Game.CFG.swerve_speed)
    if randf() < float(c.hit_chance) * (float(c.swerve_dodge) if swerving else 1.0):
        run._tracer(muzzle, Vector3(run.car_x + 0.95 * side, randf_range(0.7, 1.3), randf_range(-1.6, 1.8)), Color("ff9a6b"))
        run._hurt(float(c.round), "gunfire", side)
        run._hurt_cargo(float(c.cargo_per_hit), float(c.cargo_per_hit))
        Sfx.play("bullet_metal", 0.1, 0.04)
        Sfx.play("ricochet", 0.08, 0.45)
    else:
        run._tracer(muzzle, Vector3(run.car_x - 6.0 * side, randf_range(1.5, 2.6), randf_range(-6.0, 6.0)), Color("ff9a6b"))
