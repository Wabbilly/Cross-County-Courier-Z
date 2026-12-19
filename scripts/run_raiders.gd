class_name RunRaiders
extends Node3D
# Road event: raiders. One vehicle at a time comes after the car. Numbers are in Game.CFG.raiders.
#   bike       harasses the driver side: a bat or a fire bottle. The driver's handgun or a swerve into it ends it.
#   technical  paces the gun side and fires bursts. Shoot it (the gunner does on his own), or swerve to spoil its aim.
#   rammer     charges from behind or head-on, a few passes. Get out of its lane.
# Each raider is also one entry in run.zs (marked "veh") so every gun on the car can aim at it like at a zombie.

const HALF_CAR := 2.6          # the car's nose and tail, along the road

var run: Node
var plan: Array = []           # [{"at": miles, "kind": "bike"}], in the order they will show up
var cur := {}                  # the raider on the road now ({} = none)
var husks: Array = []          # wrecks, quitters and burning bottles, carried away by the road
var bottles: Array = []        # fire bottles in the air
var wrecked := 0
var seen: Array = []           # kinds that showed up this run
var test_hp := 1.0             # testing: start the next raider at this share of its health
var test_dir := ""             # testing: "front" or "rear" for the rammer's first pass
var lane_mark: MeshInstance3D  # red strip on the road in the rammer's lane
var bar_box: Control
var bar: ProgressBar
var bar_name: Label

func setup(r: Node) -> void:
    run = r
    var c: Dictionary = Game.CFG.raiders
    var secs: float = Game.run_seconds(run.miles)
    if secs < float(c.min_run_seconds) or randf() >= float(c.chance):
        return
    plan.append({"at": run.miles * randf_range(float(c.at[0]), float(c.at[1])), "kind": _pick()})
    if secs >= float(c.second_min_seconds) and randf() < float(c.second_chance):
        plan.append({"at": float(plan[0].at) + run.miles * randf_range(0.2, 0.3), "kind": _pick()})

# Which raider comes: only kinds the player has driven far enough to meet, weighted.
func _pick() -> String:
    var kinds: Dictionary = Game.CFG.raiders.kinds
    var miles: float = float(Game.state.stats.miles)
    var total := 0.0
    for k in kinds:
        if miles >= float(kinds[k].from_miles): total += float(kinds[k].weight)
    var roll := randf() * total
    for k in kinds:
        if miles >= float(kinds[k].from_miles):
            roll -= float(kinds[k].weight)
            if roll <= 0.0: return k
    return "bike"

# Testing and the trip test: send this raider now.
func force(kind: String) -> void:
    plan.push_front({"at": 0.0, "kind": kind})

func busy() -> bool:
    return not cur.is_empty()

# How the chase camera should make room for the raider: x = shift sideways (metres), back = pull back and up.
func camera() -> Vector2:
    if cur.is_empty():
        return Vector2.ZERO
    match cur.kind:
        "bike": return Vector2(-0.5, 0.0)
        "technical": return Vector2(1.3, 1.5)
        "rammer":
            if cur.st == "warn" or (cur.st == "charge" and cur.dir == "rear" and cur.z > -4.0):
                return Vector2(0.0, float(cur.c.camera_back) if cur.dir == "rear" else 0.0)
    return Vector2.ZERO

# 1 while a rammer is committed and lined up on the car: the crew braces for it.
func brace() -> float:
    if cur.is_empty() or cur.kind != "rammer" or cur.st != "charge" or cur.hit or not cur.committed:
        return 0.0
    return 1.0 if absf(run.car_x - cur.x) < float(cur.c.width) + 0.6 else 0.0

# Lanes the AI driver should keep out of (the rammer's).
func danger_lanes() -> Array:
    if cur.is_empty() or cur.kind != "rammer" or cur.st != "charge":
        return []
    return [run._nearest_lane(cur.x)]

func tick(dt: float, v: float) -> void:
    var c: Dictionary = Game.CFG.raiders
    if cur.is_empty():
        if not plan.is_empty() and run.over == "" and run.prog >= float(plan[0].at):
            if run.miles - run.prog < run.mi_per_sec * float(c.quiet_end_seconds):
                plan.clear()      # too close to the depot to start anything
            elif not run.race.busy() and not run.roadblock.active():
                _start(plan.pop_front().kind, v)
    else:
        var e: Dictionary = cur
        e.t += dt
        if run.over != "":
            _leave("")
        else:
            match e.kind:
                "bike": _bike(e, dt, v)
                "technical": _technical(e, dt, v)
                "rammer": _rammer(e, dt, v)
        if not cur.is_empty():
            e.tg.x = e.x
            e.tg.z = e.z
            e.node.position = Vector3(e.x, 0.0, e.z)
            if e.rig and e.rig.state == "ok" and float(e.tg.hp) <= float(e.c.hp) * float(c.damaged_at):
                e.rig.set_state("damaged", run, v)
                Sfx.play("panel_tear", 0.1, 0.3, 1.1, Vector3(e.x, 1.0, e.z))
            bar.value = clampf(float(e.tg.hp) / float(e.c.hp), 0.0, 1.0)
    _bottles(dt, v)
    for h in husks:
        h.own = move_toward(float(h.own), float(h.to), float(h.brake) * dt)
        h.node.position.z += (v - float(h.own)) * dt
        h.node.position.x += float(h.vx) * dt
        h.vx = float(h.vx) * 0.97
        h.life = float(h.life) - dt
    husks = husks.filter(func(h):
        if h.node.position.z > 70.0 or h.node.position.z < -260.0 or float(h.life) <= 0.0:
            h.node.queue_free()
            return false
        return true)

# ---------- arriving and going ----------
func _start(kind: String, v: float) -> void:
    var c: Dictionary = Game.CFG.raiders.kinds[kind]
    var rig := EnemyRig.make(kind)
    var node: Node3D = rig
    if rig == null:      # the model is missing: a plain box so the run still works
        node = Node3D.new()
        run._box(node, Vector3(float(c.r) * 1.4, 1.4, float(c.r) * 3.0), Vector3(0, 0.8, 0), Color("6b5a3a"))
    add_child(node)
    run.bend.hold(node)
    var tg := {"veh": true, "kind": kind, "big": kind != "bike", "hp": float(c.hp), "st": "veh", "x": 0.0, "z": 300.0, "r": float(c.r), "node": node, "from": "V"}
    run.zs.append(tg)
    cur = {"kind": kind, "c": c, "rig": rig, "node": node, "tg": tg, "x": run.car_x, "z": 300.0, "st": "arrive", "t": 0.0, "next": 0.0, "own": v, "passes": 0}
    seen.append(kind)
    tg.hp = float(c.hp) * test_hp
    _show_bar(String(c.name))
    if kind != "rammer": Sfx.play("bike_rev" if kind == "bike" else "horn", 0.03)      # (the rammer roars at the start of every pass)
    match kind:
        "bike":
            cur.x = maxf(run.car_x - float(c.gap), -run.ROAD_HALF - 3.4)
            cur.z = 34.0
            run._say("RAIDER BIKE · DRIVER SIDE", 2.4)
        "technical":
            cur.x = minf(run.car_x + float(c.gap), run.ROAD_HALF + 3.6)
            cur.z = 40.0
            run._say("RAIDER TECHNICAL · GUN SIDE", 2.4)
        "rammer":
            cur.dir = test_dir if test_dir != "" else ("rear" if randf() < 0.5 else "front")
            _rammer_pass(cur)
    node.position = Vector3(cur.x, 0.0, cur.z)

func _show_bar(title: String) -> void:
    if bar_box == null:
        bar_box = UI.hbox(8)
        bar_box.alignment = BoxContainer.ALIGNMENT_CENTER
        bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
        bar_name = UI.label("", 13, UI.BAD)
        bar_name.autowrap_mode = TextServer.AUTOWRAP_OFF
        bar_box.add_child(bar_name)
        bar = UI.bar(1.0, UI.BAD)
        bar.custom_minimum_size = Vector2(150, 8)
        bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        bar_box.add_child(bar)
        run.hud.mid.add_child(bar_box)
        run.hud.mid.move_child(bar_box, run.hud.race.get_index() + 1)
    bar_name.text = title.to_upper()
    bar.value = 1.0
    bar_box.visible = true

# The raider is done with the car without being wrecked. why "" = the run is over, say nothing.
func _leave(why: String) -> void:
    var e: Dictionary = cur
    e.tg.st = "dead"
    if why != "":
        run.events.append(why)
        run._say(why.to_upper(), 2.2)
    husks.append({"node": e.node, "own": float(e.own), "to": float(Game.CFG.world_speed) * 0.45, "brake": 6.0, "vx": 0.0, "life": 12.0})
    cur = {}
    bar_box.visible = false
    if lane_mark: lane_mark.visible = false

# Called by run._kill when the guns (or a swerve) finish it.
func on_kill(tg: Dictionary) -> void:
    if cur.is_empty() or cur.tg != tg:
        tg.st = "dead"
        return
    var e: Dictionary = cur
    var c: Dictionary = e.c
    tg.st = "dead"
    wrecked += 1
    var v: float = float(Game.CFG.world_speed) * run.speed
    Game.state.cash = float(Game.state.cash) + float(c.bounty)
    Game.state.stats["raiders"] = int(Game.state.stats.get("raiders", 0)) + 1
    run.events.append("Wrecked a %s: +%s" % [String(c.name).to_lower(), UI.money(float(c.bounty))])
    run._say("%s WRECKED · +%s" % [String(c.name).to_upper(), UI.money(float(c.bounty))], 2.6)
    Sfx.play("bike_crash" if e.kind == "bike" else "crash", 0.05, 0.0, 1.0, Vector3(e.x, 1.0, e.z))
    if e.rig:
        e.rig.set_state("wrecked", run, v)
    var away: float = -1.0 if e.x < run.car_x else 1.0
    var facing: float = e.rig.facing if e.rig else 1.0
    husks.append({"node": e.node, "own": float(e.own) * facing, "to": 0.0, "brake": 14.0 if e.kind == "bike" else 9.0, "vx": away * (2.5 if e.kind == "bike" else 0.8), "life": 14.0})
    cur = {}
    bar_box.visible = false
    if lane_mark: lane_mark.visible = false

func _slide(e: Dictionary, want_x: float, dt: float) -> float:
    var before: float = e.x
    e.x = move_toward(e.x, want_x, float(e.c.lateral) * dt)
    return (e.x - before) / maxf(dt, 0.0001)

# ---------- raider bike ----------
func _bike(e: Dictionary, dt: float, v: float) -> void:
    var c: Dictionary = e.c
    var want_x: float = run.car_x - float(c.gap)
    var want_z: float = 0.4 + sin(e.t * 0.9) * 1.1
    match e.st:
        "arrive":
            e.z = move_toward(e.z, 0.6, float(c.close_speed) * dt)
            if e.z <= 1.2:
                e.st = "pace"
                e.next = float(c.attack_every) * 0.6
        "pace":
            want_x += sin(e.t * 1.7) * 0.35
            e.next -= dt
            if e.t > float(c.stay):
                _leave("Outlasted a raider bike")
                return
            if e.next <= 0.0:
                e.bottle = randf() < float(c.bottle_chance)
                e.st = "wind"
                e.at = 0.0
                if e.rig: e.rig.show_bottle(e.bottle)
        "wind":      # the pillion winds up; for the bat the bike closes right in
            e.at += dt
            if not e.bottle: want_x = run.car_x - float(c.reach)
            want_z = 0.3
            if e.rig: e.rig.swing(e.at / float(c.wind), 0.0)
            if e.at >= float(c.wind):
                e.st = "strike"
                e.at = 0.0
                if e.bottle:
                    _throw_bottle(e)
                elif absf(run.car_x - e.x) < float(c.reach) + 0.6 and absf(e.z) < 2.8:
                    run._hurt(float(c.bat), run._side_source(e.z), -1.0)
                    Sfx.play("bat_hit", 0.08)
                    run._say("BAT ON THE DOOR · SWERVE INTO THE BIKE", 1.8)
        "strike":
            e.at += dt
            if not e.bottle: want_x = run.car_x - float(c.reach)
            if e.rig: e.rig.swing(1.0, e.at / 0.14)
            if e.at >= 0.4:
                e.st = "pace"
                e.next = float(c.attack_every)
                if e.rig:
                    e.rig.swing(0.0, 0.0)
                    e.rig.show_bottle(false)
    var vx: float = _slide(e, maxf(want_x, -run.ROAD_HALF - 3.4), dt)
    if e.st != "arrive":
        e.z = move_toward(e.z, want_z, 3.0 * dt)
    e.own = v
    if e.rig: e.rig.drive(dt, v * dt, clampf(vx * 0.2, -1.0, 1.0), clampf(vx * 0.05, -0.45, 0.45))
    # the car touches it: a hard swerve into the bike puts it down, anything gentler just shoulders it away
    if absf(e.z) < 3.0 and run.car_x - e.x < float(c.contact):
        if run.car_vx < -float(Game.CFG.swerve_speed) * float(c.swerve_kill):
            run._hurt(float(c.swerve_cost), "shove", -1.0)
            run._kill(e.tg)
        else:
            e.x = run.car_x - float(c.contact)

func _throw_bottle(e: Dictionary) -> void:
    Sfx.play("bottle_throw", 0.08, 0.0, 1.0, Vector3(e.x, 1.6, e.z))
    var from := Vector3(e.x + 0.3, 1.6, e.z + 0.5)
    var n: MeshInstance3D = run._box(self, Vector3(0.12, 0.28, 0.12), from, Color("ffb347"), true)
    bottles.append({"node": n, "from": from, "to": Vector3(run.car_x - 0.7, 1.3, 0.2), "t": 0.0, "fly": float(e.c.bottle_fly), "dmg": float(e.c.bottle)})

func _bottles(dt: float, _v: float) -> void:
    for b in bottles:
        b.t = float(b.t) + dt
        var k: float = clampf(float(b.t) / float(b.fly), 0.0, 1.0)
        var p: Vector3 = b.from.lerp(b.to, k)
        p.y += sin(k * PI) * 1.6
        b.node.position = p
        b.node.rotation.x += dt * 14.0
        if k >= 1.0:
            b.node.queue_free()
            Sfx.play("bottle_burst", 0.05, 0.0, 1.0, b.to)
            if absf(run.car_x - 0.7 - b.to.x) < 1.3 and run.over == "":      # it lands where the car was when it was thrown
                run._hurt(float(b.dmg), "fire", -1.0)
                Fx.fire(run.rig, Vector3(-0.95, 1.25, 0.1), 0.8, 1.6)
                run._say("FIRE BOTTLE · SWERVE INTO THE BIKE", 1.8)
            else:      # missed: it burns on the road and is left behind
                var spot := Node3D.new()
                add_child(spot)
                run.bend.hold(spot)
                spot.position = Vector3(b.to.x, 0.1, b.to.z)
                Fx.fire(spot, Vector3.ZERO, 0.9)
                husks.append({"node": spot, "own": 0.0, "to": 0.0, "brake": 0.0, "vx": 0.0, "life": 4.0})
    bottles = bottles.filter(func(b): return float(b.t) < float(b.fly))

# ---------- raider technical ----------
func _technical(e: Dictionary, dt: float, v: float) -> void:
    var c: Dictionary = e.c
    var want_x: float = minf(run.car_x + float(c.gap), run.ROAD_HALF + 3.6)
    if e.st == "arrive":
        e.z = move_toward(e.z, 1.5, float(c.close_speed) * dt)
        if e.z <= 2.2:
            e.st = "pace"
            e.next = 1.0
            e.shots = 0
            e.shot_t = 0.0
    else:
        if e.t > float(c.stay):
            _leave("Outlasted a raider technical")
            return
        e.z = move_toward(e.z, 1.0 + sin(e.t * 0.5) * 2.0, 2.5 * dt)
        e.next -= dt
        if e.next <= 0.0 and int(e.shots) <= 0:
            e.shots = int(c.burst)
            e.shot_t = 0.0
            e.next = float(c.burst_gap) + float(c.burst) * 60.0 / float(c.rpm)
    var vx: float = _slide(e, want_x, dt)
    e.own = v
    var muzzle := Vector3(e.x - 1.0, 1.8, e.z + 1.2)
    if e.rig:
        e.rig.drive(dt, v * dt, clampf(vx * 0.25, -1.0, 1.0))
        muzzle = e.rig.aim_gun(Vector3(run.car_x + 0.4, 1.05, 0.2))
    if e.st == "pace" and int(e.shots) > 0:
        e.shot_t -= dt
        if e.shot_t <= 0.0:
            e.shot_t = 60.0 / float(c.rpm)
            e.shots = int(e.shots) - 1
            if e.rig: e.rig.shot()
            Sfx.play("raider_mg", 0.04, 0.0, 1.0, Vector3(e.x, 1.8, e.z))
            var swerving: bool = absf(run.car_vx) > float(Game.CFG.swerve_speed)
            if randf() < float(c.hit_chance) * (float(c.swerve_dodge) if swerving else 1.0):
                run._tracer(muzzle, Vector3(run.car_x + 0.95, randf_range(0.7, 1.3), randf_range(-1.6, 1.8)), Color("ff9a6b"))
                run._hurt(float(c.round), "gunfire", 1.0)
                run._hurt_cargo(float(c.cargo_per_hit), float(c.cargo_per_hit))
                Sfx.play("bullet_metal", 0.1, 0.04)
                Sfx.play("ricochet", 0.08, 0.45)
            else:
                run._tracer(muzzle, Vector3(run.car_x - 6.0, randf_range(1.5, 2.6), randf_range(-6.0, 6.0)), Color("ff9a6b"))
    # trading paint: it costs both, and costs the truck more
    e.swipe_t = float(e.get("swipe_t", 0.0)) - dt
    if absf(e.z) < 4.3 and e.x - run.car_x < float(c.contact):
        e.x = run.car_x + float(c.contact)
        if float(e.swipe_t) <= 0.0:
            e.swipe_t = 1.0
            run._hurt(float(c.swipe), "shove", 1.0)
            e.tg.hp = float(e.tg.hp) - float(c.swipe_self)
            Sfx.play("ram_metal", 0.06)
            run._say("TRADING PAINT WITH THE TECHNICAL", 1.4)
            if float(e.tg.hp) <= 0.0:
                run._kill(e.tg)

# ---------- rammer ----------
func _rammer_pass(e: Dictionary) -> void:
    var c: Dictionary = e.c
    e.st = "warn"
    e.at = float(c.warn)
    e.hit = false
    e.erase("shove")
    e.committed = false
    e.x = run.car_x
    e.z = 300.0
    e.node.visible = false
    Sfx.play("rammer_roar", 0.03)

# A red strip on the road in the rammer's lane while it is still coming, so you can see which lane to leave.
func _mark_lane(e: Dictionary, rear: bool) -> void:
    if lane_mark == null:
        lane_mark = MeshInstance3D.new()
        lane_mark.mesh = RunBend.strip(1.9, 1.0)
        lane_mark.mesh.subdivide_depth = 15
        lane_mark.material_override = RunBend.paint(Color("ff3b30"), true, true).duplicate()
        lane_mark.extra_cull_margin = 60.0
        add_child(lane_mark)
    var coming: bool = e.st == "charge" and not e.hit and (e.z > _back_of_car() if rear else e.z < -HALF_CAR)
    lane_mark.visible = coming
    if not coming:
        return
    var near: float = _back_of_car() + 0.8 if rear else -HALF_CAR - 6.0
    var far: float = minf(e.z - float(e.c.half_length), near + 16.0) if rear else maxf(e.z + float(e.c.half_length), near - 42.0)
    lane_mark.position = Vector3(e.x, 0.04, (near + far) * 0.5)
    lane_mark.scale.z = maxf(0.5, absf(far - near))
    lane_mark.material_override.set_shader_parameter("albedo", Color(Color("ff3b30"), 0.35 + 0.3 * absf(sin(e.t * (9.0 if e.committed else 5.0)))))

func _back_of_car() -> float:
    return RunTrailer.Z1 if run.trailer else HALF_CAR

func _rammer(e: Dictionary, dt: float, v: float) -> void:
    var c: Dictionary = e.c
    var half: float = float(c.half_length)
    var rear: bool = e.dir == "rear"
    if e.st == "rest":      # between passes, out of sight
        e.at -= dt
        if e.at <= 0.0:
            _rammer_pass(e)
        return
    if e.st == "warn":
        run._say("RAMMER BEHIND · CHANGE LANES" if rear else "RAMMER AHEAD · GET OUT OF ITS LANE", 0.3)
        e.at -= dt
        if e.at <= 0.0:
            e.st = "charge"
            e.node.visible = true
            e.x = run.car_x
            e.z = _back_of_car() + 52.0 if rear else -190.0
            if e.rig:
                e.rig.face(rear)
                e.rig.ram(1.0)
        return
    var closing: float                # how fast it moves along the road relative to the car (negative = toward the front)
    if rear:
        var gap: float = e.z - half - _back_of_car()
        if not e.committed and gap <= float(c.rear_commit): e.committed = true
        closing = -(float(c.rear_lunge) if e.committed else float(c.rear_close))
        if e.hit: closing = float(c.rear_close) * 0.8                # it got its hit and drops back
        e.own = v - closing
    else:
        closing = v + float(c.front_speed)
        if not e.committed and e.z >= -closing * float(c.front_commit): e.committed = true      # it stops following your lane this many seconds out
        e.own = float(c.front_speed)
    if not e.committed and not e.hit:
        run._say("RAMMER BEHIND · CHANGE LANES" if rear else "RAMMER AHEAD · GET OUT OF ITS LANE", 0.3)
        e.x = move_toward(e.x, run.car_x, float(c.track) * dt)
    e.z += closing * dt
    if e.rig: e.rig.drive(dt, absf(float(e.own)) * dt)
    _mark_lane(e, rear)
    var dx: float = run.car_x - e.x
    var beside: bool = rear and e.z - half < _back_of_car() - 2.5 and e.z + half > -HALF_CAR      # its nose is past the car's tail: side by side
    if not e.hit and absf(dx) < float(c.width) and not beside:
        if rear and e.z - half <= _back_of_car() and e.z > 0.0:
            e.hit = true
            if run.trailer:
                run._hurt_trailer(float(c.trailer_hit))
                run._hurt(float(c.rear_hit) * 0.4, "rear", 0.0)
            else:
                run._hurt(float(c.rear_hit), "rear", 0.0)
            run._hurt_cargo(float(c.cargo_jolt), float(c.cargo_jolt))
            run.car_tx = clampf(run.car_tx + (1.0 if dx >= 0.0 else -1.0) * float(c.rear_shove), -run.ROAD_HALF - 0.6, run.ROAD_HALF + 0.6)
            run._say("RAMMED FROM BEHIND", 1.8)
            Sfx.play("ram_metal", 0.04, 0.0, 0.85)
        elif not rear and e.z + half >= -HALF_CAR and e.z - half <= HALF_CAR:
            e.hit = true
            e.shove = (-1.0 if dx >= 0.0 else 1.0) * 9.0      # it glances off instead of driving through
            run._hurt(float(c.front_hit) * lerpf(1.0, Game.ram_factor(), 0.5), "ram_big", dx)
            run._hurt_cargo(float(c.cargo_jolt), float(c.cargo_jolt))
            run.speed *= float(c.front_slow)
            e.tg.hp = float(e.tg.hp) - float(c.front_self)
            run._say("RAMMED HEAD-ON", 1.8)
            Sfx.play("crash", 0.04)
            if float(e.tg.hp) <= 0.0:
                run._kill(e.tg)
                return
    elif beside and not e.hit and absf(dx) < float(c.width) + 0.5:
        # it missed and is going by: it leans on the car as it passes. It is solid: steering into it only costs you.
        var away: float = 1.0 if dx >= 0.0 else -1.0
        if absf(dx) < float(c.width):
            run.car_x = e.x + away * float(c.width)
            if (run.car_tx - e.x) * away < float(c.width): run.car_tx = run.car_x
        e.swipe_t = float(e.get("swipe_t", 0.0)) - dt
        if float(e.swipe_t) <= 0.0:
            e.swipe_t = 1.2
            run._hurt(float(c.swipe), "shove", -dx)
            run.car_tx = clampf(run.car_x + away * 1.2, -run.ROAD_HALF - 0.6, run.ROAD_HALF + 0.6)
            Sfx.play("ram_metal", 0.06)
    if e.hit and e.has("shove"):
        e.x += float(e.shove) * dt
        e.shove = float(e.shove) * 0.97
    # the pass is over when it is out of sight again
    var done: bool = (e.z > 62.0 + _back_of_car() and (e.hit or not rear)) or (rear and e.z < -75.0)
    if done:
        e.passes = int(e.passes) + 1
        if int(e.passes) >= int(c.passes):
            e.node.visible = false
            _leave("Outran the rammer")
            return
        if rear and not e.hit: e.dir = "front"      # it went by, so it comes back at you
        elif not rear: e.dir = "rear"               # it turned round behind you
        e.st = "rest"
        e.at = float(c.pass_gap)
        e.z = 300.0
        e.node.visible = false
        lane_mark.visible = false
