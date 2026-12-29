extends Node
# The convertible's own parts for the garage's pegboard, taken from the car in the game (its paint, its rust): what looks different on it than on the first car. The rest it shares.
#   xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/car_pipeline/convertible/part_pictures.tscn -- [--only=wing_2,gun]
# Writes assets/cars/convertible/parts/<slot>_<n>.webp, as big as the first car's (326 by 194 at most).
const CAR := "convertible"
const OUT := "res://assets/cars/convertible/parts/"
const BIG := Vector2(326, 194)
# slot, part, what is in the picture (names begin with), from where it is seen (car space: forward, up, his side), and what has to be on the car for it
const PLATES := ["FenderFR", "DoorFR", "HipR"]

func _pictures() -> Array:
    var out := []
    for i in range(4): out.append(["gun_%d" % i, ["Gun_T%d" % (i + 1), "Mag_T%d" % (i + 1)], Vector3(-0.32, 0.28, 1.0), {"gun": i + 1}, "Rifle"])
    for i in range(5):
        out.append(["front_%d" % i, ["Nose_Skin", "Nose_Mesh", "Headlamps", "Front_Stock"] if i == 0 else ["Front_T%d" % i], Vector3(1.0, 0.2, 0.0), {"front": i}])
        out.append(["plate_%d" % i, ["Door_FR_Skin", "Door_FR_Mesh", "Plate_Stock_DoorFR"] if i == 0 else PLATES.map(func(p): return "Plate_T%d_%s" % [i, p]), Vector3(0.12, 0.16, 1.0), {"plate": i}])
        out.append(["win_%d" % i, ["Windshield", "Glass_ws"] if i == 0 else ["Win_T%d_" % i], Vector3(1.0, 0.5, 0.42), {"win": i}])
    for i in range(1, 5):
        out.append(["roof_%d" % i, ["Cage_T%d" % i], Vector3(0.8, 0.45, 0.62), {"roof": i}])
        out.append(["wing_%d" % i, ["Wing_T%d" % i], Vector3(-1.0, 0.5, 0.5), {"wing": i}])
    for i in range(3): out.append(["wheels_%d" % i, ["Wheel_FR", "Rim%d_FR" % i], Vector3(0.45, 0.12, 1.0), {"rim": i}])
    return out

func go(_t: String) -> void: pass
func _ready() -> void: _go.call_deferred()

func _go() -> void:
    var only := []
    for a in OS.get_cmdline_user_args(): if a.begins_with("--only="): only = Array(a.trim_prefix("--only=").split(","))
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
    Game.new_game("FLG")
    MyCars.add(CAR)
    MyCars.take(CAR)
    var vp := SubViewport.new()
    vp.size = Vector2i(1304, 1304)
    vp.transparent_bg = true
    vp.msaa_3d = Viewport.MSAA_4X
    vp.own_world_3d = true
    vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    add_child(vp)
    var rig := CarRig.new()
    vp.add_child(rig)
    rig.set_process(false)
    var env := WorldEnvironment.new()
    env.environment = Environment.new()
    env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.environment.ambient_light_color = Color("8a8580")
    env.environment.ambient_light_energy = 1.0
    vp.add_child(env)
    var cam := Camera3D.new()
    cam.projection = Camera3D.PROJECTION_ORTHOGONAL
    vp.add_child(cam)
    cam.current = true
    var lights := []
    for l in [[2.6, Color("ffe6c4")], [1.3, Color("a8c0e0")], [1.6, Color.WHITE]]:
        var d := DirectionalLight3D.new()
        d.light_energy = l[0]
        d.light_color = l[1]
        cam.add_child(d)
        lights.append(d)
    lights[0].rotation = Vector3(-0.8, -0.55, 0.0)      # from the upper left, from the right, from behind: the same for every part, whichever side it is seen from
    lights[1].rotation = Vector3(-0.3, 1.0, 0.0)
    lights[2].rotation = Vector3(0.35, 2.7, 0.0)
    for p in _pictures():
        var id: String = p[0]
        if not only.is_empty() and not only.any(func(o): return id.begins_with(o)): continue
        rig.apply(Game.look().merged(p[3], true))
        var box := AABB()
        for m in rig.find_children("*", "VisualInstance3D", true, false):
            var path := []
            var n: Node = m
            while n != rig:
                path.append(String(n.name))
                n = n.get_parent()
            var its: bool = path.any(func(q): return p[1].any(func(w): return q.begins_with(w)))
            m.layers = 1 if its else 2
            if m is MeshInstance3D and its and m.is_visible_in_tree():
                var b: AABB = m.global_transform * m.get_aabb()
                box = b if box.size == Vector3.ZERO else box.merge(b)
        cam.cull_mask = 1
        var on: Basis = (rig.part(p[4]) as Node3D).global_basis.orthonormalized() if p.size() > 4 else rig.model.global_basis.orthonormalized()
        var from: Vector3 = (on * (p[2] as Vector3)).normalized()
        cam.look_at_from_position(box.get_center() + from * 6.0, box.get_center(), on.y)
        cam.size = box.size.length() * 1.05
        for i in range(4): await get_tree().process_frame
        await RenderingServer.frame_post_draw
        var pic := vp.get_texture().get_image()
        pic = pic.get_region(pic.get_used_rect())
        if pic.get_width() < 8:
            print("PICTURE %s: nothing in it" % id)
            continue
        var k := minf(BIG.x / pic.get_width(), BIG.y / pic.get_height())
        pic.resize(maxi(1, roundi(pic.get_width() * k)), maxi(1, roundi(pic.get_height() * k)), Image.INTERPOLATE_LANCZOS)
        pic.save_webp(ProjectSettings.globalize_path(OUT + id + ".webp"), true, 0.88)
        print("PICTURE %s: %d by %d" % [id, pic.get_width(), pic.get_height()])
    get_tree().quit()
