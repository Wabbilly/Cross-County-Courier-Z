class_name CarExtras
extends RefCounted
# The bolt-on extras on the car: what only one region sells (Game.CFG.extras, data/regions.json). Each is one small mesh built here, with its
# own place on the car, so any of them can be on together with any armor tier. Original shapes, no brands.
# Car space as everywhere on the car: x forward, y up, z toward the gun side. CarRig.apply() calls fit() with the look.
# Nothing may look poured into the paint (note N39): a part stands off the panel on feet, a plate or a bracket with bolts you can see. lid_y() and NOSE say where
# the trunk lid and the nose are; the trip test (scripts/trip_test_car.gd) checks every part against the car, with every tier that could be in its way.

const LID := ["spare", "ducktail", "toolbox", "locker", "straps"]      # these ride on the trunk lid and lift with it
const ON_PANEL := {"airhorn": "fenL"}      # stands on a panel that can be torn off: it leaves with it (note N48). The lid's own hang on the lid; the rest are bolted to the body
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

# The same through a few points, rounded off between them: "n" steps from each to the next.
static func _bend(st: SurfaceTool, pts: Array, r: Array, color: String, sides := 10, tip := "", n := 4) -> void:
    var p := []
    var q := []
    for i in range(pts.size() - 1):
        for k in range(n):
            var t := float(k) / n
            p.append((pts[i] as Vector3).cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, pts.size() - 1)], t))
            q.append(lerpf(r[i], r[i + 1], t))
    p.append(pts[-1])
    q.append(r[-1])
    _tube(st, p, q, color, sides, tip)

# A bolt head with its washer, standing on a panel. up = out of the panel.
static func _bolt(st: SurfaceTool, at: Vector3, up := Vector3.UP, size := 1.0) -> void:
    _tube(st, [at, at + up * 0.003 * size], 0.0125 * size, "6d6a62", 8)
    _tube(st, [at + up * 0.003 * size, at + up * 0.011 * size], 0.0085 * size, "b3afa4", 6)

# The height of the trunk lid's paint.
static func lid_y(x: float, z: float) -> float:
    var y := 1.054 - 0.028 * z * z
    var over := maxf(0.0, -2.36 - x)      # it rolls off toward the tail
    return y - 0.9 * over * over

const NOSE := Vector3(2.602, 0.934, 0.0)      # on the lip over the grille, in the middle, and which way out of the paint is there
const NOSE_OUT := Vector3(0.595, 0.804, 0.0)

# ---------- the parts
static func _skull(st: SurfaceTool) -> void:      # hung on a bar across the tail, between the lights
    var o := Vector3(-2.768, 0.87, 0.0)
    var bone := "c9bda2"
    _bend(st, [o + Vector3(-0.0, 0.15, 0), o + Vector3(-0.045, 0.085, 0), o + Vector3(-0.07, -0.02, 0), o + Vector3(-0.075, -0.13, 0), o + Vector3(-0.06, -0.2, 0)], [0.045, 0.092, 0.085, 0.055, 0.045], bone, 12, "a3946f", 2)
    for s in [-1.0, 1.0]:
        _tube(st, [o + Vector3(-0.1, 0.045, s * 0.045), o + Vector3(-0.15, 0.04, s * 0.05)], [0.03, 0.026], "14110d", 8)      # eye
        _tube(st, [o + Vector3(-0.12, -0.17, s * 0.014), o + Vector3(-0.128, -0.15, s * 0.016)], 0.01, "14110d", 6)
        _bend(st, [o + Vector3(-0.04, 0.12, s * 0.06), o + Vector3(-0.05, 0.14, s * 0.16), o + Vector3(-0.06, 0.2, s * 0.24), o + Vector3(-0.05, 0.28, s * 0.26)], [0.034, 0.03, 0.02, 0.005], "8b7a58", 8, "2a241b", 3)
        # the bar's feet on the tail, and the wire that holds the skull to the bar
        _box(st, Vector3(-2.698, 0.985, s * 0.22), Vector3(0.022, 0.06, 0.05), "4a4843")
        _bolt(st, Vector3(-2.709, 0.998, s * 0.22), Vector3.LEFT, 0.8)
        _bolt(st, Vector3(-2.709, 0.972, s * 0.22), Vector3.LEFT, 0.8)
        for d in [0.0, 0.014]: _tube(st, [Vector3(-2.712, 0.985, s * (0.052 + d)), Vector3(-2.742, 1.012, s * (0.05 + d)), Vector3(-2.80, 1.012, s * (0.05 + d)), Vector3(-2.832, 0.985, s * (0.052 + d))], 0.0035, "a39d8e", 5)
    _tube(st, [Vector3(-2.722, 0.985, -0.26), Vector3(-2.722, 0.985, 0.26)], 0.011, "57544d", 8)

static func _ducktail(st: SurfaceTool) -> void:      # a riveted sheet-metal lip on the edge of the trunk: a flange bolted down flat, and the blade standing up behind it
    var n := 10
    for i in range(n):
        var z0 := lerpf(-0.62, 0.62, float(i) / n)
        var z1 := lerpf(-0.62, 0.62, float(i + 1) / n)
        var up := func(z: float) -> float: return 1.172 - 0.04 * pow(absf(z) / 0.62, 3.0)
        var c := Color("4a4d4f") if i % 5 != 2 else Color("5b4636")      # one panel came from something else
        var row := func(z: float) -> Array: return [Vector3(-2.33, lid_y(-2.33, z) + 0.004, z), Vector3(-2.33, lid_y(-2.33, z) + 0.011, z), Vector3(-2.42, lid_y(-2.42, z) + 0.012, z), Vector3(-2.67, up.call(z), z), Vector3(-2.684, up.call(z) - 0.006, z), Vector3(-2.63, lid_y(-2.63, z) + 0.006, z)]
        var a: Array = row.call(z0)
        var b: Array = row.call(z1)
        for k in range(5): RunShapes._quad(st, Transform3D.IDENTITY, b[k], a[k], a[k + 1], b[k + 1], c.darkened([0.2, 0.0, 0.0, -0.25, 0.3][k]))
        _bolt(st, Vector3(-2.375, lid_y(-2.375, (z0 + z1) / 2.0) + 0.0115, (z0 + z1) / 2.0), Vector3.UP, 0.8)
        if i % 3 == 0: _box(st, Vector3(-2.546, 1.122, z0), Vector3(0.2, 0.016, 0.01), "33363a", Vector3(0, 0, -0.42))      # a rib
    for s in [-1.0, 1.0]:      # the ends are closed
        var z: float = s * 0.62
        var foot := [Vector3(-2.42, lid_y(-2.42, z) + 0.012, z)]
        for k in range(5): foot.append(Vector3(-2.42 - 0.0525 * k, lid_y(-2.42 - 0.0525 * k, z) + 0.006, z))
        for k in range(5):
            for v in ([Vector3(-2.67, 1.132, z), foot[k + 1], foot[k]] if s < 0.0 else [Vector3(-2.67, 1.132, z), foot[k], foot[k + 1]]):
                st.set_normal(Vector3(0, 0, s))
                st.set_color(Color("3a3c3e"))
                st.add_vertex(v)

static func _spare(st: SurfaceTool) -> void:      # flat on a rack over the trunk, under a ratchet
    var o := Vector3(-1.87, 1.186, 0.0)
    var ring := []
    for i in range(25): ring.append(o + Vector3(cos(TAU * i / 24.0) * 0.235, 0.0, sin(TAU * i / 24.0) * 0.235))
    _tube(st, ring, 0.085, "1b1a19", 9)
    _tube(st, [o + Vector3(0, -0.05, 0), o + Vector3(0, 0.02, 0)], [0.17, 0.165], "6f6a60", 16)
    _tube(st, [o + Vector3(0, 0.02, 0), o + Vector3(0, 0.07, 0)], [0.06, 0.035], "3a3835", 8)
    for i in range(5): _tube(st, [o + Vector3(cos(TAU * i / 5.0) * 0.1, 0.015, sin(TAU * i / 5.0) * 0.1), o + Vector3(cos(TAU * i / 5.0) * 0.1, 0.032, sin(TAU * i / 5.0) * 0.1)], 0.015, "2b2a28", 6)
    for s in [-1.0, 1.0]:      # two rails on feet, bolted to the lid, and the strap over the tire
        var z: float = s * 0.15
        _box(st, Vector3(o.x, 1.087, z), Vector3(0.5, 0.02, 0.028), "57524a")
        for x in [o.x - 0.225, o.x + 0.225]:
            _box(st, Vector3(x, lid_y(x, z) + 0.013, z), Vector3(0.05, 0.026, 0.06), "45413a")
            _bolt(st, Vector3(x, lid_y(x, z) + 0.026, z + s * 0.021), Vector3.UP, 0.7)
    _tube(st, [Vector3(o.x, 1.09, -0.345), Vector3(o.x, 1.2, -0.336), Vector3(o.x, 1.274, -0.26), Vector3(o.x, 1.262, -0.04), Vector3(o.x, 1.262, 0.04), Vector3(o.x, 1.274, 0.26), Vector3(o.x, 1.2, 0.336), Vector3(o.x, 1.09, 0.345)], 0.0075, "b06a1c", 6)
    _box(st, Vector3(o.x, 1.09, 0.0), Vector3(0.028, 0.014, 0.7), "57524a")

static func _horns(st: SurfaceTool) -> void:      # wide, across the nose, on a plate bolted to the lip over the grille: in front of the hood, so it opens behind them, and clear of it by a hand
    var o := Vector3(2.636, 1.01, 0.0)
    var tilt := Vector3(0, 0, atan2(NOSE_OUT.y, NOSE_OUT.x) - PI / 2.0)
    _box(st, NOSE + NOSE_OUT * 0.009, Vector3(0.076, 0.012, 0.31), "4d4a44", tilt)
    var along := Vector3(NOSE_OUT.y, -NOSE_OUT.x, 0.0)
    for s in [-1.0, 1.0]:
        for d in [-0.022, 0.022]: _bolt(st, NOSE + NOSE_OUT * 0.015 + along * d + Vector3(0, 0, s * 0.137), NOSE_OUT)
        # a bracket from the plate up to a clamp round each horn's root
        _box(st, Vector3(2.624, 0.964, s * 0.105), Vector3(0.046, 0.05, 0.014), "5c584f", Vector3(0, 0, -0.55))
        _tube(st, [o + Vector3(0, 0.002, s * 0.094), o + Vector3(0, 0.002, s * 0.118)], 0.0535, "6a665c", 14)
        _bolt(st, o + Vector3(0.0, 0.055, s * 0.106), Vector3.UP, 0.8)
        _bend(st, [o + Vector3(0, 0, s * 0.085), o + Vector3(0.002, -0.004, s * 0.24), o + Vector3(0.0, 0.006, s * 0.42), o + Vector3(-0.012, 0.052, s * 0.58), o + Vector3(-0.034, 0.14, s * 0.695), o + Vector3(-0.056, 0.25, s * 0.745), o + Vector3(-0.066, 0.33, s * 0.735)],
            [0.047, 0.045, 0.04, 0.032, 0.022, 0.011, 0.002], "dccfae", 12, "2a2117", 4)
        _tube(st, [o + Vector3(0.001, -0.002, s * 0.118), o + Vector3(0.002, -0.003, s * 0.15)], 0.0495, "8c6a2f", 14)      # a brass cap where the horn begins
        for k in range(3): _tube(st, [o + Vector3(0.002, -0.004, s * (0.172 + 0.022 * k)), o + Vector3(0.002, -0.004, s * (0.18 + 0.022 * k))], 0.0472 - 0.0004 * k, "a8966e", 12)      # its rings
    _bend(st, [o + Vector3(0, 0, -0.095), o + Vector3(0, 0.004, -0.05), o + Vector3(0, 0.006, 0.0), o + Vector3(0, 0.004, 0.05), o + Vector3(0, 0, 0.095)], [0.044, 0.05, 0.052, 0.05, 0.044], "4a3322", 12, "", 2)      # wrapped in leather, laced
    for k in range(5): _tube(st, [o + Vector3(0.03, 0.046, -0.06 + 0.03 * k), o + Vector3(0.048, 0.02, -0.045 + 0.03 * k)], 0.0035, "c9b184", 5)

static func _flaps(st: SurfaceTool) -> void:      # rubber behind the back wheels, hung from a bar on two brackets
    for s in [-1.0, 1.0]:
        _box(st, Vector3(-1.918, 0.25, s * 0.865), Vector3(0.012, 0.33, 0.27), "1d1c1b", Vector3(0, 0, -0.1))
        _box(st, Vector3(-1.942, 0.112, s * 0.865), Vector3(0.008, 0.055, 0.25), "c2ab48", Vector3(0, 0, -0.1))
        _box(st, Vector3(-1.934, 0.185, s * 0.865), Vector3(0.006, 0.03, 0.2), "b9b3a4", Vector3(0, 0, -0.1))
        _box(st, Vector3(-1.889, 0.4, s * 0.865), Vector3(0.016, 0.03, 0.28), "6a675f")
        for d in [-0.1, 0.0, 0.1]: _bolt(st, Vector3(-1.881, 0.4, s * 0.865 + d), Vector3.RIGHT, 0.6)

static func _toolbox(st: SurfaceTool) -> void:      # on two feet, strapped down
    var o := Vector3(-1.87, 1.16, -0.485)
    _feet(st, o, 0.075)
    _box(st, o, Vector3(0.46, 0.17, 0.22), "8c2a1d")
    _box(st, o + Vector3(0, 0.1, 0), Vector3(0.47, 0.035, 0.23), "742116")
    _box(st, o + Vector3(0, -0.02, 0.112), Vector3(0.34, 0.02, 0.01), "c9c1ac")
    _box(st, o + Vector3(0, -0.02, -0.112), Vector3(0.34, 0.02, 0.01), "c9c1ac")
    for x in [-0.13, 0.13]: _box(st, o + Vector3(x, 0.055, -0.118), Vector3(0.035, 0.06, 0.016), "a9a596")
    _tube(st, [o + Vector3(-0.11, 0.115, 0), o + Vector3(-0.09, 0.16, 0), o + Vector3(0.09, 0.16, 0), o + Vector3(0.11, 0.115, 0)], 0.011, "2b2a28", 6)

# Two angle irons under a box on the trunk, across it, each bolted down at both ends. low = from the box's middle to its bottom, less what the iron takes.
static func _feet(st: SurfaceTool, o: Vector3, low: float) -> void:
    for x in [-0.15, 0.15]:
        _box(st, o + Vector3(x, -low - 0.015, 0), Vector3(0.04, 0.014, 0.28), "57524a")
        for d in [-0.128, 0.128]:
            var z: float = o.z + d
            var y := lid_y(o.x + x, z)
            _box(st, Vector3(o.x + x, (y + o.y - low - 0.01) / 2.0, z), Vector3(0.045, o.y - low - 0.01 - y, 0.022), "45413a")
            _bolt(st, Vector3(o.x + x, o.y - low - 0.008, z), Vector3.UP, 0.75)

static func _locker(st: SurfaceTool) -> void:
    var o := Vector3(-1.87, 1.165, 0.485)
    _feet(st, o, 0.08)
    _box(st, o, Vector3(0.4, 0.18, 0.24), "4c5636")
    _box(st, o + Vector3(0, 0.105, 0), Vector3(0.41, 0.03, 0.25), "3f482d")
    for x in [-0.12, 0.0, 0.12]:
        for s in [-1.0, 1.0]: _box(st, o + Vector3(x, 0.0, s * 0.122), Vector3(0.018, 0.17, 0.012), "39412a")
    _box(st, o + Vector3(-0.2, 0.02, 0), Vector3(0.012, 0.05, 0.1), "c6b24c")
    for k in [-0.03, 0.0, 0.03]: _tube(st, [o + Vector3(-0.02, 0.125, k), o + Vector3(0.1, 0.125, k)], [0.012, 0.011], "b98f3c", 6, "8a4a26")

static func _sidepipes(st: SurfaceTool) -> void:
    for s in [-1.0, 1.0]:
        var z: float = s * 1.05
        for d in [0.0, 0.085]:
            _bend(st, [Vector3(1.05, 0.28 + d * 0.5, s * 0.93), Vector3(0.96, 0.265 + d * 0.9, s * 1.04), Vector3(0.7, 0.26 + d, z), Vector3(-0.75, 0.26 + d, z), Vector3(-0.98, 0.25 + d, s * 1.1)], [0.034, 0.036, 0.038, 0.038, 0.036], "86827a", 9, "4d3a2c", 3)
            _tube(st, [Vector3(-0.98, 0.25 + d, s * 1.1), Vector3(-0.984, 0.25 + d, s * 1.101)], 0.028, "15110e", 9)
        _box(st, Vector3(1.005, 0.315, s * 0.99), Vector3(0.1, 0.13, 0.012), "57524a", Vector3(0, s * 0.25, 0))      # where they come out, behind the front wheel
        for x in [0.35, -0.1, -0.55]:      # clamps on arms off the sill
            _box(st, Vector3(x, 0.305, z + s * 0.012), Vector3(0.035, 0.18, 0.082), "3b3a38")
            _bolt(st, Vector3(x, 0.303, z + s * 0.053), Vector3(0, 0, s), 0.8)

static func _airhorn(st: SurfaceTool) -> void:      # three trumpets on the driver's front fender, on a plate with two posts; clear of the hood, which opens beside them
    var o := Vector3(1.5, 0.993, -0.918)
    var lie := Vector3(-0.1, 0, -0.04)      # as the fender lies there
    _box(st, o + Vector3(0.04, 0.003, 0), Vector3(0.26, 0.012, 0.15), "4a4843", lie)
    for c in [[-0.065, -0.055], [0.145, -0.055], [-0.065, 0.055], [0.145, 0.055]]: _bolt(st, o + Vector3(c[0], 0.009 - float(c[0]) * 0.04 + float(c[1]) * 0.1, c[1]), Vector3.UP, 0.7)
    for x in [-0.03, 0.11]: _box(st, o + Vector3(x, 0.036, 0), Vector3(0.018, 0.06, 0.12), "33322f")
    for k in range(3):
        var long: float = [0.27, 0.36, 0.46][k]
        var at := o + Vector3(0, 0.084, -0.062 + 0.062 * k)
        _tube(st, [at + Vector3(-0.08, 0, 0), at + Vector3(0, 0, 0)], [0.026, 0.028], "5c564b", 10)
        _tube(st, [at, at + Vector3(long * 0.6, 0, 0), at + Vector3(long * 0.88, 0, 0), at + Vector3(long, 0, 0)], [0.013, 0.019, 0.029, 0.045], "b08a3e", 12, "8b6a2c")
        _tube(st, [at + Vector3(long - 0.004, 0, 0), at + Vector3(long + 0.002, 0, 0)], 0.034, "16130f", 12)

static func _straps(st: SurfaceTool) -> void:      # hide straps buckled across the trunk, each drawn down to a ring on a bolted plate at either side
    for x in [-2.17, -2.27]:
        for i in range(14):
            var z := lerpf(-0.54, 0.54, i / 13.0)
            var y := lid_y(x, z) + 0.013
            _box(st, Vector3(x, y, z), Vector3(0.062, 0.016, 0.084), "4e5a34" if i % 2 == 0 else "5d6a3e")
            _box(st, Vector3(x, y + 0.012, z), Vector3(0.024, 0.014, 0.046), "39422a")
        _box(st, Vector3(x, lid_y(x, 0.28) + 0.026, -0.28), Vector3(0.088, 0.014, 0.07), "b39a55")
        _box(st, Vector3(x, lid_y(x, 0.28) + 0.034, -0.28), Vector3(0.05, 0.006, 0.036), "3d361f")
        for s in [-1.0, 1.0]:
            _box(st, Vector3(x, lid_y(x, 0.61) + 0.007, s * 0.61), Vector3(0.066, 0.01, 0.05), "57524a")
            _bolt(st, Vector3(x, lid_y(x, 0.61) + 0.012, s * 0.618), Vector3.UP, 0.8)
            var ring := []
            for k in range(11): ring.append(Vector3(x + cos(TAU * k / 10.0) * 0.026, lid_y(x, 0.585) + 0.018, s * 0.586 + sin(TAU * k / 10.0) * 0.016))
            _tube(st, ring, 0.005, "a9a596", 5)