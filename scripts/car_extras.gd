class_name CarExtras
extends RefCounted
# The bolt-on extras on the car: what only one region sells (Game.CFG.extras, data/regions.json). Each is one small mesh built here, with its
# own place on the car, so any of them can be on together with any armor tier. Original shapes, no brands.
# Car space as everywhere on the car: x forward, y up, z toward the gun side. CarRig.apply() calls fit() with the look.

const LID := ["spare", "ducktail", "toolbox", "locker", "straps"]      # these ride on the trunk lid and lift with it
const LID_AT := Vector3(-1.47, 1.05, 0.0)
const FROM_SEAT := ["horns", "airhorn"]      # seen over the hood from the driver's seat

static var _made := {}      # id -> mesh, kept between cars
static var _paint: StandardMaterial3D

static func fit(rig: CarRig, on: Array) -> void:
    for id in Game.CFG.extras:
        var have: Array = rig.all("Extra_" + id)
        if have.is_empty():
            if not on.has(id): continue
            var mi := MeshInstance3D.new()
            mi.name = "Extra_" + id
            mi.mesh = mesh(id)
            mi.material_override = paint()
            mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            mi.layers = CarRig.ON_CAR | CarRig.ON_SHOULDER | CarRig.ON_SEAT | (CarRig.ON_CABIN if id in FROM_SEAT else 0)
            var lid: bool = id in LID
            var home := rig.part("TrunkLid" if lid else "Body")
            if home == null: continue
            home.add_child(mi)
            if lid: mi.position = -LID_AT
            rig.by_name["Extra_" + id] = [mi]
            have = [mi]
        have[0].visible = on.has(id)

static func paint() -> StandardMaterial3D:
    if _paint == null:
        _paint = StandardMaterial3D.new()
        _paint.vertex_color_use_as_albedo = true
        _paint.roughness = 0.7
    return _paint

static func mesh(id: String) -> ArrayMesh:
    if not _made.has(id):
        var st := SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        match id:
            "skull": _skull(st)
            "ducktail": _ducktail(st)
            "spare": _spare(st)
            "horns": _horns(st)
            "flaps": _flaps(st)
            "toolbox": _toolbox(st)
            "locker": _locker(st)
            "sidepipes": _sidepipes(st)
            "airhorn": _airhorn(st)
            "straps": _straps(st)
        _made[id] = st.commit()
    return _made[id]

# ---------- tools
static func _box(st: SurfaceTool, at: Vector3, size: Vector3, color: String, turn := Vector3.ZERO) -> void:
    RunShapes._box(st, Transform3D(Basis.from_euler(turn), at), size, Color(color))

# A round bar along a line of points, r = its radius at each (one number = the same all along), smooth, closed at both ends.
static func _tube(st: SurfaceTool, pts: Array, r, color: String, sides := 10, tip := "") -> void:
    var rows := []
    for i in range(pts.size()):
        var along: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
        var a := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
        var b := along.cross(a).normalized()
        var row := []
        for k in range(sides):
            var n := a * cos(TAU * k / sides) + b * sin(TAU * k / sides)
            row.append([pts[i] + n * float(r[i] if r is Array else r), n])
        rows.append(row)
    var c0 := Color(color)
    var c1 := Color(tip) if tip != "" else c0
    for i in range(rows.size() - 1):
        var ca := c0.lerp(c1, float(i) / (rows.size() - 1))
        var cb := c0.lerp(c1, float(i + 1) / (rows.size() - 1))
        for k in range(sides):
            var j := (k + 1) % sides
            for v in [[rows[i][k], ca], [rows[i + 1][k], cb], [rows[i + 1][j], cb], [rows[i][k], ca], [rows[i + 1][j], cb], [rows[i][j], ca]]:
                st.set_normal(v[0][1])
                st.set_color(v[1])
                st.add_vertex(v[0][0])
    for end in [[0, -1.0, c0], [rows.size() - 1, 1.0, c1]]:
        var row: Array = rows[end[0]]
        var mid: Vector3 = pts[end[0]]
        var n: Vector3 = (pts[mini(int(end[0]) + 1, pts.size() - 1)] - pts[maxi(int(end[0]) - 1, 0)]).normalized() * float(end[1])
        for k in range(sides):
            var j := (k + 1) % sides
            for p in ([mid, row[k][0], row[j][0]] if end[1] < 0.0 else [mid, row[j][0], row[k][0]]):
                st.set_normal(n)
                st.set_color(end[2])
                st.add_vertex(p)

# ---------- the parts
static func _skull(st: SurfaceTool) -> void:      # wired to the tail, between the lights
    var o := Vector3(-2.66, 0.8, 0.0)
    var bone := "c9bda2"
    _tube(st, [o + Vector3(-0.02, 0.14, 0), o + Vector3(-0.05, 0.08, 0), o + Vector3(-0.07, -0.02, 0), o + Vector3(-0.075, -0.13, 0), o + Vector3(-0.06, -0.2, 0)], [0.05, 0.095, 0.085, 0.055, 0.045], bone, 10, "a3946f")
    for s in [-1.0, 1.0]:
        _tube(st, [o + Vector3(-0.1, 0.045, s * 0.045), o + Vector3(-0.15, 0.04, s * 0.05)], [0.03, 0.026], "14110d", 8)      # eye
        _tube(st, [o + Vector3(-0.12, -0.17, s * 0.014), o + Vector3(-0.128, -0.15, s * 0.016)], 0.01, "14110d", 6)
        _tube(st, [o + Vector3(-0.04, 0.12, s * 0.06), o + Vector3(-0.05, 0.14, s * 0.16), o + Vector3(-0.06, 0.2, s * 0.24), o + Vector3(-0.05, 0.28, s * 0.26)], [0.034, 0.03, 0.02, 0.006], "8b7a58", 8, "2a241b")
    _box(st, o + Vector3(0.0, 0.1, 0), Vector3(0.05, 0.02, 0.5), "3c3a36")

static func _ducktail(st: SurfaceTool) -> void:      # a riveted sheet-metal lip on the edge of the trunk
    var n := 10
    for i in range(n):
        var z0 := lerpf(-0.66, 0.66, float(i) / n)
        var z1 := lerpf(-0.66, 0.66, float(i + 1) / n)
        var up := func(z: float) -> float: return 0.17 - 0.05 * pow(absf(z) / 0.66, 3.0)
        var c := Color("4a4d4f") if i % 5 != 2 else Color("5b4636")      # one panel came from something else
        var a := [Vector3(-2.3, 0.985, z0), Vector3(-2.64, 0.955 + up.call(z0), z0), Vector3(-2.64, 0.955 + up.call(z1), z1), Vector3(-2.3, 0.985, z1)]
        var b := [Vector3(-2.6, 0.95, z0), Vector3(-2.6, 0.95, z1)]
        RunShapes._quad(st, Transform3D.IDENTITY, a[3], a[0], a[1], a[2], c)
        RunShapes._quad(st, Transform3D.IDENTITY, b[1], a[2], a[1], b[0], c.darkened(0.3))
        _box(st, Vector3(-2.4, 1.01, (z0 + z1) / 2.0), Vector3(0.018, 0.012, 0.018), "8f8c84", Vector3(0, 0, -0.45))
    for s in [-1.0, 1.0]: _box(st, Vector3(-2.5, 1.0, s * 0.655), Vector3(0.26, 0.1, 0.012), "3a3c3e", Vector3(0, 0, -0.35))

static func _spare(st: SurfaceTool) -> void:      # flat on the trunk under a ratchet
    var o := Vector3(-1.8, 1.1, 0.0)
    var ring := []
    for i in range(21): ring.append(o + Vector3(cos(TAU * i / 20.0) * 0.235, 0.0, sin(TAU * i / 20.0) * 0.235))
    _tube(st, ring, 0.085, "1b1a19", 8)
    _tube(st, [o + Vector3(0, -0.05, 0), o + Vector3(0, 0.02, 0)], [0.17, 0.165], "6f6a60", 16)
    _tube(st, [o + Vector3(0, 0.02, 0), o + Vector3(0, 0.07, 0)], [0.06, 0.035], "3a3835", 8)
    for i in range(5): _tube(st, [o + Vector3(cos(TAU * i / 5.0) * 0.1, 0.015, sin(TAU * i / 5.0) * 0.1), o + Vector3(cos(TAU * i / 5.0) * 0.1, 0.032, sin(TAU * i / 5.0) * 0.1)], 0.015, "2b2a28", 6)

static func _horns(st: SurfaceTool) -> void:      # wide, across the nose
    var o := Vector3(2.42, 0.97, 0.0)
    _tube(st, [o + Vector3(0, 0, -0.1), o + Vector3(0, 0.03, 0.0), o + Vector3(0, 0, 0.1)], [0.05, 0.06, 0.05], "4a3322", 10)
    for s in [-1.0, 1.0]:
        _tube(st, [o + Vector3(0, 0.01, s * 0.09), o + Vector3(0.01, 0.03, s * 0.28), o + Vector3(0.03, 0.05, s * 0.48), o + Vector3(0.06, 0.13, s * 0.64), o + Vector3(0.09, 0.26, s * 0.7), o + Vector3(0.1, 0.34, s * 0.69)],
            [0.047, 0.043, 0.037, 0.028, 0.016, 0.003], "d8cbaa", 10, "2f261a")
        _tube(st, [o + Vector3(0, 0.005, s * 0.095), o + Vector3(0, 0.012, s * 0.14)], 0.052, "8c6a2f", 10)

static func _flaps(st: SurfaceTool) -> void:
    for s in [-1.0, 1.0]:
        _box(st, Vector3(-1.9, 0.27, s * 0.86), Vector3(0.018, 0.33, 0.27), "1d1c1b", Vector3(0, 0, -0.1))
        _box(st, Vector3(-1.913, 0.15, s * 0.86), Vector3(0.012, 0.05, 0.25), "b7a24a", Vector3(0, 0, -0.1))
        _box(st, Vector3(-1.885, 0.44, s * 0.86), Vector3(0.03, 0.03, 0.29), "6a675f")

static func _toolbox(st: SurfaceTool) -> void:
    var o := Vector3(-1.86, 1.11, -0.48)
    _box(st, o, Vector3(0.46, 0.17, 0.22), "8c2a1d")
    _box(st, o + Vector3(0, 0.1, 0), Vector3(0.47, 0.035, 0.23), "742116")
    _box(st, o + Vector3(0, -0.02, -0.112), Vector3(0.34, 0.02, 0.01), "c9c1ac")
    for x in [-0.13, 0.13]: _box(st, o + Vector3(x, 0.055, -0.118), Vector3(0.035, 0.06, 0.016), "a9a596")
    _tube(st, [o + Vector3(-0.11, 0.115, 0), o + Vector3(-0.09, 0.16, 0), o + Vector3(0.09, 0.16, 0), o + Vector3(0.11, 0.115, 0)], 0.011, "2b2a28", 6)

static func _locker(st: SurfaceTool) -> void:
    var o := Vector3(-1.86, 1.115, 0.48)
    _box(st, o, Vector3(0.4, 0.18, 0.24), "4c5636")
    _box(st, o + Vector3(0, 0.105, 0), Vector3(0.41, 0.03, 0.25), "3f482d")
    for x in [-0.12, 0.0, 0.12]: _box(st, o + Vector3(x, 0.0, 0.122), Vector3(0.018, 0.17, 0.012), "39412a")
    _box(st, o + Vector3(-0.2, 0.02, 0), Vector3(0.012, 0.05, 0.1), "c6b24c")
    for k in [-0.03, 0.0, 0.03]: _tube(st, [o + Vector3(-0.02, 0.125, k), o + Vector3(0.1, 0.125, k)], [0.012, 0.011], "b98f3c", 6, "8a4a26")

static func _sidepipes(st: SurfaceTool) -> void:
    for s in [-1.0, 1.0]:
        var z: float = s * 1.045
        for d in [0.0, 0.085]:
            _tube(st, [Vector3(0.92, 0.36, s * 0.93), Vector3(0.82, 0.3 + d * 0.4, z), Vector3(0.6, 0.26 + d, z), Vector3(-0.75, 0.26 + d, z), Vector3(-0.98, 0.25 + d, s * 1.1)], [0.034, 0.036, 0.038, 0.038, 0.036], "86827a", 9, "4d3a2c")
        for x in [0.35, -0.1, -0.55]: _box(st, Vector3(x, 0.305, z + s * 0.012), Vector3(0.035, 0.18, 0.075), "3b3a38")

static func _airhorn(st: SurfaceTool) -> void:      # three trumpets on the driver's front fender
    var o := Vector3(1.5, 1.0, -0.78)
    _box(st, o + Vector3(-0.06, 0.02, 0), Vector3(0.1, 0.05, 0.2), "33322f")
    for k in range(3):
        var long: float = [0.46, 0.36, 0.27][k]
        var at := o + Vector3(0, 0.075, -0.075 + 0.075 * k)
        _tube(st, [at + Vector3(-0.08, 0, 0), at + Vector3(0, 0, 0)], [0.032, 0.034], "5c564b", 10)
        _tube(st, [at, at + Vector3(long * 0.6, 0, 0), at + Vector3(long * 0.88, 0, 0), at + Vector3(long, 0, 0)], [0.013, 0.02, 0.032, 0.05], "b08a3e", 12, "8b6a2c")
        _tube(st, [at + Vector3(long - 0.004, 0, 0), at + Vector3(long + 0.002, 0, 0)], 0.038, "16130f", 12)

static func _straps(st: SurfaceTool) -> void:      # hide straps buckled across the trunk
    for x in [-2.17, -2.27]:
        var top := 0.998 - (absf(x) - 2.17) * 0.09
        for i in range(12):
            var z := lerpf(-0.6, 0.6, i / 11.0)
            _box(st, Vector3(x, top, z), Vector3(0.062, 0.016, 0.1), "4e5a34" if i % 2 == 0 else "5d6a3e", Vector3(0, 0, 0.08))
            _box(st, Vector3(x, top + 0.011, z), Vector3(0.022, 0.012, 0.05), "39422a", Vector3(0, 0, 0.08))
        _box(st, Vector3(x, top + 0.014, -0.28), Vector3(0.085, 0.014, 0.07), "b39a55", Vector3(0, 0, 0.08))
        for s in [-1.0, 1.0]: _box(st, Vector3(x, top - 0.05, s * 0.663), Vector3(0.062, 0.12, 0.014), "4e5a34")
