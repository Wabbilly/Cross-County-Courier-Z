class_name RunRampDrive
extends Node
# The two ends of a run (note N18). Out: the car has taken an exit; the camera lets go of it, stays by the fork and turns after it while it
# drives up the ramp to the depot. In: the car comes down the on-ramp past a camera beside it and merges, and the camera falls in behind.
# While one of them plays, run.gd does nothing else (its _process asks drive() first), so nothing can hurt the car and no time is lost.
# A tap, a click or a key skips it. The way along the ramp is run.ramps.place(); numbers are CFG.ramp_drive.
#
# On the way out the world stands still and the car really drives off through it. On the way in it does too until the car reaches the trip's
# first metre; from there the road goes by under it as in any run, and the trip has begun.

var run: Node
var C: Dictionary = Game.CFG.ramp_drive
var doing := ""                # "" | "in" | "out"
var r := {}                    # the ramp
var t := 0.0
var m := 0.0                   # where the car is on the trip, metres
var m0 := 0.0                  # where it was when it started
var side0 := 0.0               # how far from the ramp's middle it was then
var pos0 := Vector3.ZERO       # the camera then
var eye := Vector3.ZERO        # where it looks
var fov0 := 54.0
var cut := false               # the last camera was on the car itself
var v := 0.0
var shade: ColorRect
var done_out := false

func setup(r_: Node) -> void:
    run = r_

func _flat(across: float, up: float, along: float) -> Vector3:      # a place on the straight road, where it is seen
    return run.bend.point(Vector3(across, up, float(run.prog) * run.ramps.mpm - along))

# ---------- out
func leave(ramp: Dictionary) -> void:
    doing = "out"
    r = ramp
    t = 0.0
    m0 = float(run.prog) * run.ramps.mpm
    m = m0
    var e: Vector2 = run.ramps.edges(r, m)
    side0 = run.car_x - (e.x + e.y) / 2.0
    pos0 = run.cam.global_position
    eye = pos0 - run.cam.global_transform.basis.z * 14.0
    fov0 = run.cam.fov
    cut = pos0.distance_to(run.rig.global_position) < float(C.out.cut_near)      # from a camera on or in the car it cuts to the one by the fork: flying out would go through the body
    if cut: fov0 = 54.0
    v = float(Game.CFG.world_speed) * run.speed
    run.takeover = _cam_out
    run.hud_ctl.release_all()
    run.hud_ctl.visible = false
    run.hud.race.text = ""
    run._say("%s DEPOT" % String(r.name).to_upper() if r.depot else "TURNING BACK", 3.0)
    for z in run.zs:
        if z.st == "walk": z.st = "wait"      # whoever is left stands and watches it go
    Sfx.play("exit_ramp", 0.03)

func _out(dt: float) -> void:
    var O: Dictionary = C.out
    v = move_toward(v, float(Game.CFG.world_speed) * float(O.speed), 9.0 * dt)
    m += v * dt
    run.speed = v / float(Game.CFG.world_speed)
    var q: Transform3D = run.ramps.place(r, minf(m, float(r.to) - 2.0))
    var ease_in := smoothstep(0.0, 1.0, clampf((m - m0) / 55.0, 0.0, 1.0))
    _stand(q, side0 * (1.0 - ease_in), m)
    var left := minf(float(O.seconds) - t, (float(r.at) + float(O.to) - m) / maxf(v, 1.0))
    if left < float(O.fade): _shade(1.0 - maxf(0.0, left) / float(O.fade))
    if left <= 0.0: _end()

func _cam_out(cam: Camera3D, _k: float) -> void:
    var O: Dictionary = C.out
    var along := float(r.at) + float(O.hold[0])
    var hold := _flat(run.ramps.edges(r, along).x + float(O.hold[1]), run.ramps.height(r, along) + float(O.hold[2]), along)
    # it was moving with the car: it rolls on and comes to rest by the fork instead of stopping dead
    var T := float(O.settle)
    var k := 1.0 if cut else clampf(t / T, 0.0, 1.0)
    var roll := Vector3(0, 0, -float(Game.CFG.world_speed) * T * 0.75)
    var a := k * k
    var b := a * k
    var p: Vector3 = pos0 * (2.0 * b - 3.0 * a + 1.0) + roll * (b - 2.0 * a + k) + hold * (3.0 * a - 2.0 * b)
    var car: Vector3 = run.rig.global_position + Vector3(0, 0.9, 0)
    eye = eye.lerp(car, 1.0 - exp(-9.0 * get_process_delta_time())) if t < 0.6 and not cut else car
    cam.position = p
    var yard := RunDepot.plot()
    var gate := _flat(yard.position.x, run.ramps.height(r, float(r.to)) + 3.0, float(r.at) + yard.get_center().y)
    var share := float(O.depot) * smoothstep(0.9, 3.0, t) if r.depot else 0.0      # (the last exit before a boss leads to no depot)
    var far := p.distance_to(car)
    var aim := (eye - p).normalized().lerp((gate - p).normalized(), share).normalized()      # where the car is going comes into the picture
    cam.look_at(p + (aim * far) - Vector3(0, far * 0.022, 0))
    var want := clampf(rad_to_deg(2.0 * atan(float(O.frame) / 2.0 / maxf(1.0, far))), float(O.fov), fov0)
    if r.depot: want = maxf(want, rad_to_deg((car - p).angle_to(gate - p)) * 2.1 * smoothstep(0.9, 3.0, t))
    cam.fov = lerpf(fov0, want, smoothstep(0.2, 1.6, t))

func _end() -> void:
    doing = ""
    done_out = true
    _shade(1.0)
    run._summary()
    _shade(0.0)

# ---------- in
func join(ramp: Dictionary) -> void:
    doing = "in"
    r = ramp
    t = 0.0
    m = float(C["in"].from)
    v = float(Game.CFG.world_speed) * float(C["in"].speed[0])
    run.prog = 0.0
    run.takeover = _cam_in
    run.hud_ctl.modulate.a = 0.0
    _in(0.0)

func _in(dt: float) -> void:
    var I: Dictionary = C["in"]
    v = move_toward(v, float(Game.CFG.world_speed) * float(I.speed[1]) * Game.top_speed(), 5.0 * dt)
    var was := maxf(0.0, m)
    m += v * dt
    run.speed = v / float(Game.CFG.world_speed)
    var gone := maxf(0.0, m) - was      # metres of the trip that went by
    run.prog += gone / run.ramps.mpm
    Game.state.gas = maxf(0.0, float(Game.state.gas) - Game.gallons_for(gone / run.ramps.mpm))
    var q: Transform3D = run.ramps.place(r, clampf(m, float(r.from) + 2.0, float(r.to) - 2.0))
    var merge := smoothstep(float(I.merge[0]), float(I.merge[1]), m)
    var lane: float = run.LANES[int(I.lane)]
    q.origin.x = lerpf(q.origin.x, lane, merge)
    q.basis = q.basis.slerp(Basis.IDENTITY, merge)
    _stand(q, 0.0, m)
    run.hud_ctl.modulate.a = smoothstep(float(I.merge[0]), float(I.hand_over), m)
    if m >= float(I.hand_over): _begin()

func _cam_in(cam: Camera3D, _k: float) -> void:
    var I: Dictionary = C["in"]
    var along := float(r.at) + float(I.hold[0])
    var hold := _flat(run.ramps.edges(r, along).x + float(I.hold[1]), run.ramps.height(r, along) + float(I.hold[2]), along)
    var chase: Transform3D = _chase(cam)
    var fov := cam.fov
    var k := smoothstep(0.0, 1.0, clampf((m - float(I.follow)) / (float(I.hand_over) - float(I.follow)), 0.0, 1.0))
    var ahead := _flat(run.ramps.edges(r, along + 26.0).x + 1.5, -0.6, along + 26.0)      # until the car is past it, it looks down the ramp
    var car: Vector3 = run.rig.global_position
    eye = ahead.lerp(car, smoothstep(1.0, 16.0, m - along))
    cam.position = hold.lerp(chase.origin, k)
    cam.look_at(eye.lerp(chase.origin - chase.basis.z * 18.0, k))
    var far := maxf(1.0, cam.position.distance_to(car))
    cam.fov = lerpf(clampf(rad_to_deg(2.0 * atan(float(I.frame) / 2.0 / far)), float(I.fov), 46.0), fov, k * k)

func _chase(cam: Camera3D) -> Transform3D:      # where the player's own camera would be now
    run.takeover = Callable()
    run._camera(1.0)
    run.takeover = _cam_in
    return cam.transform

func _begin() -> void:      # the player has the wheel
    doing = ""
    run.takeover = Callable()
    run.hud_ctl.modulate.a = 1.0
    run.rig.transform = Transform3D(run.rig.basis, Vector3(run.car_x, 0.0, 0.0))
    if run.trailer: run.trailer.axle_x = run.car_x + sin(run.trailer.rotation.y) * RunTrailer.AXLE      # it goes on from how it stands, with no swing

# ---------- both
# Puts the car (and its trailer) on the ramp: q = its place on the straight road, aside = metres off the middle, at = its metre.
func _stand(q: Transform3D, aside: float, at: float) -> void:
    var z: float = float(run.prog) * run.ramps.mpm - at
    run.car_x = q.origin.x + aside
    run.car_tx = run.car_x
    run.car_vx = 0.0
    var spot: Vector3 = run.bend.point(Vector3(run.car_x, q.origin.y, z))
    run.feel.tick(get_process_delta_time(), v, 0.0)
    run.rig.transform = Transform3D(run.bend.lie(z) * q.basis, spot)
    run.feel.dust.emitting = false
    if run.trailer:      # the ball is behind the car, the wheels behind that follow the ramp
        var ball: Vector3 = run.rig.transform * Vector3(0, 0, run.size.ball)
        var back: float = at - run.size.ball - RunTrailer.AXLE
        var w: Vector3 = run.ramps.place(r, clampf(back, float(r.from) + 2.0, float(r.to) - 2.0)).origin
        if doing == "in": w.x = lerpf(w.x, run.LANES[int(C["in"].lane)], smoothstep(float(C["in"].merge[0]), float(C["in"].merge[1]), back))
        elif back < float(r.at) + 20.0: w.x = lerpf(run.car_x, w.x, clampf((back - m0) / 20.0 + 0.5, 0.0, 1.0))
        var axle: Vector3 = run.bend.point(Vector3(w.x, w.y, float(run.prog) * run.ramps.mpm - back))
        ball.y -= 0.0
        if axle.distance_to(ball) > 0.5: run.trailer.transform = Transform3D(Basis.looking_at(Vector3(ball.x, spot.y, ball.z) - axle, Vector3.UP), Vector3(ball.x, spot.y, ball.z))

func _shade(a: float) -> void:
    if shade == null:
        shade = ColorRect.new()
        shade.color = Color(0.03, 0.025, 0.02)
        shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
        run.hud_ctl.get_parent().add_child(shade)
    shade.color.a = a
    shade.visible = a > 0.0

func skip() -> void:
    if doing == "out": _end()
    elif doing == "in":
        while doing == "in": _in(1.0 / 30.0)
        run.scenery.jump()

func _unhandled_input(ev: InputEvent) -> void:
    if doing == "" or (doing == "out" and t < 0.4): return
    if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventKey and ev.pressed and not ev.echo and not ev.keycode in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]):
        get_viewport().set_input_as_handled()
        skip()

# Called by run._process before anything else. True while the car is on a ramp: the run waits.
func drive(dt: float) -> bool:
    if doing == "": return false
    t += dt
    run.bend.straighten()
    var metre := float(run.prog) * float(run.ramps.mpm)
    if doing == "out": _out(dt)
    else: _in(dt)
    var by: float = (float(run.prog) * float(run.ramps.mpm) - metre) / maxf(dt, 0.0001)      # how fast the road goes by under the rules' car
    FxPuffs.road = by
    run.bend.tick(float(run.prog) * run.scenery.metres_per_mile)
    run.road.tick()
    run.scenery.tick(dt)
    run.signs.tick(dt)
    run.ramps.tick()
    run.depots.tick()
    run.rig.crew.steer = 0.0
    run.rig.crew.steer_goal = 0.0
    run.rig.crew.roll(v * dt)
    run._fade_tracers(dt)
    for e in [run.shots, run.pickups, run.race, run.roadblock, run.raiders, run.hazards, run.rockets, run.blast]: e.tick(dt, by)      # (what is in the air comes down)
    if doing == "" and run.hud.has("done"): return true
    run._camera(1.0)
    run.crowd.tick(dt, by)
    run.bend.lay()
    run.hud.msg.tick(dt)
    return true
