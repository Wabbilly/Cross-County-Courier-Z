extends Node
# Pictures of the two views from the gunner's seat (the car's file, gunner.views, scripts/run_gunview.gd), the same frozen moment each time: a raider beside the car, zombies ahead and behind.
#   xvfb-run -s "-screen 0 800x1000x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 --resolution 390x844 res://tools/playtest/gunner_views.tscn -- --out=/tmp/g
# Writes <out>/<view><tag>_<aim>.jpg and prints draw calls and triangles of each.
#   --styles=shoulder,seat   --aims=fwd,half,side,back   --aimat=-0.4 (any one angle)   --up=0.2 (how high the gun points)   --tag=x   --nohud
#   --fit=front:3,win:3  --glass=1|2  --dents=0.6|1  --extras=spare,horns  --livery=Taxi  --dry (out of ammo)  --arms [--turns] (no picture: is any of his arms in the door, the rail or the pillar, at every aim)  --fire  --road=FLG:ABQ --at=0.3
#   --film   the gun swung all the way round and back      --cost   what the draw calls go to
#   --probe  which parts of the car a view never shows, for "far_side" and "gun_hides" in the car's file      --pick=x,y;x,y   which part is at that spot of the picture
var run
var out := "/tmp/g"
var styles := PackedStringArray(["shoulder", "seat"])
var fit := ""
var road := "FLG:ABQ"
var at := 0.3
var tag := ""
var fire := false
var film := false
var probe := false
var hud := true
var dry := false     # --dry  out of belt ammo: his handgun is up
var up := -0.02      # --up=0.3  how high the gun points
var aims := {"fwd": 1.5, "half": 0.7, "side": 0.0, "back": -1.3}
var pins := []
func go(_t: String) -> void: pass
func _ready() -> void:
    process_priority = -20
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
        if a.begins_with("--styles="): styles = a.trim_prefix("--styles=").split(",")
        if a.begins_with("--fit="): fit = a.trim_prefix("--fit=")
        if a.begins_with("--road="): road = a.trim_prefix("--road=")
        if a.begins_with("--at="): at = float(a.trim_prefix("--at="))
        if a.begins_with("--tag="): tag = a.trim_prefix("--tag=")
        if a == "--fire": fire = true
        if a == "--film": film = true
        if a == "--probe": probe = true
        if a == "--nohud": hud = false
        if a == "--dry": dry = true
        if a.begins_with("--up="): up = float(a.trim_prefix("--up="))
        if a.begins_with("--aimat="): aims = {"at": float(a.trim_prefix("--aimat="))}      # one angle of your own
        if a.begins_with("--aims="):
            var keep := a.trim_prefix("--aims=").split(",")
            for k in aims.keys(): if not k in keep: aims.erase(k)
    DirAccess.make_dir_recursive_absolute(out)
    _go.call_deferred()
func _pick(id: String) -> void:
    for i in range(RunGunView.cams().size()): if RunGunView.cams()[i].id == id: run.gun_view = i
    run.gunview.mix = run.gun_view
func _pin(x: float, z: float, big: bool) -> void:
    run._spawn(big, "R")
    pins.append([run.zs[-1], x, z])
func _process(_d: float) -> void:
    if run == null: return
    for p in pins:
        p[0].x = run.car_x + p[1]
        p[0].z = p[2]
        p[0].hp = 1e6
        if p[0].st != "walk": p[0].st = "walk"
    var r = run.raiders.first() if run.raiders else null
    if r:
        r.x = run.car_x + 4.7
        r.z = -0.6
    Game.state.health = Game.max_health()
    Game.state.ammo = 0.0 if dry else Game.ammo_max() * 0.8
    run.heat = 0.0
func _go() -> void:
    seed(7)
    Game.new_game("FLG")
    Game.state.cash = 999999.0
    for pair in fit.split(",", false):
        for i in range(1, int(pair.get_slice(":", 1)) + 1): Game.buy_part(pair.get_slice(":", 0), i)
    Game.state.cash = 500.0
    for arg in OS.get_cmdline_user_args():      # --glass=1 cracked, 2 gone;  --dents=0.6 (dented) or 1 (torn off);  --extras=spare,horns;  --livery=taxi
        if arg.begins_with("--glass="): for k in Game.car().panes: Game.state.glass[k] = [0.0, 0.7, 1.0][int(arg.trim_prefix("--glass="))]
        if arg.begins_with("--dents="): for k in Game.car().zones: Game.state.dmg[k] = float(arg.trim_prefix("--dents="))
        if arg.begins_with("--extras="): Game.state.extras_on = Array(arg.trim_prefix("--extras=").split(","))
        if arg.begins_with("--livery="): Game.state.livery = arg.trim_prefix("--livery=")
    var ends := road.split(":")
    Game.state.at = ends[0]
    Game.pending_run = Game.route(ends[0], ends[1])
    run = load("res://tools/playtest/probe_run.gd").new()
    add_child(run)
    run.calm = true
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    for k in run.pickups.timers: run.pickups.timers[k] = 1e9
    run.speed = Game.top_speed()
    run.prog = run.miles * at
    run.bend.flat = true
    run.scenery.jump()
    run.signs.jump()
    run._swap_seat()
    run.raiders.spawn("technical", {"body": "technical", "side": 1.0, "quiet": true, "x": run.car_x + 4.7, "z": -0.6})
    for q in [[2.6, -11.0, false], [4.8, -15.0, true], [1.8, -19.0, false], [6.5, -24.0, false], [3.2, -30.0, false], [2.4, 6.5, false], [4.4, 9.0, true], [1.6, 13.0, false], [3.6, 18.0, false]]: _pin(q[0], q[1], q[2])
    RenderingServer.render_loop_enabled = false
    for i in range(45): await get_tree().process_frame
    for s in styles:
        _pick(s)
        for k in aims:
            run.aim = Vector2(aims[k], up)
            run.aim_down = fire
            for i in range(26):
                run.aim = Vector2(aims[k], up)
                await get_tree().process_frame
            run.hud_ctl.visible = hud
            for a in OS.get_cmdline_user_args():
                if a == "--noshadow": run.scenery.sun.shadow_enabled = false
                if a.begins_with("--bias="): run.scenery.sun.shadow_bias = float(a.get_slice("=", 1))
                if a.begins_with("--nbias="): run.scenery.sun.shadow_normal_bias = float(a.get_slice("=", 1))
                if a.begins_with("--far="): run.scenery.sun.directional_shadow_max_distance = float(a.get_slice("=", 1))
            run.hud.mid.visible = false
            for tr in run.tracers: tr.node.visible = fire
            RenderingServer.render_loop_enabled = true
            await get_tree().process_frame
            await get_tree().process_frame
            await RenderingServer.frame_post_draw
            if OS.get_cmdline_user_args().has("--dbg"):
                var gn: Dictionary = run.rig.crew.GN
                for arm in gn.arms: print("VIEW dbg %s %s el %s wrist %s short %.3f on %s vis %s hand %s" % [k, arm.s, arm.el, arm.wrist, arm.short, arm.on, arm.hand.is_visible_in_tree(), arm.hand.position])
                print("VIEW dbg yaw %.2f pitch %s U %s cam %s" % [run.rig.crew.yaw.rotation.y, run.rig.model.to_local(run.rig.crew.pitch.global_position), run.rig.model.to_local(gn.U.global_position), run.rig.model.to_local(run.cam.global_position)])
            var n := "%s%s%s_%s" % [s, "", tag, k]
            print("VIEW %s: %d draw calls, %d triangles" % [n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
            get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.92)
            if OS.get_cmdline_user_args().has("--cost"):      # draw calls by what they go to: the scene without the car, without shadows, without the raider
                for q in [["the car", run.rig], ["the raider", run.raiders.first().rig if run.raiders.first() else null]]:
                    if q[1] == null: continue
                    q[1].visible = false
                    await get_tree().process_frame
                    await RenderingServer.frame_post_draw
                    print("VIEW %s without %s: %d" % [n, q[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
                    q[1].visible = true
                run.scenery.sun.shadow_enabled = false
                await get_tree().process_frame
                await RenderingServer.frame_post_draw
                print("VIEW %s without shadows: %d" % [n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
                run.scenery.sun.shadow_enabled = true
                var bit := CarRig.ON_SHOULDER if s == "shoulder" else CarRig.ON_SEAT
                if k == "fwd":
                    var rows: Array = run.rig.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.layers & bit and m.is_visible_in_tree()).map(func(m): return "%s:%d" % [m.name, m.mesh.get_surface_count()])
                    print("VIEW %s car: %s" % [n, " ".join(rows)])
            for arg in OS.get_cmdline_user_args():
                if arg.begins_with("--pick="):
                    for q in arg.trim_prefix("--pick=").split(";"): _what(Vector2(float(q.get_slice(",", 0)), float(q.get_slice(",", 1))))
            RenderingServer.render_loop_enabled = false
    if probe: await _probe()
    if OS.get_cmdline_user_args().has("--arms"): await _arms()
    if film:      # the gun swung all the way round and back, firing, 10 pictures a second
        _pick(styles[0])
        run.aim_down = false
        for i in range(50): await get_tree().process_frame
        for i in range(180):
            var u := i / 180.0 * TAU
            run.aim = Vector2(0.1 + 1.4 * sin(u), -0.03 + 0.03 * sin(u * 3.0))
            run.aim_down = (i % 60) > 22
            RenderingServer.render_loop_enabled = i % 3 == 0
            await get_tree().process_frame
            if i % 3 == 0:
                await RenderingServer.frame_post_draw
                get_viewport().get_texture().get_image().save_jpg("%s/film_%s_%03d.jpg" % [out, styles[0], i / 3], 0.92)
    get_tree().quit()

# Which parts of the car a view never shows: every mesh is painted in a colour of its own and the picture read back, at a round of aims.
# Prints those that never got a pixel, for CarRig.GUN_HIDES. (Glass is left out: one sees through it.)
func _probe() -> void:
    var plain := Environment.new()
    plain.background_mode = Environment.BG_COLOR
    plain.background_color = Color.BLACK
    get_viewport().msaa_3d = Viewport.MSAA_DISABLED
    for id in styles:
        _pick(id)
        var bit := CarRig.ON_SHOULDER if id == "shoulder" else CarRig.ON_SEAT
        var all: Array = run.rig.model.find_children("*", "MeshInstance3D", true, false).filter(func(n): return n.layers & bit and n.is_visible_in_tree() and not "Glass" in n.name and not "Crack" in n.name)
        var panes: Array = run.rig.model.find_children("*", "MeshInstance3D", true, false).filter(func(n): return n.layers & bit and not all.has(n))
        for n in panes: n.layers &= ~bit
        var seen := {}
        for i in range(27 if run.guns.one_side else 72):
            run.aim = Vector2(-1.3 + 2.8 * (i / 3) / 8.0, [-0.25, 0.0, 0.3][i % 3]) if run.guns.one_side else Vector2(TAU * (i / 3) / 24.0, [-0.5, -0.2, 0.3][i % 3])
            var keep: Vector2 = run.aim
            for k in range(14):
                run.aim = keep
                await get_tree().process_frame
            run.process_mode = Node.PROCESS_MODE_DISABLED
            run.hud_ctl.get_parent().visible = false
            for n in range(all.size()):
                var m := StandardMaterial3D.new()
                m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
                m.albedo_color = Color8(40 + 24 * (n % 8), 40 + 24 * ((n / 8) % 8), 40 + 24 * (n / 64))
                all[n].material_override = m
            run.cam.environment = plain
            var mask: int = run.cam.cull_mask
            run.cam.cull_mask = bit
            RenderingServer.render_loop_enabled = true
            await get_tree().process_frame
            await RenderingServer.frame_post_draw
            await RenderingServer.frame_post_draw
            var img: Image = get_viewport().get_texture().get_image()
            for y in range(0, img.get_height()):
                for x in range(0, img.get_width()):
                    var c: Color = img.get_pixel(x, y)
                    if c.r8 < 20: continue
                    var n: int = int(round((c.r8 - 40) / 24.0)) + 8 * int(round((c.g8 - 40) / 24.0)) + 64 * int(round((c.b8 - 40) / 24.0))
                    seen[n] = int(seen.get(n, 0)) + 1
            if i == 13: img.save_png("%s/probe_%s.png" % [out, id])
            RenderingServer.render_loop_enabled = false
            run.cam.cull_mask = mask
            run.cam.environment = null
            for n in all: n.material_override = null
            run.process_mode = Node.PROCESS_MODE_INHERIT
        for n in panes: n.layers |= bit
        var never: Array = range(all.size()).filter(func(n): return int(seen.get(n, 0)) < 12).map(func(n): return "%s(%d)" % [all[n].name, all[n].mesh.get_surface_count()])
        print("VIEW %s: %d meshes drawn, %d never seen: %s" % [id, all.size(), never.size(), " ".join(never)])

# What is at a spot of the picture (--pick=x,y;x,y in picture pixels): the parts under it, nearest first, with the triangle in car space.
func _what(at_px: Vector2) -> void:
    var from: Vector3 = run.cam.project_ray_origin(at_px)
    var dir: Vector3 = run.cam.project_ray_normal(at_px)
    var hits := []
    for m in run.rig.find_children("*", "MeshInstance3D", true, false):
        if not (m.layers & run.cam.cull_mask) or not m.is_visible_in_tree(): continue
        var inv: Transform3D = m.global_transform.affine_inverse()
        var faces: PackedVector3Array = m.mesh.get_faces()
        for i in range(0, faces.size(), 3):
            var h = Geometry3D.ray_intersects_triangle(inv * from, (inv.basis * dir).normalized(), faces[i], faces[i + 1], faces[i + 2])
            if h != null: hits.append([(m.global_transform * h).distance_to(from), m.name, range(3).map(func(k): return (run.rig.body.global_transform.affine_inverse() * (m.global_transform * faces[i + k])).snapped(Vector3.ONE * 0.001))])
    hits.sort_custom(func(a, b): return a[0] < b[0])
    print("VIEW at %s: %s" % [at_px, hits.slice(0, 4)])

# --arms  how deep his arms go into the door and the window frame, at every angle of the gun (millimetres, worst first). Straight down on each
# point of an arm: where the door's top is above it, the arm is in the door.
func _arms() -> void:
    var car: Node3D = run.rig.body
    for id in styles:
        _pick(id)
        var worst := []
        for i in range(29):
            for up_ in [-0.25, -0.1, 0.0, 0.15, 0.3]:
                var a := Vector2(-1.3 + 0.1 * i, up_)
                for f in range(14):
                    run.aim = a
                    await get_tree().process_frame
                if OS.get_cmdline_user_args().has("--turns"): print("VIEW turn %s %s  %s" % [id, a, "  ".join(run.rig.crew.GN.arms.map(func(m): return "%s own %4d is %4d elbow %s" % ["L" if m.s < 0.0 else "R", rad_to_deg(m.own), rad_to_deg(wrapf(m.turn, -PI, PI)), m.el.snapped(Vector3.ONE * 0.01)]))])
                for hit in RunGunView.arms_in_door(run.rig): worst.append([hit[1], hit[0], a, hit[2]])
        worst.sort_custom(func(p, q): return p[0] > q[0])
        var by := {}
        for w in worst:
            if not by.has(w[1]): by[w[1]] = [0, w]
            by[w[1]][0] += 1
        print("VIEW %s arms: %d cases. %s" % [id, worst.size(), " | ".join(by.keys().map(func(k): return "%s %d times, worst %.0f mm at aim %s, spot %s" % [k, by[k][0], by[k][1][0] * 1000.0, by[k][1][2], by[k][1][3]]))])
