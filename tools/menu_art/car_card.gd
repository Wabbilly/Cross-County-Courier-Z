extends Node
# A car's pictures for the shop (scripts/garage_cars.gd), five of them in its folder: card.webp from ahead and top.webp from above, and beside each one with _paint its painted panels alone and white, so the
# game can put any paint on them. A fifth, card_shine.webp, is only the light that lies on glossy paint, white and see-through: it goes over that paint (note N54). From above its front is up, a metre is 40 pixels, and its zero is in the middle, so that every place its file names can be marked on it.
#   XDG_DATA_HOME=$(mktemp -d) xvfb-run -a godot --path . --audio-driver Dummy --rendering-driver opengl3 res://tools/menu_art/car_card.tscn -- [--car=muscle] [--out=/tmp/cards]
# Without --car it takes every car on the list, without --out it writes into their folders. Run it for a new car, then import (godot --headless --path . --import).

const SIZE := Vector2i(1320, 600)      # drawn four times as big as it is kept
const KEEP := Vector2i(330, 150)
const ABOVE := Vector2i(120, 260)      # and the one from above
const METRE := 40.0                    # its pixels a metre (GarageCars.plan reads it that way)
const FROM := Vector3(-0.62, 0.27, -1.0)      # where the camera stands, from the car: ahead of it, on the driver's side

func _ready() -> void:
    var one := ""
    var out := ""
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--car="): one = a.trim_prefix("--car=")
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
    for id in Cars.ids(): if one == "" or one == id: await _take(id, out if out != "" else ProjectSettings.globalize_path(String(Cars.of(id).model).get_base_dir()))
    get_tree().quit()

func _take(id: String, folder: String) -> void:
    var view := SubViewport.new()
    view.size = SIZE
    view.transparent_bg = true
    view.msaa_3d = Viewport.MSAA_4X
    view.own_world_3d = true
    view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    add_child(view)
    var env := WorldEnvironment.new()
    env.environment = Environment.new()
    env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.environment.ambient_light_color = Color("cfc8ba")
    env.environment.ambient_light_energy = 0.62
    env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
    view.add_child(env)
    for l in [[Vector3(-52, -150, 0), 1.2, Color("fff0d8")], [Vector3(-12, 100, 0), 0.4, Color("b9cbe6")]]:
        var d := DirectionalLight3D.new()
        d.rotation_degrees = l[0]
        d.light_energy = l[1]
        d.set_meta("full", l[1])
        d.light_color = l[2]
        view.add_child(d)
    var rig := CarRig.new()
    rig.car = Cars.of(id)
    rig.close_up = true      # (as in the garage: without what only the driver sees through his windshield)
    var its := MyCars.stock(id)
    MyCars.as_if(id, its, func(): view.add_child(rig))
    for who in ["Crew_Driver", "Crew_Gunner", "Crew_Driver_Arms", "Crew_Gunner_Arms"]: if rig.part(who): rig.part(who).visible = false
    var cam := Camera3D.new()
    cam.projection = Camera3D.PROJECTION_ORTHOGONAL
    cam.near = 0.1
    view.add_child(cam)
    var box := AABB()      # what of it is to be seen
    var begun := false
    for m in rig.find_children("*", "MeshInstance3D", true, false):
        if not m.is_visible_in_tree() or m.mesh == null: continue
        var b: AABB = m.global_transform * m.get_aabb()
        box = b if not begun else box.merge(b)
        begun = true
    cam.look_at_from_position(box.get_center() + FROM.normalized() * 12.0, box.get_center())
    var low := Vector2.INF
    var high := -Vector2.INF
    for m in rig.find_children("*", "MeshInstance3D", true, false):
        if not m.is_visible_in_tree() or m.mesh == null: continue
        for i in range(8):
            var q: Vector3 = cam.global_transform.affine_inverse() * (m.global_transform * m.get_aabb().get_endpoint(i))
            low = low.min(Vector2(q.x, q.y))
            high = high.max(Vector2(q.x, q.y))
    cam.position += cam.global_transform.basis * Vector3((low.x + high.x) / 2.0, (low.y + high.y) / 2.0, 0.0)
    cam.size = maxf(high.y - low.y, (high.x - low.x) * SIZE.y / float(SIZE.x)) * 1.01
    var first := await _shot(view)      # closer: a row or a column with next to nothing in it (an antenna) does not count
    var ends := [KEEP.x, 0, KEEP.y, 0]
    for x in range(KEEP.x): if range(KEEP.y).filter(func(y): return first.get_pixel(x, y).a > 0.5).size() >= 3: ends = [mini(ends[0], x), maxi(ends[1], x + 1), ends[2], ends[3]]
    for y in range(KEEP.y): if range(KEEP.x).filter(func(x): return first.get_pixel(x, y).a > 0.5).size() >= 4: ends = [ends[0], ends[1], mini(ends[2], y), maxi(ends[3], y + 1)]
    var one := cam.size / KEEP.y      # metres a pixel
    cam.position += cam.global_transform.basis * Vector3((ends[0] + ends[1] - KEEP.x) / 2.0 * one, (KEEP.y - ends[2] - ends[3]) / 2.0 * one, 0.0)
    cam.size = maxf((ends[3] - ends[2]) * one, (ends[1] - ends[0]) * one * KEEP.y / float(KEEP.x)) * 1.02
    var eyes := [["card", SIZE, KEEP, cam.global_transform, cam.size], ["top", ABOVE * 4, ABOVE, rig.model.global_transform.orthonormalized() * Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3(0, 12, 0)), ABOVE.y / METRE]]      # (in the model x is ahead and z its right side)
    rig.look.finish = "matte"      # (the shine comes on top, in a picture of its own)
    CarPaint.wear(rig)
    var paints: Array = CarRig.PAINT_MATS.filter(func(p): return rig.mats.has(p))
    for p in paints: rig.mats[p].albedo_color = Color.WHITE
    var lit := []
    for e in eyes: lit.append(await _look(view, cam, e))
    rig.look.finish = "high"      # black paint shows nothing but what lies on it
    CarPaint.wear(rig)
    for p in rig.glossy:
        p[1].set_shader_parameter("color", Color.BLACK)
        p[1].set_shader_parameter("dusty", 0.0)
    var shine: Image = await _look(view, cam, eyes[0])
    rig.look.finish = "matte"
    CarPaint.wear(rig)
    var flat := {true: _plain(Color.WHITE), false: _plain(Color.BLACK)}
    for m in rig.find_children("*", "MeshInstance3D", true, false):
        if m.mesh == null: continue
        for i in range(m.mesh.get_surface_count()):
            var was: Material = m.get_active_material(i)
            m.set_surface_override_material(i, flat[was != null and was.resource_name in CarRig.PAINT_MATS])
    env.environment.ambient_light_energy = 0.0
    DirAccess.make_dir_recursive_absolute(folder)
    for k in range(eyes.size()):
        var where: Image = await _look(view, cam, eyes[k])
        var paint: Image = lit[k].duplicate()
        for y in range(paint.get_height()):
            for x in range(paint.get_width()):
                var c: Color = lit[k].get_pixel(x, y)
                paint.set_pixel(x, y, Color(c, c.a * where.get_pixel(x, y).r))
        lit[k].save_webp("%s/%s.webp" % [folder, eyes[k][0]], false)
        paint.save_webp("%s/%s_paint.webp" % [folder, eyes[k][0]], false)
        if k > 0: continue
        for y in range(shine.get_height()): for x in range(shine.get_width()): shine.set_pixel(x, y, Color(1, 1, 1, maxf(0.0, shine.get_pixel(x, y).get_luminance() - 0.1) / 0.9 * where.get_pixel(x, y).r * lit[k].get_pixel(x, y).a))      # (without the little that is everywhere: it only made the paint grey)
        shine.save_webp("%s/card_shine.webp" % folder, false)
    print("CARD %s: %s" % [id, folder])
    view.queue_free()

func _look(view: SubViewport, cam: Camera3D, eye: Array) -> Image:
    view.size = eye[1]
    cam.global_transform = eye[3]
    for l in view.get_children(): if l is DirectionalLight3D: l.light_energy = float(l.get_meta("full")) * (0.6 if eye[0] == "top" else 1.0)      # (hood and roof face that one)
    cam.size = eye[4]
    return await _shot(view, eye[2])

func _plain(c: Color) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.albedo_color = c
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    return m

func _shot(view: SubViewport, keep := KEEP) -> Image:
    for i in range(5): await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var im := view.get_texture().get_image()
    im.convert(Image.FORMAT_RGBA8)
    im.resize(keep.x, keep.y, Image.INTERPOLATE_LANCZOS)
    return im
