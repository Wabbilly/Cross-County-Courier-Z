class_name RaiderBike
extends Raider
# Raider bike: rides in a pack (raider_pack.gd says where and what), on either side of the car. Two kinds share this: the pillion with the
# bat and the fire bottles, who can also drop caltrops and oil or jump onto the car, and the one with a machine pistol (bike_smg).
# A handgun or the gunner shoots them off it, and a hard swerve puts it down (bike_wreck.gd). Without his pillion the rider drops back,
# then comes in close and kicks the car. Without its rider the bike goes down.
# st: pace (in its place), wind and strike (bat or bottle), spray (a burst), ahead, aim (over the drop), tail, crouch (about to jump),
# run (coming past), peel, away and oncoming (turned round ahead), then the ones every raider has: react, regroup, fury, loose.

var pack: RaiderPack
var row := 0
var number := 0
var smg := false
var waiting := false           # hanging back for a hit and run
var bottle := false
var struck := false
var shots := 0
var shot_t := 0.0
var drops := ""                # what it is about to put on the road: caltrops, oil or bottle
var mark: MeshInstance3D       # where that will land
var alert := 0.0               # seconds since the car started coming at it sideways
var dodge_t := 0.0             # getting out of the way for this much longer
var wary := false              # this one saw it coming
var fury_t := 0.0
var lean := 0.0

func start(opts: Dictionary) -> void:
    pack = opts.get("pack")
    number = int(opts.get("late", 0))
    smg = c.has("smg")
    side = float(opts.get("side", -1.0 if randf() < 0.5 else 1.0))
    st = "pace"
    x = clampf(run.car_x + side * (float(c.gap) + 0.8 * number), -run.ROAD_HALF - 2.4, run.ROAD_HALF + 2.4)
    z = back_of_car() + 30.0 + 5.0 * number
    own = run.road_v() + 10.0
    if rig and rig.def.has("swing"):
        EnemyParts.hold(rig, "Weapon_Bat")
        _face()

func shooter() -> bool: return shooters_left() > 0
func can_drop() -> bool: return not smg and shooter() and not fury
func can_leap() -> bool: return not smg and shooter() and not fury and ev.boarders.is_empty()
func in_place() -> bool: return absf(z - _place().y) < 2.0 and absf(x - run.car_x - _place().x) < 1.0

func camera() -> Vector2:
    if z > back_of_car() + 3.0: return Vector2(0.0, float(ev.C.pack.camera_back)) if st in ["tail", "crouch"] or waiting else Vector2(0.0, 2.0)
    if z < -6.0: return Vector2.ZERO
    return Vector2(0.6 * signf(x - run.car_x), 1.0)

func about_to_hit() -> bool: return st in ["wind", "crouch", "cut", "spray"]
func danger_lanes() -> Array: return [run._nearest_lane(x)] if st == "aim" and since > 0.3 else []

# ---------- riding
# Its place beside the car: x = metres from the car's middle (signed), y = along the road.
func _place() -> Vector2:
    if waiting: return Vector2(side * (float(c.gap) - 0.4 + (number % 2) * 1.5), back_of_car() + 6.0 + number * 3.4)
    var p: Array = ev.C.pack.places[clampi(row, 0, 2)]
    return Vector2(side * (float(c.gap) + float(p[0])), float(p[1]) + (back_of_car() - half_car if float(p[1]) > 2.0 else 0.0))

# Goes to a spot without riding through the car or another bike: past the car only with room beside it, across its lane only well clear.
func ride(want_x: float, want_z: float, dt: float, v: float, close := 12.0, fall := 10.0) -> void:
    var dx: float = x - run.car_x
    var goal: float = want_x - run.car_x
    var room := float(c.contact) + 0.75
    var tail := back_of_car()
    var here := signf(dx) if dx != 0.0 else side
    var behind := z > tail + 1.8
    var front := z < -half_car - 2.2
    if not behind and not front:      # beside the car: it stays on its side of it
        if signf(goal) != here or absf(goal) < room:
            want_x = run.car_x + here * (room + 0.3)
            if absf(goal) >= room: want_z = tail + 4.0      # it has to get across: it drops back first
    elif absf(dx) < room or signf(goal) != here:      # in the car's lane: not past it until it is out of the way
        if behind and want_z < tail + 2.0: want_z = tail + 3.6
        elif front and want_z > -half_car - 2.5: want_z = minf(z, -half_car - 5.0)
    if pack:
        for o in pack.bikes:
            if o == self or absf(o.x - x) > 1.5 or absf(o.z - z) > 3.0: continue
            var first := o.z < z if absf(o.z - z) > 0.2 else o.number < number
            want_z += 2.6 if first else -1.2
            want_x += signf(x - o.x if absf(x - o.x) > 0.05 else float(number - o.number)) * 0.9
    steer_to(clampf(want_x, -run.ROAD_HALF - 2.4, run.ROAD_HALF + 2.4), float(c.lateral), dt, 45.0)
    drive_to(want_z, close, fall, v + float(c.surge), dt, v)

func _rolling(dt: float) -> void:
    if rig == null: return
    lean = lerpf(lean, clampf(vx * 0.075, -0.55, 0.55), minf(1.0, dt * 9.0))      # it leans into a move before it has got there
    rig.drive(dt, own * dt * rig.facing, clampf(vx * 0.2, -1.0, 1.0), lean * rig.facing)
    rig.rotation.y = lerp_angle(rig.rotation.y, -atan2(vx, maxf(absf(own), 9.0)) * 0.9 * rig.facing, minf(1.0, dt * 9.0))

func _face() -> void:      # the pillion swings and throws to the side the car is on
    if rig and rig.def.has("swing"): EnemyParts.side(rig, "right" if (run.car_x - x) * rig.facing > 0.0 else "left")

# ---------- what the pack asks for
func strike() -> void:
    waiting = false
    struck = false
    if not shooter(): return
    if smg:
        shots = int(c.smg.burst)
        shot_t = float(c.smg.wind)
        ev.warn.show_side("L" if side < 0.0 else "R", float(c.smg.wind) + 0.4)
        go_to("spray", 4.0)
        return
    _face()
    bottle = randf() < float(c.bottle_chance)
    EnemyParts.hold(rig, "Weapon_Bottle" if bottle else "Weapon_Bat")
    go_to("wind", float(c.wind))
    ev.warn.show_side("L" if side < 0.0 else "R", float(c.wind) + 0.2)

func ride_ahead() -> void:
    drops = ev.test_drop if ev.test_drop != "" else ["caltrops", "oil", "bottle"][_pick(ev.C.pack.drops)]
    if rig: EnemyParts.hold(rig, {"caltrops": "Weapon_Caltrops", "oil": "Weapon_OilCan", "bottle": "Weapon_Bottle"}[drops])
    go_to("ahead", 7.0)
    Sfx.play("bike_rev", 0.05, 0.4, 1.15, Vector3(x, 0.8, z))
    run._say("BIKE GETTING IN FRONT", 1.6)
    ev.warn.show_side("F", 2.4)

func _pick(weights: Array) -> int:
    var total := 0.0
    for w in weights: total += float(w)
    var roll := randf() * total
    for i in range(weights.size()):
        roll -= float(weights[i])
        if roll <= 0.0: return i
    return 0

func tailgate() -> void:
    go_to("tail", 6.0)
    Sfx.play("bike_rev", 0.05, 0.4, 0.95, Vector3(x, 0.8, z))
    run._say("BIKE ON YOUR TAIL", 1.6)
    ev.warn.show_side("B", 2.4)

func make_a_run() -> void:
    waiting = false
    struck = false
    if smg: shots = int(c.smg.burst)
    elif shooter():
        EnemyParts.hold(rig, "Weapon_Bat")
    go_to("run", 5.0)
    Sfx.play("bike_rev", 0.05, 0.3, 1.2, Vector3(x, 0.8, z))

# ---------- the car swerves at it: he may see it coming and get out of the way. Not while he is busy with an attack: that is the moment to hit him.
func _evade(dt: float, v: float) -> bool:
    var D: Dictionary = c.dodge
    var dx: float = x - run.car_x
    var turning: float = maxf(run.car_vx, run.car_tx - run.car_x) if dx > 0.0 else maxf(-run.car_vx, run.car_x - run.car_tx)      # he sees the wheels turn, not just the car move
    var coming: bool = turning > float(D.sees) and absf(dx) < 5.0 and z > -5.0 and z < back_of_car() + 2.0
    if dodge_t > 0.0:
        dodge_t -= dt
        vx = move_toward(vx, signf(dx) * float(D.speed), 70.0 * dt)
        var to: float = x + vx * dt
        if absf(to) > run.ROAD_HALF + 2.4 or absf(to) > absf(x) and absf(squeezed(to)) < absf(to): vx = 0.0      # (with a rail at his side he cannot get out of the way)
        x += vx * dt
        own = maxf(own - float(D.brake) * dt, v - 14.0)
        z += (v - own) * dt
        return true
    if not coming:
        alert = 0.0
        return false
    if alert == 0.0: wary = randf() < float(D.chance)
    alert += dt
    if wary and alert > float(D.react) and st in ["pace", "peel", "return", "rest"]:
        dodge_t = float(D.time)
        Sfx.play("skid", 0.1, 0.3, 1.2, Vector3(x, 0.4, z))
    return false

# ---------- every frame
func tick(dt: float, v: float) -> void:
    if mark: mark.visible = st == "aim"
    if st in ["pace", "peel", "return", "rest"] and _evade(dt, v):
        _rolling(dt)
        _touch(dt, v)
        return
    if regrouping(dt, v):
        _rolling(dt)
        _touch(dt, v)
        return
    if fury:
        _fury(dt, v)
        return
    var p := _place()
    match st:
        "pace":
            if pack and pack.tactic != "hit_run": waiting = false
            ride(run.car_x + p.x + sin(t * 1.7 + number * 2.1) * 0.3, p.y + sin(t * 0.9 + number * 1.3) * 0.8, dt, v)
        "wind": _wind(dt, v)
        "strike":
            ride(run.car_x + side * (float(c.gap) if bottle else float(c.reach)), 0.3, dt, v)
            if rig: EnemyParts.swing(rig, "throw_back" if bottle else "bat_back", "throw_forward" if bottle else "bat_hit", since / 0.14)
            if at <= 0.0: _settle_down()
        "spray": _spray(dt, v)
        "ahead", "aim": _ahead(dt, v)
        "tail", "crouch": _tail(dt, v)
        "run", "peel", "away", "oncoming": _run(dt, v)
    if gone: return
    _rolling(dt)
    if smg and rig and st != "spray" and shooter(): EnemyParts.aim(rig, Vector3(run.car_x, 1.0, 0.0))
    _touch(dt, v)

func _settle_down() -> void:
    go_to("pace")
    if rig and rig.def.has("swing"):
        EnemyParts.swing(rig, "rest", "rest", 0.0)
        EnemyParts.hold(rig, "Weapon_Bat")

func _wind(dt: float, v: float) -> void:      # the pillion winds up; for the bat the bike closes right in
    ride(run.car_x + side * (float(c.gap) if bottle else float(c.reach)), 0.3, dt, v)
    if rig: EnemyParts.swing(rig, "rest", "throw_back" if bottle else "bat_back", since / float(c.wind))
    if at > 0.0: return
    go_to("strike", 0.4)
    if bottle:
        EnemyParts.hold(rig, "")
        ev.throw_bottle(Vector3(x - side * 0.3, 1.7, z + 0.5), Vector3(run.car_x + side * 0.7, 1.3, 0.2), c)
    else: _bat()

func _bat() -> void:
    if absf(run.car_x - x) < float(c.reach) + 0.6 and absf(z) < 3.0:
        struck = true
        run._hurt(float(c.bat), run.size.side_source(clampf(z, -2.4, 2.4)), side)
        Sfx.play("bat_hit", 0.08)
        run._say("BAT · RAM THE BIKE", 1.8)

func _spray(dt: float, v: float) -> void:
    var m: Dictionary = c.smg
    ride(run.car_x + side * float(m.gap), 0.6, dt, v)
    _rounds(dt)
    if shots <= 0 or at <= 0.0: go_to("pace")

func _rounds(dt: float) -> void:
    if rig == null or shots <= 0 or not shooter(): return
    var m: Dictionary = c.smg
    var muzzle := EnemyParts.aim(rig, Vector3(run.car_x, 1.0, 0.2))
    shot_t -= dt
    if shot_t > 0.0: return
    shot_t = 60.0 / float(m.rpm)
    shots -= 1
    rig.shot()
    Sfx.play("raider_smg", 0.04, 0.0, 1.0, muzzle)
    ev.round_at_car(muzzle, m, signf(x - run.car_x))

# ---------- getting in front: caltrops, oil, or a bottle thrown back
func _ahead(dt: float, v: float) -> void:
    var P: Dictionary = ev.C.pack
    var far := -float(P.ahead)
    if st == "ahead":
        ride(run.car_x if z < -12.0 else run.car_x + signf(x - run.car_x) * (float(c.gap) + 0.4), far, dt, v, 20.0, 8.0)
        if z < far + 3.0 and absf(x - run.car_x) < 1.4:
            go_to("aim", float(P.aim))
            run._say({"caltrops": "CALTROPS AHEAD · CHANGE LANES", "oil": "OIL AHEAD · CHANGE LANES", "bottle": "FIRE BOTTLE AHEAD · CHANGE LANES"}[drops], 1.6)
        elif at <= 0.0: _settle_down()
        return
    # over the spot: the strip shows where it will lie. He follows your lane at first, then holds his own
    if since < float(P.aim) * 0.45: steer_to(run.car_x, float(P.track), dt)
    else: vx = move_toward(vx, 0.0, 30.0 * dt)
    drive_to(far, 6.0, 6.0, v + float(c.surge), dt, v)
    _mark(x, -half_car - 5.0, z + 1.5)
    if rig: EnemyParts.swing(rig, "rest", "throw_back", since / float(P.aim))
    if at > 0.0: return
    if rig: EnemyParts.swing(rig, "throw_back", "throw_forward", 1.0)
    if drops == "bottle": ev.throw_bottle(Vector3(x, 1.8, z + 0.6), Vector3(x, 1.1, -2.2), c, x)
    else: ev.drop(drops, x, z + 1.6, number * 2)
    side = 1.0 if randf() < 0.5 else -1.0
    _settle_down()

func _mark(at_x: float, from_z: float, to_z: float) -> void:
    if mark == null:
        mark = MeshInstance3D.new()
        mark.mesh = RunBend.strip(1.9, 1.0)
        mark.mesh.subdivide_depth = 15
        mark.material_override = RunBend.paint(RaiderRammer.RED, true, true).duplicate()
        mark.extra_cull_margin = 60.0
        ev.add_child(mark)
    mark.visible = true
    mark.position = Vector3(at_x, 0.04, (from_z + to_z) * 0.5)
    mark.scale.z = maxf(0.5, absf(to_z - from_z))
    mark.material_override.set_shader_parameter("albedo", Color(RaiderRammer.RED, 0.3 + 0.25 * absf(sin(t * 7.0))))

# ---------- tailgating: the pillion jumps onto the trunk
func _tail(dt: float, v: float) -> void:
    var P: Dictionary = ev.C.pack
    var tail := half_car + float(P.leap_from) if run.trailer == null else back_of_car() + float(P.leap_from)
    ride(run.car_x, tail, dt, v)
    if st == "tail":
        if z < tail + 1.0 and absf(x - run.car_x) < 0.8:
            go_to("crouch", float(P.crouch))
            run._say("HE WILL JUMP · SWERVE", float(P.crouch))
            ev.warn.show_side("B", float(P.crouch))
        elif at <= 0.0: _settle_down()
        return
    if rig: EnemyParts.swing(rig, "rest", "throw_back", since / float(P.crouch))
    if at > 0.0: return
    var man: RaiderPerson = null
    for p in people:
        if p.alive and not p.is_driver(): man = p
    if man == null: return _settle_down()
    ev.board(self, man, absf(x - run.car_x) < float(P.leap_reach) + run.size.extra and absf(run.car_vx) < float(Game.CFG.swerve_speed) * 0.75 and z < tail + 2.2)
    fury = true      # the rider is on his own now
    drop = randf_range(5.0, 9.0)
    drop_x = randf_range(-3.0, 3.0)
    go_to("regroup", randf_range(1.2, 2.4))

# ---------- hit and run: past the car, one strike, away; some turn round up the road and come back head-on
func _run(dt: float, v: float) -> void:
    var P: Dictionary = ev.C.pack
    match st:
        "run":
            ride(run.car_x + side * (float(c.smg.gap) if smg else float(c.reach) + 0.1), -16.0, dt, v, float(P.run_speed), 4.0)
            if smg and absf(z) < 9.0: _rounds(dt)
            elif shooter() and not smg:
                _face()
                if rig and z > 1.6: EnemyParts.swing(rig, "rest", "bat_back", clampf((9.0 - z) / 6.0, 0.0, 1.0))
                elif rig: EnemyParts.swing(rig, "bat_back", "bat_hit", clampf((1.6 - z) / 1.2, 0.0, 1.0))
                if not struck and z < 1.0: _bat(); struck = true
            if z < -9.0 or at <= 0.0: go_to("peel", 1.1)
        "peel":      # out toward the edge, then it either lets the car by or goes on to turn round
            steer_to(clampf(run.car_x + side * 5.4, -run.ROAD_HALF - 1.6, run.ROAD_HALF + 1.6), 8.0, dt, 45.0)
            drive_to(-20.0, 10.0, 4.0, v + float(c.surge), dt, v)
            if at <= 0.0:
                if rig: EnemyParts.hold(rig, "Weapon_Bat") if rig.def.has("swing") else null
                if randf() < float(P.oncoming): go_to("away", 6.0)
                else: _settle_down()
        "away":
            own = move_toward(own, v + 34.0, 30.0 * dt)
            z += (v - own) * dt
            vx = move_toward(vx, 0.0, 20.0 * dt)
            x += vx * dt
            if z < -float(P.turn_at):
                rig.face(false) if rig else null
                rig.rotation.y = 0.0 if rig else 0.0
                x = run.car_x + side * 3.0
                struck = false
                go_to("oncoming", 9.0)
                run._say("BIKE HEAD-ON", 1.8)
                ev.warn.show_side("F", 1.8)
                Sfx.play("bike_rev", 0.05, 0.0, 1.2, Vector3(x, 0.8, -30.0))
        "oncoming":
            own = -float(P.oncoming_speed)
            z += (v - own) * dt
            if z < -14.0: steer_to(run.car_x + side * (float(c.reach) + 0.35), 5.0, dt)
            else: vx = move_toward(vx, 0.0, 30.0 * dt)
            _face()
            if smg and absf(z) < 22.0: _rounds(dt)
            elif rig and shooter() and not smg:
                EnemyParts.swing(rig, "bat_back" if z > -6.0 else "rest", "bat_hit" if z > -6.0 else "bat_back", 1.0)
                if not struck and z > -2.5 and z < 4.0: _bat(); struck = true
            if z > back_of_car() + 34.0:
                if rig: rig.face(true)
                if rig: rig.rotation.y = 0.0
                own = v + 8.0
                _settle_down()

# ---------- alone and angry: he keeps cutting in on the car and kicks whatever he passes
func come_back() -> void:
    side = 1.0 if x > run.car_x else -1.0
    if randf() < 0.4: side = -side
    go_to("return", 6.0)
    Sfx.play("bike_rev", 0.05, 0.0, 1.1, Vector3(x, 0.8, z))
    run._say("RIDER BACK · RAM HIM", 2.2)
    ev.warn.show_side("L" if side < 0.0 else "R", 1.6)

func _fury(dt: float, v: float) -> void:
    var m: Dictionary = c.kick
    fury_t += dt
    if fury_t > float(m.stay) and st != "cut":
        leave("Outlasted a raider bike" if ev.cars.size() <= 1 else "")
        return
    match st:
        "return", "rest":
            ride(run.car_x + side * float(c.gap) + sin(t * 2.3) * 0.4, sin(t * 1.3) * 1.2, dt, v)
            if absf(x - run.car_x - side * float(c.gap)) < 1.0 and absf(z) < 2.2 and at <= (5.0 if st == "return" else 0.0): go_to("cut", float(m.time))
        "cut":
            steer_to(run.car_x + side * float(m.reach), 9.0, dt, 60.0)
            drive_to(0.2, 5.0, 5.0, v + float(c.surge), dt, v)
            if absf(x - run.car_x) < float(m.reach) + 0.25 and absf(z) < 2.8:
                run._hurt(float(m.hit), run.size.side_source(clampf(z, -2.4, 2.4)), side)
                Sfx.play("bat_hit", 0.1, 0.0, 0.85)
                run._say("KICKED · RAM THE BIKE", 1.6)
                go_to("rest", randf_range(float(m.every[0]), float(m.every[1])))
            elif at <= 0.0: go_to("rest", randf_range(float(m.every[0]), float(m.every[1])))
    if gone: return
    _rolling(dt)
    _touch(dt, v)

# ---------- the car and the bike touch
func _touch(_dt: float, v: float) -> void:
    if gone: return
    var dx: float = x - run.car_x
    var closing: float = v - own      # how fast the car gains on it
    var tail := back_of_car()
    if absf(dx) < run.size.wide + 0.25 and z < -half_car + 0.3 and z > -half_car - 1.3 and closing > 2.5:      # it is in front and gets run into
        crash("head" if rig and rig.facing < 0.0 else "rear", closing)
        return
    if absf(dx) < run.size.wide + 0.15 and z > tail - 0.3 and z < tail + 1.25:      # on the tail: if the car brakes hard he cannot stop in time
        if -closing > float(ev.C.crash.tail_speed): crash("tail", -closing)
        else:
            z = tail + 1.25
            own = minf(own, v)
        return
    if z < -half_car - 0.8 or z > tail + 0.8 or absf(dx) >= float(c.contact): return
    var away := signf(dx) if dx != 0.0 else side
    if run.car_vx * away > float(Game.CFG.swerve_speed) * float(c.swerve_kill): crash("head" if rig and rig.facing < 0.0 else "side", absf(run.car_vx) + absf(closing) * 0.5)
    else:      # anything gentler just shoulders it away
        x = run.car_x + away * float(c.contact)
        vx = maxf(0.0, vx * away) * away

# The car put it down. how: side, rear (run into from behind), head (met head-on), tail (it ran into the back of the car).
func crash(how: String, hard: float) -> void:
    var K: Dictionary = ev.C.crash
    var away := signf(x - run.car_x) if x != run.car_x else side
    fall_how = {"side": "ram", "rear": "over", "head": "over", "tail": "over"}[how]
    crash_how = how
    crash_hard = clampf(hard / float(K.full_at), 0.5, 1.4) if how != "head" else 1.4
    var source: String = {"side": run.size.side_source(clampf(z, -2.4, 2.4)), "rear": "ram", "head": "ram", "tail": "rear"}[how]
    run._hurt(float(c.swerve_cost) * (1.6 if how == "head" else 1.0), source, away)
    ev.dent(source, "L" if away < 0.0 else "R", float(K.dent) * crash_hard)
    ev.pause_t = float(K.pause) * crash_hard
    run.feel.shake(float(K.shake) * crash_hard)
    if how in ["rear", "head"]: run.speed *= float(K.slow)
    Sfx.play("big_hit", 0.06, 0.0, 1.1)
    run._kill(tg)

var crash_how := "drop"
var crash_hard := 0.7

func wreck() -> void:
    if mark: mark.queue_free()
    super()

func forget() -> void:
    pack = null
    super()

func lose_control() -> void:
    if mark: mark.queue_free()
    mark = null
    super()

func leave(why: String, say := true) -> void:
    if mark: mark.queue_free()
    super(why, say)

# What is left of it slides and tumbles down the road by itself (bike_wreck.gd) instead of stopping like a truck.
func left_behind() -> void:
    ev.ends.append([crash_how, snappedf(t, 0.1)])
    if rig: ev.wrecks.append(BikeWreck.new(ev, self, crash_how, crash_hard))
    else: super()
