class_name RunHudRocket
extends RefCounted
# The rocket's button on the dash (note N57; Billy, Dec 27: "short cap 7"): a cap on FIRE's shoulder, in the gap between the screen's edge, NOS and FIRE. A lamp over it for
# every shot the rack holds. It fills from below while it reloads, and its rim glows while a shot would hit something worth it (scripts/run_rockets.gd, hot()).
# Until a launcher is bought there is an empty socket, as NOS has, and the places of all the buttons stay the same.
# It is made of a few meshes that are worked out once and kept, not drawn stroke by stroke in every frame: 4 draw calls (6 with the rim aglow) where it would be 40.

const BAND := [47.5, 83.5]      # round FIRE's middle: from here to there
const ARC := [200.0, 300.0]     # degrees
const EDGE := 5.5               # how far it keeps from the screen's edge
const LAMPS := [87.2, 241.5, 282.0]      # the shots' lamps: how far from FIRE's middle, from and to, degrees
const SIGN := Vector2(-16.0, -60.5)      # the middle of its sign, from FIRE's
const FEATHER := 0.42           # its edges are this soft, so they need no smoothing

var hud: RunHud
var shapes := {}                # how much smaller -> the cap's outline
var kept := {}                  # what it shows -> its mesh
var fits := Vector2.INF         # the screen they were made for

func _init(h: RunHud) -> void: hud = h

func _fresh() -> void:
    var now := Vector2(hud.size.x, hud._bot())
    if now == fits: return
    fits = now
    shapes = {}
    kept = {}

# A touch counts a little inside the cap you see, so nobody fires one without meaning to; FIRE wins its own disc.
func hit(p: Vector2) -> bool:
    if hud.run.guide.on and not hud.run.rockets.has(): return false
    return p.distance_to(hud._c_fire()) > 48.0 and Geometry2D.is_point_in_polygon(p, shape(float(Game.CFG.rockets.inset)))

# The cap's outline, this much smaller all round (less than nothing = larger).
func shape(less: float) -> PackedVector2Array:
    _fresh()
    if not shapes.has(less): shapes[less] = _cut(less)
    return shapes[less]

func _cut(less: float) -> PackedVector2Array:
    var c := hud._c_fire()
    var poly := PackedVector2Array()
    for i in range(33): poly.append(c + Vector2.from_angle(deg_to_rad(lerpf(ARC[0], ARC[1], i / 32.0))) * float(BAND[1]))
    for i in range(33): poly.append(c + Vector2.from_angle(deg_to_rad(lerpf(ARC[1], ARC[0], i / 32.0))) * float(BAND[0]))
    poly = _biggest(Geometry2D.intersect_polygons(poly, PackedVector2Array([Vector2(EDGE, c.y - 200), Vector2(300, c.y - 200), Vector2(300, c.y + 80), Vector2(EDGE, c.y + 80)])), poly)
    for cut in [[hud._c_nos(), 36.0], [hud._c_swap(), 31.0]]:      # three clear of the rings beside it
        var disc := PackedVector2Array(range(40).map(func(i): return cut[0] + Vector2.from_angle(TAU * i / 40.0) * cut[1]))
        poly = _biggest(Geometry2D.clip_polygons(poly, disc), poly)
    for step in [-6.0, 6.0 - less]: poly = _biggest(Geometry2D.offset_polygon(poly, step, Geometry2D.JOIN_ROUND), poly)      # round corners
    return poly

func _biggest(bits: Array, other: PackedVector2Array) -> PackedVector2Array:
    bits.sort_custom(func(a, b): return absf(_area(a)) > absf(_area(b)))
    return other if bits.is_empty() else bits[0]

static func _area(p: PackedVector2Array) -> float:
    var a := 0.0
    for i in range(p.size()): a += p[i].cross(p[(i + 1) % p.size()])
    return a * 0.5

# ---------- drawn
func draw() -> void:
    _fresh()
    var R: RunRockets = hud.run.rockets
    if not R.has():
        hud.draw_mesh(_once("socket", _socket), null)
        return
    var left := R.shots()
    var wait := R.reload_share()
    var hot := R.hot()
    var none := left <= 0
    var off := none or R.locked()
    var held: bool = hud.down.get("rocket", false)
    var beat := absf(sin(hud.t * 6.0))
    if hot: hud.draw_mesh(_once("glow", _glow), null, Transform2D.IDENTITY, Color(1, 1, 1, 0.72 + 0.28 * beat))
    hud.draw_mesh(_once(["under", held], _under.bind(held)), null)
    hud.draw_mesh(_once("rim", _rim), null, Transform2D.IDENTITY, RunHud.ROUND.lerp(Color.WHITE, 0.35 * beat) if hot else hud._dim(RunHud.BEZEL, 0.55 if off else 1.0))
    var what := [Game.fitted("rocket"), left, Game.rack(), held, hot, off, wait > 0.0]
    hud.draw_mesh(_once(what, _face.bind(what)), null)
    if wait > 0.0 and not none:      # what is left of the reload
        var step := int(ceil(wait * 40.0))
        hud.draw_mesh(_once(["wait", step, held], _shade.bind(step / 40.0, held)), null)
    var two := int(Game.part("rocket").tubes) == 2
    hud._text(middle() + Vector2(9.1 if not two else 11.2, 7.6), str(left), 21, Color(RunHud.RED.lightened(0.3)) if none else Color(RunHud.ROUND, 0.6 if wait > 0.0 or off else 1.0), 1)

func middle() -> Vector2: return hud._c_fire() + SIGN

func _once(what, make: Callable) -> ArrayMesh:
    if not kept.has(what):
        if kept.size() > 160: kept = {}
        var ink := Ink.new()
        make.call(ink)
        kept[what] = ink.done()
    return kept[what]

func _socket(ink: Ink) -> void:
    ink.fill(shape(1.0), Color(0.07, 0.07, 0.075, 0.55))
    var line := shape(1.0)
    var gone := 0.0
    var dash := PackedVector2Array()
    for i in range(line.size()):
        var a := line[i]
        var b := line[(i + 1) % line.size()]
        var n := maxi(1, int(ceil(a.distance_to(b) / 1.2)))
        for k in range(n):
            if fmod(gone, 9.4) < 5.2: dash.append(a.lerp(b, float(k) / n))
            elif dash.size() > 1:
                ink.stroke(dash, 2.0, Color("55585d"))
                dash = PackedVector2Array()
            gone += a.distance_to(b) / n
    if dash.size() > 1: ink.stroke(dash, 2.0, Color("55585d"))

func _glow(ink: Ink) -> void:
    for i in range(4): ink.stroke(shape(-2.0 - i * 1.6), 2.2, Color(RunHud.ROUND, 0.62 - i * 0.14), true)

func _under(ink: Ink, held: bool) -> void:
    ink.fill(PackedVector2Array(Array(shape(-0.5)).map(func(q): return q + Vector2(0, 1.0 if held else 3.0))), Color(0, 0, 0, 0.42))
    ink.fill(shape(-1.5), Color(0.055, 0.055, 0.063, 0.6))

func _rim(ink: Ink) -> void: ink.fill(shape(0.0), Color.WHITE)

func _face(ink: Ink, what: Array) -> void:
    var left: int = what[1]
    var rack: int = what[2]
    var held: bool = what[3]
    var hot: bool = what[4]
    var off: bool = what[5]
    var waits: bool = what[6]
    ink.fill(shape(2.6), Color(0, 0, 0, 0.55))
    var olive := RunHud.CAP_OLIVE
    var col: Color = hud._dim(olive.darkened(0.22) if held else (olive.lightened(0.12) if hot else olive), 0.55 if off else 1.0)
    ink.fill(shape(5.0 if held else 3.8), col)
    ink.stroke(shape(5.0 if held else 3.8), 1.0, Color(col.lightened(0.1), 0.6), true)
    var p: Dictionary = Game.CFG.slots.rocket.parts[what[0]]
    var two := int(p.tubes) == 2
    var big: bool = p.big
    var pale := Color(RunHud.CREAM, 0.45 if off or waits else 1.0)
    for s in ([-1.0, 1.0] if two else [0.0]):
        _sign(ink, middle() + Vector2((-6.4 if not two else -7.2) + s * (5.0 if big else 4.3), -0.6), (1.11 if big else 1.0) * ((0.74 if big else 0.86) if two else 1.0), pale, big)
    for i in range(rack):
        var a := deg_to_rad(lerpf(LAMPS[1], LAMPS[2], float(i) / rack) + 1.2)
        var b := deg_to_rad(lerpf(LAMPS[1], LAMPS[2], float(i + 1) / rack) - 1.2)
        ink.stroke(PackedVector2Array(range(9).map(func(k): return hud._c_fire() + Vector2.from_angle(lerpf(a, b, k / 8.0)) * float(LAMPS[0]))), 3.0, Color(RunHud.ROUND, 0.62 if waits else 1.0) if i < left else Color(0.4, 0.4, 0.41, 0.7))

# A rocket standing up, thin or fat like the ones in the tubes.
func _sign(ink: Ink, c: Vector2, k: float, col: Color, big: bool) -> void:
    var w := 4.4 if big else 3.2
    var at := func(list: Array, flip := 1.0) -> PackedVector2Array: return PackedVector2Array(list.map(func(q): return c + Vector2(q[0] * flip, q[1]) * k))
    ink.fill(at.call([[0, -12.7], [w * 0.7, -9.2], [w + 0.2, -5.2], [w + 0.2, 7.2], [-w - 0.2, 7.2], [-w - 0.2, -5.2], [-w * 0.7, -9.2]]), col)
    for s in [1.0, -1.0]: ink.fill(at.call([[-w, 2.3], [-w, 8.4], [-w - 3.2, 10.7], [-w - 3.2, 5.8]], s), col)
    ink.stroke(at.call([[-w, -4.4], [w, -4.4]]), 1.5 * k, Color(RunHud.CAP_OLIVE.darkened(0.3), col.a))
    ink.fill(at.call([[-w * 0.6, 7.8], [w * 0.6, 7.8], [0, 12.8]]), Color(RunHud.ROUND, col.a))

func _shade(ink: Ink, share: float, held: bool) -> void:
    var face := shape(5.0 if held else 3.8)
    var box := Rect2(face[0], Vector2.ZERO)
    for q in face: box = box.expand(q)
    box = box.grow(1.0)
    var line := lerpf(box.position.y, box.end.y, share)
    for q in Geometry2D.intersect_polygons(face, PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), Vector2(box.end.x, line), Vector2(box.position.x, line)])): ink.fill(q, Color(0.02, 0.02, 0.02, 0.5))

# ---------- filled shapes and lines with soft edges, all in one mesh
class Ink extends RefCounted:
    var pts := PackedVector2Array()
    var cols := PackedColorArray()
    var idx := PackedInt32Array()

    func fill(poly: PackedVector2Array, col: Color) -> void:
        var tris := Geometry2D.triangulate_polygon(poly)
        if tris.is_empty(): return
        var n := poly.size()
        var out := 1.0 if RunHudRocket._area(poly) > 0.0 else -1.0
        var base := pts.size()
        for i in range(n):
            var t := (poly[(i + 1) % n] - poly[(i + n - 1) % n]).normalized()
            var side := Vector2(t.y, -t.x) * out
            pts.append(poly[i] - side * FEATHER)
            cols.append(col)
            pts.append(poly[i] + side * FEATHER)
            cols.append(Color(col, 0.0))
        for i in tris: idx.append(base + i * 2)
        for i in range(n): _quad(base + i * 2, base + (i + 1) % n * 2)

    func stroke(line: PackedVector2Array, wide: float, col: Color, closed := false) -> void:
        var n := line.size()
        var base := pts.size()
        for i in range(n):
            var a := line[(i + n - 1) % n] if closed else line[maxi(0, i - 1)]
            var b := line[(i + 1) % n] if closed else line[mini(n - 1, i + 1)]
            var t := (b - a).normalized()
            var side := Vector2(t.y, -t.x)
            for q in [[-wide * 0.5 - FEATHER, 0.0], [-wide * 0.5 + FEATHER, 1.0], [wide * 0.5 - FEATHER, 1.0], [wide * 0.5 + FEATHER, 0.0]]:
                pts.append(line[i] + side * float(q[0]))
                cols.append(Color(col, col.a * float(q[1])))
        for i in range(n if closed else n - 1):
            for k in range(3): _quad(base + i * 4 + k, base + (i + 1) % n * 4 + k)

    func _quad(a: int, b: int) -> void:      # between two corners and the ones after them
        for i in [a, a + 1, b + 1, a, b + 1, b]: idx.append(i)

    func done() -> ArrayMesh:
        var m := ArrayMesh.new()
        if idx.is_empty(): return m
        var all := []
        all.resize(Mesh.ARRAY_MAX)
        all[Mesh.ARRAY_VERTEX] = pts
        all[Mesh.ARRAY_COLOR] = cols
        all[Mesh.ARRAY_INDEX] = idx
        m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
        return m
