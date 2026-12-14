class_name RunShapes
extends RefCounted
# Builds placeholder shapes for the roadside (scenery props and signs) from a short list of parts, as one mesh with
# its colours baked into the vertices. One mesh and one shared material per shape keeps draw calls low: scenery puts
# each shape in a MultiMesh, a sign is one mesh however many posts and panels it has.
#
# A part is an array:
#   ["box",  [x, y, z], [width, height, depth], "colour"]            centre and size, metres
#   ["cyl",  [x, y, z], [bottom radius, top radius, height], "colour"]   upright, six sides; top radius 0 makes a cone
#   ["ball", [x, y, z], [radius x, radius y, radius z], "colour"]    a low-poly blob
#   ["roof", [x, y, z], [width, height, depth], "colour"]            a ridge roof: triangle across x, running along z
#   ["poly", [x, y, z], [[px, py], ...], "colour", depth, turn]      a flat plate with that outline (counter-clockwise), facing +z
#   ["ring", count, "x" | "y" | "z", [cx, cy, cz], part]             the part repeated around an axis through that centre
# Any box, cyl, ball or roof may end with a turn [x, y, z] in degrees.
# Shapes for scenery are data in Game.CFG.scenery.shapes, so their sizes and colours are tuned there.

const SIDES := 6
const CAP_FROM := 0.6      # an upright thinner than this at the top (a trunk, a pole) gets no top cap: nobody sees it

static var _material: StandardMaterial3D

# The one material every roadside shape shares: vertex colours (times the MultiMesh instance colour) as the paint.
static func material() -> StandardMaterial3D:
    if _material == null:
        _material = StandardMaterial3D.new()
        _material.vertex_color_use_as_albedo = true
        _material.roughness = 0.95
    return _material

static func build(parts: Array) -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for p in parts:
        _part(st, p, Transform3D.IDENTITY)
    var mesh := st.commit()
    mesh.surface_set_material(0, material())
    return mesh

static func triangles(mesh: Mesh) -> int:
    return mesh.surface_get_array_len(0) / 3 if mesh.get_surface_count() > 0 else 0

static func _v3(a: Array) -> Vector3:
    return Vector3(float(a[0]), float(a[1]), float(a[2]))

static func _turn(a: Array) -> Basis:
    return Basis.from_euler(Vector3(deg_to_rad(float(a[0])), deg_to_rad(float(a[1])), deg_to_rad(float(a[2]))))

static func _part(st: SurfaceTool, p: Array, parent: Transform3D) -> void:
    var kind := String(p[0])
    if kind == "ring":
        var axis := Vector3.UP
        if String(p[2]) == "x": axis = Vector3.RIGHT
        elif String(p[2]) == "z": axis = Vector3.BACK
        var n := int(p[1])
        for i in range(n):
            _part(st, p[4], parent * Transform3D(Basis(axis, TAU * i / n), _v3(p[3])))
        return
    var turn_at := 5 if kind == "poly" else 4
    var xf := parent * Transform3D(_turn(p[turn_at]) if p.size() > turn_at else Basis(), _v3(p[1]))
    var color := Color(String(p[3]))
    match kind:
        "box": _box(st, xf, _v3(p[2]), color)
        "cyl": _cyl(st, xf, float(p[2][0]), float(p[2][1]), float(p[2][2]), color)
        "ball": _ball(st, xf, _v3(p[2]), color)
        "roof": _roof(st, xf, _v3(p[2]), color)
        "poly": _poly(st, xf, p[2], color, float(p[4]) if p.size() > 4 else 0.1)

static func _tri(st: SurfaceTool, xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
    var pa := xf * a
    var pb := xf * b
    var pc := xf * c
    var n := (pb - pa).cross(pc - pa).normalized()      # a, b, c run counter-clockwise seen from outside
    for v in [pa, pc, pb]:                                # Godot wants them clockwise
        st.set_normal(n)
        st.set_color(color)
        st.add_vertex(v)

static func _quad(st: SurfaceTool, xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
    _tri(st, xf, a, b, c, color)
    _tri(st, xf, a, c, d, color)

static func _box(st: SurfaceTool, xf: Transform3D, size: Vector3, color: Color) -> void:
    var h := size / 2.0
    var c := []
    for i in range(8):
        c.append(Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
    _quad(st, xf, c[4], c[5], c[7], c[6], color)      # front (+z)
    _quad(st, xf, c[1], c[0], c[2], c[3], color)      # back
    _quad(st, xf, c[5], c[1], c[3], c[7], color)      # right
    _quad(st, xf, c[0], c[4], c[6], c[2], color)      # left
    _quad(st, xf, c[6], c[7], c[3], c[2], color)      # top
    _quad(st, xf, c[0], c[1], c[5], c[4], color)      # bottom

static func _cyl(st: SurfaceTool, xf: Transform3D, r0: float, r1: float, height: float, color: Color) -> void:
    var y0 := -height / 2.0
    var y1 := height / 2.0
    for i in range(SIDES):
        var a0 := TAU * i / SIDES
        var a1 := TAU * (i + 1) / SIDES
        var b0 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
        var b1 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
        var t0 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
        var t1 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
        if r1 > 0.0:
            _quad(st, xf, b1, b0, t0, t1, color)
            if r1 >= CAP_FROM:
                _tri(st, xf, Vector3(0, y1, 0), t1, t0, color)      # top cap; the bottom sits on the ground and is never seen
        else:
            _tri(st, xf, b1, b0, Vector3(0, y1, 0), color)

static func _ball(st: SurfaceTool, xf: Transform3D, r: Vector3, color: Color) -> void:
    var rings := [-0.5, 0.5]      # two rings of six between the poles
    var ring_pts := []
    for lat in rings:
        var pts := []
        for i in range(SIDES):
            var a := TAU * (i + (0.5 if lat > 0.0 else 0.0)) / SIDES
            pts.append(Vector3(cos(a) * r.x * 0.87, lat * r.y, sin(a) * r.z * 0.87))
        ring_pts.append(pts)
    var top := Vector3(0, r.y, 0)
    var bottom := Vector3(0, -r.y, 0)
    for i in range(SIDES):
        var j := (i + 1) % SIDES
        var lo: Array = ring_pts[0]
        var hi: Array = ring_pts[1]
        _tri(st, xf, bottom, lo[i], lo[j], color)
        _tri(st, xf, top, hi[j], hi[i], color)
        _tri(st, xf, lo[j], lo[i], hi[i], color)
        _tri(st, xf, lo[j], hi[i], hi[j], color)

static func _roof(st: SurfaceTool, xf: Transform3D, size: Vector3, color: Color) -> void:
    var h := size / 2.0
    var l0 := Vector3(-h.x, -h.y, -h.z)
    var r0 := Vector3(h.x, -h.y, -h.z)
    var t0 := Vector3(0, h.y, -h.z)
    var l1 := Vector3(-h.x, -h.y, h.z)
    var r1 := Vector3(h.x, -h.y, h.z)
    var t1 := Vector3(0, h.y, h.z)
    _tri(st, xf, l1, r1, t1, color)
    _tri(st, xf, r0, l0, t0, color)
    _quad(st, xf, r1, r0, t0, t1, color)
    _quad(st, xf, l0, l1, t1, t0, color)

static func _poly(st: SurfaceTool, xf: Transform3D, outline: Array, color: Color, depth: float) -> void:
    var flat := PackedVector2Array()
    for q in outline:
        flat.append(Vector2(float(q[0]), float(q[1])))
    var z := depth / 2.0
    var cut := Geometry2D.triangulate_polygon(flat)      # works for outlines that curve inwards too (a shield)
    for i in range(0, cut.size(), 3):
        var a := flat[cut[i]]
        var b := flat[cut[i + 1]]
        var c := flat[cut[i + 2]]
        if (b - a).cross(c - a) < 0.0:      # keep every triangle counter-clockwise seen from the front
            var swap := b
            b = c
            c = swap
        _tri(st, xf, Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(c.x, c.y, z), color)
    for i in range(flat.size()):
        var a := flat[i]
        var b := flat[(i + 1) % flat.size()]
        _quad(st, xf, Vector3(b.x, b.y, z), Vector3(a.x, a.y, z), Vector3(a.x, a.y, -z), Vector3(b.x, b.y, -z), color.darkened(0.25))
