class_name SignKit
extends RefCounted
# Builds one road sign as one mesh: posts, panels, shields, arrows and the lettering itself, all with their colours in the vertices, so a
# sign is one draw call whatever is on it. Layouts follow the US standard (MUTCD): Highway Gothic lettering (the Overpass font), white on
# green for guide signs, blue for services and welcomes, yellow for EXIT ONLY, black on white for speed limits.
# Colours and letter sizes are in Game.CFG.signs. scripts/run_signs.gd decides which sign says what.

const FONT_PX := 48
const CAP := 0.7                     # a capital letter is about this share of the font size

static var _glyphs := {}             # text -> [triangles in metres for a 1 m capital, width], kept between signs

var C: Dictionary = Game.CFG.signs
var st := SurfaceTool.new()
var font: Font
var heavy: Font
var rng := RandomNumberGenerator.new()
var said := []                       # everything lettered on this sign, for the tests
var clean := false                   # somebody looks after this one: no grime, stains or bullet holes (the signs of a depot)

func _init(f: Font, h: Font, salt := 0) -> void:
    font = f
    heavy = h
    rng.seed = hash("sign %d" % salt)
    st.begin(Mesh.PRIMITIVE_TRIANGLES)

var low := INF        # the lower edge of its lowest panel, before the lift
var lift := 0.0      # how much higher the whole sign hangs (overhead signs: set by truss)
func done() -> ArrayMesh:
    var mesh := st.commit()
    if lift != 0.0:
        var up := SurfaceTool.new()
        up.append_from(mesh, 0, Transform3D(Basis.IDENTITY, Vector3(0, lift, 0)))
        mesh = up.commit()
    mesh.surface_set_material(0, RunShapes.material())
    return mesh

func color(key: String) -> Color: return Color(String(C.colors.get(key, key)))
func tall(key: String) -> float: return float(C.letters[key])

# ---------- plain parts
func box(at: Vector3, size: Vector3, key: String, turn := 0.0) -> void:
    RunShapes._box(st, Transform3D(Basis(Vector3.BACK, deg_to_rad(turn)), at), size, color(key))

func plate(outline: PackedVector2Array, z: float, c: Color, deep := 0.0) -> void:      # a flat shape facing the traffic
    var cut := Geometry2D.triangulate_polygon(outline)
    for i in range(0, cut.size(), 3):
        var a := outline[cut[i]]
        var b := outline[cut[i + 1]]
        var d := outline[cut[i + 2]]
        if (b - a).cross(d - a) < 0.0:
            var swap := b
            b = d
            d = swap
        RunShapes._tri(st, Transform3D.IDENTITY, Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(d.x, d.y, z), c)
    if deep > 0.0:
        for i in range(outline.size()):
            var a := outline[i]
            var b := outline[(i + 1) % outline.size()]
            RunShapes._quad(st, Transform3D.IDENTITY, Vector3(b.x, b.y, z), Vector3(a.x, a.y, z), Vector3(a.x, a.y, z - deep), Vector3(b.x, b.y, z - deep), c.darkened(0.3))

static func round_rect(x: float, y: float, wide: float, high: float, r: float) -> PackedVector2Array:
    var out := PackedVector2Array()
    r = minf(r, minf(wide, high) * 0.45)
    for q in [[1, 1, 0.0], [-1, 1, 90.0], [-1, -1, 180.0], [1, -1, 270.0]]:
        var c := Vector2(x + float(q[0]) * (wide / 2.0 - r), y + float(q[1]) * (high / 2.0 - r))
        for k in range(4):
            out.append(c + Vector2.from_angle(deg_to_rad(float(q[2]) + k * 30.0)) * r)
    return out

# A sign face with the rounded corners and the contrasting edge real ones have, a little grimier toward the bottom, with a few stains and
# the odd bullet hole. Lettering goes at z + 0.12.
func face(x: float, y: float, wide: float, high: float, key: String, edge := "border", z := 0.1) -> void:
    low = minf(low, y - high / 2.0)
    var b := float(C.border)
    var r := float(C.corner)
    plate(round_rect(x, y, wide, high, r), z, color(edge), 0.12)
    var inner := round_rect(x, y, wide - b * 2.0, high - b * 2.0, r - b * 0.5)
    var base := color(key)
    var w: Dictionary = C.wear
    if clean:
        plate(inner, z + 0.05, base * float(C.clean))
        return
    var mid := Vector2(x, y)
    var shade := func(p: Vector2) -> Color: return base.lerp(Color(String(w.grime)), float(w.low) * (0.5 - (p.y - y) / high)) * (1.0 + 0.05 * (p.y - y) / high)
    for i in range(inner.size()):
        var p := inner[i]
        var q := inner[(i + 1) % inner.size()]
        for v in [[mid, base], [q, shade.call(q)], [p, shade.call(p)]]:
            st.set_normal(Vector3.BACK)
            st.set_color(v[1])
            st.add_vertex(Vector3(v[0].x, v[0].y, z + 0.05))
    var top := y + high / 2.0 - b
    for i in range(int(round(wide * high * float(w.stains)))):      # water runs down from the top edge
        var sx := x + rng.randf_range(-0.48, 0.48) * (wide - b * 3.0)
        var long := rng.randf_range(0.2, 0.75) * (high - b * 2.0)
        var thick := rng.randf_range(0.04, 0.12)
        plate(PackedVector2Array([Vector2(sx - thick, top), Vector2(sx - thick * 0.3, top - long), Vector2(sx + thick * 0.3, top - long), Vector2(sx + thick, top)]), z + 0.075, base.lerp(Color(String(w.rust)), rng.randf_range(0.12, 0.3)))
    if rng.randf() < float(w.shot):
        for i in range(rng.randi_range(1, 4)):
            var at := Vector2(x + rng.randf_range(-0.44, 0.44) * wide, y + rng.randf_range(-0.4, 0.4) * high)
            for k in [[0.11, Color(String(w.rust)), 0.085], [0.05, Color(0.02, 0.02, 0.02), 0.095]]:
                var ring := PackedVector2Array()
                for j in range(6): ring.append(at + Vector2.from_angle(TAU * j / 6.0) * float(k[0]))
                plate(ring, z + float(k[2]), k[1])

# ---------- lettering
func _shape(text: String, f: Font) -> Array:
    var key := "%s|%s" % [text, f.resource_path]
    if not _glyphs.has(key):
        var tm := TextMesh.new()
        tm.text = text
        tm.font = f
        tm.font_size = FONT_PX
        tm.depth = 0.0
        tm.curve_step = 3.0
        tm.pixel_size = 1.0 / (FONT_PX * CAP)
        var tris := PackedVector3Array()
        if tm.get_surface_count() > 0:
            var a := tm.surface_get_arrays(0)
            var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
            var ix = a[Mesh.ARRAY_INDEX]
            if ix != null and not ix.is_empty():
                for i in ix: tris.append(v[i])
            else: tris = v
        var lo := INF
        var hi := -INF
        for v in tris:
            lo = minf(lo, v.x)
            hi = maxf(hi, v.x)
        _glyphs[key] = [tris, maxf(0.0, hi - lo), (lo + hi) / 2.0 if hi > lo else 0.0]
        if text != "H": _glyphs[key].append(_shape("H", f)[3])      # where the middle of a capital is
        else:
            var foot := INF
            var head := -INF
            for v in tris:
                foot = minf(foot, v.y)
                head = maxf(head, v.y)
            _glyphs[key].append((foot + head) / 2.0 if head > foot else 0.0)
    return _glyphs[key]

# One line of lettering: capitals "high" metres tall, squeezed if needed to be no wider than "fit". align -1 = starts at x, 0 = centred, 1 = ends
# at x. y is the middle of the capitals. Returns how wide it came out.
func text(words: String, high: float, x: float, y: float, z: float, key := "text", fit := 0.0, bold := false, align := 0) -> float:
    if words == "": return 0.0
    said.append(words)
    var g := _shape(words, heavy if bold else font)
    var k := high
    if fit > 0.0 and float(g[1]) * k > fit: k = fit / float(g[1])
    var wide := float(g[1]) * k
    var shift := Vector3(x - float(g[2]) * k - align * wide / 2.0, y - float(g[3]) * k, z)
    var c := color(key)
    for v in g[0]:
        st.set_normal(Vector3.BACK)
        st.set_color(c)
        st.add_vertex(Vector3(v.x * k, v.y * k, 0.0) + shift)
    return wide

func arrow(x: float, y: float, z: float, size: float, degrees: float, key := "text") -> void:      # 0 = right, 45 = up to the right, -90 = straight down
    var out := PackedVector2Array()
    for p in [[0.5, 0.0], [0.02, 0.42], [-0.14, 0.26], [0.0, 0.11], [-0.5, 0.11], [-0.5, -0.11], [0.0, -0.11], [-0.14, -0.26], [0.02, -0.42]]:
        out.append(Vector2(x, y) + Vector2(float(p[0]), float(p[1])).rotated(deg_to_rad(degrees)) * size)
    out.reverse()
    plate(out, z, color(key))

# ---------- painted on by hand (note N25): words and crosses in strokes of a wide brush, planks nailed to a sign, scorch marks
static var _brush := {}
static func brush_font() -> Dictionary:
    if _brush.is_empty(): _brush = JSON.parse_string(FileAccess.get_file_as_string("res://data/brush_font.json"))
    return _brush

# words "high" metres tall round (x, y), squeezed to "fit"; tilt in degrees. The same letters as on the blockades (tools/scenery_pipeline/models_exits.py).
func brush(words: String, high: float, x: float, y: float, z: float, c: Color, fit := 0.0, thick := 0.17, tilt := 0.0) -> void:
    said.append(words)
    var f := brush_font()
    var gap := 0.2
    var wide := -gap
    for ch in words: wide += float(f[ch].w) + gap
    var k := high if fit <= 0.0 or wide * high <= fit else fit / wide
    var at := -wide / 2.0
    var turn := deg_to_rad(tilt)
    for ch in words:
        var up := rng.randf_range(-0.05, 0.05)
        var lean := rng.randf_range(-0.05, 0.05)
        for s in f[ch].s:
            for i in range(s.size() - 1):
                var a := Vector2(at + float(s[i][0]) + lean * float(s[i][1]), float(s[i][1]) - 0.5 + up)
                var b := Vector2(at + float(s[i + 1][0]) + lean * float(s[i + 1][1]), float(s[i + 1][1]) - 0.5 + up)
                var d := (b - a).normalized() * thick * 0.5
                var e := d.orthogonal()
                var h0 := rng.randf_range(0.82, 1.15)
                var h1 := rng.randf_range(0.82, 1.15)
                var q := PackedVector2Array([a - d * 0.7 - e * h0, b + d * 0.7 - e * h1, b + d * 0.7 + e * h1, a - d * 0.7 + e * h0])
                for n in range(4): q[n] = Vector2(x, y) + (q[n] * k).rotated(turn)
                plate(q, z, c * rng.randf_range(0.92, 1.05))
            if rng.randf() < 0.4:      # it ran
                var low: Vector2 = Vector2(at + float(s[-1][0]), float(s[-1][1]) - 0.5 + up) if float(s[-1][1]) < float(s[0][1]) else Vector2(at + float(s[0][0]), float(s[0][1]) - 0.5 + up)
                var l := rng.randf_range(0.15, 0.4)
                var drip := PackedVector2Array([low + Vector2(-0.02, -l), low + Vector2(0.02, -l), low + Vector2(0.05, 0), low + Vector2(-0.05, 0)])
                for n in range(4): drip[n] = Vector2(x, y) + (drip[n] * k).rotated(turn)
                plate(drip, z, c * 0.94)
        at += float(f[ch].w) + gap

func planks(x: float, y: float, wide: float, high: float, z: float, c: Color, tilt := 0.0, n := 2) -> void:      # boards nailed side by side
    for i in range(n):
        var h := high / n
        var w := wide * rng.randf_range(0.94, 1.04)
        var mid := Vector2(rng.randf_range(-0.08, 0.08), (i + 0.5 - n / 2.0) * h)
        var q := PackedVector2Array([mid + Vector2(w, h * 0.95) / 2.0, mid + Vector2(-w, h * 0.95) / 2.0, mid - Vector2(w, h * 0.95) / 2.0, mid + Vector2(w, -h * 0.95) / 2.0])
        for k in range(q.size()): q[k] = Vector2(x, y) + q[k].rotated(deg_to_rad(tilt + rng.randf_range(-0.6, 0.6)))
        plate(q, z, c * rng.randf_range(0.84, 1.06), 0.07)
    for sx in [-0.4, 0.4]:      # nails
        for i in range(n):
            var at := Vector2(x, y) + Vector2(sx * wide, (i + 0.5 - n / 2.0) * high / n).rotated(deg_to_rad(tilt))
            plate(round_rect(at.x, at.y, 0.09, 0.09, 0.04), z + 0.01, Color("2b2622"))

func scorch(x: float, y: float, wide: float, high: float, z: float, from_right: bool) -> void:      # fire licked up one corner of the face
    var side := 1.0 if from_right else -1.0
    for k in [[1.0, Color("2a241d"), 0.0], [0.72, Color("14110f"), 0.004]]:
        var edge := PackedVector2Array([Vector2(x + side * wide / 2.0, y - high / 2.0)])
        var n := 9
        for i in range(n + 1):
            var f := float(i) / n
            var reach: float = k[0] * (0.82 + 0.3 * (i % 2)) * rng.randf_range(0.85, 1.1)
            edge.append(Vector2(clampf(x + side * (wide / 2.0 - wide * 0.62 * reach * cos(f * PI / 2.0)), x - wide / 2.0, x + wide / 2.0), clampf(y - high / 2.0 + high * 1.05 * reach * sin(f * PI / 2.0), y - high / 2.0, y + high / 2.0)))
        if Geometry2D.is_polygon_clockwise(edge): edge.reverse()
        plate(edge, z + float(k[2]), k[1])

func part() -> SignKit:      # a piece of this sign built apart, to be put on turned (see join)
    var p := SignKit.new(font, heavy, rng.randi() % 100000)
    p.clean = clean
    return p

func join(p: SignKit, at: Vector2, degrees: float, yaw := 0.0) -> void:      # turned round the point "at"
    var pin := Vector3(at.x, at.y, 0)
    st.append_from(p.st.commit(), 0, Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.BACK, deg_to_rad(degrees)), pin) * Transform3D(Basis.IDENTITY, -pin))
    said.append_array(p.said)
    low = minf(low, p.low)

# ---------- route shields: lookalikes of the real ones, drawn for this game. (x, y) is the middle, k = 1 makes one 3 m tall. To change how a
# kind of shield looks everywhere, change its one function here.
func shield(hwy: String, x: float, y: float, k: float, z: float) -> void:
    var h := hwy.strip_edges().to_upper()
    var n := h.get_slice("-", h.get_slice_count("-") - 1)
    if h.begins_with("I-"): _interstate(n, x, y, k, z)
    elif h.begins_with("US-"): _us_route(n, x, y, k, z)
    elif h == "NJ TURNPIKE": _nj_turnpike(x, y, k, z)
    elif h == "GARDEN STATE PARKWAY": _parkway(x, y, k, z)
    elif h == "AC EXPRESSWAY": _expressway(x, y, k, z)
    elif h.contains("TURNPIKE"): _turnpike(x, y, k, z)
    else: _state_route(n, x, y, k, z)

static func _spot(points: Array, x: float, y: float, kx: float, ky: float) -> PackedVector2Array:      # half an outline from top to bottom, mirrored
    var out := PackedVector2Array()
    for p in points: out.append(Vector2(x + float(p[0]) * kx, y + float(p[1]) * ky))
    for i in range(points.size() - 1, -1, -1):
        if absf(float(points[i][0])) > 0.001: out.append(Vector2(x - float(points[i][0]) * kx, y + float(points[i][1]) * ky))
    if Geometry2D.is_polygon_clockwise(out): out.reverse()
    return out

# Interstate: red crown, blue field, white edge and number. Our own outline and proportions, and nothing written in the crown (Billy, Dec 16).
const INTERSTATE := [[0.0, 1.34], [0.3, 1.22], [0.68, 1.18], [1.04, 1.38], [1.3, 0.98], [1.44, 0.42], [1.42, -0.1], [1.22, -0.6], [0.86, -1.02], [0.42, -1.34], [0.0, -1.54]]
func _interstate(n: String, x: float, y: float, k: float, z: float) -> void:
    var wide := k * (1.0 if n.length() <= 2 else 1.24)
    var rim := _spot(INTERSTATE, x, y, wide, k)
    plate(rim, z, color("shield_white"), 0.06)
    var inner := _spot(INTERSTATE, x, y, wide * 0.915, k * 0.915)
    var split := y + 0.62 * k
    for part in [["shield_red", split + 0.05 * k, y + 3.0 * k], ["shield_blue", y - 3.0 * k, split - 0.05 * k]]:
        var band := PackedVector2Array([Vector2(x - 4.0 * k, part[1]), Vector2(x + 4.0 * k, part[1]), Vector2(x + 4.0 * k, part[2]), Vector2(x - 4.0 * k, part[2])])
        for piece in Geometry2D.intersect_polygons(inner, band): plate(piece, z + 0.04, color(part[0]))
    text(n, tall("shield") * 0.95 * k, x, y - 0.22 * k, z + 0.08, "text", 1.85 * wide, true)

# US route: the black square with the white six-pointed shield.
const US_ROUTE := [[0.0, 1.14], [0.3, 1.2], [0.62, 1.14], [0.88, 1.0], [1.08, 1.16], [1.34, 0.9], [1.2, 0.62], [1.17, 0.3], [1.26, -0.06], [1.28, -0.4], [1.12, -0.74], [0.8, -0.96], [0.4, -1.06], [0.16, -1.16], [0.0, -1.3]]
func _us_route(n: String, x: float, y: float, k: float, z: float) -> void:
    var wide := k * (1.0 if n.length() <= 2 else 1.22)
    plate(round_rect(x, y, 3.0 * wide, 3.0 * k, 0.2 * k), z, color("black"), 0.06)
    plate(_spot(US_ROUTE, x, y, wide, k), z + 0.04, color("white"))
    text(n, tall("shield") * 1.05 * k, x, y - 0.02 * k, z + 0.08, "text_dark", 1.95 * wide, true)

# A state route: the plain white circle on black that several states use.
func _state_route(n: String, x: float, y: float, k: float, z: float) -> void:
    plate(round_rect(x, y, 3.0 * k, 3.0 * k, 0.2 * k), z, color("black"), 0.06)
    var ring := PackedVector2Array()
    for i in range(20): ring.append(Vector2(x, y) + Vector2(cos(TAU * i / 20.0) * 1.38 * k, sin(TAU * i / 20.0) * 1.2 * k))
    plate(ring, z + 0.04, color("white"))
    text(n, tall("shield") * 0.95 * k, x, y, z + 0.08, "text_dark", 2.1 * k, true)

# The Florida Turnpike: a green plate with a pointed foot, an orange sun over its road.
func _turnpike(x: float, y: float, k: float, z: float) -> void:
    var shape := [[0.0, 1.45], [1.0, 1.45], [1.34, 1.12], [1.34, -0.45], [0.0, -1.5]]
    plate(_spot(shape, x, y, k, k), z, color("white"), 0.06)
    plate(_spot(shape, x, y, 0.9 * k, 0.9 * k), z + 0.04, color("turnpike"))
    var sun := PackedVector2Array()
    for i in range(13): sun.append(Vector2(x, y - 0.42 * k) + Vector2.from_angle(PI * i / 12.0) * 0.62 * k)
    plate(sun, z + 0.07, color("sun"))
    plate(PackedVector2Array([Vector2(x - 0.5 * k, y - 0.97 * k), Vector2(x + 0.5 * k, y - 0.97 * k), Vector2(x + 0.12 * k, y - 0.42 * k), Vector2(x - 0.12 * k, y - 0.42 * k)]), z + 0.07, color("white"))
    text("FLORIDA'S", 0.34 * k, x, y + 1.0 * k, z + 0.08, "text", 2.1 * k)
    text("TURNPIKE", 0.46 * k, x, y + 0.48 * k, z + 0.08, "text", 2.2 * k, true)

# The three toll roads of New Jersey have badges of our own, on purpose not lookalikes (note N62): the owner of the real Parkway has gone to court over one.
# The real ones are a green and white plate with a monogram, a round green and yellow one with a map of the state, and a round blue one with a red flag.
# Keep ours clear of that: other colours, no circle, no monogram, no map, no flag.
static func toll(hwy: String) -> bool: return hwy.to_upper() in ["NJ TURNPIKE", "GARDEN STATE PARKWAY", "AC EXPRESSWAY"]      # (a yellow TOLL plate hangs under these)

static func _cut(points: Array, x: float, y: float, k: float) -> PackedVector2Array:      # a whole outline, corner by corner
    var out := PackedVector2Array()
    for p in points: out.append(Vector2(x + float(p[0]) * k, y + float(p[1]) * k))
    if Geometry2D.is_polygon_clockwise(out): out.reverse()
    return out

# The New Jersey Turnpike: the ticket it hands out, a bite out of every corner, with the road running to the horizon.
func _nj_turnpike(x: float, y: float, k: float, z: float) -> void:
    var ticket := func(wide: float, high: float, bite: float) -> PackedVector2Array:
        var out := []
        for c in [[1, 1, 270.0], [-1, 1, 360.0], [-1, -1, 90.0], [1, -1, 180.0]]:      # round the corners against the clock, each bitten out inwards
            for i in range(5):
                var a := deg_to_rad(float(c[2]) - 22.5 * i)
                out.append([c[0] * wide + cos(a) * bite, c[1] * high + sin(a) * bite])
        return _cut(out, x, y, k)
    plate(ticket.call(1.74, 1.46, 0.36), z, color("black"), 0.06)
    var paper: PackedVector2Array = ticket.call(1.66, 1.38, 0.4)
    plate(paper, z + 0.04, color("ticket"))
    for ink in Geometry2D.intersect_polygons(paper, _cut([[-2, -2], [2, -2], [2, -0.44], [-2, -0.44]], x, y, k)): plate(ink, z + 0.07, color("black"))
    plate(_cut([[-1.12, -0.45], [1.12, -0.45], [0.13, 0.66], [-0.13, 0.66]], x, y, k), z + 0.07, color("black"))
    for q in [[-0.4, -0.12, 0.085, 0.066], [0.03, 0.22, 0.056, 0.044], [0.34, 0.47, 0.036, 0.027]]: plate(_cut([[-q[2], q[0]], [q[2], q[0]], [q[3], q[1]], [-q[3], q[1]]], x, y, k), z + 0.1, color("amber"))
    text("NEW JERSEY", 0.36 * k, x, y + 0.98 * k, z + 0.1, "text_dark", 2.3 * k, true)
    text("TURNPIKE", 0.58 * k, x, y - 0.88 * k, z + 0.1, "text", 3.0 * k, true)

# The Garden State Parkway: a brown gabled board as at the gate of a park, and a pitch pine.
func _parkway(x: float, y: float, k: float, z: float) -> void:
    plate(_cut([[0, 1.62], [1.7, 0.74], [1.7, -1.42], [-1.7, -1.42], [-1.7, 0.74]], x, y, k), z, color("ticket"), 0.06)
    plate(_cut([[0, 1.48], [1.58, 0.665], [1.58, -1.3], [-1.58, -1.3], [-1.58, 0.665]], x, y, k), z + 0.04, color("park"))
    plate(_cut([[-0.1, -0.2], [0.1, -0.2], [0.08, 0.3], [-0.08, 0.3]], x, y, k), z + 0.07, color("ticket"))
    for q in [[0.06, 0.78, 0.5], [0.4, 0.62, 0.48], [0.74, 0.44, 0.48]]: plate(_cut([[-q[1], q[0]], [q[1], q[0]], [0, q[0] + q[2]]], x, y, k), z + 0.07, color("ticket"))
    text("GARDEN STATE", 0.3 * k, x, y - 0.46 * k, z + 0.1, "text", 2.8 * k, true)
    text("PARKWAY", 0.62 * k, x, y - 0.96 * k, z + 0.1, "text", 2.86 * k, true)

# The Atlantic City Expressway: the sun coming up out of the sea.
func _expressway(x: float, y: float, k: float, z: float) -> void:
    var dome := func(r: float, foot: float) -> PackedVector2Array:
        var out := [[r, foot]]
        for i in range(19): out.append([cos(PI * i / 18.0) * r, -0.3 + sin(PI * i / 18.0) * r])
        out.append([-r, foot])
        return _cut(out, x, y, k)
    plate(dome.call(1.74, -1.42), z, color("ticket"), 0.06)
    var inner: PackedVector2Array = dome.call(1.62, -1.3)
    plate(inner, z + 0.04, color("sunrise"))
    for w in [[-0.14, "ticket", 0.06], [-0.27, "sea", 0.08]]:      # a white crest, and the sea under it
        var wave := [[2, -2]]
        for i in range(25): wave.append([1.8 - 3.6 * i / 24.0, float(w[0]) + 0.075 * cos(i * PI / 3.0)])
        wave.append([-2, -2])
        for piece in Geometry2D.intersect_polygons(inner, _cut(wave, x, y, k)): plate(piece, z + float(w[2]), color(w[1]))
    text("AC", 0.96 * k, x, y + 0.55 * k, z + 0.1, "text_dark", 1.8 * k, true)
    text("EXPRESSWAY", 0.5 * k, x, y - 0.83 * k, z + 0.11, "text", 2.94 * k, true)

# ---------- what they hang on
func post(x: float, top: float, thick := 0.24) -> void:
    box(Vector3(x, top / 2.0 - 0.3, -0.12), Vector3(thick, top + 0.6, thick), "post")      # (a little into the ground: the road may rise there)

# A truss over the road from post to post (or from one post reaching out to x1): two chords, braces, and a walkway under the panels.
func truss(x0: float, x1: float, top: float, both := true) -> void:
    lift = float(C.lift)
    var mid := (x0 + x1) / 2.0
    var wide := absf(x1 - x0)
    for x in ([x0, x1] if both else [x0]):
        box(Vector3(x, (top - lift) / 2.0 - 0.3, -0.45), Vector3(0.42, top + lift + 0.6, 0.42), "post")
    for y in [top - 0.15, top - 1.15]:
        for z in [-0.28, -0.82]: box(Vector3(mid, y, z), Vector3(wide, 0.14, 0.14), "post")
    var n := maxi(2, int(round(wide / 2.2)))
    for i in range(n):
        var a := minf(x0, x1) + wide * (i + 0.5) / n
        box(Vector3(a, top - 0.65, -0.28), Vector3(0.09, 1.35, 0.09), "post", 48.0 if i % 2 == 0 else -48.0)
