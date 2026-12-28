class_name RunWreck
extends Node
# How a run is lost (audit U6): the car breaks away and either spins down the road or goes broadside, trips and rolls, with parts, sparks, dust and
# smoke, seen from outside. Only a picture: the wreck is already decided, and scripts/run_summary.gd settles it when this is over. A tap skips it.
# Numbers: CFG.wreck. run.gd calls start() when the health is gone and tick() after the car has been placed.

var run: Node
var C: Dictionary = Game.CFG.wreck
var rng := RandomNumberGenerator.new()      # its own dice: looks never change how a run plays out
var kind := ""                 # "" | "spin" | "roll"
var t := 0.0
var way := 1.0                 # which way the tail comes round: 1 = the nose goes left
var total := 0.0               # how far it turns (spin) or goes over (roll), radians
var slide := 0.0               # how fast it drifts across the road, metres a second
var over_at := 0.0             # how far over it was last frame
var was_yaw := 0.0
var mark_at := 0.0             # road gone by since the last tire marks
var tires := []                # where the four of them stand
var tread := []                # where each tire last left a mark
var pos0 := Transform3D.IDENTITY
var fov0 := 54.0
var cut := false
var fire: FxPuffs
static var shard: BoxMesh

func setup(r: Node) -> void:
    run = r
    rng.randomize()
    for z in [run.size.rear, run.size.front]: for x in [run.size.out, -run.size.out]: tires.append(Vector3(x, 0, z))

# what: "spin" or "roll" to pick one (tests and films); else the speed and the load decide.
func start(what := "") -> void:
    var fast: float = run.road_v() / float(Game.CFG.world_speed)
    kind = what if what != "" else ("roll" if run.trailer == null and fast > float(C.roll_from) and rng.randf() < float(C.rolls) else "spin")      # (towing, the trailer folds instead)
    t = 0.0
    tread.clear()
    way = signf(run.car_vx) * -1.0 if absf(run.car_vx) > 1.0 else (1.0 if run.car_x > 0.0 else -1.0)      # the nose goes toward the middle of the road
    slide = way * -1.0 * float(C.slide) * clampf(fast, 0.3, 1.2)
    if kind == "roll": total = deg_to_rad(float(C.over.pick_random()))
    else: total = deg_to_rad(rng.randf_range(float(C.spin[0]), float(C.spin[1])) * clampf(fast, 0.35, 1.0)) if run.trailer == null else deg_to_rad(float(C.fold))
    was_yaw = run.rig.rotation.y
    run.over_t = float(C.secs)
    run.hud_ctl.release_all()
    run.hud_ctl.visible = false
    run.hud.race.text = ""
    for z in run.zs.duplicate():      # whatever hangs on is flung off
        if z.st in ["grab", "grabT"]: run._kill(z, false, "shake", float(z.side))
    for i in range(int(C.parts)): _shard(fast)
    if fire == null:
        fire = Fx.fire(run.rig.body, run.rig.car.engine.fire, 1.2)
        var black := Fx.smoke(run.rig.body, run.rig.car.engine.column, 1.7, 44)      # a thick column of it
        black.lifetime = 2.0
        black.initial_velocity_min = 1.8
        black.initial_velocity_max = 3.0
        black.lift = 1.4
        black.drag = 0.3
    _scrape(0.6)
    run.feel.shake(1.0)
    run._camera(1.0)      # where the player was looking from
    pos0 = run.cam.global_transform
    fov0 = run.cam.fov
    cut = pos0.origin.distance_to(run.rig.global_position) < float(C.cut_near)
    run.view = 0.0
    for id in ["Crew_Gunner", "Crew_Gunner_Arms"]: if run.rig.part(id): run.rig.part(id).visible = true
    run.takeover = _cam

func _ground() -> Color: return run.scenery.ground_under_car().lightened(0.3)

func _shard(fast: float) -> void:      # a bit of trim, all one mesh
    if shard == null:
        shard = BoxMesh.new()
        shard.size = Vector3(0.34, 0.03, 0.16)
    var d := Debris.new()
    var m := MeshInstance3D.new()
    m.mesh = shard
    m.scale = Vector3(rng.randf_range(0.5, 1.6), 1.0, rng.randf_range(0.5, 1.5))
    m.material_override = run._mat(Color("3a3836") if rng.randf() < 0.6 else Color(String(Game.paint().color)).darkened(0.2))
    m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    d.add_child(m)
    run.add_child(d)
    d.position = Vector3(run.car_x + rng.randf_range(-0.9, 0.9), rng.randf_range(0.4, 1.2), rng.randf_range(-2.4, 1.5))
    d.vel = Vector3(rng.randf_range(-5.0, 5.0), rng.randf_range(2.5, 6.5), rng.randf_range(-6.0, 2.0) * fast)
    d.spin = Vector3(rng.randf_range(-9, 9), rng.randf_range(-9, 9), rng.randf_range(-9, 9))
    d.drift = run.road_v()

func _scrape(hard: float) -> void:      # metal on the road: sparks, dust, a clang
    var v: float = run.road_v()
    var at := Vector3(run.car_x, 0.15, 0.0)
    Fx.sparks(run, at, v, int(46.0 * hard))
    Fx.dust(run, at, maxf(v, 5.0), _ground(), int(24.0 * hard))
    run.feel.shake(0.7 * hard)
    Sfx.play(["ram_metal", "panel_tear", "crash"][mini(int(hard * 3.0), 2)], 0.1, 0.08, rng.randf_range(0.8, 0.95))

func tick(dt: float, v: float) -> void:
    if kind == "": return
    t += dt
    # ----- across the road
    var edge := float(C.edge)
    slide = move_toward(slide, 0.0, float(C.slide) * 0.55 * dt)
    run.car_x = clampf(run.car_x + slide * dt, -edge, edge)
    run.thrown = float(Game.CFG.swerve_speed) * 1.5 if kind == "spin" and v > 4.0 else 0.0      # the tires howl (scripts/run_sound.gd)
    # ----- how it lies
    var yaw := 0.0
    var tip := 0.0
    if kind == "spin":
        var u := clampf(t / float(C.spin_secs), 0.0, 1.0)
        yaw = way * total * (1.0 - (1.0 - u) * (1.0 - u))
        tip = -way * 0.13 * sin(minf(u * 1.35, 1.0) * PI)      # it leans hard out of it and drops back
    else:
        yaw = way * deg_to_rad(float(C.broadside)) * smoothstep(0.0, float(C.trip) * 1.15, t)
        var u := clampf((t - float(C.trip)) / float(C.roll_secs), 0.0, 1.0)
        tip = -way * total * (1.0 - pow(1.0 - u, 1.8))
    yaw += was_yaw * maxf(0.0, 1.0 - t * 4.0)
    # it rolls over its corners like a box: its middle rises and falls with them, and the first trip throws it into the air
    var half := Vector2(float(run.rig.car.size.tumble[0]), float(run.rig.car.size.tumble[1]))
    var mid := half.x * absf(sin(tip)) + half.y * absf(cos(tip))
    if kind == "roll": mid += float(C.hop) * sin(clampf(absf(tip) / (PI * 1.1), 0.0, 1.0) * PI)
    run.rig.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, tip), Vector3(run.car_x, mid, 0.0)) * Transform3D(Basis.IDENTITY, Vector3(0.0, -half.y, 0.0))
    if kind == "roll":
        for k in [1.0, 2.0, 3.0]:      # each time a side of it comes down
            var down: float = PI * 0.5 * k
            if over_at < down and absf(tip) >= down:
                _scrape(1.0 if k == 1.0 else 0.7)
                for i in range(3): _shard(run.speed)
                if k == 1.0: Sfx.play("glass_shatter", 0.08, 0.1)
        over_at = absf(tip)
    if run.trailer:      # it goes straight on while the car swings round in front of it, as far as the hitch lets it
        run.trailer.position = Vector3(run.car_x + run.size.ball * sin(yaw), 0.0, run.size.ball * cos(yaw))
        run.trailer.rotation.y = -yaw * 0.3
    # ----- what it leaves
    mark_at += v * dt
    for i in range(tread.size()): tread[i].z += v * dt      # (the road has carried the last ones back)
    if mark_at > 0.6 and (kind == "spin" or t < float(C.trip)) and v > 2.0:
        mark_at = 0.0
        for i in range(tires.size()):
            var p: Vector3 = Basis(Vector3.UP, yaw) * tires[i]
            var now := Vector3(run.car_x + p.x, 0.0, p.z)
            if i < tread.size():
                var d: Vector3 = now - tread[i]
                var mid_way: Vector3 = (now + tread[i]) / 2.0
                run.feel.mark(mid_way.x, mid_way.z, d.length() + 0.12, atan2(d.x, d.z))
                tread[i] = now
            else: tread.append(now)
            run.shots.puff(Vector3(run.car_x + p.x, 0.2, p.z), Vector3(rng.randf_range(-0.6, 0.6), 0.8, -v * 0.35), 0.5, 2.4, 0.8, Color(0.85, 0.85, 0.87, 0.35))
    for z in run.zs:      # whoever stands in the way goes flying
        if z.st == "walk" and not z.has("veh") and absf(z.x - run.car_x) < 3.0 and absf(z.z) < run.size.solid: run._kill(z, false, "ram", z.x - run.car_x)

# From wherever the player was looking, out beside the road. From a camera on or in the car it is a cut.
func _cam(cam: Camera3D, _k: float) -> void:
    var side := -1.0 if run.car_x > 0.0 else 1.0      # from the middle of the road
    var off := Vector3(float(C.cam[0]), float(C.cam[1]), float(C.cam[2]))
    if run.trailer: off += Vector3(float(C.cam_tow[0]), float(C.cam_tow[1]), float(C.cam_tow[2]))
    var to := Transform3D(Basis.IDENTITY, Vector3(run.car_x + side * off.x, off.y, off.z)).looking_at(Vector3(run.car_x, 0.75, 0.0), Vector3.UP)
    var k := 1.0 if cut else smoothstep(0.0, float(C.cam_secs), t)
    cam.global_transform = pos0.interpolate_with(to, k)
    cam.fov = lerpf(fov0, float(C.fov), k)
    run.feel.camera(cam, 0.0)

func _unhandled_input(ev: InputEvent) -> void:
    if kind == "" or run.over != "wreck" or t < float(C.skip_after) or run.hud.has("done"): return
    if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventKey and ev.pressed and not ev.echo and not ev.keycode in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]):
        get_viewport().set_input_as_handled()
        run.over_t = 0.0
