class_name RaiderTechnical
extends Raider
# Raider technical: paces the gun side and fires bursts. Shoot it (the gunner does on his own), or swerve to spoil its aim.

var shots := 0
var shot_t := 0.0

func start(_opts: Dictionary) -> void:
    side = 1.0
    x = minf(run.car_x + float(c.gap), run.ROAD_HALF + 3.6)
    z = 40.0
    run._say("RAIDER TECHNICAL · GUN SIDE", 2.4)

func camera() -> Vector2:
    return Vector2(1.3 * side, 1.5)

func tick(dt: float, v: float) -> void:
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
    if st == "pace" and shots > 0:
        shot_t -= dt
        if shot_t <= 0.0: _shoot(muzzle)
    # trading paint: it costs both, and costs the truck more
    swipe_t -= dt
    if absf(z) < 4.3 and (x - run.car_x) * side < float(c.contact):
        x = run.car_x + side * float(c.contact)
        if swipe_t <= 0.0:
            swipe_t = 1.0
            run._hurt(float(c.swipe), "shove", side)
            Sfx.play("ram_metal", 0.06)
            run._say("TRADING PAINT WITH THE TECHNICAL", 1.4)
            hurt_self(float(c.swipe_self))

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
