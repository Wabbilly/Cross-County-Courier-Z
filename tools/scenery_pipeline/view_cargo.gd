extends Node
# Pictures of the models of assets/cargo (the trailers with their loads, pickups, roadblock pieces) as the game draws them, in the light of a look.
#   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1400x900 res://tools/scenery_pipeline/view_cargo.tscn -- --out=/tmp/m.jpg --models=flatbed:1,tanker --tint=8a3a2a
var out := "/tmp/m.jpg"
var names := ["flatbed:1", "flatbed:2", "flatbed:3", "flatbed:4", "box:1", "box:2", "box:3", "box:4", "tanker:1", "hauler:1", "hauler:2", "hauler:3"]
var look := "red_rock"
var tint := "b8452e"
var high := 0.4
var turn := -0.6

func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
        if a.begins_with("--models="): names = Array(a.trim_prefix("--models=").split(","))
        if a.begins_with("--look="): look = a.trim_prefix("--look=")
        if a.begins_with("--tint="): tint = a.trim_prefix("--tint=")
        if a.begins_with("--high="): high = float(a.trim_prefix("--high="))
        if a.begins_with("--turn="): turn = float(a.trim_prefix("--turn="))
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
    add_child(sun)
    var big := 0.0
    for id in names:
        var i: Dictionary = RoadProp.info(id.get_slice(":", 0))
        big = maxf(big, Vector3(i.hi[0] - i.lo[0], i.hi[1] - i.lo[1], i.hi[2] - i.lo[2]).length())
    var cols := mini(names.size(), int(ceil(sqrt(names.size() * 1.7))))
    var rows := (names.size() - 1) / cols + 1
    for k in range(names.size()):
        var id: String = names[k].get_slice(":", 0)
        var v := maxi(1, int(names[k].get_slice(":", 1)))
        var spot := Node3D.new()
        spot.position = Vector3((k % cols) * big * 0.85, 0, (k / cols) * big * 1.1)
        spot.rotation.y = turn
        add_child(spot)
        var n := RoadProp.make(id, v, Color.WHITE if id.begins_with("pick_") and id != "pick_paint" else Color(tint))
        var i: Dictionary = RoadProp.info(id)
        n.position = -Vector3(i.hi[0] + i.lo[0], 0, i.hi[2] + i.lo[2]) / 2.0
        spot.add_child(n)
        if id in ["flatbed", "box", "tanker", "hauler"]:
            for w in RunTrailer.WHEELS:
                var m := RoadProp.make("trailer_wheel", 1, Color(tint))
                m.transform = n.transform * w
                spot.add_child(m)
            var lamps := MeshInstance3D.new()
            lamps.mesh = RoadProp.mesh("trailer_lamps")
            lamps.material_override = RunTrailer._glass()
            lamps.position = n.position
            spot.add_child(lamps)
    var g := MeshInstance3D.new()
    g.mesh = PlaneMesh.new()
    g.mesh.size = Vector2(900, 900)
    var gm := StandardMaterial3D.new()
    gm.albedo_color = Color("6a6660")
    g.material_override = gm
    add_child(g)
    var cam := Camera3D.new()
    cam.projection = Camera3D.PROJECTION_ORTHOGONAL
    cam.size = maxf(rows * big * 1.1 * sin(high) + big * 0.35, cols * big * 0.72)
    cam.far = 900
    add_child(cam)
    var mid := Vector3((cols - 1) * big * 0.425, minf(1.0, big * 0.2), (rows - 1) * big * 0.55)
    cam.position = mid + Vector3(0, sin(high), cos(high)) * 200.0
    cam.look_at(mid)
    for q in range(6): await get_tree().process_frame
    await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_jpg(out, 0.9)
    get_tree().quit()
