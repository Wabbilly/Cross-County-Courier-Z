class_name RoadProp
# Hands out the models of assets/cargo (tools/scenery_pipeline/models_cargo.py), those of assets/road (models_road.py: what lies on the road to be steered
# round) and those of the roadside that get used on the road itself (wrecks in a roadblock): one mesh and one material each, so one draw call. A model that
# holds several variants gives just the one asked for. The trailers (tools/trailers) have a file for each load, and pictures and a shader of their own.

static var _index := {}
static var _road := {}
static var _meshes := {}
static var _mats := {}

static func models() -> Dictionary:
    if _index.is_empty(): _index = JSON.parse_string(FileAccess.get_file_as_string("res://data/cargo_models.json"))
    return _index

static func road() -> Dictionary:
    if _road.is_empty(): _road = JSON.parse_string(FileAccess.get_file_as_string("res://data/road_models.json"))
    return _road

static func info(id: String) -> Dictionary: return models().get(id, road().get(id, RunScenery.models().get(id, {})))

static func file(id: String) -> String: return "res://assets/%s/%s.res" % ["cargo" if models().has(id) else ("road" if road().has(id) else "scenery/models"), id]

static func mesh(id: String, variant := 1) -> Mesh:
    var key := "%s %d" % [id, variant]
    if not _meshes.has(key):
        if info(id).has("files"): _meshes[key] = load("res://assets/cargo/%s.res" % info(id).files[clampi(variant, 1, info(id).files.size()) - 1])
        else:
            var all: ArrayMesh = load(file(id))
            _meshes[key] = all if int(info(id).get("variants", 1)) < 2 else _only(all, variant)
    return _meshes[key]

# Just the triangles of one variant, and what all of them share.
static func _only(all: ArrayMesh, variant: int) -> ArrayMesh:
    var a := all.surface_get_arrays(0)
    var kind: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
    var from: PackedInt32Array = a[Mesh.ARRAY_INDEX]
    var to := {}
    var ix := PackedInt32Array()
    for i in from:
        var k := int(kind[i].y + 0.5) % 16
        if k != 0 and k != variant: continue
        if not to.has(i): to[i] = to.size()
        ix.append(to[i])
    var out := []
    out.resize(Mesh.ARRAY_MAX)
    for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
        var part = a[slot].duplicate()
        part.resize(to.size())
        for i in to: part[to[i]] = a[slot][i]
        out[slot] = part
    out[Mesh.ARRAY_INDEX] = ix
    var m := ArrayMesh.new()
    m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
    return m

static func material(tint := Color.WHITE, shine := 0.35, burnt := 0.0) -> ShaderMaterial:
    var key := "%s %.2f %.2f" % [tint.to_html(), shine, burnt]
    if not _mats.has(key):
        var m := ShaderMaterial.new()
        m.shader = preload("res://scripts/road_prop.gdshader")
        m.set_shader_parameter("solid", RunLand.pic("solid"))
        m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
        m.set_shader_parameter("shine", shine)
        m.set_shader_parameter("burnt", burnt)
        _mats[key] = m
    return _mats[key]

# What a trailer is made of, in its own paint; burnt = how knocked about its load is.
static func rig(paint := Color.WHITE, burnt := 0.0) -> ShaderMaterial:
    var key := "rig %s %.2f" % [paint.to_html(), burnt]
    if not _mats.has(key):
        var m := ShaderMaterial.new()
        m.shader = preload("res://scripts/trailer.gdshader")
        m.set_shader_parameter("skin", load("res://assets/cargo/rig_color.webp"))
        m.set_shader_parameter("shape", load("res://assets/cargo/rig_shape.webp"))
        m.set_shader_parameter("tint", paint)
        m.set_shader_parameter("burnt", burnt)
        _mats[key] = m
    return _mats[key]

static func make(id: String, variant := 1, tint := Color.WHITE, shine := 0.35, burnt := 0.0) -> MeshInstance3D:
    var n := MeshInstance3D.new()
    n.mesh = mesh(id, variant)
    n.material_override = rig(tint, burnt) if info(id).get("rig", false) else material(tint, shine, burnt)
    return n
