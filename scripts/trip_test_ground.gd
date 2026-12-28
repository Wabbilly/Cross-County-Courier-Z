extends RefCounted
# The trip test's check that a phone gets the ground (note N50; called from scripts/trip_test.gd, alone with --only=ground). Returns "" or what is wrong.
# Until Dec 26 no iPhone ever drew the land: its shape was kept in a picture of 32-bit numbers, which a phone cannot filter. Godot turned the picture into a 16-bit
# one there and then refused every update of it. A computer does not do that, and this test draws nothing, so nobody saw it. What it can see is the format.
# The picture itself, as a phone draws it: tools/playtest/phone_view.sh.

const REFUSED := ["RF", "RGF", "RGBF", "RGBAF"]
const BAD := [Image.FORMAT_RF, Image.FORMAT_RGF, Image.FORMAT_RGBF, Image.FORMAT_RGBAF, Image.FORMAT_R16, Image.FORMAT_RG16, Image.FORMAT_RGB16, Image.FORMAT_RGBA16]      # (the last four are turned into one of the others)
const FOLDERS := ["res://scripts/", "res://phone_test/"]

var t: Node          # the trip test
func _init(test: Node) -> void: t = test

func run() -> String:
    var at: String = Game.state.at
    for check in [words, pictures, smooth, bodies, shadows]:
        var why: String = await check.call()
        if why != "": return why
    Game.state.at = at
    t.main.go("garage")
    await t._frames(2)
    return ""

# Nobody asks for such a picture. (A build carries its scripts in another form: there is nothing to read then, and pictures() still looks.)
func words() -> String:
    for dir in FOLDERS:
        for f in DirAccess.get_files_at(dir):
            if not (f.ends_with(".gd") or f.ends_with(".gdshader") or f.ends_with(".gdshaderinc")): continue
            var code := FileAccess.get_file_as_string(dir + f)
            for w in REFUSED:
                if RegEx.create_from_string("\\bFORMAT_%s\\b" % w).search(code) and f != "trip_test_ground.gd": return "%s makes a picture in the format %s: an iPhone cannot use it and leaves out every update (use RunBend.FORMAT)" % [f, w]
            if code.contains("bend_map") and RegEx.create_from_string("texelFetch\\(bend_map[^;]*\\)\\.(a|w)\\b").search(code): return "%s reads the car's metre out of the bend's picture: 16-bit numbers only know whole metres there (use the uniform along)" % f
    return ""

func _start(a: String, b: String) -> Node:
    Game.state.at = a
    Game.pending_run = Game.route(a, b)
    t.main.go("run")
    await t._frames(2)
    t.main.current.calm = true
    t.main.current.set_process(false)
    return t.main.current

func _to(run: Node, d: float) -> void:
    run.prog = d / run.scenery.metres_per_mile
    run.bend.tick(d)
    run.scenery.tick(0.0)

# Every picture that a shader of the run reads is in a format a phone takes as it is, and the land's own one holds the land.
func pictures() -> String:
    var run: Node = await _start("GJT", "DEN")
    var seen := {}
    var todo: Array = [run]
    while not todo.is_empty():
        var n: Node = todo.pop_back()
        todo.append_array(n.get_children())
        if not n is GeometryInstance3D: continue
        var m := n.material_override as ShaderMaterial
        if m == null or m.shader == null or seen.has(m): continue
        seen[m] = true
        for u in m.shader.get_shader_uniform_list():
            var p = m.get_shader_parameter(u.name)
            if not p is Texture2D or seen.has(p): continue
            seen[p] = true
            if p is ImageTexture and p.get_format() in BAD: return "the picture \"%s\" of %s is in a format an iPhone cannot use (%d)" % [u.name, n.name, p.get_format()]
    var land: RunLand = run.scenery.land
    for pair in [[land.shape_t, land.shape], [land.paint_t, land.paint], [land.kinds_t, land.kinds], [RunBend.texture(), run.bend.img], [run.crowd.live_tex, run.crowd.live_img]]:
        if not seen.has(pair[0]): return "the check for phone formats did not come across all the pictures that change during a run"
        if pair[0].get_format() != pair[1].get_format(): return "a picture that changes during a run is updated in another format than it was made in"
    if ZombieCrowd.kit.poses.get_format() in BAD: return "the zombies' poses are kept in a format an iPhone cannot use (assets/zombies/poses.res)"
    var off := Vector2.ZERO      # what the 16 bits cost: across and up
    var high := 0.0
    for d in range(0, 6000, 400):
        _to(run, float(d))
        for i in range(land.first, land.first + land.rows):
            var here := land.row0 + i * land.row
            if run.ramps.cut(here, here + land.row) != Vector2.ZERO: continue      # (the land is moved aside where a ramp drops away)
            var made: PackedFloat32Array = land._line(i)[1]
            for q in range(land.cols.size()):
                var c := land.shape.get_pixel(q, i % land.tall)
                if absf(land.cols[q]) < 100.0: off.x = maxf(off.x, absf(c.r - land.cols[q]))
                off.y = maxf(off.y, absf(c.g - made[q]))
                high = maxf(high, c.g)
    if high < 3.0: return "the picture of the land is flat between Grand Junction and Denver"
    if off.x > 0.04 or off.y > 0.04: return "the land's picture is %.2f m off across and %.2f m up" % [off.x, off.y]
    print("TRIP ground: %d materials and pictures of a run in formats a phone takes as they are; the land's picture is true to %.0f mm" % [seen.size(), 1000.0 * maxf(off.x, off.y)])
    return ""

# What is painted on the road streams past evenly, all the way round its 1600 metres.
func smooth() -> String:
    var run: Node = await _start("GJT", "DEN")
    var ramp := RunBend.paint(Color.WHITE, false, false, 1.0, 1.0)
    for d in [3.0, 500.0, 1020.0, 1100.0, 1590.0, 1601.0, 2900.0]:
        for k in range(20):
            var at: float = d + k * 0.413
            run.bend.tick(at)
            for m in [run.scenery.land.road, ramp]:
                var got = m.get_shader_parameter("along")
                if got == null or absf(float(got) - fposmod(at, 1600.0)) > 0.002: return "at %.2f m the road's surface is drawn for %s m" % [at, str(got)]
    return ""

# The sun's shadows are drawn on a computer exactly as on a phone, or nobody sees it when a phone gets them wrong (until Dec 26 the car's had teeth like a saw there). In one
# picture, not two halves, and as long as every camera needs it.
func shadows() -> String:
    for key in ["directional_shadow/size", "directional_shadow/soft_shadow_filter_quality", "positional_shadow/soft_shadow_filter_quality"]:
        var k: String = "rendering/lights_and_shadows/" + key
        if ProjectSettings.get_setting(k + ".mobile") != ProjectSettings.get_setting(k): return "a phone draws shadows in another way than a computer: %s (project.godot)" % key
    var run: Node = await _start("GJT", "DEN")
    run.set_process(true)
    var sun: DirectionalLight3D = run.scenery.sun
    if sun.directional_shadow_mode != DirectionalLight3D.SHADOW_ORTHOGONAL: return "the sun's shadows are drawn in halves: the car goes into both of them and gets its shadow from the coarse one"
    for v in range(Game.cams().size() + 2):
        if v < Game.cams().size(): run.cam_view = v
        elif v == Game.cams().size(): run._swap_seat()
        else: run.gun_view = 1
        await t._frames(60)
        var on_car: bool = v >= Game.cams().size() or Game.cams()[v].has("on_car")
        var far := sun.directional_shadow_max_distance
        if on_car and far > 30.0: return "camera %d is on the car, and the shadows go %.0f m far: too coarse for the cabin" % [v, far]
        if not on_car and far * sun.directional_shadow_fade_start < float(Game.CFG.zombies.shadow_far) - 0.1: return "in camera %d shadows fade before the zombies stop throwing one" % v
        if far > 55.0: return "in camera %d shadows go %.0f m far: they get coarse" % [v, far]
    return ""

# A body far behind the car is still drawn where it is, limb by limb.
func bodies() -> String:
    var run: Node = await _start("GJT", "DEN")
    run._spawn(false, "F", 0.0, 0.0)
    var z: Dictionary = run.zs[-1]
    z.xf = Transform3D(Basis(Vector3.UP, 0.7), Vector3(-21.3, 0.0, 14.7))
    run.crowd.fall(z, "shot")
    var doll: ZombieRagdoll = run.crowd.dolls[0]
    var from := doll.write(run.crowd.live_img, 0)
    var most := 0.0
    for i in range(doll.parts.size()):
        var r := [0, 1, 2].map(func(k): return run.crowd.live_img.get_pixel(i * 3 + k, 0))
        var p: Vector3 = doll.rest[i]
        var here := Vector3(r[0].r * p.x + r[0].g * p.y + r[0].b * p.z + r[0].a, r[1].r * p.x + r[1].g * p.y + r[1].b * p.z + r[1].a, r[2].r * p.x + r[2].g * p.y + r[2].b * p.z + r[2].a) + from
        most = maxf(most, here.distance_to(doll.parts[i].global_transform.origin))
    if most > 0.004: return "a body 26 m away is drawn up to %.0f mm from where it is" % (most * 1000.0)
    return ""
