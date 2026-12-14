class_name RunSigns
extends Node3D
# Road signs along a run, planned from Game.trip_track() before the car moves and stood up as it gets near:
#   shield    an original route shield with the road's number and heading, after the start and after each town
#             (a road that is not a numbered interstate, like the Florida Turnpike, gets a plain marker instead)
#   mileage   a board over the driver's side listing what is ahead with the miles to each
#   marker    mile markers counting down to the next town, every CFG.signs.marker_every miles
#   exit      a real town between the map's towns, hung over the gun side (data/world.json, "exits")
#   welcome   "Welcome to <state>" over the road at a state line (data/world.json, "lines")
#   guide     the overhead sign before each town, with the depot called out on the last one
# Each sign is one mesh (posts and panels, colours in the vertices) plus its lettering. Spacing, sizes of the letters
# and colours are in Game.CFG.signs. All shapes are placeholders.

const ROAD_HALF := 7.4
const FONT_PX := 96                  # the size lettering is drawn at before it is scaled to metres
const CAP := 0.7                     # a capital letter is about this share of the font size
const PRIORITY := {"guide": 5, "welcome": 4, "exit": 3, "shield": 3, "mileage": 2, "marker": 1}
const MOVABLE := ["shield", "mileage"]      # these step further down the road when their spot is taken; the rest are left out

var run: Node
var C: Dictionary = Game.CFG.signs
var track := {}
var metres_per_mile := 15.0
var road: Node3D
var queue := []                  # signs still to come, nearest first
var standing := []               # sign nodes on the road now
var built := []                  # every sign stood up so far (what it says), for the tests
var rng := RandomNumberGenerator.new()
var font: Font

func setup(r: Node) -> void:
    run = r
    track = run.track
    metres_per_mile = Game.metres_per_mile(run.miles)
    rng.seed = hash("signs %s>%s" % [run.run.stops[0], run.run.to])
    font = ThemeDB.fallback_font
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
        var board := leg_start + float(C.mileage_after) / metres_per_mile
        want.append({"at": board, "kind": "mileage", "rows": _mileage_rows(t, board, i), "before": float(town.at)})
        var then := ""
        if not last and String(towns[i + 1].hwy) != String(town.hwy):      # the trip changes highway here
            then = "%s %s" % [towns[i + 1].hwy, Game.heading(town.town, towns[i + 1].town, towns[i + 1].hwy)]
        want.append({"at": float(town.at) - float(C.guide_before), "kind": "guide", "name": town_name, "hwy": town.hwy, "last": last, "then": then})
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
        want.append({"at": float(e.at), "kind": "exit", "name": String(e.name)})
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

func jump() -> void:      # a test moved the car down the road: forget what is behind it
    for n in standing:
        n.queue_free()
    standing.clear()
    var car_mile := float(run.prog)
    queue = plan(run.run, track).filter(func(s): return float(s.at) > car_mile - 1.0)
    tick(0.0)

func _stand(s: Dictionary) -> void:
    var g := Node3D.new()
    g.position = Vector3(0, 0, -float(s.at) * metres_per_mile)
    road.add_child(g)
    var parts := []
    match String(s.kind):
        "shield": _shield(g, parts, s)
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
    if String(s.kind) in ["shield", "marker"]:      # the small roadside signs have been left to lean
        g.rotation.z = rng.randf_range(-1.0, 1.0) * float(C.lean)
    standing.append(g)
    built.append(s)

# ---------- lettering
# One piece of lettering: capitals "tall" metres high, shrunk if needed so it is no wider than "fit" metres.
func _text(g: Node3D, text: String, tall: float, pos: Vector3, color: String, fit := 0.0) -> Label3D:
    var l := Label3D.new()
    l.text = text
    l.font = font
    l.font_size = FONT_PX
    l.outline_size = 0
    l.modulate = Color(color)
    var px := tall / (FONT_PX * CAP)
    if fit > 0.0:
        var wide := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX).x * px
        if wide > fit:
            px *= fit / wide
    l.pixel_size = px
    l.position = pos
    g.add_child(l)
    return l

func _wide(l: Label3D) -> float:      # how wide a piece of lettering is, metres
    return font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX).x * l.pixel_size

func _c(key: String) -> String:
    return String(C.colors[key])

func _t(key: String) -> float:
    return float(C.letters[key])

# ---------- the signs
# A route shield at (x, y): an original five-sided plate with a dark band over the number. Not the Interstate shield.
# A road with no interstate number gets a plain plate with its name instead.
func _shield_plate(g: Node3D, parts: Array, hwy: String, x: float, y: float, k: float) -> void:
    var num := Game.route_number(hwy)
    if num <= 0:
        parts.append(["box", [x, y, 0.1], [3.7 * k, 2.6 * k, 0.08], _c("shield_edge")])
        parts.append(["box", [x, y, 0.15], [3.4 * k, 2.3 * k, 0.08], _c("plain")])
        _text(g, "\n".join(hwy.to_upper().split(" ", false)), _t("plain") * k, Vector3(x, y, 0.21), _c("text_dark"), 3.0 * k)
        return
    var w := 1.45 * k
    var top := 1.5 * k
    var low := -0.55 * k
    var tip := -1.5 * k
    parts.append(["poly", [x, y, 0.1], [[0, tip * 1.1], [w * 1.1, low * 1.1], [w * 1.1, top * 1.07], [-w * 1.1, top * 1.07], [-w * 1.1, low * 1.1]], _c("shield_edge"), 0.08])
    parts.append(["poly", [x, y, 0.16], [[0, tip], [w, low], [w, top], [-w, top], [-w, low]], _c("shield"), 0.08])
    parts.append(["box", [x, y + top - 0.33 * k, 0.21], [w * 2.0, 0.66 * k, 0.04], _c("shield_band")])
    _text(g, "INTERSTATE", _t("shield_band") * k, Vector3(x, y + top - 0.33 * k, 0.25), _c("text"), w * 1.8)
    _text(g, str(num), _t("shield") * k, Vector3(x, y - 0.15 * k, 0.22), _c("text_dark"), w * 1.7)

func _shield(g: Node3D, parts: Array, s: Dictionary) -> void:
    var x := float(C.side_x) + 2.0
    parts.append(["box", [x, 3.6, 0], [0.26, 7.2, 0.26], _c("post")])
    parts.append(["box", [x, 7.2, 0.1], [3.6, 1.1, 0.08], _c("shield")])
    _text(g, String(s.heading), _t("banner"), Vector3(x, 7.2, 0.16), _c("text_dark"), 3.2)
    _shield_plate(g, parts, String(s.hwy), x, 4.55, 1.25)

func _marker(g: Node3D, parts: Array, s: Dictionary) -> void:
    var x := float(C.side_x) + 1.2
    parts.append(["box", [x, 1.3, 0], [0.2, 2.6, 0.2], _c("post")])
    parts.append(["box", [x, 3.75, 0.1], [3.0, 3.1, 0.1], _c("marker")])
    _text(g, String(s.name).to_upper(), _t("marker_small"), Vector3(x, 4.85, 0.17), _c("text"), 2.7)
    _text(g, str(int(s.miles)), _t("marker"), Vector3(x, 3.75, 0.17), _c("text"), 2.7)
    _text(g, "MILES", _t("marker_small"), Vector3(x, 2.62, 0.17), _c("text"), 2.7)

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

func _exit(g: Node3D, parts: Array, s: Dictionary) -> void:
    var m := _arm(parts, 1.0, 8.8, 3.6, 5.0)
    parts.append(["box", [m.x, m.y, 0.16], [8.8, 3.6, 0.12], _c("exit")])
    parts.append(["box", [m.x + 2.9, m.y + 2.25, 0.16], [3.0, 0.95, 0.12], _c("exit_tab")])
    _text(g, "EXIT", _t("exit_tab"), Vector3(m.x + 2.9, m.y + 2.25, 0.24), _c("text_dark"))
    _text(g, String(s.name), _t("exit"), Vector3(m.x - 1.0, m.y + 0.55, 0.24), _c("text"), 6.2)
    _text(g, "NEXT RIGHT", _t("line") * 0.8, Vector3(m.x - 1.0, m.y - 1.05, 0.24), _c("text"), 6.2)
    parts.append(["box", [m.x + 3.15, m.y - 0.1, 0.24], [1.7, 0.3, 0.04], _c("text"), [0, 0, 45]])      # an arrow up and to the right
    parts.append(["poly", [m.x + 3.75, m.y + 0.5, 0.24], [[0.6, 0], [-0.3, 0.5], [-0.3, -0.5]], _c("text"), 0.04, [0, 0, 45]])

func _mileage(g: Node3D, parts: Array, s: Dictionary) -> void:
    var rows: Array = s.rows
    var step := _t("mileage") * 1.55
    var high := step * rows.size() + 0.7
    var m := _arm(parts, -1.0, 9.6, high, 5.0)
    parts.append(["box", [m.x, m.y, 0.16], [9.6, high, 0.12], _c("guide")])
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

func _welcome(g: Node3D, parts: Array, s: Dictionary) -> void:
    _gantry(parts, 9.6)
    parts.append(["box", [0, 7.35, 0.14], [16.4, 4.5, 0.14], _c("welcome")])
    parts.append(["box", [0, 5.35, 0.18], [16.4, 0.5, 0.1], _c("welcome_band")])
    _text(g, "WELCOME TO", _t("welcome_small"), Vector3(0, 8.75, 0.24), _c("welcome_text"), 14.5)
    _text(g, String(s.name).to_upper(), _t("welcome"), Vector3(0, 7.05, 0.24), _c("welcome_text"), 15.0)

func _guide(g: Node3D, parts: Array, s: Dictionary) -> void:
    _gantry(parts, 9.4)
    parts.append(["box", [0, 7.25, 0.14], [15.6, 4.1, 0.14], _c("depot") if bool(s.last) else _c("guide")])
    _shield_plate(g, parts, String(s.hwy), -5.9, 7.3, 0.82)
    var line := "DEPOT · NEXT EXIT" if bool(s.last) else "%d MILES" % int(round(float(C.guide_before)))
    if String(s.then) != "":
        line += " · THEN %s" % String(s.then).to_upper()
    _text(g, String(s.name), _t("town"), Vector3(1.6, 7.95, 0.24), _c("text"), 10.6)
    _text(g, line, _t("line"), Vector3(1.6, 6.05, 0.24), _c("text"), 10.6)
