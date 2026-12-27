extends Node
# Pictures of the models of models_road.py as the game draws them, each in a square of its own, all brought to one size, in the light of a look.
#   xvfb-run -a -s "-screen 0 1700x1300x24" godot --path . --rendering-driver opengl3 --resolution 1600x1200 res://tools/scenery_pipeline/view_road.tscn -- --out=/tmp/m.jpg --models=car_side_1,car_roof_2:90
# A model is name:degrees turned (car_side_1:35). Without --models it shows all of them. --tint= --burnt=0.6 --high= (radians the camera stands above) --look= --real (all to one scale) --cols=
var out := "/tmp/m.jpg"
var names := []
var look := "red_rock"
var tint := ""
var burnt := 0.0
var high := 0.42
var real := false
var cols := 0
var turn := 35.0
const PAINTS := ["8a4a30", "5f6a6e", "9a8a5a", "6b3a2a", "4a5a66", "b0a890"]

func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
        if a.begins_with("--models="): names = Array(a.trim_prefix("--models=").split(","))
        if a.begins_with("--look="): look = a.trim_prefix("--look=")
        if a.begins_with("--tint="): tint = a.trim_prefix("--tint=")
        if a.begins_with("--burnt="): burnt = float(a.trim_prefix("--burnt="))
        if a.begins_with("--high="): high = float(a.trim_prefix("--high="))
        if a.begins_with("--turn="): turn = float(a.trim_prefix("--turn="))
        if a.begins_with("--cols="): cols = int(a.trim_prefix("--cols="))
        if a == "--real": real = true
    if names.is_empty():
        names = RoadProp.road().keys()
    for k in names:
        if not RoadProp.road().has(k.get_slice(":", 0)):
            print("no such model: ", k)
            get_tree().quit(1)
            return
    var L: Dictionary = Game.CFG.scenery.looks[look]
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(L.sky_horizon)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(L.get("shade", L.sky_top))
    env.ambient_light_energy = float(L.ambient)
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.tonemap_white = float(Game.CFG.scenery.white)
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)
    var sun := DirectionalLight3D.new()
    sun.rotation = Vector3(-float(L.get("sun_high", 0.95)), 0.55, 0)
    sun.light_color = Color(L.sun)
    sun.light_energy = float(L.sun_energy)
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 400.0
    add_child(sun)
    var aspect := float(get_viewport().get_visible_rect().size.x) / get_viewport().get_visible_rect().size.y
    if cols == 0: cols = maxi(1, int(round(sqrt(names.size() * aspect * 0.62))))
    var rows := (names.size() - 1) / cols + 1
    const CELL := 7.0
    for k in range(names.size()):
        var id: String = names[k].get_slice(":", 0)
        var spot := Node3D.new()
        spot.position = Vector3((k % cols) * CELL, 0, (k / cols) * CELL * 1.25)
        spot.rotation.y = deg_to_rad(float(names[k].get_slice(":", 1)) if ":" in names[k] else turn)
        add_child(spot)
        var n := RoadProp.make(id, 1, Color(tint if tint != "" else PAINTS[k % PAINTS.size()]), 0.3, burnt)
        var box := n.mesh.get_aabb()
        if not real: spot.scale = Vector3.ONE * (CELL * 0.78 / maxf(1.2, box.size.length()))
        n.position = Vector3(-box.get_center().x, 0, -box.get_center().z)
        spot.add_child(n)
        var l := Label3D.new()
        l.text = "%s · %d" % [id, n.mesh.surface_get_array_index_len(0) / 3]
        l.font_size = 40
        l.pixel_size = 0.0085
        l.position = spot.position + Vector3(0, 0.45, CELL * 0.6)
        l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        l.modulate = Color.BLACK
        l.outline_size = 0
        add_child(l)
    var g := MeshInstance3D.new()
    g.mesh = PlaneMesh.new()
    g.mesh.size = Vector2(900, 900)
    var gm := StandardMaterial3D.new()
    gm.albedo_color = Color("55524e")
    g.material_override = gm
    add_child(g)
    var cam := Camera3D.new()
    cam.projection = Camera3D.PROJECTION_ORTHOGONAL
    cam.keep_aspect = Camera3D.KEEP_WIDTH
    cam.size = maxf(cols * CELL * 1.02, (rows * CELL * 1.25 * sin(high) + 3.0) * aspect)
    cam.far = 900
    add_child(cam)
    var mid := Vector3((cols - 1) * CELL / 2.0, 0.8, (rows - 1) * CELL * 1.25 / 2.0)
    cam.position = mid + Vector3(0, sin(high), cos(high)) * 200.0
    cam.look_at(mid)
    for q in range(6): await get_tree().process_frame
    await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_jpg(out, 0.92)
    get_tree().quit()
