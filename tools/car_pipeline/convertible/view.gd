extends SceneTree
# Pictures of the convertible's model with his partner in it, before the game itself can drive it. Needs a display (on a server: xvfb-run -a):
#   godot --path . --rendering-driver opengl3 --resolution 1280x720 -s tools/car_pipeline/convertible/view.gd -- <out prefix> <shot> <shot> ...
# A shot: name:build(0 to 4):turn,height,distance,x,y,z[:what]     what = rest, look, aim=<heading>[,<up>], hand=<heading>[,<up>], change=<seconds in>, turn=<-1 to 1>, pistol=<heading>,<seconds in>

var by := {}
var P: PartnerRig
var model: Node3D

func _index(n: Node) -> void:
    if not by.has(String(n.name)): by[String(n.name)] = n
    for c in n.get_children(): _index(c)

# the rules of CarRig.apply() for this car
func _wear(k: int) -> void:
    var t := "Stock" if k == 0 else "T%d" % k
    var gun := maxi(1, k)
    var hide: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/cars/convertible/car_rig.json")).hidden
    var everything := []
    var walk := func(n: Node, f: Callable) -> void:
        everything.append(n)
        for c in n.get_children(): f.call(c, f)
    walk.call(model, walk)
    for n in everything:
        if not n is Node3D: continue
        var id := String(n.name)
        var on: bool = not id in hide and not id.begins_with("Holes_L")
        for pre in ["Front_", "Plate_", "Cage_", "Wing_"]:
            if id.begins_with(pre): on = id == pre + t or id.begins_with(pre + t + "_")
        if id.begins_with("Win_T"): on = id.begins_with("Win_T%d_" % k)
        elif id.begins_with("Gun_T") or id.begins_with("Mag_T"): on = id.ends_with("T%d" % gun)
        elif id.begins_with("Hood_T"): on = id == "Hood_T%d" % gun
        elif id.begins_with("EngineTop_T"): on = id == "EngineTop_T%d" % gun
        elif id.begins_with("Engine_T"): on = false
        elif id.begins_with("Fuel_"): on = id.begins_with(["Fuel_Stock", "Fuel_Stock", "Fuel_BigTank", "Fuel_Cell", "Fuel_Cell"][k])
        elif id.begins_with("Rim"): on = id.begins_with("Rim%d_" % [0, 0, 1, 2, 2][k])
        elif id in ["HeadlightGun_L", "HeadlightGun_R", "Nose_Pods"]: on = k > 0
        if id.ends_with("_Pop") or id.begins_with("Trunk") and id == "Trunk": on = false
        n.visible = on

func _init() -> void:
    var args := OS.get_cmdline_user_args()
    var world := Node3D.new()
    root.add_child(world)
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color("4d5158")
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("d8dce4")
    env.ambient_light_energy = 0.55
    env.tonemap_mode = Environment.TONE_MAPPER_ACES
    var we := WorldEnvironment.new()
    we.environment = env
    world.add_child(we)
    var sun := DirectionalLight3D.new()
    sun.rotation = Vector3(-0.85, 2.3, 0)
    sun.light_energy = 1.25
    sun.shadow_enabled = true
    world.add_child(sun)
    var ground := MeshInstance3D.new()
    var pm := PlaneMesh.new()
    pm.size = Vector2(60, 60)
    ground.mesh = pm
    var gm := StandardMaterial3D.new()
    gm.albedo_color = Color("3b3a37")
    gm.roughness = 0.95
    ground.material_override = gm
    world.add_child(ground)
    model = load("res://assets/cars/convertible/convertible.glb").instantiate()
    world.add_child(model)
    _index(model)
    for n in by.values():
        if n is MeshInstance3D and n.mesh:
            for s in range(n.mesh.get_surface_count()):
                var m := n.mesh.surface_get_material(s) as BaseMaterial3D
                if m == null: continue
                if m.resource_name in ["paint", "paintD"]: m.albedo_color = Color("efbd2c")
    var cam := Camera3D.new()
    world.add_child(cam)
    cam.make_current()
    cam.fov = 30.0
    P = PartnerRig.new()
    P.setup(load("res://scripts/cars/convertible.gd").CAR.gun, "convertible", func(id): return by.get(id))
    await process_frame
    for a in args.slice(1):
        var f: PackedStringArray = a.split(":")
        var k := int(f[1])
        _wear(k)
        P.wears({"gun": maxi(0, k - 1), "cage": k, "win": k, "wing": k, "engine": maxi(1, k)})
        var v := f[2].split(",")
        var to := Vector3(float(v[3]), float(v[4]), float(v[5]))
        cam.position = to + Vector3(cos(float(v[0])) * cos(float(v[1])), sin(float(v[1])), sin(float(v[0])) * cos(float(v[1]))) * float(v[2])
        cam.look_at(to)
        var what := (f[3] if f.size() > 3 else "rest").split("=")
        var n := (what[1] if what.size() > 1 else "0").split(",")
        P.mode = "rest"
        P.hard = 0.0
        P._change = -1.0
        P._calm = 0.0
        P._looks = false
        P._rest_t = 99.0
        P._eyes_t = 99.0
        P.target = Vector3.INF
        P._w.look = 0.0
        var frames := 90
        match what[0]:
            "look":
                P._looks = true
                P._eyes_t = 0.0
            "aim", "hand":
                P.mode = what[0]
                P.heading = float(n[0])
                P.goal = float(n[0])
                P.elev = deg_to_rad(float(n[1])) if n.size() > 1 else 0.0
            "turn": P.hard = float(n[0])
        for i in range(frames): P.update(1.0 / 60.0)
        if what[0] == "change":
            P.change(2.6)
            for i in range(int(float(n[0]) * 60.0)): P.update(1.0 / 60.0)
        P.pistol = what[0] == "pistol"
        var hand: Node3D = by.get("Gunner_Handgun")
        if P.pistol:
            P.mode = "aim"
            P.pistol = false
            P.heading = float(n[0])
            P.goal = float(n[0])
            for i in range(60): P.update(1.0 / 60.0)
            P.pistol = true
            for i in range(int(float(n[1]) * 60.0)): P.update(1.0 / 60.0)
            var at := P.right_hand()
            var x: Vector3 = (at[1] as Vector3).normalized()
            var y := (Vector3.UP - x * x.y).normalized()
            hand.get_parent().remove_child(hand)
            by.Body.add_child(hand)
            hand.transform = Transform3D(Basis(x, y, x.cross(y)), (at[0] as Vector3) + x * 0.075 + y * 0.045)
        if hand: hand.visible = P.pistol and P.pistol_out()
        for i in range(3): await process_frame
        await RenderingServer.frame_post_draw
        var img := root.get_texture().get_image()
        img.convert(Image.FORMAT_RGB8)
        img.save_png(args[0] + f[0] + ".png")
        print("%s: %d things drawn, %d triangles" % [f[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
    quit()
