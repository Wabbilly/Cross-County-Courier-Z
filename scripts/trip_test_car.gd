extends RefCounted
# The trip test's checks of the car itself, made by the "car" chat of batch B6: the driver's view (the mirror, and nothing cutting through it)
# the bolt-on extras (nothing sunk into the car, whatever else is fitted) and the trailer in the garage.
# Run by scripts/trip_test.gd;  --only=car  runs just these, --only=car_mirror and so on a single one.

var t: Node

func _init(test: Node) -> void:
    t = test

func run(one := "") -> String:
    for check in (["_mirror", "_extras", "_trailer"] if one == "" else ["_" + one]):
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

# ---------- note N39: the bolt-on extras stand on the car and not in it. Every edge of every one of them is tried against every part of the car near it, with each front end,
# hood, engine and headlight gun that could be in the way, with the hood and the trunk open, and against each other
const SINK := 0.004          # a foot or a plate may settle this deep into a curved panel
const THROUGH := {"sidepipes": ["Body", "Body_Shell", "Fender_FL_Skin", "Fender_FR_Skin", "Fender_FL_Mesh", "Fender_FR_Mesh", "EngineBay"]}      # the pipes do come out of the car

func _edges(mi: MeshInstance3D) -> PackedVector3Array:
    var seen := {}
    var out := PackedVector3Array()
    var f := mi.mesh.get_faces()
    for i in range(0, f.size(), 3):
        for k in range(3):
            var a := f[i + k].snapped(Vector3.ONE * 0.0001)
            var b := f[i + (k + 1) % 3].snapped(Vector3.ONE * 0.0001)
            var key := [a, b] if a < b else [b, a]
            if seen.has(key): continue
            seen[key] = true
            out.append(f[i + k])
            out.append(f[i + (k + 1) % 3])
    return out

var _solid := {}      # mesh -> its triangles, ready to be hit

# How deep the edges of one mesh go into another, at the worst. [metres, where (in the first one's space)]
func _into(edges: PackedVector3Array, mi: MeshInstance3D, other: MeshInstance3D) -> Array:
    var x := other.global_transform.affine_inverse() * mi.global_transform
    var box := other.get_aabb().grow(0.001)
    if not (x * mi.get_aabb()).intersects(box): return [0.0, Vector3.ZERO]
    if not _solid.has(other.mesh): _solid[other.mesh] = other.mesh.generate_triangle_mesh()
    var tm: TriangleMesh = _solid[other.mesh]
    var worst := [0.0, Vector3.ZERO]
    if tm == null: return worst
    for i in range(0, edges.size(), 2):
        var a := x * edges[i]
        var b := x * edges[i + 1]
        if not box.intersects_segment(a, b): continue
        var hit := tm.intersect_segment(a, b)
        if hit.is_empty(): continue
        var deep := minf(absf((hit.position - a).dot(hit.normal)), absf((hit.position - b).dot(hit.normal)))      # the end that is less far through: a foot's edge that just dips in is shallow
        if deep > worst[0]: worst = [deep, edges[i]]
    return worst

func _extras() -> String:
    var run: Node = await t._stage()
    var rig: CarRig = run.rig
    var ids: Array = Game.CFG.extras.keys()
    Game.state.extras_on = ids.duplicate()
    rig.nose_seen = true
    _dress(rig, {})
    await t._frames(2)
    var mine := {}
    for id in ids:
        var n := rig.part("Extra_" + id) as MeshInstance3D
        if n == null or not n.is_visible_in_tree(): return "the %s is not on the car" % id
        mine[id] = [n, _edges(n)]
    # on top of each other
    for a in ids:
        for b in ids:
            if a == b: continue
            var d := _into(mine[a][1], mine[a][0], mine[b][0])
            if d[0] > SINK: return "the %s cuts %.0f mm into the %s at %s" % [a, d[0] * 1000.0, b, d[1]]
    # against the car, whatever is fitted
    var states := []
    for i in range(5): states.append([{"front": i, "headgun": i, "engine": i % 4, "plate": i, "roof": i}, {}, 0.0])
    for e in range(4): states.append([{"engine": e}, {"hood": 0.6, "lid": 0.6}, 0.0])
    for a in [0.3, 0.6, 1.0]: states.append([{"front": 2, "engine": 3}, {}, a])
    var deepest := 0.0
    for s in states:
        Game.state.stance = states.find(s) % Game.CFG.stances.size()
        _dress(rig, s[0], {}, s[1])
        rig.nose_out = true
        rig.nose_k = 1.0
        await t._frames(2)
        if s[2] > 0.0:      # the hood and the trunk swing open
            rig.engine_bay(true)
            rig.part("Hood").rotation.z = 0.95 * s[2]
            rig.part("TrunkLid").rotation.z = -1.1 * s[2]
        for other in rig.find_children("*", "MeshInstance3D", true, false):
            if not other.is_visible_in_tree() or (other.layers & CarRig.ON_CAR) == 0 or String(other.name).begins_with("Extra_") or String(other.name).begins_with("Flash_"): continue
            for id in ids:
                if other.name in THROUGH.get(id, []): continue
                var d := _into(mine[id][1], mine[id][0], other)
                deepest = maxf(deepest, d[0])
                if d[0] > SINK: return "the %s is %.0f mm deep in %s at %s, with %s%s" % [id, d[0] * 1000.0, other.name, d[1], str(s[0]), " and the hood and trunk %d%% open" % int(s[2] * 100.0) if s[2] > 0.0 else ""]
    _dress(rig, {})
    rig.part("Hood").rotation.z = 0.0
    rig.part("TrunkLid").rotation.z = 0.0
    # daylight under the horns: from their caps outward, nothing of the car within 2.5 cm below or behind them
    var horns: MeshInstance3D = mine.horns[0]
    for other in rig.find_children("*", "MeshInstance3D", true, false):
        if not other.is_visible_in_tree() or (other.layers & CarRig.ON_CAR) == 0 or String(other.name).begins_with("Extra_"): continue
        var x: Transform3D = other.global_transform.affine_inverse() * horns.global_transform
        if not (x * horns.get_aabb()).grow(0.05).intersects(other.get_aabb()): continue
        var tm: TriangleMesh = other.mesh.generate_triangle_mesh()
        for p in mine.horns[1]:
            if absf(p.z) < 0.16: continue
            for way in [Vector3(0, -0.025, 0), -CarExtras.NOSE_OUT * 0.025, Vector3(-0.025, 0, 0)]:
                if not tm.intersect_segment(x * p, x * (p + way)).is_empty(): return "a horn all but lies on %s at %s" % [other.name, p]
    # the driver sees the road over them, and the bumper camera does not see them at all
    if (horns.layers & CarRig.ON_NOSE) != 0: return "the horns are in the bumper camera's picture"
    var eye: Array = Game.CFG.run.cams[t._cam_named("cabin")].at
    for p in mine.horns[1]:
        if absf(p.z) < 0.5 and (p.y - float(eye[1])) / (p.x - float(eye[0])) > -0.07: return "the horns stand in the driver's view of the road (%s)" % p      # (from 18 m ahead of him on, the road is free)
    print("TRIP extras: all %d stand on the car, at most %.1f mm into a panel with %d sets of parts round them, hood and trunk open or shut, none in another; daylight under the horns" % [ids.size(), deepest * 1000.0, states.size()])
    return ""

# ---------- the audit's trailer: the garage shows the one you will tow. For every trailer type and every load it has: the same body, load, paint and wear as the
# road's, its eye on the same ball, and none when nothing is on the hitch
func _trailer() -> String:
    var seen := 0
    for type in Game.CFG.trailers:
        var look = Game.CFG.trailers[type]
        if not (look is Dictionary and look.has("loads")): continue
        for load_name in (look.loads.keys() if not look.loads.is_empty() else ["Salvaged cars"]):
            for cond in ([100.0, 30.0] if seen == 0 else [100.0]):
                Game.state.cargo = [{"id": 41, "name": load_name, "slot": "trailer", "trailer": type, "person": "", "fragile": false, "from": "FLG", "dest": "ABQ",
                    "miles": 325.0, "pay": 300.0, "due": 99.0, "cond": cond}]
                t.main.go("garage")
                await t._frames(3)
                var shown: Node3D = t.main.current.room.trailer
                if shown == null: return "trailer: the garage shows no %s" % type
                var body := shown.get_child(0) as MeshInstance3D
                var here := [body.mesh, body.material_override, shown.position.z]
                var loaded: Array = Game.state.cargo
                var run: Node = await t._stage()
                Game.state.cargo = loaded
                var road := RunTrailer.new()
                run.add_child(road)
                road.setup(run)
                var same: bool = road.body.mesh == here[0] and road.body.material_override == here[1] and is_equal_approx(road.position.z, here[2])
                road.free()
                if not same: return "trailer: the garage's %s with %s is not the one on the road" % [type, load_name]
                seen += 1
    t.main.go("garage")
    await t._frames(3)
    t.main.current.sel = "trailer"
    t.main.current._look_at_tab()
    if t.main.current.goal.focus != t.main.current.VIEWS.trailer[3]: return "trailer: the garage does not look at the trailer when its spot is open"
    Game.state.cargo = []
    t.main.current.refresh()
    await t._frames(2)
    if t.main.current.room.trailer != null: return "trailer: it is still there with nothing to tow"
    print("TRIP car: the garage shows the trailer you will tow, %d trailers and loads" % seen)
    return ""
