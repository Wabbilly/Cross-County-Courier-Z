class_name BossHauler
extends RefCounted
# The boss's rig on the road: a tractor and a trailer that bends at the hitch (assets/enemies/boss_hauler.glb). This file is the vehicle: how it
# drives, sways and swings its trailer, its eight weak spots and what a round hits, and what happens when the car touches it. What the boss does
# with it is in scripts/run_boss.gd. Numbers: CFG.boss.
# Places are the run's: x across the road, z along it, the car at z = 0. His own middle is the middle of the rig; his tail is TAIL behind it.

const TAIL := 8.6
const NOSE := 2.6              # the car's, from its middle
const HITCH := 2.35            # ahead of his middle
const BOX := [-10.8, -0.3, 1.37]         # the trailer, in its own space (from the hitch): back, front, half its width
const CAB := [1.3, 8.6, 1.3]             # the tractor, in the model's space (x forward)
const ARMOR := [-1.6, -4.4, -7.2, -9.6]  # where along the trailer its armor swallows rounds

var b                          # RunBoss
var run: Node
var C: Dictionary
var rig: EnemyRig
var x := 1.85
var z := -200.0
var vx := 0.0
var own := 0.0
var want_x := 1.85
var bend := 0.0                # the trailer at the hitch, + = its tail to the right
var bend_to := 0.0             # held there by a swing (or by dragging on its rims)
var bend_rate := 2.0
var roll := 0.0
var t := 0.0
var spots := {}                # node -> {hp, max, def, look, tg}
var armor: Array = []          # entries of run.zs that only ring
var driver := {}               # {hp, max, tg}, {} until he can be hit
var body := {}                 # the entry for the rig as a whole: its engine is heard there, and the HUD's badge
var open := {}                 # spot -> true while it stands open: it takes more
var rub_t := 0.0
var swung := false             # this swing has landed
var swinging := false
var hit_t := {}                # spot -> seconds its mark still flashes
var scrape: Array = []
var told_armor := 0

func make(boss, tough: float, tint: Color) -> void:
    b = boss
    run = boss.run
    C = boss.C
    rig = EnemyRig.make("boss")
    boss.add_child(rig)
    run.bend.hold(rig)
    _paint(tint)
    for k in C.spots:
        var d: Dictionary = C.spots[k]
        var hp := float(d.hp) * tough
        spots[k] = {"hp": hp, "max": hp, "def": d, "look": "ok", "tg": _entry({"spot": k, "r": float(d.r), "hp": hp})}
        EnemyParts.weak(rig, k, "ok")
    for a in ARMOR: armor.append(_entry({"spot": "", "r": 1.2, "idle": true, "along": a}))
    body = {"veh": true, "boss": b, "spot": "", "kind": "boss", "big": true, "idle": true, "hp": 1.0, "st": "veh", "x": x, "y": 2.4, "z": z, "r": 1.2, "node": rig, "from": "V"}
    run.zs.append(body)
    place(0.0)

# (marked "veh" so nothing treats it as a zombie, "who" so the HUD does not mark every part)
func _entry(more: Dictionary) -> Dictionary:
    var e := {"veh": true, "who": null, "boss": b, "big": true, "idle": false, "st": "veh", "x": x, "y": 1.0, "z": -300.0, "from": "V", "hp": 1.0}
    e.merge(more, true)
    run.zs.append(e)
    return e

# His own colour over the same model: a copy of the shared paint with a tint, on everything but the striped parts.
func _paint(tint: Color) -> void:
    if tint == Color.WHITE: return
    var made := {}
    for n in rig.by_name:
        var m = rig.by_name[n]
        if not m is MeshInstance3D or m.mesh == null or String(n).begins_with("Wheel_") or n == "Far_Wrecked": continue
        if C.spots.keys().any(func(k): return String(n).begins_with(k)): continue
        for s in range(m.mesh.get_surface_count()):
            var mat: Material = m.mesh.surface_get_material(s)
            if not mat is StandardMaterial3D or mat.resource_path != "res://assets/enemies/enemy.tres": continue
            if not made.has(mat):
                made[mat] = mat.duplicate()
                made[mat].albedo_color = mat.albedo_color * tint.lerp(Color.WHITE, 0.15)
            m.set_surface_override_material(s, made[mat])

func tail_z() -> float: return z + TAIL
func gap() -> float: return -NOSE - tail_z()      # road between the car's nose and his tail
func stand_at_gap(g: float) -> float: return -NOSE - g - TAIL

func top_speed() -> float: return float(Game.CFG.world_speed) * Game.top_speed() * float(C.drive.top)

func drive_to(want_z: float, dt: float, v: float, close := -1.0, fall := -1.0) -> void:
    var D: Dictionary = C.drive
    var behind := 2.0 if z > 14.0 else 1.0      # somebody has gone past him: he comes up again twice as fast
    var want := clampf(v - clampf((want_z - z) * float(D.eager), -(close if close > 0.0 else float(D.close)) * behind, fall if fall > 0.0 else float(D.fall)), float(D.least), top_speed())
    own = move_toward(own, want, float(D.accel if want > own else D.brakes) * (2.0 if want_z < z - 12.0 else 1.0) * dt)
    z += (v - own) * dt

func steer_to(to: float, speed: float, dt: float) -> void:
    var keep := float(C.drive.keep_in)
    want_x = clampf(to, -keep, keep)
    var go := want_x - x
    vx = move_toward(vx, signf(go) * minf(speed, absf(go) * 1.6), float(C.drive.pull) * dt)
    x += vx * dt

func act_free() -> bool: return b.act != "swing" and b.swap == ""      # (the bot asks: is he just driving?)

# ---------- every frame, after he has moved
func place(dt: float) -> void:
    t += dt
    rub_t -= dt
    for k in hit_t.keys():
        hit_t[k] -= dt
        if hit_t[k] <= 0.0: hit_t.erase(k)
    var D: Dictionary = C.drive
    var free: float = -vx * float(D.trail) + sin(t * 1.7) * float(D.sway) * (1.0 + 0.35 * tires_gone())
    bend = move_toward(bend, bend_to if swinging or bend_to != 0.0 else clampf(free, -0.16, 0.16), bend_rate * dt)
    rig.position = Vector3(x, 0.0, z)
    if dt > 0.0: rig.drive(dt, own * dt, clampf(vx * 0.2, -1.0, 1.0))
    rig.rotation.y = lerp_angle(rig.rotation.y, -atan2(vx, maxf(own, 10.0)), minf(1.0, dt * 5.0)) if dt > 0.0 else 0.0
    EnemyParts.bend(rig, bend)
    var box := rig.part("Trailer")
    box.rotation.x = roll + sin(t * 2.3) * 0.008
    body.x = x
    body.z = z - 4.5
    for k in spots:
        var s: Dictionary = spots[k]
        if s.tg.st == "dead": continue
        var p: Vector3 = rig.part("Hit_" + k).global_position
        s.tg.x = p.x
        s.tg.y = p.y
        s.tg.z = p.z
        s.tg.hp = s.hp
    for a in armor:
        var p: Vector3 = box.global_transform * Vector3(float(a.along), 1.3, 0.0)
        a.x = p.x
        a.y = p.y
        a.z = p.z
    if not driver.is_empty():
        var p: Vector3 = chest()
        driver.tg.x = p.x if run.mode == "gun" else aim_line()
        driver.tg.y = p.y
        driver.tg.z = p.z
        if run.mode == "gun" and seen_from_gun():      # a window's width of him shows past the trailer: rounds along that line are his, not its
            var gun := Vector3(run.car_x + 1.12, 1.18, 0.0)
            p = p.move_toward(gun, minf(float(C.driver.gun_near), p.distance_to(gun) * 0.6))
            driver.tg.x = p.x
            driver.tg.y = p.y
            driver.tg.z = p.z
        driver.tg.hp = driver.hp
    for q in scrape:
        q.position = run.bend.point(rig.part(String(q.get_meta("wheel"))).global_position - Vector3(0, 0.5, 0))
        q.emitting = own > 8.0 and rig.visible

func chest() -> Vector3: return rig.part("Crew_Driver_Upper").global_position + Vector3(0, 0.25, 0)

# Which side the trailer is dragged out to (+1 right), and the line beside the cab that is open to a shot from behind.
func trailer_side() -> float: return signf(bend) if absf(bend) > 0.02 else 1.0
func aim_line() -> float: return chest().x - trailer_side() * float(C.driver.side)
# From the gunner's seat: the trailer out on the gun side and the car far enough over to the other to look past its front corner.
func seen_from_gun() -> bool:
    var c := chest()
    var off: float = c.x - (run.car_x + 1.12)
    return not driver.is_empty() and bend > 0.2 and off > float(C.driver.gun_off[0]) * maxf(1.0, -c.z)
func driver_open() -> bool:      # from where the car is now, with the trailer out of the way
    return not driver.is_empty() and absf(bend) > 0.25 and absf(run.car_x - aim_line()) < float(C.aim.driver)

# ---------- weak spots
func alive(k: String) -> bool: return spots[k].hp > 0.0
func left() -> int: return spots.keys().filter(alive).size()
func tires_gone() -> int: return spots.keys().filter(func(k): return k.begins_with("Wheel") and not alive(k)).size()
func can(attack: String) -> bool: return spots.keys().any(func(k): return String(spots[k].def.shuts) == attack and alive(k))

# Which part a round from the driver's seat or from the crew goes into: they do not aim like you do from the gunner's seat, so what counts is
# where the car is. Behind him it is the part at the tail nearest to the car's own line, further out to the side the tires there.
func reached() -> String:
    var A: Dictionary = C.aim
    var best := ""
    var low := INF
    var off: float = run.car_x - rig.part("Trailer").global_transform.origin.x if bend_to != 0.0 else run.car_x - x
    for k in spots:
        if not alive(k): continue
        var dx: float = absf(float(spots[k].tg.x) - run.car_x)
        var score := INF
        if k.begins_with("Wheel"):
            if signf(off) == (1.0 if k.ends_with("R") else -1.0) and absf(off) >= float(A.tire[0]) and absf(off) <= float(A.tire[1]): score = maxf(0.0, 1.8 - absf(off)) + 0.3
        elif dx < float(A.tail): score = dx
        if score == INF: continue
        if spots[k].hp < spots[k].max: score -= 0.45      # it stays on what it has started on
        if score < low:
            low = score
            best = k
    return best

func shot(tg: Dictionary, amount: float) -> void:
    var k: String = tg.spot
    if run.mode != "gun":
        k = "driver" if driver_open() else reached()
    elif k == "driver" and not seen_from_gun(): k = ""
    if run.mode == "gun": amount *= float(C["aimed" if Game.fitted("headgun") > 0 else "aimed_one"][1 if k == "driver" else 0])
    if k == "driver" and not driver.is_empty(): _hurt_driver(amount)
    elif k != "" and k != "driver" and alive(k): hurt_spot(k, amount)
    else:
        Sfx.play("ricochet", 0.1, 0.3, 1.0, Vector3(tg.x, 1.5, tg.z))
        if told_armor < 3 and b.state == "fight" and b.say_t <= 0.0:
            told_armor += 1
            b.say("THE TRAILER IS IN THE WAY · GET BEHIND THE CAB" if not driver.is_empty() else "ARMOR · SHOOT THE STRIPED PARTS", 2.0)

func hurt_spot(k: String, amount: float) -> void:
    var s: Dictionary = spots[k]
    s.hp -= amount * (float(C.open_hurt) if open.has(k) else 1.0)
    hit_t[k] = 0.12
    if s.look == "ok" and s.hp < s.max * float(C.hurt_at):
        s.look = "damaged"
        EnemyParts.weak(rig, k, "damaged")
        Sfx.play("ram_metal", 0.1, 0.1, 1.2, Vector3(s.tg.x, s.tg.y, s.tg.z))
    if s.hp <= 0.0: break_spot(k)

func break_spot(k: String) -> void:
    var s: Dictionary = spots[k]
    if s.look == "destroyed": return
    s.hp = 0.0
    s.look = "destroyed"
    s.tg.st = "dead"
    EnemyParts.weak(rig, k, "destroyed")
    var at: Vector3 = run.bend.point(rig.part("Hit_" + k).global_position)
    for i in range(16): run.shots.puff(at, Vector3(randf_range(-5, 5), randf_range(0, 7), randf_range(-2, 7)), randf_range(0.5, 1.1), 2.4, randf_range(0.25, 0.6), Color(1.0, randf_range(0.35, 0.65), 0.12, 0.95), true, true)
    for i in range(7): run.shots.puff(at, Vector3(randf_range(-2, 2), randf_range(1, 5), randf_range(0, 3)), 0.7, 2.6, randf_range(0.6, 1.2), Color(0.2, 0.19, 0.18, 0.7))
    Fx.sparks(run, at, own, 34)
    run.feel.shake(0.4)
    if k.begins_with("Wheel"):
        Sfx.play("tire_pop", 0.05, 0.0, 0.8, Vector3(s.tg.x, 0.5, s.tg.z))
        var p := Fx.scrape(b, 1.1)
        p.set_meta("wheel", "Hit_" + k)
        scrape.append(p)
    else: Sfx.play("hatch_break", 0.04, 0.0, 1.0, Vector3(s.tg.x, s.tg.y, s.tg.z))
    b.broke(k)

func expose(hp: float) -> void:
    driver = {"hp": hp, "max": hp, "tg": _entry({"spot": "driver", "r": float(C.driver.r), "hp": hp})}

func _hurt_driver(amount: float) -> void:
    if driver.hp <= 0.0: return
    driver.hp -= amount
    hit_t.driver = 0.12
    run.crowd.splat(chest(), 4, Vector3(0, 1.2, 2.0))
    if driver.hp <= 0.0:
        driver.tg.st = "dead"
        b.driver_dead()

func forget() -> void:      # nothing on him can be aimed at any more
    for k in spots: spots[k].tg.st = "dead"
    for a in armor: a.st = "dead"
    if not driver.is_empty(): driver.tg.st = "dead"
    body.st = "dead"

# ---------- he is solid. Where the car (three circles along its length) overlaps the tractor or the trailer, it is pushed out: sideways it
# rubs along him, from behind its nose runs into his tail. A trailer that is being swung hits instead.
func touch(dt: float, v: float) -> void:
    if tail_z() < -NOSE - 4.0 or run.over != "": return
    for part in [[rig.part("Trailer"), BOX], [rig.model, CAB]]:
        var to: Transform3D = part[0].global_transform
        var back := to.affine_inverse()
        for cz in [-1.6, 0.0, 1.6]:
            var p: Vector3 = back * Vector3(run.car_x, to.origin.y, cz)
            var q := Vector3(clampf(p.x, float(part[1][0]), float(part[1][1])), p.y, clampf(p.z, -float(part[1][2]), float(part[1][2])))
            var away := Vector2(p.x - q.x, p.z - q.z)
            var deep := 1.05 - away.length()
            if deep <= 0.0: continue
            var n := Vector3(away.x, 0, away.y).normalized() if away.length() > 0.01 else Vector3(0, 0, signf(p.z) if p.z != 0.0 else 1.0)
            if away.length() <= 0.01: deep = 1.05 + float(part[1][2]) - absf(p.z)
            n = (to.basis * n).normalized()
            if n.z > 0.75 and not swinging:      # nose to tail
                z -= deep
                _tail(v)
            else: _side(n, deep, dt)

func _tail(v: float) -> void:
    var hard := v - own
    run.speed = minf(run.speed, maxf(own, 4.0) / float(Game.CFG.world_speed))
    if hard < 4.0 or rub_t > 0.0: return
    rub_t = float(C.rub.every)
    run._hurt(float(C.rub.tail) * clampf(hard / 12.0, 0.4, 1.0) * lerpf(1.0, Game.ram_factor(), 0.5), "ram_big", 0.0)
    run._hurt_cargo(float(C.rub.cargo), float(C.rub.cargo))
    run.speed *= float(C.rub.tail_keep)
    Sfx.play("ram_metal", 0.06)
    b.sparks(Vector3(run.car_x, 0.9, -NOSE))

func _side(n: Vector3, deep: float, _dt: float) -> void:
    var s := signf(n.x) if absf(n.x) > 0.05 else (1.0 if run.car_x > x else -1.0)
    run.car_x = clampf(run.car_x + s * deep / maxf(0.4, absf(n.x)), -run.ROAD_HALF - 0.8, run.ROAD_HALF + 0.8)
    if (run.car_tx - run.car_x) * s < 0.0: run.car_tx = run.car_x
    if swinging:
        if swung: return
        swung = true
        b.swing_lands(s)
        return
    if rub_t > 0.0: return
    rub_t = float(C.rub.every)
    run._hurt(float(C.rub.hurt), "shove", -s)
    run._hurt_cargo(float(C.rub.cargo), float(C.rub.cargo))
    run.car_tx = clampf(run.car_x + s * 1.0, -run.ROAD_HALF - 0.6, run.ROAD_HALF + 0.6)
    Sfx.play("ram_metal", 0.06)
    b.sparks(Vector3(run.car_x - s, 0.9, 0.0))
