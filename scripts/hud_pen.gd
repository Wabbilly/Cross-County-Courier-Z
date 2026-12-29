class_name HudPen
extends RefCounted
# Draws shapes into one mesh, to be kept and shown again (batch B14, Dec 29). A Control that draws stroke by stroke hands every stroke to the graphics chip anew in every picture: the dash was
# 280 draw calls of a run that way, more than half of them all, with hundreds of buffers made and thrown away again, 60 times a second, however quiet the road. Now each piece of it is made once for everything it can show.
# The shapes are the ones Godot 4.6 draws (draw_circle, draw_arc, draw_polyline, draw_line with smooth edges, draw_colored_polygon, draw_rect and StyleBoxFlat), so nothing looks different.

const SOFT := 1.25               # how far a smooth edge fades out (Godot's FEATHER_SIZE)

static var fine := 1.0           # and that of a rounded box: one pixel of the screen
static var made := 0             # how many pieces there were to make so far (the trip test looks at it)
static var _rounds := {}         # corners -> that many on a circle, and the first one again

var pts := PackedVector2Array()
var cols := PackedColorArray()
var idx := PackedInt32Array()
var at := Transform2D.IDENTITY

# What follows stands here, turned by so much and so much larger: what draw_set_transform() does.
func place(pos := Vector2.ZERO, turn := 0.0, k := 1.0) -> void: at = Transform2D(turn, Vector2(k, k), 0.0, pos)

static func _round(n: int) -> PackedVector2Array:
    if not _rounds.has(n):
        var p := PackedVector2Array()
        for i in range(n + 1): p.append(Vector2.from_angle(TAU * i / n))
        _rounds[n] = p
    return _rounds[n]

func _put(p: PackedVector2Array, col: Color) -> int:      # corners of one colour. Returns the number of the first
    var n := pts.size()
    pts.append_array(at * p)
    var c := PackedColorArray()
    c.resize(p.size())
    c.fill(col)
    cols.append_array(c)
    return n

# Two lines of as many corners each, and what lies between them. round = back to the first ones too.
func _between(a: int, b: int, n: int, closed := false) -> void:
    var w := idx.size()
    idx.resize(w + (n if closed else n - 1) * 6)
    for i in range(n if closed else n - 1):
        var next := i + 1 if i < n - 1 else 0
        idx[w] = a + i
        idx[w + 1] = b + i
        idx[w + 2] = b + next
        idx[w + 3] = a + i
        idx[w + 4] = b + next
        idx[w + 5] = a + next
        w += 6

func disc(c: Vector2, r: float, col: Color, soft := true) -> void:
    var k := 64 if r > 6.0 else 32
    var u := _round(k)
    var mid := _put(PackedVector2Array([c]), col)
    var edge := _put(Transform2D(0.0, Vector2(r, r), 0.0, c) * u, col)
    var w := idx.size()
    idx.resize(w + k * 3)
    for i in range(k):
        idx[w] = mid
        idx[w + 1] = edge + i
        idx[w + 2] = edge + i + 1
        w += 3
    if soft: _between(edge, _put(Transform2D(0.0, Vector2(r + SOFT, r + SOFT), 0.0, c) * u, Color(col, 0.0)), k + 1)

func arc(c: Vector2, r: float, from: float, to: float, n: int, col: Color, wide: float, soft := true) -> void:
    var p := PackedVector2Array()
    p.resize(n)
    var step := clampf(to - from, -TAU, TAU) / (n - 1.0)
    for i in range(n): p[i] = c + Vector2.from_angle(from + step * i) * r
    lines(p, col, wide, soft)

func fill(p: PackedVector2Array, col: Color) -> void:      # hard edges, any shape without holes
    var n := _put(p, col)
    var tris := Geometry2D.triangulate_polygon(p)
    var w := idx.size()
    idx.resize(w + tris.size())
    for i in range(tris.size()): idx[w + i] = n + tris[i]

func rect(r: Rect2, col: Color) -> void:
    var n := _put(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]), col)
    _between(n, n + 2, 2)

func frame(r: Rect2, col: Color, wide: float) -> void:      # its outline
    lines(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]), col, wide, false)

func line(a: Vector2, b: Vector2, col: Color, wide: float, soft := true) -> void: lines(PackedVector2Array([a, b]), col, wide, soft)

# A line round corners. It closes when it ends where it began.
func lines(p: PackedVector2Array, col: Color, wide: float, soft := true) -> void:
    var n := p.size()
    if n < 2: return
    var first := Vector2.ZERO
    var last := Vector2.ZERO
    for i in range(1, n):
        first = (p[i] - p[i - 1]).normalized()
        if not first.is_zero_approx(): break
    for i in range(n - 1, 0, -1):
        last = (p[i] - p[i - 1]).normalized()
        if not last.is_zero_approx(): break
    var closed := p[0].is_equal_approx(p[n - 1])
    var off := PackedVector2Array()      # which way its edge lies at each corner
    off.resize(n)
    var was := last if closed else first
    for i in range(n):
        var dir := was
        if i < n - 1:
            dir = (p[i + 1] - p[i]).normalized()
            if dir.is_zero_approx(): dir = was
        elif closed: dir = first
        off[i] = _corner(dir, was)
        was = dir
    var h := wide * 0.5
    var f := SOFT * minf(wide, 1.0)
    var side := [PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]      # clear, the line's left edge, its right one, clear
    var k := 0
    for d: float in [h + f, h, -h, -h - f]:
        var q: PackedVector2Array = side[k]
        q.resize(n)
        for i in range(n): q[i] = p[i] + off[i] * d
        side[k] = q
        k += 1
    var a := _put(side[1], col)
    var b := _put(side[2], col)
    _between(a, b, n)
    if not soft: return
    var clear := Color(col, 0.0)
    var la := _put(side[0], clear)
    var lb := _put(side[3], clear)
    _between(a, la, n)
    _between(b, lb, n)
    if closed: return
    for end in [[0, first * -f, off[0] * f], [n - 1, last * f, off[n - 1] * f]]:      # both its ends fade out as well
        var i: int = end[0]
        var out: Vector2 = end[1]
        var o := _put(PackedVector2Array([side[1][i] + out, side[2][i] + out, side[1][i] + out + end[2], side[2][i] + out - end[2]]), clear)
        idx.append_array([a + i, b + i, o + 1, a + i, o + 1, o, a + i, o, o + 2, a + i, o + 2, la + i, b + i, o + 1, o + 3, b + i, o + 3, lb + i])

static func _corner(dir: Vector2, was: Vector2) -> Vector2:
    var half := (was - dir).normalized()
    var s := half.cross(was)      # (the sine of the angle between them)
    if is_zero_approx(s) or dir.is_equal_approx(was): return dir.orthogonal()
    return half * clampf(1.0 / s, -3.0, 3.0)

# A rounded box, as a StyleBoxFlat draws it: radii clockwise from the top left corner. wide = only its rim.
func box(r: Rect2, radii: Array, col: Color, wide := 0.0) -> void:
    var clear := Color(col, 0.0)
    var h := fine * 0.5
    var more := fine if wide > 0.0 else 0.0
    var edge := _put(_box(r, radii, -h, more), col)
    var out := _put(_box(r, radii, h, more), clear)
    _between(edge, out, 36, true)
    if wide > 0.0:
        var inner := _put(_box(r, radii, h - wide, more), col)
        _between(edge, inner, 36, true)
        _between(inner, _put(_box(r, radii, -h - wide, more), clear), 36, true)
        return
    for i in range(1, 35): idx.append_array([edge, edge + i, edge + i + 1])

static func _box(r: Rect2, radii: Array, by: float, more: float) -> PackedVector2Array:
    var b := r.grow(by)
    var out := PackedVector2Array()
    var u := _round(32)
    for k in range(4):
        var c := maxf(0.0, float(radii[k]) + by + more)
        var mid := Vector2(b.position.x + c if k in [0, 3] else b.end.x - c, b.position.y + c if k < 2 else b.end.y - c)
        for i in range(9): out.append(mid + u[(16 + k * 8 + i) % 32] * c)
    return out

# The same by the names that a CanvasItem has for them, so that UI.icon() can draw with a pen too.
func draw_circle(c: Vector2, r: float, col: Color, _filled := true, _wide := -1.0, soft := false) -> void: disc(c, r, col, soft)
func draw_arc(c: Vector2, r: float, from: float, to: float, n: int, col: Color, wide := 1.0, soft := false) -> void: arc(c, r, from, to, n, col, wide, soft)
func draw_line(a: Vector2, b: Vector2, col: Color, wide := 1.0, soft := false) -> void: line(a, b, col, wide, soft)
func draw_polyline(p: PackedVector2Array, col: Color, wide := 1.0, soft := false) -> void: lines(p, col, wide, soft)
func draw_colored_polygon(p: PackedVector2Array, col: Color) -> void: fill(p, col)
func draw_rect(r: Rect2, col: Color, filled := true, wide := 1.0, _soft := false) -> void:
    if filled: rect(r, col)
    else: frame(r, col, wide)

func done() -> ArrayMesh:
    made += 1
    var m := ArrayMesh.new()
    if idx.is_empty(): return m
    var all := []
    all.resize(Mesh.ARRAY_MAX)
    all[Mesh.ARRAY_VERTEX] = pts
    all[Mesh.ARRAY_COLOR] = cols
    all[Mesh.ARRAY_INDEX] = idx
    m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
    return m
