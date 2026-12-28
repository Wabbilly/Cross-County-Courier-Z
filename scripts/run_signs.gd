class_name RunSigns
extends Node3D
# Road signs along a run, planned from Game.trip_track() and the ramps (scripts/run_ramps.gd) before the car moves, and stood up as it gets
# near. They follow the real ones (note N10): the US Interstate system and the sign standard (MUTCD).
#   advance   an exit announced ahead: its number, the town, 1 MILE (a depot also 1/2 MILE)
#   exit      at the exit: number, town and arrow, hung over the lane. At a depot a gantry: the lane marked EXIT ONLY, and beside it where
#             the road itself goes on to
#   gore      the small EXIT sign in the fork
#   guide     over the road before a town that has no depot, with the next highway where the trip changes there
#   welcome   the state's welcome sign at a state line
#   shield    the highway's shield under its direction, after the start, after each town and where the highway changes
#   mileage   a board over the driver's side listing what is ahead with the miles to each
#   speed     a speed limit, by the look of the country
#   marker    small green mile markers with the highway's real mile, at every CFG.signs.marker_every of them
# How a sign is drawn is in scripts/sign_kit.gd; spacing, letter sizes and colours are in Game.CFG.signs.
# The exit of a depot is planned like any other exit, for every depot on the way, so a trip can end at any of them.

const ROAD_HALF := 7.4
const PRIORITY := {"closed": 10, "exit": 9, "guide": 8, "advance": 6, "welcome": 7, "shield": 4, "mileage": 3, "speed": 2, "marker": 1, "gore": 0}
const MOVABLE := ["shield", "mileage", "speed"]      # these step further down the road when their spot is taken; the rest are left out

var run: Node
var C: Dictionary = Game.CFG.signs
var track := {}
var metres_per_mile := 15.0
var road: Node3D
var queue := []                  # signs still to come, nearest first
var standing := []               # sign nodes on the road now
var built := []                  # every sign stood up so far (and what it says), for the tests
var font: Font                   # the lettering of place names and legends
var heavy: Font                  # the heavier cut, for route numbers and speed limits

func setup(r: Node) -> void:
    run = r
    track = run.track
    metres_per_mile = Game.trip_mpm(run.run)
    font = load(String(C.font)) if ResourceLoader.exists(String(C.font)) else ThemeDB.fallback_font
    heavy = load(String(C.font_heavy)) if ResourceLoader.exists(String(C.font_heavy)) else font
    road = Node3D.new()
    add_child(road)
    queue = plan(run.run, track)

# ---------- what stands where
# Every sign of a trip, in driving order: [{at, kind, ...}]. "at" is the mile of the trip the sign stands at.
func plan(trip: Dictionary, t: Dictionary) -> Array:
    var want := _exits(trip, t)
    want.append_array(_towns(trip, t))
    for l in t.lines:
        want.append({"at": float(l.at), "kind": "welcome", "st": String(l.to), "name": Game.state_name(l.to)})
    want.append_array(_markers(t))
    for b in t.get("boards", []): want.append({"at": float(b.at), "kind": "closed", "says": b.says, "boss": b.boss})
    # the important signs take their spots first; a lesser one that would crowd them moves on or is left out
    var weight := func(s): return float(PRIORITY[s.kind]) + (1.5 if bool(s.get("depot", false)) else 0.0)
    want.sort_custom(func(a, b): return weight.call(a) > weight.call(b) or (weight.call(a) == weight.call(b) and float(a.at) < float(b.at)))
    var out := []
    var gap := float(C.min_gap) / metres_per_mile      # the room a sign needs, in miles of this trip
    var first := float(C.first_after) / metres_per_mile      # nothing stands closer to the start than this: it would fill the screen
    var last := float(t.miles) - 0.2
    for s in want:
        if s.kind == "gore" or s.kind == "exit":      # they stand where their ramp is
            if s.kind == "gore" or float(s.at) >= first: out.append(s)
            continue
        if s.kind in ["welcome", "guide", "advance", "closed"]:      # these belong to a spot: there, or just before or after it
            var must: bool = s.kind != "advance" or bool(s.depot) or s.name == RunBoss.EXIT      # a state line, a town and a depot always get theirs, if need be close to another sign
            var spot := _spot(out, float(s.at), gap, first, last, true)
            if spot < 0.0 and must: spot = _spot(out, float(s.at), gap * 0.5, first, last, false)
            if spot >= 0.0:
                s.at = spot
                out.append(s)
            continue
        var tries := 8 if MOVABLE.has(s.kind) else 1
        for n in range(tries):
            if float(s.at) < first or float(s.at) >= last or (s.has("before") and float(s.at) > float(s.before) - gap * 2.0):
                break
            if _free(out, float(s.at), gap) and not _in_ramp(s.kind, float(s.at)):
                out.append(s)
                break
            s.at = float(s.at) + gap
    out.sort_custom(func(a, b): return float(a.at) < float(b.at))
    return out

# The exits the trip passes and the way off at every depot: announced, signed at the lane, and marked in the fork.
func _exits(_trip: Dictionary, t: Dictionary) -> Array:
    var out := []
    for r in run.ramps.list:
        if r.kind != "off": continue
        var base := {"name": r.name, "num": r.num, "depot": r.depot, "town": r.town, "open": RunBlocks.open(r), "shut": RunBlocks.mark(r)}      # (shut: what somebody did to the signs of an exit nobody can use)
        var ahead: Array = C.advance_depot if r.depot else C.advance
        for i in range(ahead.size()):
            out.append(base.merged({"kind": "advance", "at": (float(r.from) - float(ahead[i])) / metres_per_mile, "says": C.advance_says[i]}))
        var x := base.merged({"kind": "exit", "at": (float(r.at) - (float(r.lane) if r.depot else 0.0) - float(C.exit_before)) / metres_per_mile})
        if r.depot: x.merge(_goes_on(t, String(r.town), bool(r.last)))
        out.append(x)
        out.append(base.merged({"kind": "gore", "at": (float(r.at) + float(C.gore_after)) / metres_per_mile}))
    return out

# What the through lanes are signed for at a depot: the highway the trip leaves on, its direction and its control city.
func _goes_on(t: Dictionary, town: String, last: bool) -> Dictionary:
    for i in range(t.towns.size()):
        if t.towns[i].town != town: continue
        var here: Dictionary = t.towns[i]
        if last or i + 1 >= t.towns.size():
            var before: float = float(here.at) - 1.0
            var p: Dictionary = Game.post_at(t, before)
            return {"hwy": String(p.get("hwy", here.hwy)), "heading": Game.sign_heading(t, before, _map_heading(t, i)), "control": _beyond(town, t.towns[i - 1].town if i > 0 else String(run.run.stops[0]), String(p.get("hwy", here.hwy)), Game.sign_heading(t, before, _map_heading(t, i)))}
        var after: float = float(here.at) + 1.0
        var q: Dictionary = Game.post_at(t, after)
        return {"hwy": String(q.get("hwy", t.towns[i + 1].hwy)), "heading": Game.sign_heading(t, after, _map_heading(t, i + 1)), "control": String(t.towns[i + 1].control)}
    return {"hwy": "", "heading": "", "control": ""}

func _beyond(town: String, from: String, hwy: String, heading: String) -> String:      # the control city of the same highway past a town, coming from another ("" = it goes no further on the map)
    for r in Game.roads:
        if r.hwy != hwy or not (town in [r.a, r.b]) or from in [r.a, r.b]: continue
        var p: Dictionary = {} if r.get("posts", []).is_empty() else r.posts[0 if r.a == town else -1]
        if p.has("dir") and (String(p.dir) if r.a == town else String(Game.AGAINST[p.dir])) != heading: continue      # (the Expressway ends in Atlantic City: from New York it does not go on EAST to Philadelphia)
        return String(r.control[1] if r.a == town else r.control[0])
    return ""

func _map_heading(t: Dictionary, i: int) -> String:      # the direction of the leg that ends at town i, by the map
    var from: String = t.towns[i - 1].town if i > 0 else String(run.run.stops[0])
    return Game.heading(from, t.towns[i].town, t.towns[i].hwy)

func _towns(_trip: Dictionary, t: Dictionary) -> Array:
    var want := []
    var leg_start := 0.0
    var towns: Array = t.towns
    for i in range(towns.size()):
        var town: Dictionary = towns[i]
        var at_end := float(town.at)
        var starts := [leg_start]      # a shield after the start of the leg and wherever it moves to another highway
        for p in t.posts:
            if float(p.from) > leg_start + 1.0 and float(p.from) < at_end - 1.0 and String(Game.post_at(t, float(p.from) - 0.5).hwy) != String(p.hwy): starts.append(float(p.from))
        for s in starts:
            var at: float = s + float(C.shield_after if s == leg_start else 10.0) / metres_per_mile
            var hwy := String(Game.post_at(t, at).get("hwy", town.hwy))
            want.append({"at": at, "kind": "shield", "hwy": hwy, "heading": Game.sign_heading(t, at, _map_heading(t, i)), "before": at_end})
        var limit_at := leg_start + float(C.speed_after) / metres_per_mile
        want.append({"at": limit_at, "kind": "speed", "limit": _limit_at(t, limit_at), "before": at_end})
        var board := leg_start + float(C.mileage_after) / metres_per_mile
        want.append({"at": board, "kind": "mileage", "rows": _mileage_rows(t, board, i), "before": at_end})
        if not Game.towns[town.town].depot:
            var g := {"at": at_end - float(C.guide_before) / metres_per_mile, "kind": "guide", "name": Game.towns[town.town].name, "then": {}}
            g.hwy = String(Game.post_at(t, g.at).get("hwy", town.hwy))
            g.heading = Game.sign_heading(t, g.at, _map_heading(t, i))
            if i + 1 < towns.size() and String(towns[i + 1].hwy) != String(town.hwy):      # the trip changes highway here
                g.then = {"hwy": String(towns[i + 1].hwy), "heading": Game.sign_heading(t, at_end + 1.0, _map_heading(t, i + 1)) if String(Game.post_at(t, at_end + 1.0).get("hwy", "")) == String(towns[i + 1].hwy) else _map_heading(t, i + 1), "control": String(towns[i + 1].control)}
            want.append(g)
        leg_start = at_end
    return want

func _markers(t: Dictionary) -> Array:
    var out := []
    var every := maxi(1, int(C.marker_every))
    for p in t.posts:
        if not bool(p.real): continue
        var a := float(p.mile0)
        var b := float(p.mile1)
        var k := int(ceil(minf(a, b) / every)) * every
        while k <= maxf(a, b):
            if k > 0: out.append({"at": lerpf(float(p.from), float(p.to), (k - a) / (b - a)), "kind": "marker", "miles": k})
            k += every
    return out

# The speed limit posted at a mile of the trip: by the look of the country there (CFG.signs.speed).
func _limit_at(t: Dictionary, mile: float) -> int:
    for s in t.looks:
        if mile < float(s.to):
            return int(C.speed.get(s.look, C.speed_default))
    return int(C.speed_default)

# The nearest free spot to a mile for a sign with a post on the right, or -1 (near: no further off than CFG.signs.shift metres).
func _spot(taken: Array, at: float, gap: float, first: float, last: float, near: bool) -> float:
    var step := 6.0 / metres_per_mile
    for n in range(int(float(C.shift) * (1.0 if near else 4.0) / 6.0) + 1):
        for way in ([-1.0, 1.0] if n > 0 else [1.0]):
            var spot: float = maxf(first, at) + way * n * step
            if spot >= first and spot < last and _free(taken, spot, gap) and not _in_ramp("", spot): return spot
    return -1.0

func _in_ramp(kind: String, at: float) -> bool:      # would its post stand in a ramp?
    return kind != "mileage" and run.ramps.takes(at * metres_per_mile, float(C.side_x), 1.5)

func _free(taken: Array, at: float, gap: float) -> bool:
    for s in taken:
        if absf(float(s.at) - at) < (gap if s.kind != "gore" else gap * 0.3):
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

# A sign over the road that the camera will not pass under (it rides high, or it is pulled back and up for a trailer, a raider or a boss) goes see-through
# as it gets near and is gone before the camera is in it; it used to fill the picture. From lower down nothing changes. Called once the camera has moved.
var thinned := []
func clear_of(cam: Camera3D) -> void:
    var T: Dictionary = C.see_through
    for n in standing:
        if not n.has_meta("low"): continue
        var over: float = cam.global_position.y + float(T.room) - n.global_position.y - float(n.get_meta("low"))
        var gap: float = cam.global_position.z - n.global_position.z
        var from := float(T.from) + maxf(over, 0.0) * float(T.per)
        var now: bool = over > 0.0 and gap < from + float(T.ahead) and gap > -float(T.behind)
        if now:
            thin().distance_fade_max_distance = from
            thin().distance_fade_min_distance = from * float(T.gone)
        if now == thinned.has(n): continue
        n.material_override = thin() if now else null
        if now: thinned.append(n)
        else: thinned.erase(n)
    thinned = thinned.filter(func(n): return is_instance_valid(n))

static var _thin: StandardMaterial3D
static func thin() -> StandardMaterial3D:
    if _thin == null:
        _thin = RunShapes.material().duplicate()
        _thin.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
        _thin.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
    return _thin

func jump() -> void:      # a test moved the car down the road: forget what is behind it
    for n in standing:
        n.queue_free()
    standing.clear()
    var car_mile := float(run.prog)
    queue = plan(run.run, track).filter(func(s): return float(s.at) > car_mile - 1.0)
    tick(0.0)

func _stand(s: Dictionary) -> void:
    var salt := hash("%s %.1f" % [s.kind, float(s.at)])
    var k := draw(s, salt)
    s.said = k.said
    var g := MeshInstance3D.new()
    g.mesh = k.done()
    g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    g.position = Vector3(0, 0, -float(s.at) * metres_per_mile)
    if String(s.kind) in ["shield", "marker", "speed"]:      # the small roadside signs have been left to lean
        g.rotation.z = (float(posmod(salt, 2001)) / 1000.0 - 1.0) * float(C.lean)
    if bool(s.get("depot", false)) and s.kind in ["advance", "exit"]:      # LOW FUEL flashes over these (scripts/run_exits.gd)
        g.set_meta("depot", s.town)
        g.set_meta("x", 8.2 if s.kind == "exit" else float(C.side_x) - 3.8)
        g.set_meta("top", (10.75 if s.kind == "exit" else 10.15) + k.lift)
    if k.lift > 0.0: g.set_meta("low", k.low + k.lift)
    road.add_child(g)
    run.bend.hold(g)
    standing.append(g)
    built.append(s)

# ---------- the signs. One sign on a fresh kit, standing at z = 0 and facing the traffic (tools/view_signs.gd draws them all with this too).
func draw(s: Dictionary, salt := 0) -> SignKit:
    var k := SignKit.new(font, heavy, salt)
    k.clean = bool(s.get("open", false))
    match String(s.kind):
        "shield": _shield(k, s)
        "speed": _speed(k, s)
        "mileage": _mileage(k, s)
        "marker": _marker(k, s)
        "advance": _advance(k, s)
        "exit": _exit(k, s)
        "gore": _gore(k, s)
        "welcome": _welcome(k, s)
        "guide": _guide(k, s)
        "closed": _closed(k, s)
    return k

# Somebody holds the road ahead: the real ROAD CLOSED board first, then one the boss had painted.
func _closed(k: SignKit, s: Dictionary) -> void:
    k.truss(-ROAD_HALF - 1.8, ROAD_HALF + 1.8, 9.4)
    if int(s.says) == 0:
        k.face(0, 7.2, 13.0, 4.0, "white", "black")
        k.text("ROAD CLOSED", k.tall("welcome"), 0, 8.0, 0.22, "text_dark", 11.6, true)
        k.text("LOCAL TRAFFIC ONLY", k.tall("line"), 0, 6.1, 0.22, "text_dark", 11.0)
    else:
        k.face(0, 7.2, 13.6, 4.2, "shield_red", "black")
        k.text("TURN BACK", k.tall("welcome"), 0, 8.1, 0.22, "text", 12.0, true)
        k.text(String(s.boss).to_upper(), k.tall("line"), 0, 6.1, 0.22, "text", 12.4)

# The direction plate over the shield: blue and white with an interstate, white and black with the others.
func _shield(k: SignKit, s: Dictionary) -> void:
    var x := float(C.side_x) + 2.2
    var blue := String(s.hwy).begins_with("I-")
    k.post(x, 8.3)
    k.face(x, 7.75, 3.5, 1.2, "shield_blue" if blue else "white", "shield_white" if blue else "black")
    k.text(String(s.heading), k.tall("banner"), x, 7.75, 0.22, "text" if blue else "text_dark", 2.9)
    k.shield(String(s.hwy), x, 5.2, 1.28, 0.1)
    if SignKit.toll(String(s.hwy)):
        k.face(x, 2.75, 2.5, 0.92, "only", "black")
        k.text("TOLL", k.tall("banner"), x, 2.75, 0.22, "text_dark", 1.9)

func _speed(k: SignKit, s: Dictionary) -> void:
    var x := float(C.side_x) + 1.7
    k.post(x, 6.4)
    k.face(x, 4.6, 3.0, 3.8, "white", "black")
    k.text("SPEED", k.tall("speed_small"), x, 5.85, 0.22, "text_dark", 2.4)
    k.text("LIMIT", k.tall("speed_small"), x, 5.1, 0.22, "text_dark", 2.4)
    k.text(str(int(s.limit)), k.tall("speed"), x, 3.85, 0.22, "text_dark", 2.4, true)

# A mile marker: a small narrow green panel, MILE over the digits stacked one above another.
func _marker(k: SignKit, s: Dictionary) -> void:
    var x := float(C.side_x) + 0.9
    var digits := str(int(s.miles))
    var pitch := k.tall("marker") * 1.26
    var high := pitch * digits.length() + 0.86
    var bottom := 1.5
    k.post(x, bottom + high, 0.14)
    k.face(x, bottom + high / 2.0, 1.4, high, "guide")
    k.text("MILE", k.tall("marker_small"), x, bottom + high - 0.46, 0.22, "text", 1.0)
    for i in range(digits.length()):
        k.text(digits[i], k.tall("marker"), x, bottom + high - 0.78 - pitch * (i + 0.5), 0.22, "text", 1.0, true)

# The number on its own small panel, on the right above the sign because the ramp leaves to the right.
func _tab(k: SignKit, num: String, right: float, top: float) -> void:
    var words := ("EXIT " + num).strip_edges()
    var wide := _tab_wide(num)
    k.face(right - wide / 2.0, top + 0.56, wide, 1.22, "guide")
    k.text(words, k.tall("exit_tab"), right - wide / 2.0, top + 0.56, 0.22, "text", wide - 0.6)

func _tab_wide(num: String) -> float: return 1.35 + 0.42 * ("EXIT " + num).strip_edges().length()

func _depot_tag(k: SignKit, left: float, top: float) -> void:      # blue: the colour of services
    k.face(left + 1.65, top + 0.56, 3.3, 1.22, "service")
    k.text("DEPOT", k.tall("service"), left + 1.65, top + 0.56, 0.22, "text", 2.6)

func _advance(k: SignKit, s: Dictionary) -> void:
    var x := float(C.side_x)
    var wide := 9.4
    var mid := x - wide / 2.0 + 0.9
    k.truss(x, mid - wide / 2.0, 9.2, false)
    var p := _panel(k, s)
    p.face(mid, 7.1, wide, 3.5, "guide")
    _spoil(p, s, mid, 7.1, wide, 3.5)
    _tab(p, String(s.num), mid + wide / 2.0, 8.85)
    if bool(s.depot): _depot_tag(p, mid - wide / 2.0, 8.85)
    p.text(String(s.name), k.tall("exit"), mid, 7.75, 0.22, "text", wide - 1.0)
    p.text(String(s.says), k.tall("line"), mid, 6.15, 0.22, "text", wide - 1.0)
    if p != k: _hang(k, p, s, mid, 7.1, wide, 3.5)

# ---------- the signs of an exit nobody can use (note N25). The real number and name stay readable; a plank with CLOSED, NO EXIT or INFECTED on
# it stands on the left corner, where a depot has its blue tag. On top of that some hang crooked, some are scorched, some crossed out.
func _panel(k: SignKit, s: Dictionary) -> SignKit: return k.part() if not s.get("shut", {}).is_empty() else k

func _paint(s: Dictionary) -> Color:
    var all: Array = Game.CFG.blocks.paint
    return Color(String(all[int(s.shut.salt) % all.size()]))

func _spoil(p: SignKit, s: Dictionary, x: float, y: float, wide: float, high: float) -> void:      # under the lettering
    match String(s.get("shut", {}).get("sign", "")):
        "burnt": p.scorch(x, y, wide - 0.3, high - 0.3, 0.2, int(s.shut.salt) % 2 == 0)
        "crossed": for d in [[-1.0, 1.0], [1.0, 1.0]]:      # one long stroke each way, behind the words
            var a := Vector2(x - d[0] * (wide / 2.0 - 0.5), y + high / 2.0 - 0.45)
            var b := Vector2(x + d[0] * (wide / 2.0 - 0.5), y - high / 2.0 + 0.45)
            var e := (b - a).normalized().orthogonal() * 0.24
            p.plate(PackedVector2Array([a + e, b + e * 0.8, b - e * 0.8, a - e] if d[0] < 0.0 else [a - e, a + e, b + e * 0.8, b - e * 0.8]), 0.19, _paint(s).darkened(0.18))

func _hang(k: SignKit, p: SignKit, s: Dictionary, x: float, y: float, wide: float, high: float) -> void:
    var all: Array = Game.CFG.blocks.plank
    var tilt := -3.0 if int(s.shut.salt) % 3 == 0 else 2.5
    var room := wide - _tab_wide(String(s.num)) + 0.75      # it sticks out on the left, and leaves the number free
    var left := x - wide / 2.0 - 0.9 + room / 2.0
    p.planks(left, y + high / 2.0 + 0.66, room, 1.5, 0.3, Color(String(all[int(s.shut.salt) % all.size()])), tilt)
    p.brush(String(s.shut.says), 1.05, left, y + high / 2.0 + 0.66, 0.4, _paint(s), room - 0.5, 0.2, tilt)
    # crooked: it came loose on the side away from the lanes, so nothing hangs down over them
    if s.shut.sign == "bent": k.join(p, Vector2(x - wide / 2.0, y + high / 2.0), -8.0, -5.0)
    else: k.join(p, Vector2(x, y), 0.0)

# At the lane itself. The posts stand clear of it.
func _exit(k: SignKit, s: Dictionary) -> void:
    var R: Dictionary = Game.CFG.ramps
    var post_x := ROAD_HALF + float(R.width) + float(R.gravel) + 0.6
    if not bool(s.depot):
        var wide := 9.2
        var mid := post_x - wide / 2.0 - 1.6
        k.truss(post_x, mid - wide / 2.0, 9.0, false)
        var p := _panel(k, s)
        p.face(mid, 6.9, wide, 3.2, "guide")
        _spoil(p, s, mid, 6.9, wide, 3.2)
        _tab(p, String(s.num), mid + wide / 2.0, 8.5)
        _name(p, String(s.name), mid - 1.1, 6.9, wide - 3.4)
        p.arrow(mid + wide / 2.0 - 1.5, 6.9, 0.22, 2.0, 45.0)
        if p != k:
            p.brush("X", 2.5, mid + wide / 2.0 - 1.5, 6.9, 0.25, _paint(s), 0.0, 0.2)      # the arrow is crossed out
            _hang(k, p, s, mid, 6.9, wide, 3.2)
        return
    k.truss(post_x, -ROAD_HALF - 1.8, 10.6)
    var r := 8.2      # the depot's panel, with its yellow foot over the lane
    k.face(r, 7.95, 8.8, 3.0, "guide")
    _tab(k, String(s.num), r + 4.4, 9.45)
    _depot_tag(k, r - 4.4, 9.45)
    k.text(String(s.name), k.tall("exit"), r, 7.95, 0.22, "text", 7.8)
    k.face(r, 5.7, 8.8, 1.5, "only", "black")
    k.text("EXIT", k.tall("line"), r - 2.6, 5.7, 0.22, "text_dark", 2.6)
    k.text("ONLY", k.tall("line"), r + 2.6, 5.7, 0.22, "text_dark", 2.6)
    k.arrow(r, 5.7, 0.22, 1.1, -90.0, "text_dark")
    if String(s.hwy) != "": _through(k, s, -3.3, 7.35, 8.6)

# A shield on a panel over the road. The boards of the toll roads are wider than a shield: a little smaller there, and off the name beside them.
func _on_panel(k: SignKit, hwy: String, x: float, y: float, size: float) -> void:
    var wide := SignKit.toll(hwy)
    k.shield(hwy, x - (0.12 if wide else 0.0), y, size * (0.9 if wide else 1.0), 0.2)

# Where the road goes on to: shield, direction, control city, and an arrow down at the lanes.
func _through(k: SignKit, s: Dictionary, x: float, y: float, wide: float) -> void:
    var city := String(s.control)
    k.face(x, y, wide, 4.0, "guide")
    if city == "":      # nothing beyond is known: the shield and the direction alone
        _on_panel(k, String(s.hwy), x - 1.7, y + 0.35, 0.86)
        k.text(String(s.heading), k.tall("line"), x + 1.7, y + 0.35, 0.22, "text", 3.0)
    else:
        _on_panel(k, String(s.hwy), x - wide / 2.0 + 1.75, y + 0.45, 0.78)
        k.text(String(s.heading), k.tall("heading"), x + 1.25, y + 1.2, 0.22, "text", wide - 4.4)
        k.text(city, k.tall("control"), x + 1.25, y + 0.05, 0.22, "text", wide - 4.0)
    for a in [-1.9, 1.9]: k.arrow(x + a, y - 1.42, 0.22, 0.85, -90.0)

# A place name in the room it has; a long one of several words goes on two lines, broken nearest its middle.
func _name(k: SignKit, words: String, x: float, y: float, room: float) -> void:
    if words.length() <= int(C.two_lines) or not words.contains(" "):
        k.text(words, k.tall("exit"), x, y, 0.22, "text", room)
        return
    var cut := -1
    for i in range(words.length()):
        if words[i] == " " and (cut < 0 or absf(i - words.length() / 2.0) < absf(cut - words.length() / 2.0)): cut = i
    k.text(words.substr(0, cut), k.tall("exit_two"), x, y + 0.68, 0.22, "text", room)
    k.text(words.substr(cut + 1), k.tall("exit_two"), x, y - 0.68, 0.22, "text", room)

func _gore(k: SignKit, s: Dictionary) -> void:      # between the road and the ramp, where the fork has room for it
    var x := ROAD_HALF + 2.0
    var num := String(s.num)
    var shut: bool = not s.get("shut", {}).is_empty()
    k.post(x, 2.2, 0.14)
    k.face(x, 3.1, 2.6, 2.3, "guide")
    if shut:
        k.planks(x, 4.55, 3.0, 0.8, 0.12, Color(String(Game.CFG.blocks.plank[0])), 4.0, 1)
        k.brush(String(s.shut.says), 0.55, x, 4.55, 0.22, _paint(s), 2.7, 0.2, 4.0)
    k.text("EXIT", k.tall("gore"), x, 3.72, 0.22, "text", 2.0)
    if num == "":
        k.arrow(x, 2.65, 0.22, 1.2, 45.0)
    else:
        k.text(num, k.tall("gore"), x - 0.42, 2.65, 0.22, "text", 1.3, true)
        k.arrow(x + 0.82, 2.65, 0.22, 0.8, 45.0)

func _mileage(k: SignKit, s: Dictionary) -> void:
    var rows: Array = s.rows
    var step := k.tall("mileage") * 1.55
    var high := step * rows.size() + 0.8
    var wide := 9.8
    var x := -float(C.side_x)
    var mid := x + wide / 2.0 - 0.6
    k.truss(x, mid + wide / 2.0, 5.2 + high, false)
    k.face(mid, 5.0 + high / 2.0, wide, high, "guide")
    for i in range(rows.size()):
        var y := 5.0 + high / 2.0 + (rows.size() - 1) * step / 2.0 - i * step
        k.text(String(rows[i].name), k.tall("mileage"), mid - wide / 2.0 + 0.6, y, 0.22, "text", 6.2, false, -1)
        k.text(str(int(rows[i].miles)), k.tall("mileage"), mid + wide / 2.0 - 0.6, y, 0.22, "text", 0.0, false, 1)

# The state's welcome sign: its name, what it calls itself, and its hills along the foot of the board.
func _welcome(k: SignKit, s: Dictionary) -> void:
    var board := "service"
    for c in C.welcome_colors:
        if C.welcome_colors[c].has(String(s.st)): board = c
    k.truss(-ROAD_HALF - 1.8, ROAD_HALF + 1.8, 9.9)
    k.face(0, 7.35, 16.0, 5.0, board)
    var land := k.color(board).lightened(0.16)
    var foot := PackedVector2Array([Vector2(-7.7, 5.05), Vector2(7.7, 5.05), Vector2(7.7, 5.9), Vector2(5.6, 6.25), Vector2(3.4, 5.75), Vector2(0.6, 6.35), Vector2(-2.2, 5.8), Vector2(-4.9, 6.45), Vector2(-7.7, 5.75)])
    k.plate(foot, 0.17, land)
    k.text("Welcome to", k.tall("welcome_small"), 0, 9.05, 0.22, "text", 14.0)
    k.text(String(s.name), k.tall("welcome"), 0, 7.5, 0.22, "text", 14.6)
    k.text(String(C.nicknames.get(String(s.st), "")), k.tall("nickname"), 0, 5.95, 0.22, "text", 14.0)

# Over the road before a town without a depot: the highway and the town, and beside it the next highway where the trip changes there.
func _guide(k: SignKit, s: Dictionary) -> void:
    k.truss(-ROAD_HALF - 1.8, ROAD_HALF + 1.8, 9.8)
    var two: bool = not s.then.is_empty()
    var wide := 8.2 if two else 13.0
    var x := -4.35 if two else 0.0
    k.face(x, 7.35, wide, 4.0, "guide")
    var sx := x - wide / 2.0 + 1.75
    k.text(String(s.heading), k.tall("heading"), sx, 8.75, 0.22, "text", 2.6)
    _on_panel(k, String(s.hwy), sx, 7.0, 0.78)
    var room := wide - 3.9
    var tx := sx + 1.55 + room / 2.0
    k.text(String(s.name), k.tall("town"), tx, 7.95, 0.22, "text", room)
    k.text("NEXT EXITS", k.tall("line") * 0.8, tx, 6.3, 0.22, "text", room)
    if two:
        var n: Dictionary = s.then
        k.face(4.35, 7.35, 8.2, 4.0, "guide")
        k.text("JCT", k.tall("heading"), 1.95, 8.75, 0.22, "text", 2.4)
        _on_panel(k, String(n.hwy), 1.95, 7.0, 0.78)
        k.text(String(n.heading), k.tall("heading"), 5.6, 8.45, 0.22, "text", 4.2)
        k.text(String(n.control), k.tall("control"), 5.6, 7.15, 0.22, "text", 4.4)
        k.arrow(5.6, 6.0, 0.22, 1.0, 45.0)
