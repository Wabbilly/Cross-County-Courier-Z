class_name CarExtras
extends RefCounted
# The bolt-on extras on the car: what only one region sells (Game.CFG.extras, data/regions.json). Each is one small mesh built here, with its
# own place on the car, so any of them can be on together with any armor tier. Original shapes, no brands.
# Car space as everywhere on the car: x forward, y up, z toward the gun side. CarRig.apply() calls fit() with the look.
# Which of them fit a car, and where each is bolted on, is in the car's file ("extras" and "lid", scripts/cars): "at" is what the comment beside each part here says it is, and
# everything else is measured from there. A part that is not in the file does not go on that car.
# Nothing may look poured into the paint (note N39): a part stands off the panel on feet, a plate or a bracket with bolts you can see. lid_y() says where the trunk lid
# is; the trip test (scripts/trip_test_car.gd) checks every part against the car, with every tier that could be in its way.

static var _made := {}      # "car id" -> mesh, kept between cars
static var _paint: StandardMaterial3D
static var _lid := {}      # the trunk lid of the car a part is being built for

static func fit(rig: CarRig, on: Array) -> void:
    for id in rig.car.extras:
        var have: Array = rig.all("Extra_" + id)
        if have.is_empty():
            if not on.has(id): continue
            var mi := MeshInstance3D.new()
            mi.name = "Extra_" + id
            mi.mesh = mesh(rig.car, id)
            mi.material_override = paint()
            mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            mi.layers = CarRig.ON_CAR | CarRig.ON_SHOULDER | CarRig.ON_SEAT | (CarRig.ON_CABIN if rig.car.extras[id].get("ahead", false) else 0)
            var lid: bool = rig.car.extras[id].get("lid", false)
            var home := rig.part(rig.car.lid.part if lid else "Body")
            if home == null: continue
            home.add_child(mi)
            if lid: mi.position = -rig.car.lid.at
            rig.by_name["Extra_" + id] = [mi]
            have = [mi]
        have[0].visible = on.has(id)

static func paint() -> StandardMaterial3D:
    if _paint == null:
        _paint = StandardMaterial3D.new()
        _paint.vertex_color_use_as_albedo = true
        _paint.roughness = 0.7
    return _paint

# The zone of damage an extra stands on and is gone with, or "" (note N48). The lid's own hang on the lid; the rest are bolted to the body.
static func zone_of(car: Dictionary, id: String) -> String:
    var e: Dictionary = car.extras.get(id, {})
    return String(car.lids[car.lid.part].zone) if e.get("lid", false) else String(e.get("zone", ""))

static func mesh(car: Dictionary, id: String) -> ArrayMesh:
    var key := "%s %s" % [car.id, id]
    if not _made.has(key):
        var st := SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        var e: Dictionary = car.extras[id]
        _lid = car.get("lid", {})
        match id:
            "skull": _skull(st, e.at)
            "ducktail": _ducktail(st, e.at)
            "spare": _spare(st, e.at)
            "horns": _horns(st, e.at, e.lip, e.lip_out)
            "flaps": _flaps(st, e.at)
            "toolbox": _toolbox(st, e.at)
            "locker": _locker(st, e.at)
            "sidepipes": _sidepipes(st, e.at, float(e.to), e.clamps)
            "airhorn": _airhorn(st, e.at, e.lie)
            "straps": _straps(st, e.at, float(e.every))
        _made[key] = st.commit()
    return _made[key]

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
    var y: float = float(_lid.top) - float(_lid.bow) * z * z
    var over := maxf(0.0, float(_lid.from) - x)      # it rolls off toward the tail
    return y - float(_lid.roll) * over * over

# ---------- the parts. o = the "at" of the car's file
static func _skull(st: SurfaceTool, o: Vector3) -> void:      # hung on a bar across the tail, between the lights. o = the middle of the skull, 7 cm behind the tail
    var bone := "c9bda2"
    _bend(st, [o + Vector3(-0.0, 0.15, 0), o + Vector3(-0.045, 0.085, 0), o + Vector3(-0.07, -0.02, 0), o + Vector3(-0.075, -0.13, 0), o + Vector3(-0.06, -0.2, 0)], [0.045, 0.092, 0.085, 0.055, 0.045], bone, 12, "a3946f", 2)
    for s in [-1.0, 1.0]:
        _tube(st, [o + Vector3(-0.1, 0.045, s * 0.045), o + Vector3(-0.15, 0.04, s * 0.05)], [0.03, 0.026], "14110d", 8)      # eye
        _tube(st, [o + Vector3(-0.12, -0.17, s * 0.014), o + Vector3(-0.128, -0.15, s * 0.016)], 0.01, "14110d", 6)
        _bend(st, [o + Vector3(-0.04, 0.12, s * 0.06), o + Vector3(-0.05, 0.14, s * 0.16), o + Vector3(-0.06, 0.2, s * 0.24), o + Vector3(-0.05, 0.28, s * 0.26)], [0.034, 0.03, 0.02, 0.005], "8b7a58", 8, "2a241b", 3)
        # the bar's feet on the tail, and the wire that holds the skull to the bar
        _box(st, o + Vector3(0.07, 0.115, s * 0.22), Vector3(0.022, 0.06, 0.05), "4a4843")
        _bolt(st, o + Vector3(0.059, 0.128, s * 0.22), Vector3.LEFT, 0.8)
        _bolt(st, o + Vector3(0.059, 0.102, s * 0.22), Vector3.LEFT, 0.8)
        for d in [0.0, 0.014]: _tube(st, [o + Vector3(0.056, 0.115, s * (0.052 + d)), o + Vector3(0.026, 0.142, s * (0.05 + d)), o + Vector3(-0.032, 0.142, s * (0.05 + d)), o + Vector3(-0.064, 0.115, s * (0.052 + d))], 0.0035, "a39d8e", 5)
    _tube(st, [o + Vector3(0.046, 0.115, -0.26), o + Vector3(0.046, 0.115, 0.26)], 0.011, "57544d", 8)

static func _ducktail(st: SurfaceTool, o: Vector3) -> void:      # a riveted sheet-metal lip on the edge of the trunk: a flange bolted down flat, and the blade standing up behind it. o = where the flange begins, how high the blade is in the middle, and half its width
    var n := 10
    for i in range(n):
        var z0 := lerpf(-o.z, o.z, float(i) / n)
        var z1 := lerpf(-o.z, o.z, float(i + 1) / n)
        var up := func(z: float) -> float: return o.y - 0.04 * pow(absf(z) / o.z, 3.0)
        var c := Color("4a4d4f") if i % 5 != 2 else Color("5b4636")      # one panel came from something else
        var row := func(z: float) -> Array: return [Vector3(o.x, lid_y(o.x, z) + 0.004, z), Vector3(o.x, lid_y(o.x, z) + 0.011, z), Vector3(o.x - 0.09, lid_y(o.x - 0.09, z) + 0.012, z), Vector3(o.x - 0.34, up.call(z), z), Vector3(o.x - 0.354, up.call(z) - 0.006, z), Vector3(o.x - 0.3, lid_y(o.x - 0.3, z) + 0.006, z)]
        var a: Array = row.call(z0)
        var b: Array = row.call(z1)
        for k in range(5): RunShapes._quad(st, Transform3D.IDENTITY, b[k], a[k], a[k + 1], b[k + 1], c.darkened([0.2, 0.0, 0.0, -0.25, 0.3][k]))
        _bolt(st, Vector3(o.x - 0.045, lid_y(o.x - 0.045, (z0 + z1) / 2.0) + 0.0115, (z0 + z1) / 2.0), Vector3.UP, 0.8)
        if i % 3 == 0: _box(st, Vector3(o.x - 0.216, o.y - 0.05, z0), Vector3(0.2, 0.016, 0.01), "33363a", Vector3(0, 0, -0.42))      # a rib
    for s in [-1.0, 1.0]:      # the ends are closed
        var z: float = s * o.z
        var x0 := o.x - 0.09
        var foot := [Vector3(x0, lid_y(x0, z) + 0.012, z)]
        for k in range(5): foot.append(Vector3(x0 - 0.0525 * k, lid_y(x0 - 0.0525 * k, z) + 0.006, z))
        for k in range(5):
            for v in ([Vector3(o.x - 0.34, o.y - 0.04, z), foot[k + 1], foot[k]] if s < 0.0 else [Vector3(o.x - 0.34, o.y - 0.04, z), foot[k], foot[k + 1]]):
                st.set_normal(Vector3(0, 0, s))
                st.set_color(Color("3a3c3e"))
                st.add_vertex(v)

static func _spare(st: SurfaceTool, o: Vector3) -> void:      # flat on a rack over the trunk, under a ratchet. o = the middle of the wheel
    var ring := []
    for i in range(25): ring.append(o + Vector3(cos(TAU * i / 24.0) * 0.235, 0.0, sin(TAU * i / 24.0) * 0.235))
    _tube(st, ring, 0.085, "1b1a19", 9)
    _tube(st, [o + Vector3(0, -0.05, 0), o + Vector3(0, 0.02, 0)], [0.17, 0.165], "6f6a60", 16)
    _tube(st, [o + Vector3(0, 0.02, 0), o + Vector3(0, 0.07, 0)], [0.06, 0.035], "3a3835", 8)
    for i in range(5): _tube(st, [o + Vector3(cos(TAU * i / 5.0) * 0.1, 0.015, sin(TAU * i / 5.0) * 0.1), o + Vector3(cos(TAU * i / 5.0) * 0.1, 0.032, sin(TAU * i / 5.0) * 0.1)], 0.015, "2b2a28", 6)
    for s in [-1.0, 1.0]:      # two rails on feet, bolted to the lid, and the strap over the tire
        var z: float = s * 0.15
        _box(st, Vector3(o.x, o.y - 0.099, z), Vector3(0.5, 0.02, 0.028), "57524a")
        for x in [o.x - 0.225, o.x + 0.225]:
            _box(st, Vector3(x, lid_y(x, z) + 0.013, z), Vector3(0.05, 0.026, 0.06), "45413a")
            _bolt(st, Vector3(x, lid_y(x, z) + 0.026, z + s * 0.021), Vector3.UP, 0.7)
    _tube(st, [o + Vector3(0, -0.096, -0.345), o + Vector3(0, 0.014, -0.336), o + Vector3(0, 0.088, -0.26), o + Vector3(0, 0.076, -0.04), o + Vector3(0, 0.076, 0.04), o + Vector3(0, 0.088, 0.26), o + Vector3(0, 0.014, 0.336), o + Vector3(0, -0.096, 0.345)], 0.0075, "b06a1c", 6)
    _box(st, o + Vector3(0, -0.096, 0.0), Vector3(0.028, 0.014, 0.7), "57524a")

# Wide, across the nose, on a plate bolted to the lip over the grille: in front of the hood, so it opens behind them, and clear of it by a hand.
# o = the middle between the horns; lip = on that lip, in the middle, and out = which way out of the paint is there.
static func _horns(st: SurfaceTool, o: Vector3, lip: Vector3, out: Vector3) -> void:
    var tilt := Vector3(0, 0, atan2(out.y, out.x) - PI / 2.0)
    _box(st, lip + out * 0.009, Vector3(0.076, 0.012, 0.31), "4d4a44", tilt)
    var along := Vector3(out.y, -out.x, 0.0)
    for s in [-1.0, 1.0]:
        for d in [-0.022, 0.022]: _bolt(st, lip + out * 0.015 + along * d + Vector3(0, 0, s * 0.137), out)
        # a bracket from the plate up to a clamp round each horn's root
        _box(st, o + Vector3(-0.012, -0.046, s * 0.105), Vector3(0.046, 0.05, 0.014), "5c584f", Vector3(0, 0, -0.55))
        _tube(st, [o + Vector3(0, 0.002, s * 0.094), o + Vector3(0, 0.002, s * 0.118)], 0.0535, "6a665c", 14)
        _bolt(st, o + Vector3(0.0, 0.055, s * 0.106), Vector3.UP, 0.8)
        _bend(st, [o + Vector3(0, 0, s * 0.085), o + Vector3(0.002, -0.004, s * 0.24), o + Vector3(0.0, 0.006, s * 0.42), o + Vector3(-0.012, 0.052, s * 0.58), o + Vector3(-0.034, 0.14, s * 0.695), o + Vector3(-0.056, 0.25, s * 0.745), o + Vector3(-0.066, 0.33, s * 0.735)],
            [0.047, 0.045, 0.04, 0.032, 0.022, 0.011, 0.002], "dccfae", 12, "2a2117", 4)
        _tube(st, [o + Vector3(0.001, -0.002, s * 0.118), o + Vector3(0.002, -0.003, s * 0.15)], 0.0495, "8c6a2f", 14)      # a brass cap where the horn begins
        for k in range(3): _tube(st, [o + Vector3(0.002, -0.004, s * (0.172 + 0.022 * k)), o + Vector3(0.002, -0.004, s * (0.18 + 0.022 * k))], 0.0472 - 0.0004 * k, "a8966e", 12)      # its rings
    _bend(st, [o + Vector3(0, 0, -0.095), o + Vector3(0, 0.004, -0.05), o + Vector3(0, 0.006, 0.0), o + Vector3(0, 0.004, 0.05), o + Vector3(0, 0, 0.095)], [0.044, 0.05, 0.052, 0.05, 0.044], "4a3322", 12, "", 2)      # wrapped in leather, laced
    for k in range(5): _tube(st, [o + Vector3(0.03, 0.046, -0.06 + 0.03 * k), o + Vector3(0.048, 0.02, -0.045 + 0.03 * k)], 0.0035, "c9b184", 5)

static func _flaps(st: SurfaceTool, o: Vector3) -> void:      # rubber behind the back wheels, hung from a bar on two brackets. o = the middle of the one on the gun side
    for s in [-1.0, 1.0]:
        var m := Vector3(o.x, o.y, s * o.z)
        _box(st, m, Vector3(0.012, 0.33, 0.27), "1d1c1b", Vector3(0, 0, -0.1))
        _box(st, m + Vector3(-0.024, -0.138, 0), Vector3(0.008, 0.055, 0.25), "c2ab48", Vector3(0, 0, -0.1))
        _box(st, m + Vector3(-0.016, -0.065, 0), Vector3(0.006, 0.03, 0.2), "b9b3a4", Vector3(0, 0, -0.1))
        _box(st, m + Vector3(0.029, 0.15, 0), Vector3(0.016, 0.03, 0.28), "6a675f")
        for d in [-0.1, 0.0, 0.1]: _bolt(st, m + Vector3(0.037, 0.15, d), Vector3.RIGHT, 0.6)

static func _toolbox(st: SurfaceTool, o: Vector3) -> void:      # on two feet, strapped down. o = its middle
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

static func _locker(st: SurfaceTool, o: Vector3) -> void:      # o = its middle
    _feet(st, o, 0.08)
    _box(st, o, Vector3(0.4, 0.18, 0.24), "4c5636")
    _box(st, o + Vector3(0, 0.105, 0), Vector3(0.41, 0.03, 0.25), "3f482d")
    for x in [-0.12, 0.0, 0.12]:
        for s in [-1.0, 1.0]: _box(st, o + Vector3(x, 0.0, s * 0.122), Vector3(0.018, 0.17, 0.012), "39412a")
    _box(st, o + Vector3(-0.2, 0.02, 0), Vector3(0.012, 0.05, 0.1), "c6b24c")
    for k in [-0.03, 0.0, 0.03]: _tube(st, [o + Vector3(-0.02, 0.125, k), o + Vector3(0.1, 0.125, k)], [0.012, 0.011], "b98f3c", 6, "8a4a26")

# Two pipes along either sill. o = where the straight part of the lower one on the gun side begins, to = where it ends, clamps = where it is held, along the car.
static func _sidepipes(st: SurfaceTool, o: Vector3, to: float, clamps: Array) -> void:
    for s in [-1.0, 1.0]:
        var z: float = s * o.z
        for d in [0.0, 0.085]:
            var end := Vector3(to - 0.23, o.y - 0.01 + d, s * (o.z + 0.05))
            _bend(st, [Vector3(o.x + 0.35, o.y + 0.02 + d * 0.5, s * (o.z - 0.12)), Vector3(o.x + 0.26, o.y + 0.005 + d * 0.9, s * (o.z - 0.01)), Vector3(o.x, o.y + d, z), Vector3(to, o.y + d, z), end], [0.034, 0.036, 0.038, 0.038, 0.036], "86827a", 9, "4d3a2c", 3)
            _tube(st, [end, end + Vector3(-0.004, 0, s * 0.001)], 0.028, "15110e", 9)
        _box(st, Vector3(o.x + 0.305, o.y + 0.055, s * (o.z - 0.06)), Vector3(0.1, 0.13, 0.012), "57524a", Vector3(0, s * 0.25, 0))      # where they come out, behind the front wheel
        for x in clamps:      # on arms off the sill
            _box(st, Vector3(x, o.y + 0.045, z + s * 0.012), Vector3(0.035, 0.18, 0.082), "3b3a38")
            _bolt(st, Vector3(x, o.y + 0.043, z + s * 0.053), Vector3(0, 0, s), 0.8)

# Three trumpets on the driver's front fender, on a plate with two posts; clear of the hood, which opens beside them. o = on the paint, lie = as the fender lies there.
static func _airhorn(st: SurfaceTool, o: Vector3, lie: Vector3) -> void:
    _box(st, o + Vector3(0.04, 0.003, 0), Vector3(0.26, 0.012, 0.15), "4a4843", lie)
    for c in [[-0.065, -0.055], [0.145, -0.055], [-0.065, 0.055], [0.145, 0.055]]: _bolt(st, o + Vector3(c[0], 0.009 - float(c[0]) * 0.04 + float(c[1]) * 0.1, c[1]), Vector3.UP, 0.7)
    for x in [-0.03, 0.11]: _box(st, o + Vector3(x, 0.036, 0), Vector3(0.018, 0.06, 0.12), "33322f")
    for k in range(3):
        var long: float = [0.27, 0.36, 0.46][k]
        var at := o + Vector3(0, 0.084, -0.062 + 0.062 * k)
        _tube(st, [at + Vector3(-0.08, 0, 0), at + Vector3(0, 0, 0)], [0.026, 0.028], "5c564b", 10)
        _tube(st, [at, at + Vector3(long * 0.6, 0, 0), at + Vector3(long * 0.88, 0, 0), at + Vector3(long, 0, 0)], [0.013, 0.019, 0.029, 0.045], "b08a3e", 12, "8b6a2c")
        _tube(st, [at + Vector3(long - 0.004, 0, 0), at + Vector3(long + 0.002, 0, 0)], 0.034, "16130f", 12)

# Hide straps buckled across the trunk, each drawn down to a ring on a bolted plate at either side. o = where the first one lies along the car, and how far it goes to either side; every = from it to the next.
static func _straps(st: SurfaceTool, o: Vector3, every: float) -> void:
    for x in [o.x, o.x + every]:
        for i in range(14):
            var z := lerpf(-o.z, o.z, i / 13.0)
            var y := lid_y(x, z) + 0.013
            _box(st, Vector3(x, y, z), Vector3(0.062, 0.016, 0.084), "4e5a34" if i % 2 == 0 else "5d6a3e")
            _box(st, Vector3(x, y + 0.012, z), Vector3(0.024, 0.014, 0.046), "39422a")
        _box(st, Vector3(x, lid_y(x, 0.28) + 0.026, -0.28), Vector3(0.088, 0.014, 0.07), "b39a55")
        _box(st, Vector3(x, lid_y(x, 0.28) + 0.034, -0.28), Vector3(0.05, 0.006, 0.036), "3d361f")
        for s in [-1.0, 1.0]:
            var end := o.z + 0.07
            _box(st, Vector3(x, lid_y(x, end) + 0.007, s * end), Vector3(0.066, 0.01, 0.05), "57524a")
            _bolt(st, Vector3(x, lid_y(x, end) + 0.012, s * (end + 0.008)), Vector3.UP, 0.8)
            var ring := []
            for k in range(11): ring.append(Vector3(x + cos(TAU * k / 10.0) * 0.026, lid_y(x, end - 0.025) + 0.018, s * (end - 0.024) + sin(TAU * k / 10.0) * 0.016))
            _tube(st, ring, 0.005, "a9a596", 5)