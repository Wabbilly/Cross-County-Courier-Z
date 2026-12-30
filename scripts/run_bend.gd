class_name RunBend
extends RefCounted
# Curves and hills. The rules of a run stay straight and flat: everything is so many metres across the road and so many ahead of the
# car. This bends the picture of it. The road's shape is laid out once per trip (bends and rises, stronger in some country than other:
# CFG.road_shape), and every frame it is turned into "how far is the road off a straight line, this far ahead of the car".
#   - long and plentiful things bend in their shader (scripts/road.gdshader, scripts/zombie.gdshader), all reading one small picture;
#   - single things (signs, raiders, wrecks, pickups) are registered with hold(): they are moved onto the bent road after the run has
#     done its sums and put back before the next frame, so no rule ever sees the bent position.
# Anything that aims at something on the road uses point(), because that is where it is seen.

const BACK := 78.0              # the same numbers as in road_bend.gdshaderinc
const STEP := 6.0
const N := 144
const GRAIN := 2.0              # the road's shape is kept every this many metres

# Every picture made in code is 16-bit (FORMAT_RGBAH), never 32-bit (RGBAF, RGBF, RGF, RF). An iPhone cannot filter those, so Godot quietly turns them into 16-bit
# there and then refuses every update of them: that is why the ground was missing on the phone until Dec 26 (note N50). The trip test refuses them.
const FORMAT := Image.FORMAT_RGBAH

static var _tex: ImageTexture
static var _mats := {}
static var _grainy: Array[ShaderMaterial] = []      # the paints that have the road's grain on them (the ramps)

var S: Dictionary = Game.CFG.road_shape
var turn := PackedFloat32Array()      # along the trip: which way the road points (radians, right is positive) ...
var side := PackedFloat32Array()      # ... and where that takes it, metres
var slope := PackedFloat32Array()     # the same for rises: how steep, and how high
var high := PackedFloat32Array()
var bends := []                       # [{from, to, r}] r > 0 bends right (tests and the HUD can ask)
var rows := PackedFloat32Array()
var img: Image
var along := 0.0                # how far down the road the car is, for what is painted on it: round and round, everything there repeats within 1600 m
var grainy: Array[ShaderMaterial] = []      # materials that are told so every frame (their "along"): a picture of 16-bit numbers could only say it in whole metres
var car := 0.0
var heading := 0.0              # the road under the car
var grade := 0.0
var curve := 0.0                # 1 / radius, right is positive
var held := []                  # [node, its straight transform or null]
var flat := false               # testing: a straight, level road

static func texture() -> ImageTexture:
    if _tex == null: _tex = ImageTexture.create_from_image(Image.create(N, 1, false, FORMAT))
    return _tex

# Paint that follows the road. see_through: the colour's alpha counts. glow: not lit.
static func paint(color := Color.WHITE, see_through := false, glow := false, sideways := 1.0, relief := 0.0) -> ShaderMaterial:
    var key := "%s %s %s %s %s" % [color.to_html(), see_through, glow, sideways, relief]
    if not _mats.has(key):
        var kind := "shader %s %s" % [see_through, glow]
        if not _mats.has(kind):
            var sh := Shader.new()
            var code: String = load("res://scripts/road.gdshader").code
            if glow:      # (no sun on it, so the engine's own haze is right)
                code = code.replace("render_mode world_vertex_coords", "render_mode unshaded, world_vertex_coords").replace("    FOG = misty;\n", "")
            if see_through: code = code.replace("    ROUGHNESS = roughness;", "    ROUGHNESS = roughness;\n    ALPHA = albedo.a;")
            sh.code = code
            _mats[kind] = sh
        var m := ShaderMaterial.new()
        m.shader = _mats[kind]
        m.set_shader_parameter("bend_map", texture())
        m.set_shader_parameter("albedo", color)
        m.set_shader_parameter("sideways", sideways)
        m.set_shader_parameter("relief", relief)
        m.set_shader_parameter("grain", 1.0 if relief > 0.0 else 0.0)
        if relief > 0.0:
            m.set_shader_parameter("tarmac", RunLand.pic("road"))
            m.set_shader_parameter("detail", RunLand.pic("ground"))
            _grainy.append(m)
        _mats[key] = m if glow else Haze.add(m)
    return _mats[key]

# A flat strip that can follow a bend: it has an edge every few metres. long runs away from the camera.
static func strip(wide: float, long: float) -> PlaneMesh:
    var q := PlaneMesh.new()
    q.size = Vector2(wide, long)
    q.subdivide_depth = maxi(0, int(ceil(long / STEP)) - 1)
    return q

# ---------- the road's shape
func setup(run: Node) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = hash("bend %s>%s#%d" % [run.run.stops[0], run.run.to, int(Game.state.runs)])
    var mpm: float = run.scenery.metres_per_mile
    var length: float = run.miles * mpm
    var count := int((length + N * STEP + BACK * 2.0) / GRAIN) + 4
    var kx := PackedFloat32Array()
    var ky := PackedFloat32Array()
    kx.resize(count)
    ky.resize(count)
    var strength := func(d: float, which: int) -> float:      # how strong bends (0) or hills (1) are in the country there
        var m: Array = run.scenery.mix_at(d / mpm)
        var a: Array = S.looks.get(m[0], S.looks.other)
        var b: Array = S.looks.get(m[1], S.looks.other)
        return lerpf(float(a[which]), float(b[which]), float(m[2]))
    for which in range(2):
        var K: Dictionary = S.bend if which == 0 else S.hill
        var into := kx if which == 0 else ky
        var d: float = float(S.first_after) + rng.randf_range(0.0, float(K.gap[0]))
        var lean := 0.0
        var sign := -1.0 if rng.randf() < 0.5 else 1.0
        while d < length - float(S.last_before):
            var long := rng.randf_range(float(K.long[0]), float(K.long[1]))
            var mid := d + long / 2.0
            var k: float = strength.call(mid, which) / rng.randf_range(float(K.radius[0]), float(K.radius[1]))
            var by := k * long * 0.5      # how far this one turns the road in all
            if absf(lean + sign * by) > float(K.most) and lean != 0.0: sign = -signf(lean)      # never too far round, so the far hills stay beside the road (from level, either way will do: by is cut to size below)
            by = minf(by, float(K.most) + absf(lean))
            k = by / (long * 0.5)
            var a := int(d / GRAIN)
            var b := mini(count - 1, int((d + long) / GRAIN))
            for i in range(a, b): into[i] += sign * k * (0.5 - 0.5 * cos(TAU * (i * GRAIN - d) / long))      # it eases in and out
            if which == 0: bends.append({"from": d, "to": d + long, "r": sign / maxf(k, 0.00001)})
            lean += sign * by
            sign = -signf(lean) if rng.randf() < float(K.back) and lean != 0.0 else (-1.0 if rng.randf() < 0.5 else 1.0)
            d += long + rng.randf_range(float(K.gap[0]), float(K.gap[1]))
        if which == 0: kx = into      # (packed arrays are handed over by value)
        else: ky = into
    turn = _sum(kx)
    side = _sum(turn)
    slope = _sum(ky)
    high = _sum(slope)
    rows.resize(N * 4)
    img = Image.create(N, 1, false, FORMAT)
    tick(0.0)

func _sum(a: PackedFloat32Array) -> PackedFloat32Array:
    var out := PackedFloat32Array()
    out.resize(a.size())
    for i in range(1, a.size()): out[i] = out[i - 1] + (a[i] + a[i - 1]) * 0.5 * GRAIN
    return out

func _look(a: PackedFloat32Array, d: float) -> float:
    var f := clampf(d / GRAIN, 0.0, a.size() - 1.001)
    var i := int(f)
    return lerpf(a[i], a[i + 1], f - i)

# Takes the samples from i0 up to i1 out of the road ahead (scripts/run_boss.gd): what comes after joins on where they began, pointing the same way.
func take_out(i0: int, i1: int) -> void:
    for pair in [[turn, side], [slope, high]]:
        var a: PackedFloat32Array = pair[0]
        var b: PackedFloat32Array = pair[1]
        var off := a[i0] - a[i1]
        var from := b[i0] - b[i1]
        var n := i1 - i0
        for i in range(i1, a.size()):
            b[i - n] = b[i] + from + off * (i - i1) * GRAIN
            a[i - n] = a[i] + off
        for i in range(a.size() - n, a.size()):      # (past the end of the trip it goes straight on)
            a[i] = a[a.size() - n - 1]
            b[i] = b[i - 1] + a[i] * GRAIN
        if pair[0] == turn:
            turn = a
            side = b
        else:
            slope = a
            high = b

# ---------- every frame: at = how far down the road the car is, metres
func tick(at: float) -> void:
    car = at
    heading = 0.0 if flat else _look(turn, at)
    grade = 0.0 if flat else _look(slope, at)
    curve = 0.0 if flat else (_look(turn, at + 2.0) - _look(turn, at - 2.0)) / 4.0
    var x0 := _look(side, at)
    var y0 := _look(high, at)
    for i in range(N):
        var s := i * STEP - BACK
        var k := i * 4
        if flat:
            rows[k] = 0.0; rows[k + 1] = 0.0; rows[k + 2] = 0.0
            continue
        var f := clampf((at + s) / GRAIN, 0.0, side.size() - 1.001)
        var j := int(f)
        var r := f - j
        rows[k] = side[j] + (side[j + 1] - side[j]) * r - x0 - heading * s
        rows[k + 1] = high[j] + (high[j + 1] - high[j]) * r - y0 - grade * s
        rows[k + 2] = slope[j] + (slope[j + 1] - slope[j]) * r
    for i in range(N): img.set_pixel(i, 0, Color(rows[i * 4], rows[i * 4 + 1], rows[i * 4 + 2]))
    texture().update(img)
    along = fposmod(at, 1600.0)
    for m in grainy: m.set_shader_parameter("along", along)
    for m in _grainy: m.set_shader_parameter("along", along)

# How far the road at this z is off the straight: x aside, y up.
func at(z: float) -> Vector3:
    var f := minf((BACK - z) / STEP, N - 1.001)
    var j := int(maxf(f, 0.0))      # (further back than the picture knows it goes straight on, the same as in the shader)
    var i := j * 4
    var r := f - j
    return Vector3(rows[i] + (rows[i + 4] - rows[i]) * r, rows[i + 1] + (rows[i + 5] - rows[i + 1]) * r, 0.0)

func point(p: Vector3) -> Vector3:      # where a point of the straight road is seen
    return p + at(p.z)

func lie(z: float) -> Basis:      # how something standing at z is turned to lie along the road
    var a := at(z + 3.0)
    var b := at(z - 3.0)
    return Basis(Vector3.UP, -atan2(b.x - a.x, 6.0)) * Basis(Vector3.RIGHT, atan2(b.y - a.y, 6.0))

# ---------- single things
func hold(n: Node3D) -> void:
    held.append([n, null])

func straighten() -> void:      # before the run does its sums
    for h in held:
        if h[1] != null and is_instance_valid(h[0]): h[0].transform = h[1]
        h[1] = null

func lay() -> void:      # after them
    held = held.filter(func(h): return is_instance_valid(h[0]) and not h[0].is_queued_for_deletion())
    for h in held:
        var n: Node3D = h[0]
        if not n.visible: continue
        var t := n.transform
        var z := n.global_position.z
        h[1] = t
        n.transform = Transform3D(lie(z) * t.basis, t.origin + at(z))

func done() -> void:      # the run is over: leave a straight road behind for the next one
    texture().update(Image.create(N, 1, false, FORMAT))
