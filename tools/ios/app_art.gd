extends Node3D
# Renders the game's own car (and zombies) for the app icon and the launch image, on nothing, in separate passes that
# tools/ios/make_icons.py turns into the finished pictures.
#   xvfb-run -s "-screen 0 2048x2048x24" godot --path . --rendering-driver opengl3 --resolution 2048x2048 res://tools/ios/app_art.tscn -- --shots=shots.json --out=/tmp/art
# make_icons.py runs this for you. shots.json (tools/ios/app_art.json): [{"name", "eye": [x, y, z], "at": [x, y, z], "fov", "roll", "look": {...}, "gun": degrees out of the window, "steer", "passes": [...], "zombies": [...]}]
# Metres; the car stands on 0, 0, 0 with its nose toward -z and the gun side toward +x.
# Passes: beauty (dusk light), key, rim, fill (one lamp at a time, white), flat (paint colours without light), id (which part is what), normal, depth.

const LOOK := {"front": 0, "plate": 0, "win": 0, "roof": 0, "engine": 1, "fuel": 0, "rim": 1, "stance": 1, "paint": "", "livery": "", "trunk": "", "seat": "",
    "driver_handgun": false, "gunner_handgun": false, "gloves": false, "shades": false, "gun": 2, "headgun": 0}

var rig: CarRig
var cam: Camera3D
var env: Environment
var lamps := {}
var crowd: ZombieCrowd
var trailer = null
var speed := 0.0
var materials := {}        # pass -> what every surface wears in it

func _mat(c: Color, _r := 0.9) -> Material:
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    return m

func _ready() -> void:
    var out := "/tmp/art"
    var list := ""
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
        if a.begins_with("--shots="): list = a.trim_prefix("--shots=")
    DirAccess.make_dir_recursive_absolute(out)
    seed(5)
    get_viewport().transparent_bg = true
    get_viewport().msaa_3d = Viewport.MSAA_4X
    var we := WorldEnvironment.new()
    env = Environment.new()
    env.background_mode = Environment.BG_CLEAR_COLOR
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    we.environment = env
    add_child(we)
    RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
    cam = Camera3D.new()
    add_child(cam)
    cam.make_current()
    cam.cull_mask = CarRig.SEEN[""]
    _reflections()
    rig = CarRig.new()
    add_child(rig)
    for shot in JSON.parse_string(FileAccess.get_file_as_string(list)):
        if shot.has("dusk"): await _dusk(shot, out)
        else: await _take(shot, out)
    get_tree().quit()

func _v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])

func _lamp(id: String, from: Vector3, c: Color, energy: float) -> void:
    var l := DirectionalLight3D.new()
    add_child(l)
    l.look_at_from_position(from, Vector3.ZERO)
    l.light_color = c
    l.light_energy = energy
    l.shadow_enabled = id == "key"
    l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
    l.directional_shadow_max_distance = 30.0
    l.shadow_bias = 0.03
    lamps[id] = {"node": l, "color": c, "energy": energy}

func _take(shot: Dictionary, out: String) -> void:
    var look := LOOK.duplicate()
    look.paint = Game.CFG.paints[0].color if Game.CFG.paints.size() else "#3d7fbf"
    look.merge(shot.get("look", {}), true)
    rig.apply(look)
    rig.nose_out = int(look.headgun) > 0
    rig.visible = bool(shot.get("car", true))
    _zombies(shot.get("zombies", []))
    for id in shot.get("hide", ["Wiper_L", "Wiper_R", "TowHitch"]): if rig.part(id): rig.part(id).visible = false
    rig.crew.steer = float(shot.get("steer", 0.0))
    rig.crew.steer_goal = float(shot.get("steer", 0.0))
    (rig.part("Gun_Yaw") as Node3D).rotation.y = -deg_to_rad(float(shot.get("gun", 0.0)))
    if rig.part("Window_R_Long") and float(shot.get("gun", 0.0)) > 5.0: rig.part("Window_R_Long").position.y = -0.37
    for l in lamps.values(): l.node.queue_free()
    lamps.clear()
    var L: Dictionary = shot.get("lamps", {})
    for id in L: _lamp(id, _v(L[id].from), Color(String(L[id].color)), float(L[id].energy))
    env.ambient_light_color = Color(String(shot.get("ambient", "6a6480")))
    env.ambient_light_energy = float(shot.get("ambient_energy", 0.5))
    cam.fov = float(shot.get("fov", 35.0))
    cam.position = _v(shot.eye)
    cam.look_at(_v(shot.at))
    cam.rotate_object_local(Vector3.FORWARD, deg_to_rad(float(shot.get("roll", 0.0))))
    cam.near = 0.2
    cam.far = 60.0
    for i in range(20): await get_tree().process_frame
    for p in shot.get("passes", ["beauty"]):
        await _pass(p)
        for i in range(2): await get_tree().process_frame
        await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, shot.name, p])
    print("SHOT ", shot.name)

# The launch image: what the title screen itself paints before its picture is ready (TitleScreen._paint_burst), so the two cannot differ.
# {"name", "dusk": [width, height] in pixels}
func _dusk(shot: Dictionary, out: String) -> void:
    var size := Vector2i(int(shot.dusk[0]), int(shot.dusk[1]))
    var k := size.x / float(ProjectSettings.get_setting("display/window/size/viewport_width"))
    var v := SubViewport.new()
    v.size = size
    v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    add_child(v)
    var title := TitleScreen.new()      # never added to the tree: only its painting is used
    title.back = Control.new()
    title.back.size = Vector2(size) / k
    title.back.scale = Vector2(k, k)
    title.back.draw.connect(title._paint_burst)
    v.add_child(title.back)
    for i in range(3): await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var img := v.get_texture().get_image()
    img.convert(Image.FORMAT_RGB8)
    img.save_png("%s/%s.png" % [out, shot.name])
    title.back = null
    title.free()
    v.queue_free()
    print("SHOT ", shot.name)

# ---------- the passes
# What a part is, by its material's name (and by its node for the gun and the wheels). make_icons.py has the same list.
const KINDS := {"paint": 1, "paintD": 1, "chrome": 2, "chromeD": 2, "brushed": 2, "grille": 3, "lensD": 4, "amber": 5, "tail": 6, "plate": 7, "glass": 8}

func _kind(node: String, mat_name: String) -> int:
    if node.begins_with("Gun_") or node.begins_with("HeadlightGun_"): return 11
    if mat_name.begins_with("crew_") or node.begins_with("Crew_"): return 9
    if node.begins_with("Engine_"): return 14
    if node.begins_with("Win_T"): return 15
    if node.begins_with("GasCan") or node.begins_with("Plate_T") or node.begins_with("Roof_T") or node.begins_with("Front_T"): return 13      # drawn in their own colours
    if KINDS.has(mat_name): return KINDS[mat_name]
    if node.begins_with("Wheel_"): return 12
    if node.begins_with("Rim"): return 2
    return 10

func _pass(p: String) -> void:
    var lit: bool = p in ["key", "rim", "fill"]
    for id in lamps:
        lamps[id].node.visible = p == "beauty" or p == id
        lamps[id].node.light_color = lamps[id].color if p == "beauty" else Color.WHITE
        lamps[id].node.light_energy = lamps[id].energy if p == "beauty" else 1.0
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if p == "beauty" else Environment.AMBIENT_SOURCE_DISABLED
    env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if p == "beauty" and env.sky else Environment.REFLECTION_SOURCE_DISABLED
    get_viewport().msaa_3d = Viewport.MSAA_DISABLED if p in ["id", "normal", "depth"] else Viewport.MSAA_4X
    _dress(rig, "" if p == "beauty" else p, lit)

func _dress(n: Node, p: String, lit: bool) -> void:
    if n is MeshInstance3D and n.mesh != null:
        for i in range(n.mesh.get_surface_count()): n.set_surface_override_material(i, null if p == "" else _wear(n, i, p, lit))
    for c in n.get_children(): _dress(c, p, lit)

func _wear(n: MeshInstance3D, i: int, p: String, lit: bool) -> Material:
    var m: Material = n.mesh.surface_get_material(i)
    var id: String = m.resource_name if m else ""
    var key := p
    if p == "id": key = "id%d" % _kind(String(n.name), id)
    elif p == "flat": key = "flat" + id
    elif lit: key = "clay"
    if materials.has(key): return materials[key]
    var w: Material
    if p == "flat" and m is BaseMaterial3D:
        w = m.duplicate()
        w.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        w.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
    elif p in ["normal", "depth"]:
        w = ShaderMaterial.new()
        w.shader = Shader.new()
        w.shader.code = "shader_type spatial; render_mode unshaded, cull_disabled; void fragment() { ALBEDO = %s; }" % ("pow(NORMAL * 0.5 + 0.5, vec3(2.2))" if p == "normal" else "vec3(pow(fract(-VERTEX.z / 16.0), 2.2), pow(clamp(-VERTEX.z / 16.0, 0.0, 1.0), 2.2), 0.0)")
    else:
        w = StandardMaterial3D.new()
        w.cull_mode = BaseMaterial3D.CULL_DISABLED
        if p == "id":
            w.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
            w.albedo_color = Color8(int(key.substr(2)) * 16, 0, 0)
        else:
            w.albedo_color = Color.WHITE
            w.roughness = 0.75
    materials[key] = w
    return w

# ---------- zombies: [{"body": 0 small, 1 big, "clip", "at": 0..1 of the clip, "pos": [x, y, z], "turn": degrees, "look": a number, "size"}]
func _zombies(list: Array) -> void:
    if crowd == null:
        crowd = ZombieCrowd.new()
        add_child(crowd)
        crowd.setup(self)
        crowd.rng.seed = 7      # the same skins and clothes every time, so the pictures can be made again exactly
        crowd.mat.set_shader_parameter("looks", crowd._roll_looks())
        for n in crowd.get_children(): if n is MultiMeshInstance3D: n.custom_aabb = AABB(Vector3(-50, -5, -50), Vector3(100, 50, 100))
    for b in range(2):
        for l in range(crowd.mm[b].size()): crowd._show(crowd.mm[b][l], 0)
    for q in list:
        var c: Dictionary = ZombieCrowd.kit.bodies[int(q.body)].clips[q.clip]
        var m: MultiMesh = crowd.mm[int(q.body)][0]
        var n := m.visible_instance_count
        var row := int(c.start) + int(float(q.at) * int(c.frames)) % int(c.frames)
        m.set_instance_transform(n, Transform3D(Basis(Vector3.UP, deg_to_rad(float(q.turn))).scaled(Vector3.ONE * float(q.get("size", 1.0))), _v(q.pos)))
        m.set_instance_custom_data(n, Color(row, row, 0.0, int(q.look)))
        crowd._show(m, n + 1)

# A dusk sky that nothing but the chrome and the paint sees.
func _reflections() -> void:
    var g := Gradient.new()
    g.offsets = PackedFloat32Array([0.0, 0.40, 0.485, 0.5, 0.53, 1.0])
    g.colors = PackedColorArray([Color("1c1830"), Color("7a3f3c"), Color("ffb35c"), Color("3a231d"), Color("241a1a"), Color("120e10")])
    var t := GradientTexture2D.new()
    t.gradient = g
    t.fill_from = Vector2(0, 0)
    t.fill_to = Vector2(0, 1)
    t.width = 64
    t.height = 512
    var sm := PanoramaSkyMaterial.new()
    sm.panorama = t
    env.sky = Sky.new()
    env.sky.sky_material = sm
