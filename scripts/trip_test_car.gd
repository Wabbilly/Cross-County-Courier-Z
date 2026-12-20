extends RefCounted
# The trip test's checks of the car itself, made by the "car" chat of batch B6: the driver's view (the mirror, and nothing cutting through it).
# Run by scripts/trip_test.gd;  --only=car  runs just these, --only=car_mirror and so on a single one.

var t: Node

func _init(test: Node) -> void:
    t = test

func run(one := "") -> String:
    for check in (["_mirror"] if one == "" else ["_" + one]):
        var before: Dictionary = Game.state.duplicate(true)
        Game.state.at = "FLG"
        var shape := t.get_window().content_scale_aspect
        t.get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP      # (a test with no screen has a square one: this makes it a phone's, 390 by 844)
        var error: String = await call(check)
        t.get_window().content_scale_aspect = shape
        Game.state = before
        if error != "": return error
    t.main.go("garage")
    await t._frames(3)
    return ""

# ---------- tools
# Does any triangle of a mesh reach into a box? Both are brought into the box's own space. Returns the first point inside, or INF.
static func cuts(mi: MeshInstance3D, box: AABB, to_box: Transform3D) -> Vector3:
    var x := to_box * mi.global_transform
    var near := (x * mi.get_aabb())
    if not near.intersects(box): return Vector3.INF
    var f := mi.mesh.get_faces()
    var walls: Array[Plane] = [Plane(Vector3.RIGHT, box.end.x), Plane(Vector3.LEFT, -box.position.x), Plane(Vector3.UP, box.end.y), Plane(Vector3.DOWN, -box.position.y), Plane(Vector3.BACK, box.end.z), Plane(Vector3.FORWARD, -box.position.z)]
    for i in range(0, f.size(), 3):
        var p := PackedVector3Array([x * f[i], x * f[i + 1], x * f[i + 2]])
        for w in walls:
            if p.is_empty(): break
            p = Geometry3D.clip_polygon(p, w)
        if not p.is_empty(): return p[0]
    return Vector3.INF

# Fits and breaks the car as tools/playtest/parts.gd does: {"win": 3} for parts, "ws" / "dw" for glass, "hood" for that panel.
func _dress(rig: CarRig, fit: Dictionary, glass := {}, dmg := {}) -> void:
    for s in Game.state.fit: Game.state.fit[s] = int(fit.get(s, 0))
    Game.state.glass = glass
    Game.state.dmg = dmg
    Game.state.health = Game.max_health()
    rig.apply()

# ---------- note N27: the whole mirror is on a phone's screen, under what the HUD says and over the road, whatever his head does; nothing on the car reaches into
# it; every raider that comes up behind shows in it, big enough to be told apart
func _mirror() -> String:
    var cabin: int = t._cam_named("cabin")
    Game.state.settings.cam = cabin
    var run: Node = await t._stage()
    run.cam_view = cabin
    var rig: CarRig = run.rig
    var C: RunCabin = run.cams.cabin
    await t._frames(30)
    var glass := rig.part("Cabin_Mirror_Glass") as MeshInstance3D
    var shell := rig.part("Cabin_Mirror") as MeshInstance3D
    if glass == null or shell == null or C.mirror == null: return "the car has no mirror for the driver"
    var most := 0.0      # how far it strays
    var still := C.glass_rect()
    var screen: Vector2 = run.hud_ctl.size
    if still.size.x < 200.0 or still.size.y < 50.0: return "the mirror is only %d by %d on the screen" % [still.size.x, still.size.y]
    if still.position.x < 0.0 or still.end.x > screen.x: return "the mirror hangs off the screen: %s of %s" % [still, screen]
    if still.position.y < run.hud_ctl.top_origin().y + run.hud_ctl.top_height() + 128.0: return "the mirror is behind the raiders' bar (its top is at %d)" % still.position.y      # (the bar ends 74 under the gauges, and a phone's notch pushes it down by up to 51)
    if still.end.y > run.cam.unproject_position(run.cam.global_position + Vector3(0, 0, -400.0)).y - 20.0: return "the mirror hangs into the road"
    # inside the windscreen, whatever the car does: lane changes, brakes, a hit, his own gun out of the window
    Game.buy_part("handgun", 1)
    rig.apply()
    var z0: float = run.car_x
    for i in range(240):
        run.car_tx = z0 + [0.0, 6.0, -6.0, 0.0][(i / 24) % 4] if i < 120 else z0
        run.brake = 1.0 if i in range(130, 160) else 0.0
        if i == 165: run.feel.hit("ram_big", 0.0)
        if i == 180: t._put(run, false, "L", run.car_x - 4.0, -6.0)
        await t._frames(1)
        for c in C.back_corners():
            var p: Vector3 = C.glass.affine_inverse() * rig.body.global_transform.affine_inverse() * shell.global_transform * c
            if p.z > -0.002: return "the mirror pokes out through the windscreen by %.0f mm (frame %d)" % [(p.z + 0.002) * 1000.0, i]
        var r := C.glass_rect()
        most = maxf(most, absf(r.get_center().x - still.get_center().x))
        if r.position.x < -20.0 or r.end.x > screen.x + 34.0: return "the mirror leaves the screen when his head moves: %s (frame %d)" % [r, i]
    if C.glance == 0.0: return "he never reached for his handgun, so the mirror was not tried with it"
    run.zs.clear()
    # nothing reaches into it: every window guard, roof, engine, front end and state of the glass
    var tried := 0
    var states := [[{}, {}, {}]]
    for slot in ["win", "roof", "engine", "front"]:
        for i in range(1, Game.CFG.slots[slot].parts.size()): states.append([{slot: i}, {}, {}])
    for g in [0.6, 1.0]: states.append([{"win": 3}, {"ws": g, "dw": g}, {"hood": g}])
    for s in states:
        _dress(rig, s[0], s[1], s[2])
        await t._frames(2)
        var box := shell.get_aabb().merge(shell.global_transform.affine_inverse() * glass.global_transform * glass.get_aabb())
        box.size.y = 0.034      # (not the stalk: that ends in the header)
        for n in rig.find_children("*", "MeshInstance3D", true, false):
            if (n.layers & CarRig.ON_CABIN) == 0 or not n.is_visible_in_tree() or C.mirror == n or C.mirror.is_ancestor_of(n): continue
            var at := cuts(n, box, shell.global_transform.affine_inverse())
            if at != Vector3.INF: return "%s cuts into the mirror at %s with %s" % [n.name, at, str(s)]
        tried += 1
    _dress(rig, {})
    # who comes up behind is in the picture
    var sizes := []
    for e in [["bike", 25.0, 24.0], ["bike_smg", 25.0, 24.0], ["technical", 40.0, 22.0], ["flatbed", 40.0, 22.0], ["rammer", 40.0, 22.0]]:
        var r = run.raiders.spawn_pack(1, {"quiet": true, "kinds": [e[0]]}).bikes[0] if String(e[0]).begins_with("bike") else run.raiders._add(e[0], {"quiet": true})
        for i in range(6):
            r.x = run.car_x
            r.z = float(e[1]) + 2.6
            r.node.visible = true
            r.node.position = Vector3(r.x, 0.0, r.z)
            await t._frames(1)
        if not r.rig.find_children("*", "MeshInstance3D", true, false).any(func(m): return m.is_visible_in_tree() and (m.layers & C.eye_cam.cull_mask) != 0): return "the mirror does not draw a %s" % e[0]
        var low := C.in_glass(run.bend.point(Vector3(r.x, 0.0, r.z)))
        var top := C.in_glass(run.bend.point(Vector3(r.x, 2.0, r.z)))
        if low.x < 0.05 or low.x > 0.95 or low.y > 1.05 or top.y < -0.1: return "a %s %d m behind is not in the mirror: feet at %s, head at %s" % [e[0], e[1], low, top]
        var tall: float = (low.y - top.y) * still.size.y
        if tall < float(e[2]): return "a %s %d m behind is only %.0f high in the mirror" % [e[0], e[1], tall]
        sizes.append("%s %d at %d m" % [e[0], tall, e[1]])
        if not run.hud_ctl.threats().any(func(q): return q.side == "B"): return "the HUD does not mark a %s behind" % e[0]
        r.node.queue_free()
        for l in [run.raiders.cars, run.raiders.event, run.raiders.packs]: l.clear()
        run.zs.clear()
    # switched away, it is back where the car file has it
    run.cam_view = 0
    await t._frames(3)
    if not C.mirror.transform.is_equal_approx(C.mirror_rest): return "the mirror does not go back to its place when you leave the driver's view"
    Game.state.settings.cam = 0
    print("TRIP mirror: %d by %d, all of it on the screen, strays %d at most, inside the glass and clear of everything in %d states of the car; 2 m of height in it: %s" % [still.size.x, still.size.y, most, tried, ", ".join(sizes)])
    return ""
