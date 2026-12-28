class_name CarWear
extends RefCounted
# The car's damage seen from a few steps away (note N46). In a run the car is small, seen from behind and moving, and CarRig.show_damage() is made for that.
# In the depot garage and on the screens after a run it stands still and fills the picture. There the same damage (Game.zone_state, glass_state, wear) is drawn
# with what a run has no need for:
#   - as many dents and as deep, but out on the open face of the panel (a run picks them from its corners, most of which lie along the edges), and with enough
#     corners round them to look pushed in instead of nicked
#   - where something hit, the paint is scraped down to primer and steel. A panel that took a knock too small to dent is only scraped
#   - so is the armor plate that covers a panel that was hit
#   - soot and road dirt lie on paint and armor, more of it the worse the car is, and a repair takes off as much as was paid for
#   - the engine's smoke is lighter, so it can be told from a dark wall
# CarRig.close_up switches it on. Numbers: CFG.damage.close. The two pictures are drawn by tools/car_wear/make_wear.py.

const PAINTS := ["paint", "paintD"]      # (what else gets dirty is in the car's file, parts.grime)

static var _scuff: StandardMaterial3D
static var made := {}      # panels already worked out, "car zone:state:mesh:spots" -> mesh, and where each gets hit: kept, so the garage has what the screen after the run made
static var hits := {}

static func K() -> Dictionary: return Game.CFG.damage.close

# ---------- materials
static func scuff() -> StandardMaterial3D:
    if _scuff == null:
        _scuff = StandardMaterial3D.new()
        _scuff.resource_name = "scuff"
        _scuff.albedo_texture = load("res://assets/garage/scuff.webp")
        _scuff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        _scuff.vertex_color_use_as_albedo = true
        _scuff.roughness = 0.55
        _scuff.metallic = 0.35
        _scuff.texture_repeat = false
    return _scuff

# The car's paint with room for dirt on it: its own copy, so nothing in a run gets it. The dirt's mask is one grey point, how much of it there is.
static func dirty(paint: StandardMaterial3D, mask: Texture2D = null) -> StandardMaterial3D:
    var m: StandardMaterial3D = paint.duplicate()
    m.detail_enabled = true
    m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX
    m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
    m.detail_albedo = load("res://assets/garage/grime.webp")
    m.uv2_triplanar = true
    m.uv2_scale = Vector3.ONE * float(K().grime_size)
    m.detail_mask = mask if mask else _point(0.0)
    return m

static func _point(g: float) -> ImageTexture:
    var im := Image.create_empty(1, 1, false, Image.FORMAT_RGB8)
    im.set_pixel(0, 0, Color(g, g, g))
    return ImageTexture.create_from_image(im)

static func dress(rig: CarRig) -> void:      # once, when the car is put up
    rig.dirt_mask = _point(0.0)
    var mine := {}
    _dress(rig.model, rig, mine, false)
    for id in painted(rig):
        if rig.mats.has(id): rig.mats[id] = mine.get(rig.mats[id], rig.mats[id])

static func painted(rig: CarRig) -> Array:      # all that is painted on this car: what takes the colour you pick, and what has one of its own
    return PAINTS + rig.car.parts.coats.keys() + ([] if rig.car.parts.bands.is_empty() else [rig.car.parts.bands.mat])

static func _dress(n: Node, rig: CarRig, mine: Dictionary, armor: bool) -> void:
    armor = armor or rig.car.parts.grime.any(func(p): return String(n.name).begins_with(p))
    if n is MeshInstance3D and n.mesh:
        for i in range(n.mesh.get_surface_count()):
            var m := n.mesh.surface_get_material(i) as StandardMaterial3D
            if m == null or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.emission_enabled or not (armor or m.resource_name in painted(rig)): continue
            if not mine.has(m): mine[m] = dirty(m, rig.dirt_mask)
            n.set_surface_override_material(i, mine[m])
    for c in n.get_children(): _dress(c, rig, mine, armor)

# How much dirt: 0 on a whole car, all of it at the health where the car counts as badly worn.
static func dirt() -> float:
    var share := clampf(float(Game.state.health) / Game.max_health(), 0.0, 1.0)
    return clampf((1.0 - share) / (1.0 - float(Game.CFG.damage.wear_heavy)), 0.0, 1.0)

static func soil(rig: CarRig) -> void:
    var g := dirt() * float(K().grime)
    if is_equal_approx(rig.dirt, g): return
    rig.dirt = g
    var im := Image.create_empty(1, 1, false, Image.FORMAT_RGB8)
    im.set_pixel(0, 0, Color(g, g, g))
    rig.dirt_mask.update(im)      # (one for the whole car)

static func pale(smoke: CPUParticles3D) -> void:
    var c := Color(String(K().smoke))
    var ramp := Gradient.new()
    ramp.set_color(0, Color(c, 0.0))
    ramp.add_point(0.08, c)
    ramp.set_color(ramp.get_point_count() - 1, Color(c, 0.0))
    smoke.color_ramp = ramp

# ---------- panels
# Where a panel was hit: [{c, d, r, h}], the middle, the way it is pushed, how wide and how deep (0: only scraped). The same every time for the same
# panel, and a worse state keeps the spots of the one before. Under the dent line the first one or two are there as scrapes.
static func spots(rig: CarRig, skin: MeshInstance3D, zone: String, st: int) -> Array:
    var many: int = CarRig.DENTS[st - 1] if st > 0 else 0
    if st == 0:
        var d := float(Game.state.dmg.get(zone, 0.0))
        var from := float(K().scuff_at)
        if d < from: return []
        many = 1 + int((d - from) / (float(Game.CFG.damage.dent_at) - from) * 2.0)
    var key := "%s %s %s" % [rig.car.id, zone, skin.name]
    if not hits.has(key): hits[key] = _open_spots(rig.mesh0.get(skin, skin.mesh), zone, rig.car.zones[zone].out, CarRig.DENTS[1])
    var out := []
    for s in hits[key].slice(0, many): out.append({"c": s.c, "d": s.d, "r": s.r, "h": s.h * CarRig.DENT_DEPTH[st - 1] if st > 0 else 0.0})
    return out

static func _open_spots(src: Mesh, zone: String, face: Vector3, many: int) -> Array:      # face = which way the panel looks, car space
    var tris := []
    var sizes := PackedFloat32Array()
    var total := 0.0
    var box := src.get_aabb()
    for si in range(src.get_surface_count()):
        var arr := src.surface_get_arrays(si)
        if arr[Mesh.ARRAY_INDEX] == null: continue
        var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
        var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
        for k in range(0, idx.size(), 3):
            var f := (v[idx[k + 2]] - v[idx[k]]).cross(v[idx[k + 1]] - v[idx[k]])
            if f.length_squared() < 1e-12 or f.normalized().dot(face) < 0.6: continue
            tris.append([v[idx[k]], v[idx[k + 1]], v[idx[k + 2]], -f.normalized()])
            sizes.append(f.length())
            total += f.length()
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(zone)
    var out := []
    for turn in range(many * 14):
        if out.size() >= many or tris.is_empty(): break
        var pick := rng.randf() * total
        var i := 0
        while i < tris.size() - 1 and pick > sizes[i]:
            pick -= sizes[i]
            i += 1
        var a := rng.randf()
        var b := rng.randf()
        if a + b > 1.0:
            a = 1.0 - a
            b = 1.0 - b
        var c: Vector3 = tris[i][0] + (tris[i][1] - tris[i][0]) * a + (tris[i][2] - tris[i][0]) * b
        var strict := turn < many * 9      # apart from each other and off the panel's edge, as long as there is room
        var rel := (c - box.get_center()) / (box.size * 0.5 + Vector3.ONE * 0.001)
        if strict and (absf(rel.x) > 0.84 and face.x == 0.0 or absf(rel.y) > 0.8 and face.y == 0.0 and box.size.y > 0.3 or absf(rel.z) > 0.84 and face.z == 0.0): continue
        if strict and out.any(func(o): return o.c.distance_to(c) < 0.24): continue
        out.append({"c": c, "d": tris[i][3], "r": rng.randf_range(0.12, 0.24), "h": rng.randf_range(0.02, 0.045)})
    return out

# The panel as it looks from close by: finer round each spot, pushed in, with the scrapes as one more surface on top (none for zone "").
static func panel(src: Mesh, at: Array, zone: String, fine := 0.0) -> ArrayMesh:
    var out := ArrayMesh.new()
    var marks := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "t": PackedVector2Array(), "i": PackedInt32Array()}
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(zone + " scrapes")
    var turns := []
    for s in at:      # each lies flat on the panel, mostly along the car, as one of the four in the picture
        var side: Vector3 = s.d.cross(Vector3.UP if absf(s.d.y) < 0.7 else Vector3.BACK).normalized()
        turns.append({"s": side, "u": s.d.cross(side).normalized(), "a": rng.randf_range(-0.5, 0.5), "cell": Vector2(rng.randi_range(0, 1), rng.randi_range(0, 1)), "r": float(s.r) * rng.randf_range(K().scuff[0], K().scuff[1]), "flip": -1.0 if rng.randf() < 0.5 else 1.0})
    for si in range(src.get_surface_count()):
        var arr := src.surface_get_arrays(si)
        if arr[Mesh.ARRAY_INDEX] == null or arr[Mesh.ARRAY_INDEX].is_empty():
            out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
        else:
            arr[Mesh.ARRAY_TANGENT] = null
            _finer(arr, at, turns if zone != "" else [], fine if fine > 0.0 else float(K().grid[0]))
            _push(arr, at)
            out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
            if zone != "": _scrape(arr, at, turns, marks)
        out.surface_set_material(si, src.surface_get_material(si))
    if not marks.i.is_empty():
        var a := []
        a.resize(Mesh.ARRAY_MAX)
        a[Mesh.ARRAY_VERTEX] = marks.v
        a[Mesh.ARRAY_NORMAL] = marks.n
        a[Mesh.ARRAY_COLOR] = marks.c
        a[Mesh.ARRAY_TEX_UV] = marks.t
        a[Mesh.ARRAY_INDEX] = marks.i
        out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
        out.surface_set_material(out.get_surface_count() - 1, scuff())
    return out

# Cuts every long edge near a spot in half until they are short enough. Whether an edge is cut depends only on where its two ends are, so two triangles
# that share it, or two panels' edges in the same place, always agree and no crack opens.
static func _finer(arr: Array, at: Array, turns: Array, fine: float) -> void:
    var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
    var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
    var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
    var has_t: bool = arr[Mesh.ARRAY_TEX_UV] != null
    var t: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if has_t else PackedVector2Array()
    var has_c: bool = arr[Mesh.ARRAY_COLOR] != null
    var c: PackedColorArray = arr[Mesh.ARRAY_COLOR] if has_c else PackedColorArray()
    var rough := float(K().grid[1])
    var reach := []
    for s in range(at.size()): reach.append(maxf(at[s].r, turns[s].r) if s < turns.size() else at[s].r)
    var kept := PackedInt32Array()      # a triangle none of whose edges is cut is finished
    for turn in range(6):
        var mid := {}      # edge -> its new corner, or -1 when it stays whole
        var next := PackedInt32Array()
        for k in range(0, idx.size(), 3):
            var p := [idx[k], idx[k + 1], idx[k + 2]]
            var m := [-1, -1, -1]
            for e in range(3):
                var a: int = mini(p[e], p[(e + 1) % 3])
                var b: int = maxi(p[e], p[(e + 1) % 3])
                var key := a * 1000003 + b
                if not mid.has(key):
                    mid[key] = -1
                    var va := v[a]
                    var vb := v[b]
                    var long := va.distance_to(vb)
                    if long > fine:
                        for s in range(at.size()):
                            var c0: Vector3 = at[s].c
                            var far: float = reach[s]
                            if va.distance_to(c0) > far + long or (long < rough and float(at[s].h) == 0.0): continue
                            if Geometry3D.get_closest_point_to_segment(c0, va, vb).distance_to(c0) < far:
                                mid[key] = v.size()
                                v.append((va + vb) * 0.5)
                                n.append((n[a] + n[b]).normalized())
                                if has_t: t.append((t[a] + t[b]) * 0.5)
                                if has_c: c.append(c[a].lerp(c[b], 0.5))
                                break
                m[e] = mid[key]
            var count := int(m[0] >= 0) + int(m[1] >= 0) + int(m[2] >= 0)
            if count == 0: kept.append_array(PackedInt32Array(p))
            elif count == 3: next.append_array(PackedInt32Array([p[0], m[0], m[2], m[0], p[1], m[1], m[2], m[1], p[2], m[0], m[1], m[2]]))
            elif count == 1:
                var e: int = 0 if m[0] >= 0 else (1 if m[1] >= 0 else 2)
                next.append_array(PackedInt32Array([p[e], m[e], p[(e + 2) % 3], m[e], p[(e + 1) % 3], p[(e + 2) % 3]]))
            else:
                var w: int = 0 if m[0] < 0 else (1 if m[1] < 0 else 2)      # the edge that stays whole
                var x: int = m[(w + 1) % 3]
                var y: int = m[(w + 2) % 3]
                next.append_array(PackedInt32Array([x, p[(w + 2) % 3], y, p[w], p[(w + 1) % 3], x, p[w], x, y]))
        idx = next
        if idx.is_empty(): break
    idx.append_array(kept)
    arr[Mesh.ARRAY_VERTEX] = v
    arr[Mesh.ARRAY_NORMAL] = n
    arr[Mesh.ARRAY_INDEX] = idx
    if has_t: arr[Mesh.ARRAY_TEX_UV] = t
    if has_c: arr[Mesh.ARRAY_COLOR] = c

static func _faces(v: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
    var out := PackedVector3Array()
    out.resize(v.size())
    for k in range(0, idx.size(), 3):
        var f := (v[idx[k + 2]] - v[idx[k]]).cross(v[idx[k + 1]] - v[idx[k]])
        for e in range(3): out[idx[k + e]] += f
    return out

# The same push as CarRig._dented. Light follows it: every normal turns by as much as the faces round it did, so a bowl has no hard rim.
static func _push(arr: Array, at: Array) -> void:
    var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
    var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
    var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
    if at.all(func(s): return float(s.h) == 0.0): return
    var before := _faces(v, idx)
    var from := v.duplicate()
    for s in at:
        var c: Vector3 = s.c
        var far := float(s.r)
        var push: Vector3 = s.d * float(s.h)
        for i in range(v.size()):
            var q := 1.0 - from[i].distance_to(c) / far
            if q > 0.0: v[i] += push * (q * q * (3.0 - 2.0 * q))
    var after := _faces(v, idx)
    for i in range(v.size()):
        if before[i].length_squared() > 1e-16 and after[i].length_squared() > 1e-16: n[i] = (n[i] + (after[i].normalized() - before[i].normalized()) * float(K().shade)).normalized()
    arr[Mesh.ARRAY_VERTEX] = v
    arr[Mesh.ARRAY_NORMAL] = n

static func _scrape(arr: Array, at: Array, turns: Array, marks: Dictionary) -> void:
    var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
    var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
    var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
    var lift := float(K().lift)
    for s in range(at.size()):
        var c: Vector3 = at[s].c + at[s].d * float(at[s].h)      # it lies in the bowl
        var T: Dictionary = turns[s]
        var side: Vector3 = T.s.rotated(at[s].d, T.a)
        var up: Vector3 = T.u.rotated(at[s].d, T.a)
        var put := {}
        var far := float(T.r)
        var d: Vector3 = at[s].d
        var near := PackedByteArray()
        near.resize(v.size())
        for i in range(v.size()):
            if v[i].distance_squared_to(c) < far * far and n[i].dot(d) < -0.3: near[i] = 1
        for k in range(0, idx.size(), 3):
            if near[idx[k]] + near[idx[k + 1]] + near[idx[k + 2]] == 0: continue
            for e in range(3):
                var i := idx[k + e]
                if not put.has(i):
                    put[i] = marks.v.size()
                    var rel := v[i] - c
                    var uv := Vector2(rel.dot(side) * float(T.flip), rel.dot(up)) / float(T.r) * 0.5
                    marks.v.append(v[i] + n[i] * lift)
                    marks.n.append(n[i])
                    marks.t.append((uv.clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5)) + Vector2(0.5, 0.5) + T.cell) * 0.5)
                    marks.c.append(Color(1, 1, 1, 1.0 - smoothstep(0.8, 1.0, rel.length() / float(T.r))))
                marks.i.append(put[i])
