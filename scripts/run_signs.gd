class_name RunSigns
extends Node3D
# Road signs along a run, planned from Game.trip_track() before the car moves and stood up as it gets near:
#   shield    a route shield with the road's number under a heading plate, after the start and after each town. The
#             shield is an original outline in black on white, not the trademarked red and blue Interstate shield
#             (a road that is not a numbered interstate, like the Florida Turnpike, gets a plain marker instead)
#   speed     a speed limit sign, by the look of the country
#   mileage   a board over the driver's side listing what is ahead with the miles to each
#   marker    mile markers counting down to the next town, every CFG.signs.marker_every miles
#   exit      a real town between the map's towns, hung over the gun side (data/world.json, "exits")
#   welcome   "Welcome to <state>" over the road at a state line (data/world.json, "lines")
#   guide     the overhead sign before each town, with the depot called out on the last one
# The signs follow the real ones: Highway Gothic lettering (the Overpass font), white on green guide signs with a white
# edge, blue for services and welcomes, black on white for shields and speed limits, mixed-case place names.
# Each sign is one mesh (posts and panels, colours in the vertices) plus its lettering. Spacing, sizes of the letters
# and colours are in Game.CFG.signs.

const ROAD_HALF := 7.4
const FONT_PX := 96                  # the size lettering is drawn at before it is scaled to metres
const CAP := 0.7                     # a capital letter is about this share of the font size
const PRIORITY := {"guide": 6, "welcome": 5, "exit": 4, "shield": 4, "mileage": 3, "speed": 2, "marker": 1}
const MOVABLE := ["shield", "mileage", "speed"]      # these step further down the road when their spot is taken; the rest are left out

var run: Node
var C: Dictionary = Game.CFG.signs
var track := {}
var metres_per_mile := 15.0
var road: Node3D
var queue := []                  # signs still to come, nearest first
var standing := []               # sign nodes on the road now
var ramps := []                  # exit ramps: [mesh, where its far end is, metres down the road]
var built := []                  # every sign stood up so far (what it says), for the tests
var rng := RandomNumberGenerator.new()
var font: Font                   # the lettering of place names and legends
var heavy: Font                  # the heavier cut, for route numbers and speed limits

func setup(r: Node) -> void:
    run = r
    track = run.track
    metres_per_mile = Game.metres_per_mile(run.miles)
    rng.seed = hash("signs %s>%s" % [run.run.stops[0], run.run.to])
    font = load(String(C.font)) if ResourceLoader.exists(String(C.font)) else ThemeDB.fallback_font
    heavy = load(String(C.font_heavy)) if ResourceLoader.exists(String(C.font_heavy)) else font
    road = Node3D.new()
    add_child(road)
    queue = plan(run.run, track)

# ---------- what stands where
# Every sign of a trip, in driving order: [{at, kind, ...}]. "at" is the mile of the trip the sign stands at.
func plan(trip: Dictionary, t: Dictionary) -> Array:
    var want := []
    var from: String = trip.stops[0]
    var leg_start := 0.0
    var towns: Array = t.towns
    for i in range(towns.size()):
        var town: Dictionary = towns[i]
        var town_name: String = Game.towns[town.town].name
        var heading := Game.heading(from, town.town, town.hwy)
        var last := i == towns.size() - 1
        want.append({"at": leg_start + float(C.shield_after) / metres_per_mile, "kind": "shield", "hwy": town.hwy, "heading": heading, "before": float(town.at)})
        var limit_at := leg_start + float(C.speed_after) / metres_per_mile
        want.append({"at": limit_at, "kind": "speed", "limit": _limit_at(t, limit_at), "before": float(town.at)})
        var board := leg_start + float(C.mileage_after) / metres_per_mile
        want.append({"at": board, "kind": "mileage", "rows": _mileage_rows(t, board, i), "before": float(town.at)})
        var then := ""
        if not last and String(towns[i + 1].hwy) != String(town.hwy):      # the trip changes highway here
            then = "%s|%s" % [towns[i + 1].hwy, Game.heading(town.town, towns[i + 1].town, towns[i + 1].hwy)]
        want.append({"at": float(town.at) - float(C.guide_before), "kind": "guide", "name": town_name, "hwy": town.hwy, "heading": heading, "last": last, "then": then})
        var every := maxi(1, int(C.marker_every))
        var left := int(floor((float(town.at) - leg_start - 0.5) / every)) * every
        while left >= every:
            want.append({"at": float(town.at) - left, "kind": "marker", "miles": left, "name": town_name})
            left -= every
        leg_start = float(town.at)
        from = town.town
    for l in t.lines:
        want.append({"at": float(l.at), "kind": "welcome", "st": String(l.to), "name": Game.state_name(l.to)})
    for e in t.exits:
        want.append({"at": float(e.at), "kind": "exit", "name": String(e.name), "num": String(e.get("num", ""))})
    # the important signs take their spots first; a lesser one that would crowd them moves on or is left out
    want.sort_custom(func(a, b): return PRIORITY[a.kind] > PRIORITY[b.kind] or (PRIORITY[a.kind] == PRIORITY[b.kind] and float(a.at) < float(b.at)))
    var out := []
    var gap := float(C.min_gap) / metres_per_mile      # the room a sign needs, in miles of this trip
    var first := float(C.first_after) / metres_per_mile      # nothing stands closer to the start than this: it would fill the screen
    for s in want:
        if s.kind == "welcome":      # always stands: at the line, or just before or after it when a town's sign is in the way
            s.at = maxf(float(s.at), first)
            for step in [0.0, -1.0, 1.0, -2.0, 2.0]:
                var spot: float = float(s.at) + float(step) * gap
                if spot >= first and spot < float(t.miles) - 0.2 and _free(out, spot, gap):
                    s.at = spot
                    break
            out.append(s)
            continue
        var tries := 6 if MOVABLE.has(s.kind) else 1
        for n in range(tries):
            if float(s.at) < first or float(s.at) >= float(t.miles) - 0.2 or (s.has("before") and float(s.at) > float(s.before) - float(C.guide_before) - gap):
                break
            if _free(out, float(s.at), gap):
                out.append(s)
                break
            s.at = float(s.at) + gap
    out.sort_custom(func(a, b): return float(a.at) < float(b.at))
    return out

# The speed limit posted at a mile of the trip: by the look of the country there (CFG.signs.speed).
func _limit_at(t: Dictionary, mile: float) -> int:
    for s in t.looks:
        if mile < float(s.to):
            return int(C.speed.get(s.look, C.speed_default))
    return int(C.speed_default)

func _free(taken: Array, at: float, gap: float) -> bool:
    for s in taken:
        if absf(float(s.at) - at) < gap:
            return false
    return true

# What a mileage board lists: the next exit, the next town, and where the trip ends; then more exits if there is room.
func _mileage_rows(t: Dictionary, at: float, leg: int) -> Array:
    var town: Dictionary = t.towns[leg]
    var rows := [{"name": Game.towns[town.town].name, "at": float(town.at)}]
    if leg < t.towns.size() - 1:
        var end: Dictionary = t.towns[-1]
        rows.append({"name": Game.towns[end.town].name, "at": float(end.at)})
    for e in t.exits:
        if rows.size() >= int(C.mileage_rows):
            break
        if float(e.at) > at + 3.0 and float(e.at) < float(town.at) - 3.0:
            rows.append({"name": e.name, "at": float(e.at)})
    rows.sort_custom(func(a, b): return float(a.at) < float(b.at))
    var out := []
    for r in rows:
        out.append({"name": r.name, "miles": int(round(float(r.at) - at))})
    return out

# ---------- every frame
func tick(_dt: float) -> void:
    var car := float(run.prog) * metres_per_mile
    road.position.z = car
    while not queue.is_empty() and float(queue[0].at) * metres_per_mile - car < float(C.see_ahead):
        var s: Dictionary = queue.pop_front()
        if float(s.at) * metres_per_mile - car > -20.0:      # not one the car has already jumped past
            _stand(s)
    for n in standing:
        if n.position.z + car > 30.0:
            n.queue_free()
    standing = standing.filter(func(n): return n.position.z + car <= 30.0)
    for r in ramps:
        if float(r[1]) < car - 20.0: r[0].queue_free()
    ramps = ramps.filter(func(r): return float(r[1]) >= car - 20.0)

func jump() -> void:      # a test moved the car down the road: forget what is behind it
    for n in standing:
        n.queue_free()
    standing.clear()
    for r in ramps: r[0].queue_free()
    ramps.clear()
    var car_mile := float(run.prog)
    queue = plan(run.run, track).filter(func(s): return float(s.at) > car_mile - 1.0)
    tick(0.0)

func _stand(s: Dictionary) -> void:
    var g := Node3D.new()
    g.position = Vector3(0, 0, -float(s.at) * metres_per_mile)
    road.add_child(g)
    run.bend.hold(g)
    var parts := []
    match String(s.kind):
        "shield": _shield(g, parts, s)
        "speed": _speed(g, parts, s)
        "mileage": _mileage(g, parts, s)
        "marker": _marker(g, parts, s)
        "exit": _exit(g, parts, s)
        "welcome": _welcome(g, parts, s)
        "guide": _guide(g, parts, s)
    var mi := MeshInstance3D.new()
    mi.mesh = RunShapes.build(parts)
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    g.add_child(mi)
    g.move_child(mi, 0)
    if String(s.kind) in ["shield", "marker", "speed"]:      # the small roadside signs have been left to lean
        g.rotation.z = rng.randf_range(-1.0, 1.0) * float(C.lean)
    standing.append(g)
    built.append(s)

# ---------- lettering
# One piece of lettering: capitals "tall" metres high, shrunk if needed so it is no wider than "fit" metres.
func _text(g: Node3D, text: String, tall: float, pos: Vector3, color: String, fit := 0.0, face: Font = null) -> Label3D:
    var l := Label3D.new()
    l.text = text
    l.font = face if face != null else font
    l.font_size = FONT_PX
    l.outline_size = 0
    l.modulate = Color(color)
    var px := tall / (FONT_PX * CAP)
    if fit > 0.0:
        var wide := l.font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX).x * px
        if wide > fit:
            px *= fit / wide
    l.pixel_size = px
    l.position = pos
    g.add_child(l)
    return l

func _wide(l: Label3D) -> float:      # how wide a piece of lettering is, metres
    return l.font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX).x * l.pixel_size

func _c(key: String) -> String:
    return String(C.colors[key])

func _t(key: String) -> float:
    return float(C.letters[key])

# A sign face: a panel in one colour with the contrasting edge real signs have. Lettering goes at z + 0.1.
func _face(parts: Array, x: float, y: float, wide: float, high: float, color: String, edge := "border", z := 0.14) -> void:
    var b := float(C.border)
    parts.append(["box", [x, y, z], [wide, high, 0.1], _c(edge)])
    parts.append(["box", [x, y, z + 0.04], [wide - b * 2.0, high - b * 2.0, 0.1], _c(color)])

# ---------- the signs
# A route shield at (x, y), k times life size. The outline is a plain heraldic shield drawn for this game, black on
# white like a US route marker, with a dark band across the top. A road with no interstate number gets a white plate
# with its name instead.
const SHIELD := [[0.0, -1.5], [0.42, -1.34], [0.86, -1.0], [1.22, -0.48], [1.4, 0.16], [1.36, 0.86], [1.45, 1.5], [0.72, 1.36], [0.0, 1.5],
    [-0.72, 1.36], [-1.45, 1.5], [-1.36, 0.86], [-1.4, 0.16], [-1.22, -0.48], [-0.86, -1.0], [-0.42, -1.34]]

func _shield_plate(g: Node3D, parts: Array, hwy: String, x: float, y: float, k: float, z := 0.1) -> void:
    var num := Game.route_number(hwy)
    if num <= 0:
        _face(parts, x, y, 3.6 * k, 2.5 * k, "white", "black", z)
        _text(g, "\n".join(hwy.to_upper().split(" ", false)), _t("plain") * k, Vector3(x, y, z + 0.1), _c("text_dark"), 3.0 * k)
        return
    var edge := []
    var field := []
    for q in SHIELD:
        edge.append([float(q[0]) * k * 1.09, float(q[1]) * k * 1.07])
        field.append([float(q[0]) * k, float(q[1]) * k])
    parts.append(["poly", [x, y, z], edge, _c("black"), 0.08])
    parts.append(["poly", [x, y, z + 0.05], field, _c("shield"), 0.08])
    parts.append(["box", [x, y + 0.98 * k, z + 0.08], [2.5 * k, 0.5 * k, 0.04], _c("shield_band")])
    _text(g, "INTERSTATE", _t("shield_band") * k, Vector3(x, y + 0.98 * k, z + 0.12), _c("text"), 2.3 * k)
    _text(g, str(num), _t("shield") * k, Vector3(x, y - 0.3 * k, z + 0.1), _c("text_dark"), 2.2 * k, heavy)

func _shield(g: Node3D, parts: Array, s: Dictionary) -> void:
    var x := float(C.side_x) + 2.0
    parts.append(["box", [x, 3.6, 0], [0.26, 7.2, 0.26], _c("post")])
    _face(parts, x, 7.25, 3.5, 1.1, "white", "black", 0.1)
    _text(g, String(s.heading), _t("banner"), Vector3(x, 7.25, 0.2), _c("text_dark"), 3.0)
    _shield_plate(g, parts, String(s.hwy), x, 4.6, 1.25)

func _speed(g: Node3D, parts: Array, s: Dictionary) -> void:
    var x := float(C.side_x) + 1.7
    parts.append(["box", [x, 2.3, 0], [0.22, 4.6, 0.22], _c("post")])
    _face(parts, x, 4.6, 3.0, 3.8, "white", "black", 0.1)
    _text(g, "SPEED\nLIMIT", _t("speed_small"), Vector3(x, 5.55, 0.2), _c("text_dark"), 2.5)
    _text(g, str(int(s.limit)), _t("speed"), Vector3(x, 3.85, 0.2), _c("text_dark"), 2.5, heavy)

# A mile marker like the real ones: a tall narrow green panel, MILE over the digits stacked one above another.
func _marker(g: Node3D, parts: Array, s: Dictionary) -> void:
    var x := float(C.side_x) + 1.1
    var digits := str(int(s.miles))
    var pitch := _t("marker") * 1.28
    var high := pitch * digits.length() + 1.0
    var bottom := 2.2
    parts.append(["box", [x, bottom / 2.0 + 0.2, 0], [0.2, bottom + 0.4, 0.2], _c("post")])
    _face(parts, x, bottom + high / 2.0, 1.7, high, "guide", "border", 0.1)
    _text(g, "MILE", _t("marker_small"), Vector3(x, bottom + high - 0.5, 0.2), _c("text"), 1.3)
    for i in range(digits.length()):
        _text(g, digits[i], _t("marker"), Vector3(x, bottom + high - 1.0 - pitch * (i + 0.5) + 0.1, 0.2), _c("text"), 1.3, heavy)

# A panel hung over the edge of the road from one post (side 1 = gun side, -1 = driver side), so it stays in view
# until the car passes under it. Returns the panel's middle.
func _arm(parts: Array, side: float, wide: float, high: float, bottom: float) -> Vector2:
    var post := side * float(C.side_x)
    var top := bottom + high + 0.5
    var mid := Vector2(post - side * (wide / 2.0 - 0.6), bottom + high / 2.0)
    parts.append(["box", [post, top / 2.0, 0], [0.4, top, 0.4], _c("post")])
    parts.append(["box", [post - side * (wide / 2.0 - 0.4), top - 0.2, 0], [wide, 0.3, 0.3], _c("post")])
    parts.append(["box", [post - side * (wide / 2.0 - 0.4), bottom + 0.3, 0], [wide, 0.2, 0.2], _c("post")])
    return mid

# An exit: the green panel with its EXIT tab and an arrow up to the right, a small gore sign, and the ramp itself
# peeling off the gun side of the road (a strip of asphalt; nothing drives on it).
func _exit(g: Node3D, parts: Array, s: Dictionary) -> void:
    var m := _arm(parts, 1.0, 9.0, 3.4, 5.0)
    _face(parts, m.x, m.y, 9.0, 3.4, "guide")
    _face(parts, m.x + 2.6, m.y + 2.25, 3.8, 1.15, "guide")
    _text(g, ("EXIT " + String(s.num)).strip_edges(), _t("exit_tab"), Vector3(m.x + 2.6, m.y + 2.25, 0.24), _c("text"), 3.3)
    _text(g, String(s.name), _t("exit"), Vector3(m.x - 1.1, m.y, 0.24), _c("text"), 5.9)
    parts.append(["box", [m.x + 3.05, m.y - 0.3, 0.26], [1.8, 0.34, 0.04], _c("text"), [0, 0, 45]])
    parts.append(["poly", [m.x + 3.7, m.y + 0.35, 0.26], [[0.7, 0], [-0.32, 0.56], [-0.32, -0.56]], _c("text"), 0.04, [0, 0, 45]])
    _ramp(float(s.at) * metres_per_mile)
    var gore := ROAD_HALF + 2.6      # the little sign in the fork
    parts.append(["box", [gore, 1.3, -30.0], [0.16, 2.6, 0.16], _c("post")])
    _face(parts, gore, 3.3, 2.4, 1.9, "guide", "border", -29.9)
    _text(g, "EXIT", _t("marker_small") * 1.2, Vector3(gore, 3.72, -29.72), _c("text"), 2.0)
    parts.append(["box", [gore, 2.92, -29.74], [0.9, 0.16, 0.04], _c("text"), [0, 0, 45]])
    parts.append(["poly", [gore + 0.32, 3.24, -29.74], [[0.34, 0], [-0.16, 0.28], [-0.16, -0.28]], _c("text"), 0.04, [0, 0, 45]])

# The way off at an exit, all one mesh: a lane opens beside the road over a long taper, splits off round a painted fork with white
# chevrons in it, and curves away until it is lost in the country (its last stretch fades into the ground). Its first part is the
# road's own surface, so there is no seam. It follows the bends in its shader, so it stands apart from the sign, which is held.
func _ramp(at: float) -> void:
    var R: Dictionary = C.ramp
    var long := float(R.length)
    var wide := float(R.width)
    var taper := float(R.taper)          # metres over which the lane opens, up to where it leaves the road
    var asphalt := Color(String(Game.CFG.scenery.road.asphalt))
    var white := Color(_c("ramp_line"))
    var edge := ROAD_HALF - 0.1
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var lane := func(d: float) -> Vector2:      # its left and right edge, d metres past the start of the taper
        var off := maxf(0.0, d - taper)
        var drift := off * off / (2.0 * float(R.radius))
        return Vector2(edge + drift, edge + drift + wide * smoothstep(0.0, 1.0, minf(1.0, d / taper)))
    var fade := func(c: Color, d: float) -> Color:      # the end melts into the ground there
        return c.lerp(run.scenery.ground_at(at - taper + d), smoothstep(long - float(R.fade), long - 4.0, d))
    var step := 4.0
    var n := int(long / step)
    var shoulder: Color = run.scenery.shoulder_at(at)
    for i in range(n):
        var d0 := i * step
        var d1 := d0 + step
        var e0: Vector2 = lane.call(d0)
        var e1: Vector2 = lane.call(d1)
        var z0 := taper - d0
        var z1 := taper - d1
        # gravel along both sides, then the surface, then its lines; each a little above the last so nothing flickers
        _strip(st, Vector2(e0.x - 1.3, e0.y + 1.5), Vector2(e1.x - 1.3, e1.y + 1.5), z0, z1, -0.022, fade.call(shoulder, d0), fade.call(shoulder, d1))
        _strip(st, e0, e1, z0, z1, -0.008, fade.call(asphalt, d0), fade.call(asphalt, d1))
        if e0.y - edge > 0.5: _strip(st, Vector2(e0.y - 0.5, e0.y - 0.28), Vector2(e1.y - 0.5, e1.y - 0.28), z0, z1, 0.012, fade.call(white, d0), fade.call(white, d1))
        if d0 > taper: _strip(st, Vector2(e0.x + 0.15, e0.x + 0.37), Vector2(e1.x + 0.15, e1.x + 0.37), z0, z1, 0.012, fade.call(white, d0), fade.call(white, d1))
    # the fork: surface between the two, as long as it is narrow, with chevrons pointing at the traffic
    var d := taper
    while d < taper + float(R.gore):
        var e0: Vector2 = lane.call(d)
        var e1: Vector2 = lane.call(d + step)
        _strip(st, Vector2(edge, e0.x + 0.1), Vector2(edge, e1.x + 0.1), taper - d, taper - d - step, -0.01, asphalt, asphalt)
        d += step
    d = taper + 16.0
    while d < taper + float(R.gore) - 3.0:
        var e: Vector2 = lane.call(d)
        var l := edge + 0.1
        var r := e.x - 0.05
        var m := (l + r) / 2.0
        var z := taper - d
        var deep := (r - l) * 0.55
        for q in [[l, m], [r, m]]:      # two slanting bars that meet nearest the traffic
            _bar(st, Vector3(q[0], 0.014, z - deep), Vector3(q[1], 0.014, z), 1.3, white)
        d += 8.0
    var mi := MeshInstance3D.new()
    mi.mesh = st.commit()
    mi.material_override = RunBend.paint()
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    mi.extra_cull_margin = 200.0
    mi.position.z = -at
    road.add_child(mi)
    ramps.append([mi, at - taper + long])

func _strip(st: SurfaceTool, a: Vector2, b: Vector2, z0: float, z1: float, y: float, ca: Color, cb: Color) -> void:
    for v in [[a.x, z0, ca], [b.x, z1, cb], [b.y, z1, cb], [a.x, z0, ca], [b.y, z1, cb], [a.y, z0, ca]]:
        st.set_normal(Vector3.UP)
        st.set_color(v[2])
        st.add_vertex(Vector3(v[0], y, v[1]))

func _bar(st: SurfaceTool, a: Vector3, b: Vector3, thick: float, color: Color) -> void:      # a painted bar, thick along the road
    var t := Vector3(0, 0, thick)
    var q := [a, a - t, b - t, b]
    if a.x > b.x: q.reverse()
    for i in [0, 1, 2, 0, 2, 3]:
        st.set_normal(Vector3.UP)
        st.set_color(color)
        st.add_vertex(q[i])

func _mileage(g: Node3D, parts: Array, s: Dictionary) -> void:
    var rows: Array = s.rows
    var step := _t("mileage") * 1.55
    var high := step * rows.size() + 0.8
    var m := _arm(parts, -1.0, 9.8, high, 5.0)
    _face(parts, m.x, m.y, 9.8, high, "guide")
    for i in range(rows.size()):
        var y := m.y + (rows.size() - 1) * step / 2.0 - i * step
        var place := _text(g, String(rows[i].name), _t("mileage"), Vector3(m.x, y, 0.24), _c("text"), 6.0)
        place.position.x = m.x - 4.3 + _wide(place) / 2.0      # the name starts at the left edge
        var miles := _text(g, str(int(rows[i].miles)), _t("mileage"), Vector3(m.x, y, 0.24), _c("text"))
        miles.position.x = m.x + 4.3 - _wide(miles) / 2.0      # the miles end at the right edge

func _gantry(parts: Array, high: float) -> void:
    var x := ROAD_HALF + 1.6
    parts.append(["box", [-x, high / 2.0, 0], [0.4, high, 0.4], _c("post")])
    parts.append(["box", [x, high / 2.0, 0], [0.4, high, 0.4], _c("post")])
    parts.append(["box", [0, high - 0.15, 0], [x * 2.0 + 0.4, 0.34, 0.34], _c("post")])
    parts.append(["box", [0, high - 3.4, 0], [x * 2.0 + 0.4, 0.22, 0.22], _c("post")])

# Blue with a white edge, as most states' welcome signs are, with the state's name in mixed case.
func _welcome(g: Node3D, parts: Array, s: Dictionary) -> void:
    _gantry(parts, 9.6)
    _face(parts, 0, 7.3, 16.4, 4.6, "service")
    _text(g, "Welcome to", _t("welcome_small"), Vector3(0, 8.65, 0.24), _c("text"), 14.5)
    _text(g, String(s.name), _t("welcome"), Vector3(0, 6.85, 0.24), _c("text"), 15.0)

# The overhead sign before a town: heading and shield, the town's name, the distance. The last town of a trip gets
# a blue DEPOT plaque beside it (blue is the colour of services); a town where the trip changes highway gets a
# junction plaque with the next road's shield.
func _guide(g: Node3D, parts: Array, s: Dictionary) -> void:
    _gantry(parts, 9.4)
    var side := bool(s.last) or String(s.then) != ""
    var wide := 11.0 if side else 15.6
    var mid := -2.5 if side else 0.0
    _face(parts, mid, 7.25, wide, 4.1, "guide")
    var sx := mid - wide / 2.0 + 1.9
    _text(g, String(s.heading), _t("heading"), Vector3(sx, 8.8, 0.24), _c("text"), 2.6)
    _shield_plate(g, parts, String(s.hwy), sx, 6.95, 0.8, 0.2)
    var room := wide - 4.4
    _text(g, String(s.name), _t("town"), Vector3(sx + 1.9 + room / 2.0, 7.85, 0.24), _c("text"), room - 0.3)
    _text(g, "%d MILES" % int(round(float(C.guide_before))), _t("line"), Vector3(sx + 1.9 + room / 2.0, 6.15, 0.24), _c("text"), room - 0.3)
    if bool(s.last):
        _face(parts, 5.6, 7.25, 4.6, 4.1, "service")
        _text(g, "DEPOT", _t("service"), Vector3(5.6, 8.05, 0.24), _c("text"), 4.0)
        _text(g, "NEXT\nEXIT", _t("service") * 0.85, Vector3(5.6, 6.6, 0.24), _c("text"), 4.0)
    elif String(s.then) != "":
        var next := String(s.then).split("|")
        _face(parts, 5.6, 7.25, 4.6, 4.1, "guide")
        _text(g, "JCT", _t("heading"), Vector3(5.6, 8.85, 0.24), _c("text"), 3.6)
        _shield_plate(g, parts, next[0], 5.6, 7.3, 0.72, 0.2)
        _text(g, next[1], _t("heading"), Vector3(5.6, 5.65, 0.24), _c("text"), 3.6)
