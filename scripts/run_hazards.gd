class_name RunHazards
extends Node3D
# What lies in the road (note N56). Now and then a wreck to steer round: cars on their wheels, their side or their roof, two or three that met, loose
# trailers, a semi, a bus, a helicopter, or what the country drops there. In between small stuff that costs little. One lane is always free.
# Fuel stands in front of some of them. Nothing says so: shoot it and it takes the wreck along. Anything else that blows things up calls blast().
#
# Where they lie is drawn stretch by stretch, like the road events (scripts/run_exits.gd), and they keep out of the way: none near a depot's exit, none
# while an event is on or due, none on a boss's road or a guided run. An event does not start until the car is past one that is out (in_way()).
# The models are tools/scenery_pipeline/models_road.py; how far each reaches is measured from the model, so what you see is what you hit.
# Numbers: CFG.hazards (scripts/hazards_cfg.gd). It has its own dice, so what lies there never changes how the rest of a run rolls.
#
# For whatever shoots ahead (rockets): blast(at, reach) blows apart everything that lies or stands in the road round a point, a roadblock too;
# boom(at) is what that looks and sounds like; met(from, to, thick) is the first thing something flying along that line runs into.
# All three count on the straight road of the rules, like the car: x across, -z ahead.

const LANES := [-5.55, -1.85, 1.85, 5.55]
const FLAT := Vector3(1, 0, 1)

var run: Node
var S: CarSize                  # how big the car is
var C: Dictionary = Game.CFG.hazards
var rng := RandomNumberGenerator.new()      # what lies where
var dice := RandomNumberGenerator.new()     # how it flies: looks only
var mpm := 1.0                  # metres of road for a mile of this trip
var plan: Array = []            # what is still to come on this stretch, nearest first: {d (metre of the trip), big, kind, seed, look}
var to_read: Array = []         # their models, as long as they are not read yet
var groups: Array = []          # what lies on the road now: {big, kind, parts, open (lanes), drums, tg, lane, crowd, passed}
var last := {true: -INF, false: -INF}      # the metre of the last big and the last small one put down
var grace := 0.0                # seconds in which the next piece of the same wreck costs little
var chunks: Array = []          # bits in the air
var sheets: Array[MultiMeshInstance3D] = []      # bent sheet, splintered board, lump: one draw call each, and only while some fly
var next_chunk := 0
var spark_t := 0.0
var met_with := {"big": 0, "small": 0, "crash": 0, "bump": 0, "scrape": 0, "blown": 0, "passed": 0}      # this run (tests and the playtest tools)

func setup(r: Node) -> void:
    run = r
    S = run.size
    mpm = run.scenery.metres_per_mile
    rng.seed = hash("road %s>%s#%d" % [run.run.stops[0], run.run.to, int(Game.state.runs)])
    for i in range(3): sheets.append(_sheet("shrapnel_%d" % (i + 1)))
    var first: Dictionary = Game.stretches(run.run)[0]
    roll(float(first.from), float(first.to))

# ---------- what comes on the stretch between two depots, miles of the trip. Rolled again for every stretch (scripts/run_exits.gd).
func roll(from: float, to: float) -> void:
    plan.clear()
    if not bool(C.on) or run.guide.on: return
    var G: Dictionary = run.run.get("gate", {})
    if not G.is_empty() and from <= float(G.pad0) and to > float(G.pad0): return      # that stretch belongs to the boss
    var new: Dictionary = C.new[int(Game.state.runs)] if int(Game.state.runs) < C.new.size() else {"big": 1.0, "small": 1.0, "wide": 3}
    var k := float(C.tier[clampi(Game.danger_tier(run.run, (from + to) / 2.0), 1, 4) - 1])
    var a := from * mpm + float(C.first if from <= 0.0 else C.after)
    for big in [true, false]:
        var S: Dictionary = C.big if big else C.small
        var often: float = float(new.big if big else new.small) * k
        if often <= 0.0: continue
        var d := a + rng.randf_range(0.0, float(S.gap[1]) * 0.5) * often
        while d < to * mpm:
            plan.append(draw(d, big, int(new.wide)))
            d += rng.randf_range(float(S.gap[0]), float(S.gap[1])) * often
    _sort()
    for e in plan: _read(e)

func _sort() -> void: plan.sort_custom(func(p, q): return float(p.d) < float(q.d))

# One, by the country there. Everything else about it hangs on its seed.
func draw(d: float, big: bool, wide := 3) -> Dictionary:
    var m: Array = run.scenery.mix_at(d / mpm)
    var look := String(m[1] if rng.randf() < float(m[2]) else m[0])
    var kind := ""
    if big:
        var n: int = _pick(range(1, wide + 1), func(i): return float(C.lanes[i - 1]))
        kind = _pick(C.kinds.keys().filter(func(id): return int(C.kinds[id].lanes) == n), func(id): return _often(C.kinds[id], look))
    else: kind = _pick(C.bits.keys(), func(id): return _often(C.bits[id], look))
    return {"d": d, "big": big, "kind": kind, "seed": rng.randi(), "look": look}

func _often(K: Dictionary, look: String) -> float: return float(K.there) if look in K.get("in", []) else float(K.often)

func _pick(from: Array, weight: Callable):
    var sum := 0.0
    for q in from: sum += weight.call(q)
    var at := rng.randf() * sum
    for q in from:
        at -= weight.call(q)
        if at < 0.0: return q
    return from[-1]

func _read(e: Dictionary) -> void:      # its models are read before it is put down, one a frame (they are small), and not in a thread: two at once upset Godot's drawing without a screen
    for p in compose(e, range(int(C.kinds[e.kind].lanes) if e.big else 1)): if not p.id in to_read: to_read.append(p.id)

# The models this stretch will want, for whoever gets them drawn ahead of time (scripts/run_warm.gd).
func models() -> Array:
    var out := {}
    for e in plan: for p in compose(e, range(int(C.kinds[e.kind].lanes) if e.big else 1)): out[p.id] = true
    return out.keys()

func clear() -> void:      # nothing in the road and nothing coming (tests, pictures, the guided run)
    plan.clear()
    to_read.clear()
    for g in groups: _take(g)
    groups.clear()

# ---------- when and where one is put down
func _come() -> void:
    if run.over != "" or run.calm or not bool(C.on) or plan.is_empty(): return
    var here: float = run.prog * mpm
    for e in plan:
        var S: Dictionary = C.big if e.big else C.small
        var ahead := float(e.d) - here
        if ahead > float(S.seen):
            if ahead > float(C.big.seen): return
            continue
        if ahead < float(S.late):      # (a test put the car further on)
            plan.erase(e)
            return
        if _busy(e, here):      # it waits just out of sight until the road is free. One of them: the others stay away
            if plan.any(func(o): return o != e and o.big == e.big and o.get("waits", false)):
                plan.erase(e)
                return
            e.waits = true
            e.d = here + float(S.seen) + 1.0
            _sort()
            return
        var to := _spot(e)
        if to > float(e.d):      # a little further on, then
            e.d = to
            _sort()
            return
        plan.erase(e)
        if to < 0.0: return
        last[e.big] = float(e.d)
        put(e, -ahead)
        return      # (one a frame)

# An event is on, or would be before the car is past. Small stuff may lie there while raiders are about, now and then.
func _busy(e: Dictionary, here: float) -> bool:
    if run.race.busy() or run.roadblock.active() or run.boss.busy() or run.packs.busy(): return true
    if not e.has("raid"): e.raid = not e.big and rng.randf() < float(C.small.in_raid)
    if run.raiders.busy() and not e.raid: return true
    for what in [run.race, run.roadblock, run.packs, run.raiders]:
        var m: float = float(what.due()) * mpm
        if m > here - 1.0 and m < float(e.d) + float(C.room) and not (e.raid and what == run.raiders): return true
    return false

# Where it may lie: its own metre if nothing is against it, or one a little further on to look at again. -1 = not on this stretch any more.
func _spot(e: Dictionary) -> float:
    var d := float(e.d)
    if d > float(run.exits.parts[run.exits.at_part].to) * mpm: return -1.0      # (what belongs to the next stretch is rolled there)
    for r in run.exits.depots:
        if d > float(r.at) - float(C.before_exit) and d < float(r.at) + float(C.after_exit): return -1.0
    var apart := float(C.big.apart if e.big else C.small.apart)
    if d - float(last[e.big]) < apart: return float(last[e.big]) + apart + 1.0
    if absf(d - float(last[not e.big])) < 75.0: return d + 80.0      # small stuff does not hide in front of a wreck
    if e.big and not in_sight(d): return d + 30.0
    return d

# Can the driver see it from far enough off, over the rises of the road?
func in_sight(d: float) -> bool:
    var B: RunBend = run.bend
    if B.flat: return true
    var a := B._look(B.high, d - float(C.sight)) + 1.7
    var b := B._look(B.high, d) + 1.1
    for i in range(1, 14):
        if B._look(B.high, d - float(C.sight) * (1.0 - i / 14.0)) > lerpf(a, b, i / 14.0): return false
    return true

# Puts one down now, its near edge z metres from the car (negative = ahead). opts: row = the lanes it shuts, barrel, crowd = true or false.
func put(e: Dictionary, z: float, opts := {}) -> Dictionary:
    var g := {"big": e.big, "kind": e.kind, "parts": [], "open": [], "drums": null, "tg": {}, "lane": -1, "crowd": 0, "passed": false}
    var r := RandomNumberGenerator.new()
    r.seed = int(e.seed) ^ 0x5bd1
    var parts := []
    if e.big:
        var n := int(C.kinds[e.kind].lanes)
        for tries in range(8):
            var row: Array = opts.get("row", _row(n, r))
            parts = compose(e, row)
            g.open = open_lanes(parts)
            if g.open.size() >= 4 - n: break
            e.seed = int(e.seed) + 1      # (it reaches too far over: another one of its kind)
        if g.open.is_empty(): return {}
        parts = parts.filter(func(p): return p.big or not g.open.any(func(l): return p.x + p.wide.y > LANES[l] - float(C.clear) and p.x + p.wide.x < LANES[l] + float(C.clear)))      # (nothing small in a free lane)
    else: parts = compose(e, [_lane(r)] if not opts.has("row") else opts.row)
    for p in parts:
        p.z += z
        _lay(p)
        g.parts.append(p)
    groups.append(g)
    met_with["big" if e.big else "small"] += 1
    if not e.big: return g
    var K: Dictionary = C.kinds[e.kind]
    if opts.get("barrel", r.randf() < float(K.get("barrel", 0.0))): _fuel(g, r)
    if opts.get("crowd", r.randf() < float(K.get("crowd", 0.0))): g.crowd = r.randi_range(int(C.crowd[0]), int(C.crowd[1]))
    return g

func _row(n: int, r: RandomNumberGenerator) -> Array:      # lanes that lie together, more often than not with the car's own among them
    var from := range(0, 5 - n)
    var mine: int = run._nearest_lane(run.car_x)
    var over := from.filter(func(a): return mine >= a and mine < a + n)
    var a: int = over[r.randi() % over.size()] if r.randf() < float(C.yours) else from[r.randi() % from.size()]
    return range(a, a + n)

func _lane(r: RandomNumberGenerator) -> int: return run._nearest_lane(run.car_x) if r.randf() < float(C.yours) * 0.7 else r.randi() % 4

# ---------- what one is made of
# Everything that belongs to one: what, where across the road, how far on from its near edge (0, then negative) and how it lies turned. The same seed gives the same
# things in the same places; only the lanes and which way it leans go by the row.
func compose(e: Dictionary, row: Array) -> Array:
    var r := RandomNumberGenerator.new()
    r.seed = int(e.seed)
    var a: float = LANES[row[0]]
    var b: float = LANES[row[-1]]
    var mid := (a + b) / 2.0
    var flip := -1.0 if r.randf() < 0.5 else 1.0
    var out_to := flip if (row[0] == 0) == (row[-1] == 3) else (-1.0 if row[0] == 0 else 1.0)      # the shoulder it lies against
    var near_x := a if out_to > 0.0 else b      # its lane beside the open one, and the one at the shoulder
    var far_x := b if out_to > 0.0 else a
    var K: Dictionary = C.kinds.get(e.kind, {})
    var burnt := r.randf() < float(K.get("burnt", 0.0))
    var parts := []
    var add := func(id: String, x: float, z: float, turn: float, paint := "") -> Dictionary:
        parts.append(_part(id, x, z, turn, paint, burnt, e.look, r))
        return parts[-1]
    var some := func(id: String, of: int) -> String: return "%s_%d" % [id, r.randi_range(1, of)]
    var car := func() -> String: return some.call(["car_up", "car_side", "car_roof"][[0, 0, 0, 1, 1, 2, 2][r.randi() % 7]], 4)
    var wobble := func(most: float) -> float: return r.randf_range(-most, most) + (PI if r.randf() < 0.3 else 0.0)
    var paint: String = C.paints.box[r.randi() % C.paints.box.size()]
    # two halves in a line that starts at a point and runs "turn" from the traffic's way: the back one first
    var line := func(id: String, back: int, front: int, x: float, z: float, turn: float, half: float, color := "") -> void:
        add.call("%s_%d" % [id, back], x, z, turn, color)
        add.call("%s_%d" % [id, front], x - sin(turn) * half * 2.0, z - cos(turn) * half * 2.0, turn, color)
    match e.kind:
        "car":
            var id: String = car.call()
            add.call(id, mid + r.randf_range(-0.2, 0.2), 0.0, wobble.call(0.16 if "up" in id else 0.42))
        "loose": add.call(some.call("loose_trailer", 6), mid, 0.0, wobble.call(0.26))
        "semi_up":
            var t := r.randf_range(-0.045, 0.045)
            line.call("semi_box", 2, 1, mid, 0.0, t, 3.1, paint)
            add.call("semi_cab_1", mid - sin(t) * 10.7, -10.7, t + r.randf_range(-0.1, 0.1))
        "works", "works2":
            for l in row:
                add.call("jersey_%d" % [1, 1, 2, 3][r.randi() % 4], LANES[l], r.randf_range(-0.8, 0.0), PI / 2.0 + r.randf_range(-0.1, 0.1))
                add.call(["small_cone_5", "small_cone_5", "small_cone_6"][r.randi() % 3], LANES[l] + r.randf_range(-0.5, 0.5), 7.5 + r.randf_range(-1.0, 2.0), r.randf_range(-0.2, 0.2))
                for i in range(2): add.call(["small_cone_3", "small_cone_3", "small_cone_4", "small_cone_1"][r.randi() % 4], LANES[l] + (i - 0.5) * 2.4, 3.0 + r.randf_range(-0.8, 1.2), r.randf() * TAU)
        "rock":
            add.call(some.call("boulder", 3), mid, 0.0, r.randf() * TAU)
            add.call("small_rock_2", mid + r.randf_range(-1.0, 1.0), 3.4, r.randf() * TAU)
        "bale":
            add.call(some.call("hay", 2), mid, 0.0, r.randf() * TAU)
            if r.randf() < 0.6: add.call("small_bale_2", mid + r.randf_range(-0.8, 0.8), 3.2, r.randf() * TAU)
        "two":
            match r.randi() % 4:
                0:      # one ran into the side of the other
                    add.call("car_up_%d" % [2, 4][r.randi() % 2], near_x, 0.0, r.randf_range(-0.12, 0.12))
                    add.call(["car_up_1", "car_side_2", "car_up_3", "car_side_4"][r.randi() % 4], near_x + out_to * 1.9, -4.1, PI / 2.0 + r.randf_range(-0.22, 0.22))
                1:      # head on
                    add.call("car_up_2", mid - 0.7 * out_to, 0.0, 0.3 * out_to)
                    add.call("car_up_4", mid + 0.6 * out_to, -4.6, PI + 0.35 * out_to)
                2:      # one on its roof, one on its side
                    add.call(some.call("car_roof", 4), near_x, r.randf_range(-2.5, 0.0), wobble.call(0.4))
                    add.call(some.call("car_side", 4), far_x, r.randf_range(-3.5, 0.0), wobble.call(0.35))
                3:      # one in each lane, any way up
                    for x in [near_x, far_x]: add.call(car.call(), x, r.randf_range(-4.0, 0.0), wobble.call(0.3))
        "rig":      # a car and what it was towing
            var t := out_to * r.randf_range(0.75, 1.1)
            add.call("loose_trailer_%d" % r.randi_range(1, 6), mid, 0.0, t)
            add.call(car.call(), near_x + out_to * r.randf_range(0.2, 1.6), -5.4, out_to * r.randf_range(-0.35, 0.1))
        "heli":
            add.call("heli_1", near_x + out_to * 0.35, r.randf_range(-1.5, 0.0), wobble.call(0.6))
            add.call("heli_2", far_x + out_to * 0.3, r.randf_range(-3.5, 0.0), wobble.call(0.4))
        "semi_side":
            var t := r.randf_range(-0.09, 0.09)
            line.call("semi_box", 4, 3, mid, 0.0, t, 3.1, paint)
            add.call("semi_cab_2", mid - sin(t) * 13.0 + out_to * 0.5, -13.0, t + r.randf_range(-0.5, 0.5))
        "bus":
            var t := out_to * r.randf_range(0.12, 0.36)
            if r.randf() < 0.65: line.call("bus_wreck", 4, 3, mid + sin(t) * 2.5, 0.0, t, 2.5)
            else: line.call("bus_wreck", 2, 1, mid + sin(t) * 2.5, 0.0, t, 2.5)
        "logs":
            add.call("log_spill_1", a, r.randf_range(-2.0, 0.0), r.randf_range(-0.4, 0.4))
            add.call("log_spill_2", b, r.randf_range(-3.0, 0.0), r.randf_range(-0.6, 0.6))
        "rockfall":
            add.call("boulder_1", near_x + out_to * 0.2, r.randf_range(-1.5, 0.0), r.randf() * TAU)
            add.call("boulder_3", far_x, r.randf_range(-3.0, 0.5), r.randf() * TAU)
            add.call("small_rock_2", mid + r.randf_range(-1.5, 1.5), 3.6, r.randf() * TAU)
        "bales":
            add.call("hay_2", near_x + out_to * 0.2, 0.0, r.randf() * TAU)
            add.call("hay_1", far_x, r.randf_range(-3.0, 0.0), r.randf() * TAU)
            add.call("hay_1", mid + out_to * 0.4, -3.6, r.randf() * TAU)
            add.call("small_bale_2", mid + r.randf_range(-1.5, 1.5), 3.2, r.randf() * TAU)
        "pile":
            var t := PI / 2.0 + r.randf_range(-0.25, 0.25)
            add.call(car.call(), near_x, r.randf_range(-3.0, 0.0), wobble.call(0.25))
            add.call(some.call("car_side" if r.randf() < 0.6 else "car_up", 4), mid + out_to * 0.4, -5.2, t)
            add.call(car.call(), far_x, r.randf_range(-3.0, 0.0), wobble.call(0.4))
            if r.randf() < 0.5: add.call(some.call("car_roof", 4), far_x - out_to * 1.2, -9.0, wobble.call(0.6))
        "semi_across":      # from beside the open lane out over the shoulder
            var up := r.randf() < 0.5
            var t := -out_to * (PI / 2.0 + r.randf_range(-0.2, 0.2))
            var x := near_x - out_to * 1.85 + out_to * (3.1 * absf(sin(t)) + 1.75 * absf(cos(t)) + 0.15)
            line.call("semi_box", 2 if up else 4, 1 if up else 3, x, 0.0, t, 3.1, paint)
            add.call("semi_cab_1" if up else "semi_cab_2", x + out_to * 3.0, -6.4 if up else -7.2, out_to * r.randf_range(0.4, 1.0))
        "bus_across":
            var up := r.randf() < 0.45
            var t := -out_to * (PI / 2.0 + r.randf_range(-0.25, 0.25))
            var x := near_x - out_to * 1.85 + out_to * (2.5 * absf(sin(t)) + 1.5 * absf(cos(t)) + 0.15)
            line.call("bus_wreck", 2 if up else 4, 1 if up else 3, x, 0.0, t, 2.5)
            add.call("car_up_%d" % [2, 4][r.randi() % 2], x + out_to * r.randf_range(1.0, 5.0), 4.6, r.randf_range(-0.25, 0.25))
        "tree":      # its foot off the road, its crown toward the open lane
            var t := -out_to * (PI / 2.0 + r.randf_range(-0.16, 0.16))
            var x := near_x - out_to * 1.85 + out_to * (2.95 * absf(sin(t)) + 1.0 * absf(cos(t)) + 0.2)
            add.call("tree_down_2", x, 0.0, t)
            add.call("tree_down_1", x - sin(t) * 5.6, -cos(t) * 5.6, t)
        _: _small(e, mid, add, some, r)
    if parts.is_empty(): return parts
    if e.big:
        var edge := -INF
        for p in parts: if p.big: edge = maxf(edge, p.z + p.near)
        for p in parts: p.z -= edge
        for i in range(r.randi_range(int(C.litter[0]), int(C.litter[1])) if parts[0].thing.of == "metal" else 0):      # what came off it
            var x: float = LANES[row[r.randi() % row.size()]] + r.randf_range(-1.3, 1.3)
            add.call(["small_part_1", "small_part_2", "small_part_3", "small_part_4", "small_tyre_1", "small_tyre_4", "small_tyre_5", "small_junk_3"][r.randi() % 8], x, r.randf_range(2.2, 9.0), r.randf() * TAU)
        var burning := r.randf() < float(K.get("fire", 0.0))
        if burning or r.randf() < float(K.get("smoke", 0.0)):
            var from: Array = parts.filter(func(p): return p.big and p.thing.has("smoke") and not p.id in ["heli_2", "semi_box_2", "semi_box_4", "bus_wreck_2", "bus_wreck_4"])
            if not from.is_empty():
                var p: Dictionary = from[r.randi() % from.size()]
                p.smokes = true
                p.burns = burning
    return parts

# The small stuff: one thing, or two or three of a kind not far from each other.
func _small(e: Dictionary, x: float, add: Callable, some: Callable, r: RandomNumberGenerator) -> void:
    var n := 1
    if e.kind != "pothole" and r.randf() < float(C.small.more): n = 3 if r.randf() < 0.35 else 2
    var z := 0.0
    for i in range(n):
        add.call(some.call(e.kind, int(C.bits[e.kind].of)), clampf(x + r.randf_range(-0.7, 0.7), -6.4, 6.4), z, r.randf() * TAU if e.kind != "small_cone" else r.randf_range(-0.3, 0.3))
        z -= r.randf_range(7.0, 22.0)
        x = LANES[clampi(run._nearest_lane(x) + [-1, 0, 1][r.randi() % 3], 0, 3)]

func _part(id: String, x: float, z: float, turn: float, paint: String, burnt: bool, look: String, r: RandomNumberGenerator) -> Dictionary:
    var name := id.substr(0, id.rfind("_"))
    var T: Dictionary = C.things[name]
    var all: Array = C.paints.get(T.paint, ["ffffff"])
    var color := Color(paint if paint != "" else String(all[r.randi() % all.size()]))
    if T.paint == "rock": color = Color(String(Game.CFG.scenery.looks[look].rock2)) if Game.CFG.scenery.looks.has(look) else Color("948e88")
    var c := corners(id, turn)
    var wide := span(c, -99.0, 99.0)
    var big := not T.has("up") and not T.has("low")
    var black := float(C.black[0]) if burnt and big and T.of == "metal" else 0.0
    return {"id": id, "thing": T, "big": big, "x": x, "z": z, "turn": turn, "corners": c, "wide": wide, "near": maxf(maxf(c[0].y, c[1].y), maxf(c[2].y, c[3].y)), "far": minf(minf(c[0].y, c[1].y), minf(c[2].y, c[3].y)),
        "tint": color, "black": black, "hit": false, "beside": false, "vel": Vector3.ZERO, "spin": Vector3.ZERO, "smokes": false, "burns": false}

func _lay(p: Dictionary) -> void:
    var n := Node3D.new()
    n.position = Vector3(p.x, 0.0, p.z)
    n.rotation.y = p.turn
    add_child(n)
    run.bend.hold(n)
    var body := RoadProp.make(p.id, 1, p.tint, 0.25, p.black)
    if p.thing.has("low"): body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    n.add_child(body)
    p.node = n
    p.body = body
    p.box = body.mesh.get_aabb()
    p.box.size.y += minf(0.0, p.box.position.y)      # (what lies a little in the road)
    p.box.position.y = maxf(0.0, p.box.position.y)
    if p.smokes:
        var at := Vector3(p.thing.smoke[0], p.thing.smoke[1], p.thing.smoke[2])
        for f in [Fx.smoke(n, at + Vector3(0, 0.3, 0), 2.6 if p.burns or p.id == "heli_1" else 1.7, 26)] + ([Fx.fire(n, at, 1.2)] if p.burns else []): f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # (a puff throws a black disc otherwise)

# ---------- shapes on the road
# The corners of a thing that lies turned, from its own middle: x across, y along the road (toward the traffic).
static func corners(id: String, turn: float) -> PackedVector2Array:
    var s: Array = RoadProp.info(id).solid
    var out := PackedVector2Array()
    for q in [[s[0], s[1]], [s[2], s[1]], [s[2], s[3]], [s[0], s[3]]]: out.append(Vector2(q[0] * cos(turn) + q[1] * sin(turn), q[1] * cos(turn) - q[0] * sin(turn)))
    return out

# How far across the road it reaches between two distances from its own middle: from x to y. x > y = nothing of it is there.
static func span(c: PackedVector2Array, z0: float, z1: float) -> Vector2:
    var lo := INF
    var hi := -INF
    for i in range(4):
        var a := c[i]
        var b := c[(i + 1) % 4]
        if a.y >= z0 and a.y <= z1:
            lo = minf(lo, a.x)
            hi = maxf(hi, a.x)
        for z in [z0, z1]:
            if (a.y - z) * (b.y - z) < 0.0:
                var x := lerpf(a.x, b.x, (z - a.y) / (b.y - a.y))
                lo = minf(lo, x)
                hi = maxf(hi, x)
    return Vector2(lo, hi)

func shuts(p: Dictionary, lane: int, room := -1.0) -> bool:      # does it reach into that lane?
    var r := float(C.clear) if room < 0.0 else room
    return p.big and not p.hit and p.x + p.wide.y > LANES[lane] - r and p.x + p.wide.x < LANES[lane] + r

func open_lanes(parts: Array) -> Array: return range(4).filter(func(l): return not parts.any(func(p): return shuts(p, l)))

# ---------- every frame, after the car has moved
func tick(dt: float, v: float) -> void:
    grace -= dt
    spark_t -= dt
    if not to_read.is_empty(): RoadProp.mesh(to_read.pop_front())
    _come()
    for g in groups:
        for p in g.parts:
            if p.hit: _fly(p, dt, v)
            else:
                p.z += v * dt
                p.node.position.z = p.z
                if p.z + p.near > -S.solid and p.z + p.far < 10.0: _touch(g, p, v)
        if g.drums: _stand(g, v, dt)
        if g.big and not g.passed and g.parts.all(func(p): return p.hit or not p.big or p.z + p.far > 3.0):
            g.passed = true
            met_with.passed += 1
        if g.crowd > 0 and g.parts[0].z > -170.0: _wait_there(g)
    _others()
    _round()
    for g in groups: if g.parts.all(func(p): return p.node.position.z > 45.0): _take(g)
    groups = groups.filter(func(g): return not g.parts.is_empty())
    _bits(dt, v)

func _take(g: Dictionary) -> void:
    for p in g.parts: p.node.queue_free()
    g.parts = []
    _forget(g)
    if g.drums: g.drums.queue_free()
    g.drums = null

# ---------- the car meets something
func _touch(g: Dictionary, p: Dictionary, v: float) -> void:
    if run.trailer and p.big and p.z + p.near > run.trailer.z0 and p.z + p.far < run.trailer.z1: _behind(p, v)
    if p.hit or p.has("done") or p.z + p.far > S.solid: return
    var s := span(p.corners, -S.solid - p.z, S.solid - p.z)
    if s.x > s.y: return
    var over := minf(run.car_x + S.wide, p.x + s.y) - maxf(run.car_x - S.wide, p.x + s.x)
    if over <= 0.0:
        p.beside = true      # alongside: from here it is the car's side that touches it, unless more of it stands before the nose
        return
    if not p.big: _bump(p, s, v)
    elif p.beside and _before(p) < float(C.hit.glance): _scrape(p, s, over, v)
    else: _crash(g, p, maxf(over, _before(p)), v)      # (the first picture of a crash may catch only the tip of what lies turned: the same crash cost 13 or 4.5 then)

func _before(p: Dictionary) -> float:      # how much of it stands right before the car's nose, metres across
    var s := span(p.corners, -S.solid - p.z - 1.2, -S.solid - p.z + 0.4)
    return 0.0 if s.x > s.y else minf(run.car_x + S.wide, p.x + s.y) - maxf(run.car_x - S.wide, p.x + s.x)

func _fast() -> float: return clampf(run.speed / Game.top_speed(), 0.0, 1.0)

# Into it: it is thrown ahead and aside, the heavier the less. A corner just caught costs less than a hit head on.
func _crash(g: Dictionary, p: Dictionary, over: float, v: float) -> void:
    var T: Dictionary = p.thing
    var H: Dictionary = C.hit
    var fast := _fast()
    var full := smoothstep(0.1, 1.0, over)
    var share := lerpf(float(H.corner), 1.0, full) * (float(H.again) if grace > 0.0 else 1.0)
    var away := 1.0 if p.x + (p.wide.x + p.wide.y) / 2.0 > run.car_x else -1.0
    grace = float(H.grace)
    met_with.crash += 1
    _throw(p, Vector3(away * (5.0 + 5.0 * fast), 3.0 + 2.5 * fast, -v * 0.7 * lerpf(0.4, 1.0, full)), Vector3(dice.randf_range(-1.5, -0.5), away * -3.2, away * dice.randf_range(0.6, 1.8)))
    run._hurt(float(T.health) * share * lerpf(1.0, Game.ram_factor(), 0.5) * lerpf(float(H.slowest), 1.0, fast), "wreckage", p.x - run.car_x)
    run.speed *= lerpf(1.0, float(T.keep), fast * share)
    run._hurt_cargo(float(T.cargo) * fast * share, float(T.cargo) * fast * share)
    var at: Vector3 = run.bend.point(S.nose(run.car_x, p.x, 0.7))
    _sound(T.of, 1.0, Vector3(p.x, 0.6, 0.2 - S.solid), true)
    if T.of == "metal": Fx.sparks(run, at, v, 46)
    _burst(p, at, 12, v)
    _scatter(p, at, 5, v)

# Along the side of it: the paint goes, sparks fly, whoever hangs on that side is wiped off, and the car stays outside it.
func _scrape(p: Dictionary, s: Vector2, over: float, v: float) -> void:
    var side := 1.0 if p.x + (s.x + s.y) / 2.0 > run.car_x else -1.0
    run.car_x -= side * over
    if run.car_vx * side > 0.0: run.car_vx = 0.0
    run.rig.position.x = run.car_x
    if spark_t > 0.0: return
    spark_t = 0.09
    grace = maxf(grace, float(C.hit.slide))
    met_with.scrape += 1
    var along := clampf(p.z + (p.near + p.far) / 2.0, 0.6 - S.solid, S.solid - 0.6)
    run._hurt(float(C.hit.scrape) * _fast(), run.size.side_source(along), side)
    if run.over == "": run.speed *= lerpf(1.0, float(C.hit.rub), _fast())
    for z in run.zs: if z.st == "grab" and z.side == side: run._kill(z, true, "ram", side)
    run.feel.shake(0.16)
    Fx.sparks(run, run.bend.point(Vector3(run.car_x + side * (S.wide + 0.05), 0.7, along)), v, 14)
    Sfx.play("bike_scrape", 0.1, 0.3, 0.8, Vector3(run.car_x + side * S.wide, 0.7, along))
    if p.thing.of == "metal": Sfx.play("ram_metal", 0.12, 0.5, 1.2, Vector3(run.car_x + side * S.wide, 0.7, along))

# Over or through something small: it hops off, and that is nearly all.
func _bump(p: Dictionary, s: Vector2, v: float) -> void:
    var T: Dictionary = p.thing
    if T.has("low"):      # only a wheel falls into it
        var wheel := false
        for w in [-S.out, S.out]: wheel = wheel or p.x + s.y > run.car_x + w + 0.02 and p.x + s.x < run.car_x + w - 0.02
        if not wheel: return
    var fast := _fast()
    var away := signf(p.x - run.car_x) if absf(p.x - run.car_x) > 0.15 else (1.0 if dice.randf() < 0.5 else -1.0)
    met_with.bump += 1
    if T.has("low"):
        p.done = true      # (it stays where it is)
        run.feel.heave[1] -= 0.9 * fast
        run.feel.shake(0.3 * fast)
    else:
        _throw(p, Vector3(away * dice.randf_range(1.5, 5.5), float(T.up) * dice.randf_range(0.7, 1.15) * lerpf(0.4, 1.0, fast), -v * dice.randf_range(0.35, 0.85)), Vector3(dice.randf_range(-9, 9), dice.randf_range(-6, 6), dice.randf_range(-9, 9)))
        run.feel.shake(clampf(float(T.weight) * 0.45, 0.05, 0.2) * fast)
    if run.over == "" and float(T.health) > 0.0:
        run._hurt(float(T.health) * lerpf(1.0, Game.ram_factor(), 0.5) * lerpf(float(C.hit.slowest), 1.0, fast), "junk", p.x - run.car_x)
        run._hurt_cargo(float(T.cargo) * fast, float(T.cargo) * fast)
        run.speed *= lerpf(1.0, float(T.keep), fast)
    var at: Vector3 = run.bend.point(Vector3(clampf(p.x, run.car_x - S.wide + 0.1, run.car_x + S.wide - 0.1), 0.4, 0.1 - S.solid))
    _sound(T.of, 0.55 + float(T.weight), Vector3(p.x, 0.4, 0.2 - S.solid), false)
    _burst(p, at, 5, v)
    if T.of in ["wood", "junk"]: _scatter(p, at, 3, v)

# The trailer in tow catches one that the car got past.
func _behind(p: Dictionary, v: float) -> void:
    var z := clampf(p.z + (p.near + p.far) / 2.0, run.trailer.z0, run.trailer.z1)
    var s := span(p.corners, run.trailer.z0 - p.z, run.trailer.z1 - p.z)
    var x: float = run.trailer.x_at(z)
    if s.x > s.y or minf(x + 1.05, p.x + s.y) - maxf(x - 1.05, p.x + s.x) < 0.12: return
    var away := 1.0 if p.x + (s.x + s.y) / 2.0 > x else -1.0
    _throw(p, Vector3(away * 5.0, 2.0, -v * 0.3), Vector3(-0.4, away * -2.4, away * 0.8))
    run._hurt_trailer(float(C.hit.trailer) * _fast() * (float(C.hit.again) if grace > 0.0 else 1.0))
    grace = float(C.hit.grace)
    run.feel.shake(0.4)
    Fx.sparks(run, run.bend.point(Vector3(x + away, 0.8, z)), v, 30)
    _sound(p.thing.of, 0.9, Vector3(x + away, 0.8, z), true)

func _throw(p: Dictionary, vel: Vector3, spin: Vector3) -> void:
    var w: float = maxf(0.5, float(p.thing.weight))
    p.hit = true
    p.vel = vel / w
    p.spin = spin / w if w < 1.5 else spin * Vector3(0.15, 0.6, 0.15)      # long and heavy things swing round, they do not tumble

func _fly(p: Dictionary, dt: float, v: float) -> void:
    var n: Node3D = p.node
    if n.position.z > 45.0: return
    p.vel.y -= float(C.hit.gravity) * dt
    n.position += (p.vel + Vector3(0, 0, v)) * dt
    var low: float = (Transform3D(n.basis, Vector3.ZERO) * p.box).position.y      # its lowest corner, however it lies
    if n.position.y + low > 0.0:
        if p.spin != Vector3.ZERO:
            n.rotate_y(p.spin.y * dt)
            n.rotate_object_local(Vector3.RIGHT, p.spin.x * dt)
            n.rotate_object_local(Vector3.BACK, p.spin.z * dt)
        return
    n.position.y = -low
    var small: bool = p.thing.has("up")
    if p.vel.y < -2.0: _sound(p.thing.of, 0.4 if small else 0.8, n.position, not small)
    p.vel.y = -p.vel.y * (0.45 if p.thing.of == "rubber" else 0.22) if p.vel.y < -1.5 else 0.0
    var slow: float = float(C.hit.drag) * dt
    p.vel.x = move_toward(p.vel.x, 0.0, slow)
    p.vel.z = move_toward(p.vel.z, 0.0, slow * 1.6)
    if small and p.vel.y > 0.0: p.spin *= 0.6
    else:
        p.spin = Vector3(0, move_toward(p.spin.y, 0.0, dt * 4.0), 0)
        n.basis = n.basis.slerp(Basis(Vector3.UP, n.basis.get_euler().y), minf(1.0, dt * 9.0)).orthonormalized()      # it settles the way it lay

# ---------- what it sounds like, and the bits that fly
func _sound(of: String, loud: float, at: Vector3, big: bool) -> void:
    match of:
        "metal":
            if big and loud >= 1.0:
                Sfx.play("crash")
                Sfx.play("glass_shatter", 0.08, 0.2)
            else: Sfx.play("ram_metal", 0.1, 0.06, 0.8 if big else 1.35, at)
        "wood", "junk":
            var snaps: bool = big or of == "wood"
            Sfx.play("hatch_break" if snaps else "ram_metal", 0.12, 0.08, 0.85 if big else 1.5, at)
        "rock":
            Sfx.play("ram_metal", 0.1, 0.08, 0.6 if big else 0.8, at)
            if big and loud >= 1.0: Sfx.play("crash", 0.0, 0.0, 0.8)
        "hole": Sfx.play("ramp_drop", 0.08, 0.1, 1.25, at)
        "straw": Sfx.play("body_thud", 0.1, 0.06, 0.7, at)
        _: Sfx.play("hit" if big else "body_thud", 0.15, 0.06, 1.5, at)

const DUST := {"metal": Color(0.42, 0.3, 0.22, 0.6), "wood": Color(0.62, 0.5, 0.36, 0.6), "rock": Color(0.66, 0.6, 0.52, 0.65), "straw": Color(0.82, 0.7, 0.42, 0.8), "rubber": Color(0.2, 0.19, 0.18, 0.45), "plastic": Color(0.8, 0.76, 0.7, 0.3), "junk": Color(0.7, 0.66, 0.58, 0.5), "hole": Color(0.4, 0.38, 0.35, 0.5)}

func _burst(p: Dictionary, at: Vector3, n: int, v: float) -> void:      # dust, rust, straw, bits of glass, where the player sees it
    var of := String(p.thing.of)
    for i in range(n):
        var bit := of == "metal" and i % 3 == 0
        run.shots.puff(at + Vector3(dice.randf_range(-0.9, 0.9), dice.randf_range(-0.3, 0.5), dice.randf_range(-0.4, 0.4)), Vector3(dice.randf_range(-4, 4), dice.randf_range(1, 5), dice.randf_range(-6, 3)), 0.12 if bit else 0.4, 0.0 if bit else 2.0, dice.randf_range(0.4, 0.9), Color(0.75, 0.82, 0.85, 0.9) if bit else DUST[of])

func _sheet(id: String) -> MultiMeshInstance3D:
    var m := MultiMeshInstance3D.new()
    m.multimesh = MultiMesh.new()
    m.multimesh.transform_format = MultiMesh.TRANSFORM_3D
    m.multimesh.use_colors = true      # (without it the phone renderer reads black)
    m.multimesh.mesh = RoadProp.mesh(id)
    m.multimesh.instance_count = int(C.chunks)
    m.multimesh.visible_instance_count = 0
    m.material_override = RoadProp.material(Color.WHITE, 0.2, 0.0)
    m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    m.custom_aabb = AABB(Vector3(-60, -20, -200), Vector3(120, 80, 260))
    m.visible = false
    add_child(m)
    return m

# Bits of it fly off. at = where the player sees it.
func _scatter(p: Dictionary, at: Vector3, n: int, v: float, hard := 1.0) -> void:
    var kind: int = {"wood": 1, "straw": 1, "rock": 2}.get(p.thing.of, 0)
    if p.thing.of in ["rubber", "plastic", "hole"]: return
    var tone: Color = Color("c8b07c") if p.thing.of == "straw" else (Color("b8925e") if kind == 1 else p.tint)
    if hard > 1.0: tone = tone.darkened(0.45)
    for i in range(n):
        var one := {"kind": kind, "p": at + Vector3(dice.randf_range(-0.8, 0.8), dice.randf_range(0.0, 0.8), dice.randf_range(-0.8, 0.8)), "turn": Basis.from_euler(Vector3(dice.randf() * TAU, dice.randf() * TAU, 0)), "size": dice.randf_range(0.5, 1.25), "tone": tone, "life": dice.randf_range(1.6, 2.6),
            "v": Vector3(dice.randf_range(-6, 6), dice.randf_range(3, 8), dice.randf_range(-0.75, -0.2) * v) * Vector3(hard, hard, 1.0), "spin": Vector3(dice.randf_range(-12, 12), dice.randf_range(-12, 12), dice.randf_range(-12, 12))}
        if chunks.size() < int(C.chunks) * 2: chunks.append(one)
        else:
            chunks[next_chunk] = one
            next_chunk = (next_chunk + 1) % chunks.size()

func _bits(dt: float, v: float) -> void:
    if chunks.is_empty(): return
    var n := [0, 0, 0]
    var left := false
    for c in chunks:
        if float(c.life) <= 0.0: continue
        left = true
        c.life -= dt
        c.v.y -= 12.0 * dt
        c.p += (c.v + Vector3(0, 0, v)) * dt
        if c.p.y < 0.08 and c.v.y < 0.0:
            c.p.y = 0.08
            c.v = Vector3(c.v.x * 0.5, -c.v.y * 0.3 if c.v.y < -1.2 else 0.0, c.v.z * 0.5)
            c.spin *= 0.4
        if n[c.kind] >= int(C.chunks): continue
        c.turn = (Basis.from_euler(c.spin * dt) * c.turn).orthonormalized()
        var m := sheets[c.kind].multimesh
        m.set_instance_transform(n[c.kind], Transform3D(c.turn.scaled(Vector3.ONE * float(c.size)), c.p))
        m.set_instance_color(n[c.kind], c.tone)
        n[c.kind] += 1
    for k in range(3):
        sheets[k].multimesh.visible_instance_count = n[k]
        sheets[k].visible = n[k] > 0
    if not left: chunks.clear()

# ---------- the fuel in front of one
func _fuel(g: Dictionary, r: RandomNumberGenerator) -> void:
    var in_lane := func(l: int) -> Array: return g.parts.filter(func(p): return shuts(p, l, 0.5))
    var shut := range(4).filter(func(l): return not in_lane.call(l).is_empty())
    if shut.is_empty(): return
    g.lane = shut[r.randi() % shut.size()]
    var edge := -INF
    for p in in_lane.call(g.lane): edge = maxf(edge, p.z + p.near)
    g.drums = RoadProp.make("fuel_drums")
    g.drums.position = Vector3(LANES[g.lane] + r.randf_range(-0.35, 0.35), 0.0, edge + float(C.barrel.before))
    g.drums.rotation.y = r.randf() * TAU
    add_child(g.drums)
    run.bend.hold(g.drums)
    # (marked "veh" so nothing treats it as a zombie, "drums" so nothing takes it for a raider; "idle": the crew leaves it to you)
    for p in g.parts:      # (nothing stands in front of it)
        if p.big or absf(p.x - g.drums.position.x) > 1.5 or absf(p.z - g.drums.position.z - 0.8) > 2.2: continue
        p.z += 4.0
        p.node.position.z = p.z
    g.tg = {"veh": true, "drums": true, "prop": self, "who": null, "idle": true, "big": false, "hp": float(C.barrel.hp), "st": "veh", "x": g.drums.position.x, "y": 0.8, "z": g.drums.position.z, "r": 0.8, "from": "V"}
    run.zs.append(g.tg)

func _forget(g: Dictionary) -> void:
    if g.tg.is_empty(): return
    g.tg.st = "dead"      # (run.gd drops it from the list)
    g.tg = {}

func _stand(g: Dictionary, v: float, dt: float) -> void:
    var at: Vector3 = g.drums.position + Vector3(0, 0, v * dt)
    g.drums.position = at
    if not g.tg.is_empty(): g.tg.z = at.z
    if run.over == "" and absf(at.z) < S.solid + 0.6 and absf(at.x - run.car_x) < S.wide + 0.8: blow(g)      # driven into
    elif at.z > 6.0: _forget(g)

func shot(tg: Dictionary, amount: float) -> void:      # a round hit it (scripts/run_raiders.gd passes it on)
    for g in groups:
        if g.tg.is_empty() or not is_same(g.tg, tg): continue
        tg.hp = float(tg.hp) - amount
        if float(tg.hp) <= 0.0: blow(g)
        return

# The fuel goes up: the lane behind it is clear afterward, and so is whatever else stood close.
func blow(g: Dictionary) -> void:
    if g.drums == null: return
    var F: Dictionary = C.barrel
    var at: Vector3 = g.drums.position
    _forget(g)
    g.drums.queue_free()
    g.drums = null
    met_with.blown += 1
    for p in g.parts: if shuts(p, g.lane, 1.0): _send(g, p, at)
    blast(at, float(F.reach))
    run.blast.kill(at, float(F.kills))
    if at.z > -float(F.near) and at.z < float(F.near) and absf(at.x - run.car_x) < float(F.near): run._hurt(float(F.hurts), "fire", at.x - run.car_x)
    boom(at)

# ---------- for anything that blows up (rockets): see the top of the file
# Blows apart what lies in the road within "reach" metres of a point, sets off fuel there, and opens a roadblock. Returns how many pieces went.
# o, for a rocket: line = how far across the road it flew: a wreck it hits goes whole as far as it shuts the car's way there, however long it is; fuel = how near fuel has
# to be to go up with it, if that is further than reach.
func blast(at: Vector3, reach: float, o := {}) -> int:
    var n := 0
    var fuel := maxf(reach + 1.0, float(o.get("fuel", 0.0)))
    for g in groups:
        var whole: bool = o.has("line") and g.parts.any(func(p): return _in_line(p, o.line) and not p.hit and away_from(p, at) < maxf(reach, 2.0))
        for p in g.parts:
            if p.hit or p.thing.has("low") or (away_from(p, at) > reach and not (whole and _in_line(p, o.line))): continue
            _send(g, p, at)
            n += 1
        if g.drums and (g.drums.position * FLAT).distance_to(at * FLAT) < fuel: blow(g)
    return n + run.roadblock.blast(at, reach, run._nearest_lane(o.line) if o.has("line") else -1, fuel)

func _in_line(p: Dictionary, x: float) -> bool: return p.big and p.x + p.wide.y > x - S.wide - 0.4 and p.x + p.wide.x < x + S.wide + 0.4      # does it stand in the way of a car that drives there?

func away_from(p: Dictionary, at: Vector3) -> float:      # metres from a point to the nearest edge of it, on the ground; 0 = the point is in it
    var s: Array = RoadProp.info(p.id).solid
    var q := Vector2(at.x - p.x, at.z - p.z).rotated(p.turn)      # into its own space (its turn runs the other way round seen from above)
    return Vector2(maxf(0.0, maxf(s[0] - q.x, q.x - s[2])), maxf(0.0, maxf(s[1] - q.y, q.y - s[3]))).length()

# One piece is thrown clear, away from the lanes that are open, and is black afterward.
func _send(g: Dictionary, p: Dictionary, at: Vector3) -> void:
    if p.hit: return
    var B: Dictionary = C.blast
    if p.thing.has("up"):
        var off := Vector3(p.x - at.x, 0.0, p.z - at.z).normalized()
        _throw(p, Vector3(off.x * 5.0, dice.randf_range(3.0, 6.0), off.z * 5.0 - 3.0) * 0.5, Vector3(dice.randf_range(-9, 9), dice.randf_range(-6, 6), dice.randf_range(-9, 9)))
        return
    var free := 0.0
    for l in g.open: free += LANES[l]
    var clear := -signf(free) if absf(free) > 0.1 else (signf(p.x - at.x) if absf(p.x - at.x) > 0.3 else (1.0 if dice.randf() < 0.5 else -1.0))      # open on both sides: each to its own
    var w := float(p.thing.weight)
    _throw(p, Vector3(clear * float(B.throw[0]), float(B.throw[1]), float(B.throw[2])) * Vector3(dice.randf_range(0.85, 1.15), dice.randf_range(0.9, 1.1), dice.randf_range(0.6, 1.1)) * pow(w, 0.7), Vector3(-2.2, clear * -3.0, clear * -2.5))
    if p.thing.of in ["metal", "wood", "straw"]:
        p.black = maxf(p.black, float(C.black[1]))
        p.body.material_override = RoadProp.material(p.tint, 0.15, p.black)
    _scatter(p, run.bend.point(Vector3(p.x, 0.9, p.z)), int(B.chunks), 12.0, 1.5)

# What a blast looks and sounds like. size 1 = a barrel of fuel. (How any blast looks: scripts/run_blast.gd)
func boom(at: Vector3, size := 1.0) -> void:
    run.blast.boom(at, 6.6 * size, 1.0, {"sparks": 60})
    Sfx.play("mine_blast", 0.05, 0.0, 0.85, at)
    run.feel.shake(float(Game.CFG.feel.knock.boost) * 1.4 * size)

# The first thing in the road that something "thick" metres thick runs into on its way from a to b: {} or {at, piece (null = fuel or part of a roadblock)}.
func met(a: Vector3, b: Vector3, thick := 0.3) -> Dictionary:
    var best := 2.0
    var out := {}
    var solid := []
    var front := minf(a.z, b.z) - thick - 1.0      # what lies wholly further on or further back is passed over at once: with a launcher on the car this is asked all the time
    var back := maxf(a.z, b.z) + thick + 1.0
    for g in groups:
        for p in g.parts:
            if p.hit or p.thing.has("low") or not p.big or p.z + p.near < front or p.z + p.far > back: continue
            var s: Array = RoadProp.info(p.id).solid
            solid.append([AABB(Vector3(s[0], 0.0, s[1]), Vector3(s[2] - s[0], s[4], s[3] - s[1])), Transform3D(Basis(Vector3.UP, p.turn), Vector3(p.x, 0.0, p.z)), p])
        if g.drums: solid.append([AABB(Vector3(-0.7, 0.0, -0.7), Vector3(1.4, 1.2, 1.4)), Transform3D(Basis.IDENTITY, g.drums.position), null])
    solid.append_array(run.roadblock.solid())
    for q in solid:
        var into: Transform3D = q[1].affine_inverse()
        var k := _enters(q[0].grow(thick), into * a, into * b)
        if k < best:
            best = k
            out = {"at": a.lerp(b, k), "piece": q[2]}
    return out

static func _enters(box: AABB, a: Vector3, b: Vector3) -> float:      # share of the way at which a line comes into a box; 9 = it does not
    var t0 := 0.0
    var t1 := 1.0
    for i in range(3):
        var d := b[i] - a[i]
        var lo := box.position[i]
        var hi := box.end[i]
        if absf(d) < 1e-6:
            if a[i] < lo or a[i] > hi: return 9.0
            continue
        t0 = maxf(t0, minf((lo - a[i]) / d, (hi - a[i]) / d))
        t1 = minf(t1, maxf((lo - a[i]) / d, (hi - a[i]) / d))
    return t0 if t0 <= t1 else 9.0

# Where a round that hits nobody ends on a wreck, as the player sees it: how far along its way, or "far" if there is none.
func stops(from: Vector3, dir: Vector3, far: float, seen: bool) -> float:
    if not groups.any(func(g): return g.big and g.parts.any(func(p): return p.big and not p.hit and p.z < 8.0 and p.z + p.near > -far)): return far
    var was := from
    var step := 3.0      # a stretch at a time, because the road bends and the round does not
    var d := 0.0
    while d < far:
        d = minf(far, d + step)
        var now := from + dir * d
        var hit := met(was - run.bend.at(was.z), now - run.bend.at(now.z), 0.0) if seen else met(was, now, 0.0)
        if not hit.is_empty() and hit.piece != null: return maxf(0.5, d - step + (hit.at - (was - run.bend.at(was.z) if seen else was)).length())
        was = now
    return far

# ---------- what the others have to know
# A big one is on the road ahead: no event starts until the car is past it.
func in_way() -> bool: return groups.any(func(g): return g.big and not g.passed)

func ahead_secs() -> float:      # until the car gets to the next big one, seconds; INF = none out
    var out := INF
    for g in groups: if g.big and not g.passed: out = minf(out, maxf(0.0, -g.parts[0].z - 40.0) / maxf(4.0, run.road_v()))
    return out

func beside(z: float, room: float) -> bool: return groups.any(func(g): return g.big and not g.passed and g.parts.any(func(p): return p.big and p.z + p.near > z - room and p.z + p.far < z + room))      # does one lie within so many metres of that distance?

func near() -> bool: return groups.any(func(g): return g.big and g.parts.any(func(p): return p.big and not p.hit and p.z + p.near > -run.road_v() * 2.0 and p.z + p.far < 4.0))      # you are getting round one right now

func taken(z: float, room: float) -> Array:      # lanes in which something lies round that distance (pickups keep out)
    var out := []
    for g in groups: for p in g.parts:
        if p.hit or p.z + p.near < z - room or p.z + p.far > z + room: continue
        for l in range(4): if p.x + p.wide.y > LANES[l] - 1.2 and p.x + p.wide.x < LANES[l] + 1.2 and not out.has(l): out.append(l)
    return out

# How much the driver minds each lane (run._ai_drive). What is on the far side of one costs too, once there is no time left to cross in front of it: he stays where
# he is then, whatever else comes at him there. If the one ahead shuts his own lane he goes for the nearest that is free, however late it is.
func danger(d: Array) -> void:
    var v: float = run.road_v()
    for g in groups:
        if g.get("unseen", false): continue      # (the playtest tools: a driver who misses one)
        var shut := [false, false, false, false]
        var over := [0.0, 0.0, 0.0, 0.0]      # what getting across to that lane costs
        var mine := false
        for p in g.parts:
            if p.hit or p.z + p.near < -float(C.ai.look) * (1.0 if p.big else 0.5) or p.z + p.far > (_tail() if p.big else S.solid + 0.8): continue
            var to_it := maxf(0.0, -(p.z + p.near) - S.solid - (float(C.barrel.before) + 1.0 if g.drums else 0.0))
            mine = mine or p.big and p.x + p.wide.y > run.car_x - S.wide - 0.25 and p.x + p.wide.x < run.car_x + S.wide + 0.25
            for l in range(4):
                var x: float = LANES[l]
                if p.x + p.wide.y > x - S.wide - 0.25 and p.x + p.wide.x < x + S.wide + 0.25:
                    if p.big: shut[l] = true
                    else: d[l] += float(C.ai.small)
                elif p.big and p.x + p.wide.y > minf(x, run.car_x) - S.wide - 0.25 and p.x + p.wide.x < maxf(x, run.car_x) + S.wide + 0.25:
                    if to_it < v * 0.35: over[l] = 100.0
                    elif to_it < v * (float(C.ai.turn) + absf(x - run.car_x) / float(C.ai.across)): over[l] = maxf(over[l], 50.0)
        for l in range(4): d[l] += 100.0 if shut[l] else (minf(over[l], 50.0) if mine else over[l])

func _tail() -> float: return run.trailer.z1 + 1.0 if run.trailer else S.solid + 0.8      # so far behind the car's middle one no longer matters

# Where the car may be thrown while something hangs on it: never into what lies beside it or right ahead.
func hold(to: float) -> float:
    for g in groups:
        if g.get("unseen", false): continue
        for p in g.parts:
            if not p.big or p.hit or p.z + p.near < -run.road_v() * float(C.ai.hold) - 8.0 or p.z + p.far > _tail(): continue
            var a: float = p.x + p.wide.x - S.wide - 0.35
            var b: float = p.x + p.wide.y + S.wide + 0.35
            if run.car_x <= a: to = minf(to, a)
            elif run.car_x >= b: to = maxf(to, b)
            elif not g.open.is_empty():      # it is in the way: out into the nearest free lane
                var best: int = g.open[0]
                for l in g.open: if absf(LANES[l] - run.car_x) < absf(LANES[best] - run.car_x): best = l
                return LANES[best]
    return to

# ---------- the dead and the raiders
func _wait_there(g: Dictionary) -> void:      # some of the next small ones wait behind it instead of coming down the road
    var shut := range(4).filter(func(l): return not g.open.has(l))
    var back := INF
    for p in g.parts: if p.big: back = minf(back, p.z + p.far)
    for i in range(g.crowd): run.wait_here(LANES[shut[(i * 2 + g.parts.size()) % shut.size()]] + dice.randf_range(-1.0, 1.0), back - 1.5 - 2.5 * i)
    g.crowd = 0

func _round() -> void:      # they walk round a wreck, not through it
    var solid := []
    for g in groups: for p in g.parts: if p.big and not p.hit and p.z > -160.0 and p.z < 12.0: solid.append(p)
    if solid.is_empty(): return
    for z in run.zs:
        if z.has("veh") or not z.st in ["walk", "wait"] or absf(z.x) > 8.6: continue
        for p in solid:
            if z.z > p.z + p.near + z.r or z.z < p.z + p.far - z.r: continue
            var s := span(p.corners, z.z - p.z - z.r, z.z - p.z + z.r)
            if s.x > s.y or z.x < p.x + s.x - z.r or z.x > p.x + s.y + z.r: continue
            var to: float = p.x + s.x - z.r - 0.05 if z.x - p.x < (s.x + s.y) / 2.0 else p.x + s.y + z.r + 0.05
            z.x = move_toward(z.x, to, 0.3)

func _others() -> void:      # a raider or the one you race runs over what lies there
    var at := []
    for c in run.raiders.cars: at.append(Vector2(c.x, c.z))
    if run.race.busy(): at.append(Vector2(run.race.rx, run.race.rz))
    if at.is_empty(): return
    for g in groups:
        for p in g.parts:
            if p.hit or p.thing.has("low"): continue
            for q in at:
                if absf(q.y - p.z) < 2.0 + (p.near if p.big else 0.3) and absf(q.x - p.x) < 0.9 + (p.wide.y if p.big else 0.3):
                    var away := 1.0 if p.x > q.x else -1.0
                    _throw(p, Vector3(away * dice.randf_range(3.0, 7.0), dice.randf_range(2.5, 5.0), -run.road_v() * 0.6), Vector3(dice.randf_range(-5, 5), away * -3.0, dice.randf_range(-5, 5)))
                    _sound(p.thing.of, 0.7, Vector3(p.x, 0.5, p.z), p.big)
                    break
