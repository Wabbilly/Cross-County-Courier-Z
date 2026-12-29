class_name CarPaint
extends RefCounted
# How the paint shines (note N54): matte, gloss or high gloss. One switch for every car and every color, free, on the third page of the paint shop (scripts/garage_paint.gd).
# Numbers: CFG.finishes. The save keeps the id (state.finish), Game.look() hands it to the car, and CarRig calls wear().
#   Matte is the car's own materials and nothing else, so it looks exactly as it did before there was a switch.
#   The other two put a paint on all that is painted that has surroundings of its own to mirror (car_paint.gdshaderinc says why), and make chrome and glass smoother.
#   In the garage and on the screens after a run those surroundings stay the same; in a run they have the colors of the country it goes through (follow).
# Dents, holes, scrapes, soot, rust and liveries show as they always did, and dirt takes the shine away.
# A new car needs nothing for it. Only if the sky lies on its flat sides like a pale film: "sides": 0.5 in the "parts" of its file.

static func of(id: String) -> Dictionary:      # (one that is not on the list: the standard)
    for f in Game.CFG.finishes: if f.id == id: return f
    return of(Game.CFG.finish)

# After the car was put up, when it is to look different, and after every hit (CarRig._paint has just given its own materials their colors).
static func wear(rig: CarRig) -> void:
    var how := of(String(rig.look.get("finish", Game.CFG.finish)))
    if rig.finish != how.id: _change(rig, how)
    if rig.glossy.is_empty(): return
    if float(how.engine) > 0.0: _engine(rig, how)
    var filth := CarWear.dirt()
    for p in rig.glossy:
        p[1].set_shader_parameter("color", p[0].albedo_color)
        p[1].set_shader_parameter("striped", 1.0 if p[0].vertex_color_use_as_albedo else 0.0)
        p[1].set_shader_parameter("filth", filth)

static func _change(rig: CarRig, how: Dictionary) -> void:
    for q in rig.matte: if is_instance_valid(q[0]) and q[1] < q[0].get_surface_override_material_count(): q[0].set_surface_override_material(q[1], q[2])
    rig.finish = how.id
    rig.matte = []
    rig.glossy = []
    rig.mirrors = {}
    rig.country = []
    if how.has("paint"): _dress(rig.model, rig, how, {true: {}, false: {}})

static func _dress(n: Node, rig: CarRig, how: Dictionary, made: Dictionary) -> void:
    if n is MeshInstance3D and n.mesh and n.material_override == null:
        for i in range(n.mesh.get_surface_count()):
            var m: Material = n.get_surface_override_material(i)
            var src: Material = m if m else n.mesh.surface_get_material(i)
            if not src is BaseMaterial3D: continue
            var paint := _painted(n, src, rig)
            if not made[paint].has(src): made[paint][src] = _paint(src, rig, how) if paint else _smooth(src, how)
            if made[paint][src] == null: continue
            rig.matte.append([n, i, m])
            n.set_surface_override_material(i, made[paint][src])
    for c in n.get_children(): _dress(c, rig, how, made)

# All that is painted: what the car's file says (the color you pick, a second coat, bands), the stripes, and every panel of a livery that is not a lamp.
static func _painted(n: Node, m: BaseMaterial3D, rig: CarRig) -> bool:
    if m.resource_name in CarWear.painted(rig) + CarRig.STRIPE_MATS: return true
    return String(n.name).begins_with("Livery_") and not m.emission_enabled and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not m.vertex_color_use_as_albedo

static func _smooth(src: BaseMaterial3D, how: Dictionary) -> Material:      # chrome, glass and the like
    if not how.mats.has(src.resource_name): return null
    var m: BaseMaterial3D = src.duplicate()
    m.roughness = float(how.mats[src.resource_name][0])
    return m

static func _paint(src: BaseMaterial3D, rig: CarRig, how: Dictionary) -> ShaderMaterial:
    var where := "garage" if rig.close_up else "road"
    var m := ShaderMaterial.new()
    m.shader = shader(rig.close_up, src.cull_mode == BaseMaterial3D.CULL_DISABLED)
    for part in [how.paint, how[where]]: for k in part: m.set_shader_parameter(k, value(part[k]))
    m.set_shader_parameter("sides", float(rig.car.parts.get("sides", 1.0)))
    if src.albedo_texture:
        m.set_shader_parameter("map", src.albedo_texture)
        m.set_shader_parameter("dust_map", _dust_of(src.albedo_texture, float(how.dust[where][0]), float(how.dust[where][1])))
    if rig.close_up:      # the dirt that only shows from close by (CarWear.soil)
        m.set_shader_parameter("grime", load("res://assets/garage/grime.webp"))
        m.set_shader_parameter("grime_mask", rig.dirt_mask)
        m.set_shader_parameter("grime_size", float(CarWear.K().grime_size))
    rig.glossy.append([src, m])
    return m

static var _shaders := {}      # kept for the session: a phone would compile them again for the next car
static func shader(near: bool, both_sides: bool) -> Shader:
    var id := "res://scripts/car_paint%s%s.gdshader" % ["_near" if near else "", "_2s" if both_sides else ""]
    if not _shaders.has(id): _shaders[id] = load(id)
    return _shaders[id]

# For the warm-up (scripts/run_warm.gd): the paint of the screen after a run, which nothing in the run itself wears.
static func close_by(rig: CarRig) -> Array:
    var out := {}
    for p in rig.glossy:
        var m := ShaderMaterial.new()
        m.shader = shader(true, p[0].cull_mode == BaseMaterial3D.CULL_DISABLED)
        out[m.shader] = m
    return out.values()

# For scripts/draw_garage.gd: the other look. (Gloss and high gloss are the same thing to a graphics chip, only their numbers differ)
static func turn(rig: CarRig) -> void:
    rig.look.finish = "gloss" if rig.glossy.is_empty() else "matte"
    wear(rig)

# For scripts/draw_ahead.gd: what a mesh of this car wears wherever the car has it on, its own dented ones too. One for each surface, null = what the mesh has itself.
static func on(rig: CarRig, mesh: Mesh) -> Array:
    var by := {}
    for p in rig.glossy: by.get_or_add(p[0], p[1])
    return range(mesh.get_surface_count()).map(func(i): return by.get(mesh.surface_get_material(i)))

static func value(v) -> Variant:      # a number as it stands in CFG, as the shader wants it
    if v is String: return Color(v)
    if v is Array and v[0] is String: return Color(Color(String(v[0])), float(v[1]))
    if v is Array and v.size() == 4: return Vector4(v[0], v[1], v[2], v[3])
    if v is Array and v.size() == 2: return Vector2(v[0], v[1])
    return v

# ---------- in a run
# Every frame, and next to nothing as long as neither the sky nor the camera changes: what the paint mirrors has the colors of the country there. They are read off the run's own
# sky, which changes them in steps (RunScenery._air).
static func follow(run: Node) -> void:
    var rig: CarRig = run.rig
    if rig.glossy.is_empty(): return
    var sky: ShaderMaterial = run.scenery.sky
    var now := [run.scenery.sky_key, sky.get_shader_parameter("low"), 0.0 if run.takeover.is_valid() or run.cams.current().get("on_car", "") != "cabin" else 1.0 - float(run.view)]
    if now == rig.country: return
    var how := of(rig.finish)
    var all: Vector4 = value(how.road.bands)
    all.w *= lerpf(1.0, float(how.country.inside), float(now[2]))      # from the driver's seat the hood is seen along its length, and would be all sky
    var params := {"bands": all}
    if rig.country.is_empty() or now[0] != rig.country[0] or now[1] != rig.country[1]: params.merge(country(sky, how.country))
    for p in rig.glossy: for k in params: p[1].set_shader_parameter(k, params[k])
    rig.country = now

static func country(sky: ShaderMaterial, K: Dictionary) -> Dictionary:
    var of_ := func(k: String) -> Color: return sky.get_shader_parameter(k)
    var high: Color = of_.call("top").lerp(of_.call("middle"), 0.35)
    var low: Color = of_.call("low").lerp(Color(0.95, 0.92, 1.0), float(K.pale))      # (a sandy horizon alone turns blue paint green)
    var share := func(c: Color, k: float) -> Color:      # (of the light, not of the number on the screen)
        var q := c.srgb_to_linear()
        return Color(q.r * k, q.g * k, q.b * k).linear_to_srgb()
    return {"sky_high": share.call(high, float(K.high)), "sky_low": share.call(low, float(K.low)), "land": share.call(of_.call("under"), float(K.land)),
        "line": Color(low, float(K.line)), "streak": Color(low, float(K.streak))}

# ---------- what is worked out
# The engine that stands up through the hood, mirrored in it: how far it goes, measured on its own mesh, in the hood's space. Once for every engine that is fitted.
static var _through := {}      # car and hood -> that box (kept: the garage, the run and the screen after it all want it)
static func _engine(rig: CarRig, how: Dictionary) -> void:
    var tier := int(rig.look.get("engine", 1))
    if rig.mirrors.has(tier): return
    rig.mirrors[tier] = true
    var hood := "Hood_T%d" % tier
    var e := rig.part("EngineTop_T%d" % tier) as MeshInstance3D
    if e == null and tier >= int(rig.car.parts.through_hood): e = rig.part("Engine_T%d" % tier) as MeshInstance3D
    if e == null: return
    for id in rig.by_name.keys().filter(func(q): return q == hood or String(q).begins_with(hood + "_")):      # (a car with two noses has two of them)
        for n in rig.all(id):
            if not n is MeshInstance3D: continue
            var key := "%s %s" % [rig.car.id, id]
            if not _through.has(key): _through[key] = _above(rig, n, e)
            var box: AABB = _through[key]
            if box.size == Vector3.ZERO: continue
            for i in range(n.get_surface_override_material_count()):
                var m := n.get_surface_override_material(i) as ShaderMaterial
                if m == null: continue
                var own: ShaderMaterial = m.duplicate()
                own.set_shader_parameter("block_from", Vector3(box.position.x, -1.0, box.position.z))
                own.set_shader_parameter("block_to", box.end)
                own.set_shader_parameter("block", Color(Color("9a9b9f"), float(how.engine)))
                n.set_surface_override_material(i, own)
                for p in rig.glossy.filter(func(p): return p[1] == m): rig.glossy.append([p[0], own])
    rig.country = []

static func _above(rig: CarRig, hood: MeshInstance3D, e: MeshInstance3D) -> AABB:
    var into: Transform3D = rig.stands(hood).affine_inverse() * rig.stands(e)
    var top: float = rig.mesh0.get(hood, hood.mesh).get_aabb().end.y + 0.035      # (what is lower is in the bay)
    var box := AABB()
    var begun := false
    for i in range(e.mesh.get_surface_count()):
        for v in e.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
            var q: Vector3 = into * v
            if q.y < top: continue
            box = box.expand(q) if begun else AABB(q, Vector3.ZERO)
            begun = true
    return box

# Every car's paint has the dust that lies low on the body in its picture, as a darker band that goes with the height. How much there is at each height, 0 to 1: the
# middle one of a row's pixels, so that the rust spots in the same picture do not count.
static var _rows := {}      # picture -> how dark each of its rows is
static var _dust := {}
static func _dust_of(map: Texture2D, from: float, full: float) -> Texture2D:
    var key := [map, from, full]
    if _dust.has(key): return _dust[key]
    if not _rows.has(map): _rows[map] = _dark_rows(map)
    var rows: PackedFloat32Array = _rows[map]
    var h := maxi(1, rows.size())
    var out := Image.create_empty(1, h, false, Image.FORMAT_L8)
    out.fill(Color.BLACK)
    var most := 0.05
    var worst := 0
    for y in range(rows.size()): if rows[y] > most:
        most = rows[y]
        worst = y
    for way in [1, -1]:      # from the darkest row outward until it is clean: the film on the top of the car, further on in the picture, is not this dust
        var y := worst
        while y >= 0 and y < rows.size() and rows[y] / most > 0.03:
            var d := smoothstep(from, full, rows[y] / most)
            out.set_pixel(0, y, Color(d, d, d))
            y += way
    _dust[key] = ImageTexture.create_from_image(out)
    return _dust[key]

static func _dark_rows(map: Texture2D) -> PackedFloat32Array:
    var out := PackedFloat32Array()
    var im := map.get_image()
    if im == null or im.is_empty(): return out
    if im.is_compressed(): im.decompress()
    for y in range(im.get_height()):
        var row := PackedFloat32Array()
        for x in range(0, im.get_width(), 8): row.append(1.0 - im.get_pixel(x, y).srgb_to_linear().b)
        row.sort()
        out.append(row[row.size() / 2])
    return out
