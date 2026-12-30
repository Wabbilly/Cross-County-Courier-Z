class_name RunLand
extends Node3D
# The land a run drives through: the shape of the ground on both sides of the road (rolling country, cuts with rock walls, banks, rivers, the sea, a raised
# highway over water), the other half of the highway beside it, and the road's own surface. The numbers are in Game.CFG.scenery, "land" of every look.
#
# One grid of corners follows the car. Where each corner is and what colour it has stands in three small pictures (scripts/scenery_land.gdshader reads them);
# only the row that comes into view is written. So all of this is one draw call, and the road surface is another.
# The grid is coarse far out (8 m along the road, up to 100 m across), so whatever stands there is put on the grid as it is drawn (drawn()), not on the
# hills it was made from (_high()): they can lie many metres apart. The grid moves on two rows at a time: its triangles lean left and right by turns, and
# after one row they would all lean the other way, which showed as a flicker in the far hills.
# The rules of a run are flat: within FLAT metres of the middle the land is always level, so nothing that walks or drives there can sink or float.

const FLAT := 15.5
const LEVEL := -0.07           # the land lies this much under the road; the gravel beside the asphalt a little higher (the ramps meet both)
const GRAVEL := -0.03
const HALF := [7.3, 8.9, 9.4, 11.5, 13.5, 15.5, 16.4, 18.0, 20.0, 22.4, 25.0, 28.0, 31.5, 35.5, 40.0, 45.0, 51.0, 58.0, 66.0, 75.0, 85.0, 96.0, 108.0, 121.0, 136.0, 162.0, 200.0, 250.0, 320.0, 440.0, 700.0]      # (the last one lies past the end of the haze, so the land has no edge to the sides either)
const BANK := 25.0             # how far the bank of a road that crosses reaches to both sides of its middle (overpass_high / 0.62 + the top)
const TWIN := -30.0            # the middle of the other roadway
const TWIN_HALF := 6.6
const TWIN_OUT := 38.5         # on that side the land stays level this far out where the other roadway runs

var run: Node
var S: Dictionary = Game.CFG.scenery
var sc: Node                   # scripts/run_scenery.gd: which look is where
var cols := PackedFloat32Array()
var rows := 0                  # rows of the grid, and of the pictures (a few more: the next ones are written before they are needed)
var tall := 0
var row := 8.0
var laid := 0                  # rows written so far
var first := 0                 # the first of them the grid shows, always an even one
var on_it := []                # materials of what is draped over the land (lay_under)
var lines := {}                # row -> what it is like, for whoever stands on it (_line)
var row0 := 0.0
var shape: Image
var paint: Image
var kinds: Image
var shape_t: ImageTexture
var paint_t: ImageTexture
var kinds_t: ImageTexture
var mat: ShaderMaterial
var road: ShaderMaterial
var ground: MeshInstance3D      # the land itself (whoever checks that it is seen takes it away for a moment)
var noise := FastNoiseLite.new()
var fine := FastNoiseLite.new()
var walls := []                # [{from, to, side, high, steep}] hillsides the road was cut through, and (high < 0) banks it was raised on
var rivers := []               # [{at, half, deep, over, tint, name}]
var raised := []               # [{from, to, name}] a highway on legs over water
var over := []                 # [{at}] the earth banks of a road that crosses over this one
var pads := []                 # [{d, x, rd, rx}] places levelled for something to stand on
var under := Color.GRAY
var damp := 0.0                # how wet the road is here without rain
var _wet := -1.0
var _ctx_d := -1e9
var _ctx := {}
var _known: Variant = null     # while the scenery builds: what _at() has worked out, by metre (remember)
var _by := {}                  # and what of the ramps, banks and levelled places is near (_things), round this metre
var _by_at := INF
var _looks := {}

static var _pics := {}
static func pic(id: String) -> Texture:
    if not _pics.has(id): _pics[id] = load("res://assets/scenery/%s.webp" % id)
    return _pics[id]

func setup(r: Node, s: Node) -> void:
    run = r
    sc = s
    row = float(S.row)
    noise.seed = hash("land %s>%s" % [run.run.stops[0], run.run.to])
    noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
    noise.frequency = 1.0
    noise.fractal_octaves = 3
    fine.seed = noise.seed + 5
    fine.frequency = 1.0
    fine.fractal_octaves = 2
    for i in range(HALF.size() - 1, -1, -1): cols.append(-HALF[i])
    for x in HALF: cols.append(x)
    rows = int(ceil((float(S.see_ahead) + float(S.land_behind)) / row)) + 5
    tall = rows + 3
    shape = Image.create(cols.size(), tall, false, RunBend.FORMAT)
    paint = Image.create(cols.size(), tall, false, Image.FORMAT_RGBA8)
    kinds = Image.create(cols.size(), tall, false, Image.FORMAT_RGBA8)
    shape_t = ImageTexture.create_from_image(shape)
    paint_t = ImageTexture.create_from_image(paint)
    kinds_t = ImageTexture.create_from_image(kinds)
    mat = ShaderMaterial.new()
    mat.shader = preload("res://scripts/scenery_land.gdshader")
    var set_up := {"bend_map": RunBend.texture(), "shape": shape_t, "paint": paint_t, "kinds": kinds_t, "detail": pic("ground"), "tarmac": pic("road"), "rows": rows, "tall": tall, "row": row,
        "relief": float(S.relief), "twin": Vector4(TWIN, TWIN_HALF, 0, 0)}
    for k in set_up: mat.set_shader_parameter(k, set_up[k])
    Haze.add(mat)
    ground = _show(_grid(), mat)
    road = ShaderMaterial.new()
    road.shader = preload("res://scripts/scenery_road.gdshader")
    road.set_shader_parameter("bend_map", RunBend.texture())
    road.set_shader_parameter("tarmac", pic("road"))
    road.set_shader_parameter("relief", float(S.relief))
    Haze.add(road)
    run.bend.grainy.append(road)
    var strip := _show(RunBend.strip(RunScenery.ROAD_HALF * 2.0, RunBend.STEP * (RunBend.N - 1)), road)      # its edges fall exactly on the points the bend is known at, so nothing painted on it sinks in
    strip.position = Vector3(0, 0, RunBend.BACK - RunBend.STEP * (RunBend.N - 1) / 2.0)

func _show(m: Mesh, with: Material) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    mi.mesh = m
    mi.material_override = with
    mi.custom_aabb = AABB(Vector3(-720, -200, -900), Vector3(1440, 500, 1300))
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(mi)
    return mi

func _grid() -> ArrayMesh:      # x = which column, z = which row; the shader puts them where they belong
    var v := PackedVector3Array()
    var uv := PackedVector2Array()
    var ix := PackedInt32Array()
    var n := cols.size()
    for r in range(rows):
        for c in range(n):
            v.append(Vector3(c, 0, r))
            uv.append(Vector2(n - 1, 0))
    for r in range(rows - 1):
        for c in range(n - 1):
            var a := r * n + c
            ix.append_array([a, a + n, a + 1, a + 1, a + n, a + n + 1] if (r + c) % 2 == 0 else [a, a + n, a + n + 1, a, a + n + 1, a + 1])
    var arr := []
    arr.resize(Mesh.ARRAY_MAX)
    arr[Mesh.ARRAY_VERTEX] = v
    arr[Mesh.ARRAY_TEX_UV] = uv
    arr[Mesh.ARRAY_INDEX] = ix
    var m := ArrayMesh.new()
    m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
    return m

# ---------- laying it out, once per trip (after the ramps are known)
func plan(rng: RandomNumberGenerator, length: float) -> void:
    var d := 140.0
    while d < length - 60.0:
        var L: Dictionary = _land(sc.look_of(d / sc.metres_per_mile))
        var w: Dictionary = L.get("walls", {})
        if w.is_empty():
            d += 120.0
            continue
        d += rng.randf_range(float(w.gap[0]), float(w.gap[1]))
        var long := rng.randf_range(float(w.long[0]), float(w.long[1]))
        var high := rng.randf_range(float(w.high[0]), float(w.high[1]))
        if rng.randf() < float(w.get("bank", 0.0)): high = -minf(high, 7.0)
        var side := 0.0 if rng.randf() < float(w.get("both", 0.4)) else (-1.0 if rng.randf() < 0.5 else 1.0)
        if d + long < length - 80.0 and not busy(d - 30.0, d + long + 30.0): walls.append({"from": d, "to": d + long, "side": side, "high": high, "steep": float(w.get("steep", 0.6))})
        d += long

    # small rivers without a name
    d = rng.randf_range(200.0, 700.0)
    while d < length - 160.0:
        var gap: Array = _land(sc.look_of(d / sc.metres_per_mile)).get("creeks", S.creeks)
        if gap.is_empty():
            d += 200.0
            continue
        var half := rng.randf_range(float(S.creek.half[0]), float(S.creek.half[1]))
        if not walled(d - half - 45.0, d + half + 45.0): river(d, {"half": half, "deep": rng.randf_range(float(S.creek.deep[0]), float(S.creek.deep[1]))}, "", length)
        d += rng.randf_range(float(gap[0]), float(gap[1]))

# A river crosses here, or as near as the ramps and other rivers leave room (within 360 m for one with a name, which may also come out narrower).
func river(d: float, how: Dictionary, name_of: String, length: float) -> bool:
    for narrow in ([1.0, 0.7, 0.45] if name_of != "" and float(_every(String(how.get("over", "")))) > 0.0 else [1.0]):
        var half: float = float(how.half) * narrow
        var edge := 34.0 if narrow > 0.5 else 25.0
        for n in range(38 if name_of != "" else 1):
            var at: float = d + ceilf(n / 2.0) * 20.0 * (1.0 if n % 2 == 1 else -1.0)
            if at - half < 70.0 or at + half > length - 90.0 or busy(at - half - 20.0, at + half + 20.0) or _ramped(at - half - edge, at + half + edge): continue
            rivers.append({"at": at, "half": half, "deep": float(how.deep), "over": String(how.get("over", "")), "tint": String(how.get("tint", "ffffff")), "name": name_of})
            return true
    return false

func _every(shape: String) -> float:      # an arch or a pair of towers (0) has one size only
    for p in S.bridge:
        if p.shape == shape: return float(p.every)
    return 8.0

# The highway on legs over water for this long, or for as much of it as fits between two ramps near there.
func raise(d: float, long: float, name_of: String, length: float) -> void:
    var best := Vector2.ZERO
    var score := 0.0
    var from := 70.0
    for r in run.ramps.list + [{"from": length - 90.0 + 34.0, "to": length}]:
        var a := maxf(from, d - long / 2.0 - 200.0)
        var b := minf(float(r.from) - 34.0, d + long / 2.0 + 200.0)
        from = maxf(from, float(r.to) + 34.0)
        if b - a > long:      # more room than it needs: as close to its own mile as it gets
            a = clampf(d - long / 2.0, a, b - long)
            b = a + long
        if b - a - absf((a + b) / 2.0 - d) * 0.25 > score and not busy(a - 20.0, b + 20.0):
            score = b - a - absf((a + b) / 2.0 - d) * 0.25
            best = Vector2(a, b)
    if best.y - best.x > 90.0: raised.append({"from": best.x, "to": best.y, "name": name_of})

# Is one of the trip's known bridges between these two metres? (The ramps leave it room: scripts/run_ramps.gd.)
static func crosses(t: Dictionary, a: float, b: float, mpm: float) -> bool:
    for k in t.landmarks:
        var what: Dictionary = Game.CFG.scenery.marks.get(String(k.kind), {})
        var half := float(what.river.half) if what.has("river") else (float(what.raised.long) / 2.0 if what.has("raised") else -INF)
        if float(k.at) * mpm + half + 34.0 > a and float(k.at) * mpm - half - 34.0 < b: return true
    return false

func _ramped(a: float, b: float) -> bool:
    return run.ramps.list.any(func(r): return run.ramps.far_end(r) > a and float(r.from) < b)

func walled(a: float, b: float) -> bool:
    return walls.any(func(w): return float(w.to) > a and float(w.from) < b)

func busy(a: float, b: float) -> bool:      # a river or a highway on legs is here already
    for r in rivers:
        if float(r.at) + float(r.half) + 60.0 > a and float(r.at) - float(r.half) - 60.0 < b: return true
    for r in raised:
        if float(r.to) + 40.0 > a and float(r.from) - 40.0 < b: return true
    return false

func _low(l: Dictionary) -> float: return float(l.roll[2]) if l.has("roll") and l.roll.size() > 2 else 0.25
func _land(look: String) -> Dictionary: return S.looks[look].get("land", {})

# ---------- what one slice of it is like
func _at(d: float) -> Dictionary:
    if absf(d - _ctx_d) < 0.001: return _ctx
    if _known != null and _known.has(d):
        _ctx_d = d
        _ctx = _known[d]
        return _ctx
    var m: Array = sc.mix_at(d / sc.metres_per_mile)
    var a := _land(m[0])
    var b := _land(m[1])
    var t := float(m[2])
    var c := {"m": m, "amp": lerpf(float(a.get("roll", [0, 1])[0]), float(b.get("roll", [0, 1])[0]), t), "wave": float((a if t < 0.5 else b).get("roll", [0, 90])[1]), "low": lerpf(_low(a), _low(b), t),
        "twin": lerpf(float(a.get("twin", 0.0)), float(b.get("twin", 0.0)), t), "right": FLAT, "left": FLAT, "walls": [], "pads": [], "river": 0.0, "water": -INF, "sea": 0.0}
    var near := _things(d)
    for r in near.ramps:      # level ground round the ramps
        var k := minf(smoothstep(float(r.from) - 60.0, float(r.from) - 5.0, d), 1.0 - smoothstep(float(r.to) + 5.0, float(r.to) + 60.0, d))
        if k <= 0.0: continue
        var e: Vector2 = run.ramps.edges(r, clampf(d, float(r.from), float(r.to)))
        c.right = maxf(float(c.right), lerpf(FLAT, maxf(e.y, 12.0) + 24.0, k))
    c.left = lerpf(FLAT, TWIN_OUT, smoothstep(0.0, 0.3, float(c.twin)))
    c.over = near.over.filter(func(o): return absf(d - float(o.at)) < 34.0)
    for w in near.walls:
        var k := minf(smoothstep(float(w.from), float(w.from) + 34.0, d), 1.0 - smoothstep(float(w.to) - 34.0, float(w.to), d))
        if k > 0.0: c.walls.append([w, k])
    for p in near.pads:
        if absf(d - float(p.d)) < float(p.rd) + 16.0: c.pads.append(p)
    for r in rivers:
        var off := absf(d - float(r.at)) - float(r.half)
        if off < 22.0:
            c.river = maxf(float(c.river), 1.0 - smoothstep(-6.0, 22.0, off))
            c.deep = float(r.deep)
            c.water = -float(r.deep) + 3.0
    for r in raised:
        var k := minf(smoothstep(float(r.from) - 30.0, float(r.from), d), 1.0 - smoothstep(float(r.to), float(r.to) + 30.0, d))
        if k > 0.0:
            c.river = maxf(float(c.river), k)
            c.deep = 5.2
            c.water = -3.4
    var wa: Dictionary = S.looks[m[0]].get("water", {})
    var wb: Dictionary = S.looks[m[1]].get("water", {})
    if not wa.is_empty() or not wb.is_empty():
        c.sea_look = wb if (wa.is_empty() or t >= 0.5) and not wb.is_empty() else wa
        c.sea = 1.0 if not wa.is_empty() and not wb.is_empty() else (t if wa.is_empty() else 1.0 - t)
        if float(c.water) == -INF: c.water = -1.5
    if (a.has("pond") or b.has("pond")) and float(c.water) == -INF:      # standing water in the hollows; where the country changes it sinks away
        c.water = lerpf(float(a.get("pond", -7.0)), float(b.get("pond", -7.0)), t)
    c.river = clampf((float(c.river) - 0.12) / 0.88, 0.0, 1.0)      # the bank begins to drop only where there is deck over it
    _ctx_d = d
    _ctx = c
    if _known != null: _known[d] = c
    return c

# The scenery asks about the same metres again and again while it builds: a fence, its neighbour, the wires over both. Then each is worked out once. Only
# for as long as it builds: afterwards the road may change (run_boss.gd moves it).
func remember(on: bool) -> void:
    _known = {} if on else null
    _by_at = INF

# What _at() has to look through. While the scenery builds, only what reaches the 60 m round the place: a long road has a hundred levelled places.
func _things(d: float) -> Dictionary:
    if _known == null: return {"ramps": run.ramps.list, "over": over, "walls": walls, "pads": pads}
    if absf(d - _by_at) > 60.0:
        _by_at = d
        _by = {"ramps": run.ramps.list.filter(func(r): return d > float(r.from) - 120.0 and d < float(r.to) + 120.0),
            "over": over.filter(func(o): return absf(d - float(o.at)) < 94.0),
            "walls": walls.filter(func(w): return d > float(w.from) - 60.0 and d < float(w.to) + 60.0),
            "pads": pads.filter(func(p): return absf(d - float(p.d)) < float(p.rd) + 76.0)}
    return _by

func _high(x: float, d: float, c: Dictionary) -> float:      # the bare ground, under any water
    var ax := absf(x)
    var h := LEVEL
    if ax > FLAT or float(c.river) > 0.0:
        var inner: float = c.right if x > 0.0 else c.left
        var far := smoothstep(inner, inner + 60.0, ax)
        if far > 0.0 and float(c.amp) > 0.0:
            var n := noise.get_noise_2d(x / float(c.wave), d / float(c.wave)) * 0.5 + 0.5
            h += far * float(c.amp) * (n * n * 1.7 - float(c.low)) + far * fine.get_noise_2d(x / 22.0, d / 22.0) * minf(0.9, float(c.amp) * 0.14)
        for w in c.walls:
            if float(w[0].side) != 0.0 and signf(x) != float(w[0].side): continue
            var high: float = float(w[0].high) * float(w[1])
            var from := inner + 0.6 + 1.6 * (fine.get_noise_2d(3.0, d / 17.0) + 0.6)
            var run_out := maxf(1.0, absf(high) * float(w[0].steep) * (1.0 if high > 0.0 else 2.6))
            var up := clampf((ax - from) / run_out, 0.0, 1.0)
            h += high * (up + 0.05 * sin(up * 12.0)) if high > 0.0 else high * smoothstep(0.0, 1.0, up)
        for p in c.pads:
            var k := (1.0 - smoothstep(float(p.rx), float(p.rx) + 12.0, absf(x - float(p.x)))) * (1.0 - smoothstep(float(p.rd), float(p.rd) + 14.0, absf(d - float(p.d))))
            h = lerpf(h, LEVEL, k)
        for o in c.over:      # a road that crosses over: its bank, level on top and sloping off to both sides, sinking into the country further out
            var top := float(S.overpass_high) * smoothstep(float(S.overpass_out[0]), float(S.overpass_out[1]), ax) * (1.0 - smoothstep(170.0, 330.0, ax))
            h = maxf(h, top - maxf(0.0, absf(d - float(o.at)) - 5.6) * 0.62)
        if float(c.river) > 0.0: h = lerpf(h, -float(c.deep) + fine.get_noise_2d(x / 30.0, d / 14.0) * 1.4, float(c.river))
    if float(c.sea) > 0.0 and signf(x) == float(c.sea_look.side): h = lerpf(h, -3.0, smoothstep(float(c.sea_look.from) - 12.0, float(c.sea_look.from) + 3.0, ax) * float(c.sea))
    return h

# How high the land is beside the road, for whoever wants to stand on it.
func height(x: float, d: float) -> float:
    if absf(x) < FLAT and _at(d).river <= 0.0: return LEVEL
    return drawn(x, d)

# One row of the grid before a ramp cuts into it: [heights, the same with any water filled in].
func _line(i: int) -> Array:
    if not lines.has(i):
        var d := row0 + (i + 0.5) * row
        var c := _at(d)
        var bare := PackedFloat32Array()
        bare.resize(cols.size())
        for q in range(cols.size()):
            bare[q] = _high(cols[q], d, c)
            if float(c.river) <= 0.0 and absf(cols[q]) < 9.0: bare[q] = GRAVEL if absf(cols[q]) > 7.5 else -0.1
        var full := bare
        if float(c.water) > -INF:
            full = bare.duplicate()
            for q in range(cols.size()): full[q] = maxf(full[q], float(c.water))
        lines[i] = [bare, full]
    return lines[i]

# How high the ground is as it is drawn: on the very triangle of the grid that is seen there.
func drawn(x: float, d: float) -> float:
    var f := (d - row0) / row - 0.5
    var i := int(floor(f))
    var t := f - i
    var q := clampi(cols.bsearch(x, false) - 1, 0, cols.size() - 2)
    var u := clampf((x - cols[q]) / (cols[q + 1] - cols[q]), 0.0, 1.0)
    var near: PackedFloat32Array = _line(i)[1]
    var on: PackedFloat32Array = _line(i + 1)[1]
    var a := near[q]
    var b := near[q + 1]
    var c := on[q]
    var e := on[q + 1]
    if posmod(i + q, 2) == 0: return a + u * (b - a) + t * (c - a) if u + t <= 1.0 else e + (1.0 - u) * (c - e) + (1.0 - t) * (b - e)
    return a + t * (c - a) + u * (e - c) if t >= u else a + u * (b - a) + t * (e - b)

# The ground under a straight line, [share of the way, height] at every place where it bends: at both ends, and wherever the line crosses an edge of one of its triangles.
func along(x0: float, d0: float, x1: float, d1: float) -> PackedVector2Array:
    var at := PackedFloat32Array([0.0, 1.0])
    if absf(d1 - d0) > 0.01:
        var a := (minf(d0, d1) - row0) / row - 0.5
        var b := (maxf(d0, d1) - row0) / row - 0.5
        for i in range(int(floor(a)) + 1, int(ceil(b))): at.append((row0 + (i + 0.5) * row - d0) / (d1 - d0))
    if absf(x1 - x0) > 0.01:
        var most := maxf(x0, x1)
        for q in range(cols.bsearch(minf(x0, x1), false), cols.size()):
            if cols[q] >= most: break
            at.append((cols[q] - x0) / (x1 - x0))
    at.sort()
    var out := PackedVector2Array()
    for k in range(at.size()):
        out.append(Vector2(at[k], drawn(lerpf(x0, x1, at[k]), lerpf(d0, d1, at[k]))))
        if k + 1 == at.size() or at[k + 1] - at[k] < 0.02: continue
        var m := (at[k] + at[k + 1]) / 2.0      # inside one square of the grid: where it crosses the line between its two triangles
        var i := int(floor((lerpf(d0, d1, m) - row0) / row - 0.5))
        var q := clampi(cols.bsearch(lerpf(x0, x1, m), false) - 1, 0, cols.size() - 2)
        var f := []
        for s in [at[k], at[k + 1]]:
            var u: float = (lerpf(x0, x1, s) - cols[q]) / (cols[q + 1] - cols[q])
            var t: float = (lerpf(d0, d1, s) - row0) / row - 0.5 - i
            f.append(u + t - 1.0 if posmod(i + q, 2) == 0 else u - t)
        if f[0] * f[1] < 0.0:
            var s := lerpf(at[k], at[k + 1], f[0] / (f[0] - f[1]))
            out.append(Vector2(s, drawn(lerpf(x0, x1, s), lerpf(d0, d1, s))))
    return out

# The lowest ground inside a shape with four corners, [across, metre] each and in turn. The ground is made of flat triangles, so that is at one of their corners inside it or somewhere along its sides.
func lowest(c: PackedVector2Array) -> float:
    var low := INF
    var from := INF
    var to := -INF
    for k in range(4):
        var e := c[(k + 1) % 4]
        for p in along(c[k].x, c[k].y, e.x, e.y): low = minf(low, p.y)
        from = minf(from, c[k].y)
        to = maxf(to, c[k].y)
    for i in range(int(ceil((from - row0) / row - 0.5)), int(floor((to - row0) / row - 0.5)) + 1):
        var at := row0 + (i + 0.5) * row
        var a := INF      # the shape covers this row of the grid from a to b
        var b := -INF
        for k in range(4):
            var p := c[k]
            var e := c[(k + 1) % 4]
            if p.y == e.y or (p.y - at) * (e.y - at) > 0.0: continue
            var x := lerpf(p.x, e.x, (at - p.y) / (e.y - p.y))
            a = minf(a, x)
            b = maxf(b, x)
        if a >= b: continue
        var ys: PackedFloat32Array = _line(i)[1]
        for q in range(cols.bsearch(a), cols.size()):
            if cols[q] > b: break
            low = minf(low, ys[q])
    return low

func wet(x: float, d: float) -> bool:      # open water here
    var c := _at(d)
    return float(c.water) > -INF and _high(x, d, c) < float(c.water) - 0.05

func bridge(d: float) -> bool:      # no ground right beside the road
    return float(_at(d).river) > 0.0

func decks(from: float, to: float) -> bool:      # is there a bridge anywhere near these metres? (up to 12 m before and after them)
    if raised.any(func(r): return to > float(r.from) - 50.0 and from < float(r.to) + 50.0): return true
    return rivers.any(func(r): return absf((from + to) / 2.0 - float(r.at)) < float(r.half) + (to - from) / 2.0 + 40.0)

# ---------- the colours of a look, worked out once
func _colors(look: String) -> Dictionary:
    if not _looks.has(look):
        var L: Dictionary = S.looks[look]
        var soil: Array = L.get("soil", [L.ground, L.ground, L.ground])
        _looks[look] = {"a": Color(String(soil[0])), "b": Color(String(soil[1])), "c": Color(String(soil[2])), "rock": Color(String(L.get("rock", L.ground))), "rock2": Color(String(L.get("rock2", L.get("rock", L.ground)))),
            "shoulder": Color(String(L.shoulder)), "kind": Vector4(L.kind[0], L.kind[1], L.kind[2], L.kind[3]) if L.has("kind") else Vector4(1, 0, 0, 0), "patch": float(L.get("patch", 30.0)), "fields": L.get("fields", [])}
    return _looks[look]

func kind_at(d: float) -> Vector4:      # shares of sand, grass, rock and litter at a metre of the road
    var m: Array = sc.mix_at(d / sc.metres_per_mile)
    return (_colors(m[0]).kind as Vector4).lerp(_colors(m[1]).kind, float(m[2]))

func _tone(look: String, x: float, y: float, d: float, steep: float) -> Array:      # [colour, kinds]
    var k := _colors(look)
    var ax := absf(x)
    if ax < 9.0: return [k.shoulder, Vector4(0.75, 0, 0.25, 0)]
    var n := noise.get_noise_2d(x / float(k.patch) + 40.0, d / float(k.patch)) * 0.5 + 0.5
    var n2 := fine.get_noise_2d(x / 9.0, d / 9.0 + 70.0) * 0.5 + 0.5
    var c: Color = k.a.lerp(k.b, smoothstep(0.4, 0.62, n)).lerp(k.c, smoothstep(0.58, 0.8, n2) * 0.7)
    var v: Vector4 = k.kind
    if not k.fields.is_empty() and ax > 24.0:      # ploughed and planted land lies in squares
        var cell := hash(Vector3i(int(signf(x)), int(floor((ax - 24.0) / 95.0)), int(floor(d / 170.0))))
        c = c.lerp(Color(String(k.fields[posmod(cell, k.fields.size())])), 0.85)
    if steep > 0.28:
        var r := smoothstep(0.28, 0.7, steep)
        c = c.lerp(k.rock.lerp(k.rock2, 0.5 + 0.5 * sin(y * 1.9 + n * 2.0)), r)
        v = v.lerp(Vector4(0, 0, 1, 0), r)
    return [c, v]

func _lay(i: int) -> void:
    var d := row0 + (i + 0.5) * row
    var c := _at(d)
    var m: Array = c.m
    var slot := i % tall
    var n := cols.size()
    var xs := cols.duplicate()
    var ys: PackedFloat32Array = _line(i)[0].duplicate()
    var cut: Vector2 = run.ramps.cut(d - row / 2.0, d + row / 2.0) if float(c.sea) <= 0.0 or float(c.sea_look.side) < 0.0 else Vector2.ZERO
    if cut != Vector2.ZERO:      # a ramp drops away here: the land stops at the edges of its cut
        var a := n - 1
        var b := 0
        for q in range(n):
            if xs[q] > cut.x and xs[q] < cut.y:
                a = mini(a, q)
                b = maxi(b, q)
        if a > b:
            for q in range(n):
                if xs[q] >= cut.y:
                    a = q
                    b = q
                    break
        while b - a < 3:
            if b < n - 2: b += 1
            if b - a < 3: a -= 1
        for q in range(a, b + 1):
            xs[q] = lerpf(cut.x, cut.y, float(q - a) / (b - a))
            ys[q] = -18.0
        xs[a] = cut.x; ys[a] = LEVEL
        xs[a + 1] = cut.x + 0.03
        xs[b - 1] = cut.y - 0.03
        xs[b] = cut.y; ys[b] = LEVEL
    var water := float(c.water)
    var sea: Color = Color(String(c.sea_look.color)) if c.has("sea_look") else Color(String(S.looks[m[1] if float(m[2]) >= 0.5 else m[0]].get("river", "3a4a44")))
    for q in range(n):
        var steep := 0.0
        if q > 0 and q < n - 1 and absf(xs[q]) > 9.0: steep = absf(ys[q + 1] - ys[q - 1]) / maxf(0.5, xs[q + 1] - xs[q - 1])
        var t := _tone(m[0], cols[q], ys[q], d, steep)
        var col: Color = t[0]
        var kind: Vector4 = t[1]
        if m[0] != m[1] and float(m[2]) > 0.0:
            var t2 := _tone(m[1], cols[q], ys[q], d, steep)
            col = col.lerp(t2[0], float(m[2]))
            kind = kind.lerp(t2[1], float(m[2]))
        var w := 0.0
        if water > -INF and ys[q] < water:
            w = clampf((water - ys[q]) / 0.5, 0.0, 1.0)
            ys[q] = water
            col = col.lerp(sea, w)
        elif water > -INF and ys[q] < water + 0.8: col = col.darkened(0.25)      # the wet edge
        shape.set_pixel(q, slot, Color(xs[q], ys[q], float(c.twin) * (1.0 - float(c.river)), w))
        paint.set_pixel(q, slot, col)
        kinds.set_pixel(q, slot, Color(kind.x, kind.y, kind.z, kind.w))

# ---------- every frame
func tick(car: float) -> void:
    var before := laid
    first = maxi(0, int(floor((car - float(S.land_behind) - row0) / row)) - 1)
    first -= first % 2
    laid = maxi(laid, first)      # after a jump, start again where the car is
    while laid < first + rows or (laid < first + tall and row0 + (laid + 0.5) * row < car + float(S.see_ahead) + row * 1.75):
        _lay(laid)
        laid += 1
        lines.erase(laid - tall)
    if laid != before:
        shape_t.update(shape)
        paint_t.update(paint)
        kinds_t.update(kinds)
    var at := row0 + (first + 0.5) * row
    for m in [mat] + on_it:
        m.set_shader_parameter("first", first % tall)
        m.set_shader_parameter("z0", car - at)
    mat.set_shader_parameter("s0", fposmod(at, 1600.0))

# A material whose things lie on the land, corner by corner: it reads the same picture (scripts/scenery_prop.gdshader, "drape").
func lay_under(m: ShaderMaterial) -> void:
    if on_it.has(m): return
    var with := {"shape": shape_t, "rows": rows, "tall": tall, "row": row, "cols": PackedFloat32Array(HALF)}
    for k in with: m.set_shader_parameter(k, with[k])
    on_it.append(m)

func jump() -> void:
    row0 = -float(S.land_behind) - row * 2.0
    laid = 0
    lines.clear()
    _ctx_d = -1e9

func rain(much: float) -> void:
    var w := maxf(damp, much)
    if absf(w - _wet) < 0.01: return
    _wet = w
    road.set_shader_parameter("wet", w)

# The road follows the country too: how pale, cracked, sandy or wet it is.
func dress(m: Array, sky: Color) -> void:
    var a: Dictionary = S.road.duplicate()
    a.merge(S.looks[m[0]].get("road", {}), true)
    var b: Dictionary = S.road.duplicate()
    b.merge(S.looks[m[1]].get("road", {}), true)
    var t := float(m[2])
    var tone: Color = Color(String(a.asphalt)).lerp(Color(String(b.asphalt)), t)
    road.set_shader_parameter("tone", Vector3(tone.r, tone.g, tone.b))
    mat.set_shader_parameter("twin_tone", Vector3(tone.r, tone.g, tone.b))
    for k in ["cracked", "dusty", "slabs", "fresh"]: road.set_shader_parameter(k, lerpf(float(a[k]), float(b[k]), t))
    damp = lerpf(float(a.wet), float(b.wet), t)
    var g: Color = sc.ground_here(m)
    road.set_shader_parameter("dust", Vector3(g.r, g.g, g.b))
    road.set_shader_parameter("sky_tone", Vector3(sky.r, sky.g, sky.b))
    mat.set_shader_parameter("sky_tone", Vector3(sky.r, sky.g, sky.b))
