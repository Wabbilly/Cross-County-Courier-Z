extends Node
# Does a car still look the same after a change to the code (note N58)? The same moments every time, each as a picture and as numbers: where every part of the car stands,
# whether it shows, which cameras draw it, its colour, and where the camera is. Run it on two builds and compare them: tools/playtest/same_car.sh does all of that.
#   XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 800x1000x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 --resolution 390x844 \
#       res://tools/playtest/same_car.tscn -- --out=/tmp/same [--only=garage,parts,run,tow] [--drive=<id of another car>] [--numbers]
# Writes <out>/<moment>.png and <out>/numbers.json. --numbers: no pictures (works with --headless too, and takes a minute).
#   garage  every page with the car stock, half upgraded and finished, whole and badly damaged, and what stands open
#   parts   every part there is, tried on in the garage on a stock car
#   run     every camera and both gunner's views at four aims, the same six cars
#   tow     every kind of trailer, passenger and load

const KITS := ["stock", "half", "done"]
const AIMS := {"fwd": 1.5, "half": 0.7, "side": 0.0, "back": -1.3}

var main: Node
var out := "/tmp/same"
var only := []
var numbers := false
var told := {}
var shapes := {}      # mesh -> what it is made of, in a few numbers
var pics := 0
# (what an older build keeps somewhere else)
var cams: Array:
    get: return Game.call("cams") if Game.has_method("cams") else Game.CFG.run.cams
var groups: Array:
    get: return Game.call("groups") if Game.has_method("groups") else Game.CFG.groups
var slots: Array:
    get: return Game.call("slots") if Game.has_method("slots") else Game.CFG.slots.keys()

func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        var v := a.get_slice("=", 1)
        if a.begins_with("--out="): out = v
        if a.begins_with("--only="): only = Array(v.split(","))
        if a == "--numbers": numbers = true
    if DisplayServer.get_name() == "headless": numbers = true
    DirAccess.make_dir_recursive_absolute(out)
    RenderingServer.render_loop_enabled = false      # needs --fixed-fps: only the frames that are kept are drawn
    main = load("res://scripts/main.gd").new()
    add_child(main)
    _go.call_deferred()

func _go() -> void:
    for what in ["garage", "parts", "run", "tow"]:
        if only.is_empty() or only.has(what): await call("_" + what)
    var f := FileAccess.open(out + "/numbers.json", FileAccess.WRITE)
    f.store_string(JSON.stringify(told, "", true))
    f.close()
    print("SAME %d moments, %d pictures" % [told.size(), pics])
    get_tree().quit()

func _frames(n: int) -> void: for i in range(n): await get_tree().process_frame

# ---------- the car in one state
func put(kit: String, hurt: bool) -> void:
    seed(108)
    Game.new_game("ABQ")
    var S: Dictionary = Game.state
    S.cash = 2000.0
    S.settings.hints = false
    S.settings.auto_pick = false
    S.stats.miles = 2000.0
    for slot in slots:
        var top: int = Game.CFG.slots[slot].parts.size() - 1
        S.owned[slot] = range(top + 1)
        S.fit[slot] = {"stock": 0, "half": ceili(top * 0.5), "done": top}[kit]
    S.extras = Game.CFG.extras.keys()
    S.extras_on = {"stock": [], "half": ["horns", "spare", "toolbox", "sidepipes"], "done": Game.CFG.extras.keys()}[kit]
    if Game.has_method("fits_car"): S.extras_on = S.extras_on.filter(func(id): return Game.call("fits_car", "part", id))
    S.stance = {"stock": 1, "half": 0, "done": 2}[kit]
    S.paint = {"stock": 0, "half": 4, "done": 9}[kit]
    S.livery = {"stock": "", "half": "Stripes", "done": "Taxi"}[kit]
    if Game.has_method("fits_car") and not Game.call("fits_car", "livery", S.livery): S.livery = ""
    S.health = Game.max_health()
    S.gas = Game.tank_gal()
    S.rockets = Game.rack()
    if hurt:
        S.health = Game.max_health() * 0.22
        S.dmg = {"bumpF": 1.0, "hood": 1.0, "fenL": 1.0, "dFL": 1.0, "dRL": 0.7, "dFR": 1.0, "dRR": 0.6, "qL": 0.6, "qR": 1.0, "lid": 0.6, "bumpR": 0.6, "roof": 0.7}
        S.glass = {"ws": 1.0, "dw": 0.7, "gw": 1.0, "rw": 0.6}
        S.holed = true

func _job(slot: String, kind := "") -> void:
    Game.state.cargo.append({"id": 900 + Game.state.cargo.size(), "name": {"trailer": "Lumber", "trunk": "Medicine crate", "seat": "Passenger"}[slot], "slot": slot, "trailer": kind if slot == "trailer" else "",
        "person": kind if slot == "seat" else "", "fragile": false, "from": Game.state.at, "dest": "FLG", "miles": 325.0, "pay": 300.0, "due": 99.0, "cond": 100.0})

# ---------- the garage
func _garage() -> void:
    for q in [["stock", false], ["stock", true], ["half", false], ["half", true], ["done", false], ["done", true]]:
        put(q[0], q[1])
        var id := "garage_%s_%s" % [q[0], "bad" if q[1] else "whole"]
        for tab in ["service", "jobs", "custom"]:
            await _home(tab)
            await _take("%s_%s" % [id, tab], main.current.rig, main.current.cam)
        var home: Node = main.current
        for g in groups:
            for slot in g.slots + (["stance"] if g.id == "wheels" else []):
                _page(home, g.id, slot)
                home.trying = false
                home.refresh()
                await _settle(home)
                await _take("%s_%s" % [id, slot], home.rig, home.cam)
        for sel in ["paint", "extras"]:
            home.sel = ""
            home._pick(sel)
            await _settle(home)
            await _take("%s_%s" % [id, sel], home.rig, home.cam)
    for what in [["trunk", ""], ["seat", ""], ["trunk", "load"], ["seat", "item"], ["seat", "helpless"], ["seat", "armed"], ["trailer", "Flatbed"], ["trailer", "Box"], ["trailer", "Tanker"], ["trailer", "Car hauler"]]:
        put("half", false)
        if what[1] != "": _job(what[0], "" if what[1] in ["load", "item"] else what[1])
        await _home("jobs")
        main.current._pick(what[0])
        await _settle(main.current, 60)
        await _take("open_%s_%s" % [what[0], String(what[1]).replace(" ", "")], main.current.rig, main.current.cam)

func _home(tab: String) -> void:
    main.go("garage", {"tab": tab})
    await _settle(main.current)

func _page(home: Node, gid: String, slot: String) -> void:
    home.sub[gid] = slot
    home.sel = ""
    home._pick(gid)
    home._look_at_tab()

func _settle(home: Node, n := 40) -> void:
    await _frames(n)
    home._place_camera(1.0)

func _parts() -> void:
    put("stock", false)
    await _home("custom")
    var home: Node = main.current
    for g in groups:
        for slot in g.slots:
            for i in range(Game.CFG.slots[slot].parts.size()):
                _page(home, g.id, slot)
                home.choice[slot] = i
                home.trying = true
                home.refresh()
                await _settle(home, 25)
                await _take("part_%s_%d" % [slot, i], home.rig, home.cam)
    for id in Game.CFG.extras:
        home.sel = ""
        home._pick("extras")
        home.choice["extra"] = id
        home._look_at_tab()
        home.refresh()
        await _settle(home, 25)
        await _take("extra_%s" % id, home.rig, home.cam)

# ---------- on the road
func _road(at := 60.0) -> Node:
    Game.pending_run = Game.route("ABQ", "AMA")
    main.go("run")
    var run: Node = main.current
    for one in [run.feel, run.crowd, run.cams.cabin, run.wreck, run.raiders, run.shots, run.rockets, run.blast]: one.rng.seed = 7      # (the dice for looks are thrown anew for every run)
    if run.guns.get("ring"): run.guns.ring.dice.seed = 7      # (and so is where a gunner who can turn all the way round looks when nobody is near)
    run.calm = true
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    for k in run.pickups.timers: run.pickups.timers[k] = 1e9
    run.speed = Game.top_speed()
    run.prog = at
    run.bend.flat = true
    for part in [run.scenery, run.signs, run.ramps, run.depots, run.exits]: part.jump()
    return run

func _run() -> void:
    for q in [["stock", false], ["stock", true], ["half", false], ["half", true], ["done", false], ["done", true]]:
        put(q[0], q[1])
        var id := "run_%s_%s" % [q[0], "bad" if q[1] else "whole"]
        var run := _road()
        await _frames(30)
        for v in range(cams.size()):
            run.cam_view = v
            await _frames(20)
            await _take("%s_cam%d" % [id, v], run.rig, run.cam)
        run._swap_seat()
        for v in range(RunGunView.cams().size()):
            run.gun_view = v
            run.gunview.mix = v
            for k in AIMS:
                for i in range(24):
                    run.aim = Vector2(AIMS[k], -0.02)
                    await get_tree().process_frame
                await _take("%s_gun%d_%s" % [id, v, k], run.rig, run.cam)
        run._swap_seat()      # and the guns in the nose out, from in front
        run.cam_view = 0
        run.test_cam = PackedFloat64Array([2.4, 1.7, -7.5, 0.0, 0.7, -1.0])
        run.rig.nose_seen = true
        run.fire_held = q[0] != "stock"
        await _frames(22)
        await _take(id + "_nose", run.rig, run.cam)

func _tow() -> void:
    for t in ["Flatbed", "Box", "Tanker", "Car hauler"]:
        put("half", false)
        _job("trailer", t)
        var run := _road()
        await _frames(40)
        await _take("tow_%s_cam0" % t.replace(" ", ""), run.rig, run.cam, run.trailer)
        run._swap_seat()
        for i in range(40):
            run.aim = Vector2(-1.3, -0.02)
            await get_tree().process_frame
        await _take("tow_%s_gun" % t.replace(" ", ""), run.rig, run.cam, run.trailer)
    for q in [["seat", "helpless"], ["seat", "armed"], ["seat", ""], ["trunk", ""]]:
        put("stock", false)
        _job(q[0], q[1])
        var run := _road()
        await _frames(40)
        run.rig.cutaway()      # (no roof and no glass, so they can be seen)
        run.test_cam = PackedFloat64Array([-3.6, 2.9, 3.2, 0.0, 0.8, 0.6])
        await _frames(3)
        await _take("with_%s_%s" % [q[0], q[1]], run.rig, run.cam)

# ---------- one moment: the picture, and the numbers
func _take(id: String, rig: Node3D, cam: Camera3D, more: Node3D = null) -> void:
    var now := {"cam": _place(cam.global_transform) + [snappedf(cam.fov, 0.01), snappedf(cam.near, 0.001), cam.cull_mask]}
    var from := rig.global_transform.affine_inverse()
    _walk(rig, "", from, now)
    if more: _walk(more, "tow:", from, now)
    told[id] = now
    if numbers: return
    RenderingServer.render_loop_enabled = true
    await _frames(2)
    await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, id])
    pics += 1
    now["draws"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
    now["triangles"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
    RenderingServer.render_loop_enabled = false

func _place(t: Transform3D) -> Array:
    var v := []
    for a in [t.origin, t.basis.x, t.basis.y, t.basis.z]: v.append_array([snappedf(a.x, 0.0001), snappedf(a.y, 0.0001), snappedf(a.z, 0.0001)])
    return v

func _walk(n: Node, path: String, from: Transform3D, now: Dictionary) -> void:
    var name_ := String(n.name)
    if name_.begins_with("@"): name_ = "%s#%d" % [n.get_class(), n.get_index()]      # (made in code: its number changes with every node made before it)
    path += "/" + name_
    if n is VisualInstance3D and n.is_visible_in_tree():
        var row: Array = _place(from * n.global_transform) + [n.layers]
        if n is GeometryInstance3D: row.append(n.cast_shadow)
        if n is MeshInstance3D and n.mesh:
            row.append_array(_shape(n.mesh))
            for i in range(n.mesh.get_surface_count()):
                var m: Material = n.material_override if n.material_override else n.get_active_material(i)
                row.append(m.albedo_color.to_html() if m is BaseMaterial3D else "-")
        elif n is Light3D: row.append_array([snappedf(n.light_energy, 0.001), n.light_color.to_html()])
        now[path] = row
    for c in n.get_children(): _walk(c, path, from, now)

# How many surfaces and corners a mesh has, where its box is and how big, and the middle of all its corners: two that agree in this are the same shape.
func _shape(m: Mesh) -> Array:
    if not shapes.has(m):
        var box := m.get_aabb()
        var count := 0
        var sum := Vector3.ZERO
        for i in range(m.get_surface_count()):
            if not m is ArrayMesh: break
            for v in (m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
                sum += v
                count += 1
        var out := [m.get_surface_count(), count]
        for v in [box.position, box.size, sum / maxf(1.0, count)]: out.append_array([snappedf(v.x, 0.0001), snappedf(v.y, 0.0001), snappedf(v.z, 0.0001)])
        shapes[m] = out
    return shapes[m]
