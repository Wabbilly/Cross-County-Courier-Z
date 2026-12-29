class_name RunWings
extends Node3D
# Something with wings that crosses the road in the Pine Barrens, now and then (note N62). It is only there to be seen: it touches nothing, makes no sound,
# and no text anywhere says what it was. The numbers are in Game.CFG.scenery.wings (scripts/scenery_jersey.gd).
#   mile     where on this trip the car meets it. Settled when the trip begins, by the trip's own number, so a test can ask (plan: -1 = not on this trip).
# Three shapes of one plain material that every run has ready (RunShapes), so nothing new has to be prepared the moment it comes.

static var always := OS.get_cmdline_user_args().has("--wings")      # on every trip that has enough pines: `-- --wings`, the tests and the pictures

var run: Node
var C: Dictionary = Game.CFG.scenery.wings
var mile := -1.0
var t := -1.0                  # seconds since it left the trees
var from := -1.0               # the side it comes from
var wings := []

static func attend(r: Node) -> void:      # the one line in scripts/run.gd
    var at := plan(r.run, r.track, int(Game.state.get("runs", 0)))
    if at < 0.0: return
    var w := RunWings.new()
    w.run = r
    w.mile = at
    r.add_child(w)

# The pines of a trip, as [from, to] miles, the longest stretch of them.
static func pines(track: Dictionary) -> Vector2:
    var best := Vector2.ZERO
    for s in track.get("looks", []):
        if String(s.look) == String(Game.CFG.scenery.wings.look) and float(s.to) - float(s.from) > best.y - best.x: best = Vector2(float(s.from), float(s.to))
    return best

static func plan(trip: Dictionary, track: Dictionary, number: int) -> float:
    var c: Dictionary = Game.CFG.scenery.wings
    if trip.has("gate"): return -1.0
    var p := pines(track)
    if (p.y - p.x) * Game.trip_mpm(trip) < float(c.least): return -1.0
    var rng := RandomNumberGenerator.new()
    rng.seed = hash("wings %s %d" % [trip.stops, number])
    rng.randi()
    if rng.randf() > float(c.odds) and not always: return -1.0
    var from := lerpf(p.x, p.y, 0.2)
    var to := lerpf(p.x, p.y, 0.75)
    for m in track.get("landmarks", []):
        if m.kind != "toll_plaza": continue
        var before := float(m.at) - float(c.clear) / Game.trip_mpm(trip)
        if before - from > to - float(m.at): to = minf(to, before)
        else: from = maxf(from, float(m.at))
    return lerpf(from, to, rng.randf()) if from < to else -1.0

func _ready() -> void:
    visible = false
    from = -1.0 if hash("side %f" % mile) % 2 == 0 else 1.0
    add_child(_piece(body()))
    for side in [-1.0, 1.0]:
        var inner := _piece(wing(side, false))
        inner.position = Vector3(side * 0.28, 0.22, -0.35)
        add_child(inner)
        var outer := _piece(wing(side, true))
        outer.position = Vector3(side * REACH, 0.0, 0.0)
        inner.add_child(outer)
        wings.append([side, inner, outer])

func _piece(parts: Array) -> MeshInstance3D:
    var m := MeshInstance3D.new()
    m.mesh = RunShapes.build(parts)
    m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    m.layers = RunScenery.NOT_MIRROR
    return m

func _process(dt: float) -> void:
    if run.over != "":
        visible = false
        return
    if t < 0.0:
        if float(run.prog) < mile: return
        t = 0.0
        visible = true
    t += dt
    var k := t / float(C.seconds)
    if k >= 1.0:      # back among the trees, and that was it
        visible = false
        return queue_free()
    place(k)

# Where it is after this share of its flight: out of the trees, up over the road and down again, a little along with the car.
func place(k: float) -> void:
    var wide := float(C.wide)
    var x := from * lerpf(wide, -wide, k)
    var y := float(C.low) + (float(C.high) - float(C.low)) * sin(PI * clampf(k * 1.15 - 0.05, 0.0, 1.0))
    var z := -(float(C.ahead) - float(C.closer) * k) + sin(k * 7.0) * 1.5
    var ahead := Vector3(-from * wide * 2.0, cos(PI * k) * (float(C.high) - float(C.low)) * PI, float(C.closer) - float(Game.CFG.world_speed) * float(C.seconds))
    var beat := t * TAU * float(C.beats)
    var up := sin(beat) * 0.62 + 0.12
    transform = Transform3D(Basis.looking_at(ahead, Vector3.UP) * Basis(Vector3.BACK, from * 0.22 * cos(k * PI)), run.bend.point(Vector3(x, y - sin(beat) * 0.28, z)))
    for w in wings:
        w[1].basis = Basis(Vector3.BACK, w[0] * up)
        w[2].basis = Basis(Vector3.BACK, w[0] * (sin(beat - 0.9) * 0.55 + 0.1))

# ---------- its shape, metres, looking to -z. Dark all over: at that distance only the outline is seen.
const REACH := 2.0
const HIDE := "2c2420"
const SKIN := "3a2c28"
const BONE := "1f1a18"

static func body() -> Array:
    return [["ball", [0, 0, 0.1], [0.46, 0.52, 1.35], HIDE], ["ball", [0, 0.1, -0.75], [0.4, 0.46, 0.7], HIDE],
        ["cyl", [0, 0.62, -1.45], [0.24, 0.15, 1.35], HIDE, [-52, 0, 0]],      # a long neck
        ["ball", [0, 1.06, -2.12], [0.17, 0.21, 0.36], HIDE], ["cyl", [0, 0.94, -2.52], [0.15, 0.08, 0.62], HIDE, [-78, 0, 0]],      # a long head
        ["cyl", [-0.12, 1.4, -1.98], [0.05, 0.0, 0.5], BONE, [28, 0, 16]], ["cyl", [0.12, 1.4, -1.98], [0.05, 0.0, 0.5], BONE, [28, 0, -16]],
        ["cyl", [0, 0.05, 2.0], [0.15, 0.07, 1.8], HIDE, [82, 0, 0]], ["cyl", [0, 0.32, 3.3], [0.07, 0.04, 1.1], HIDE, [68, 0, 0]], ["poly", [0, 0.5, 3.9], [[-0.3, -0.25], [0.3, -0.25], [0.0, 0.45]], BONE, 0.06, [-20, 0, 0]], ["poly", [0, 0.5, 3.92], [[-0.3, -0.25], [0.3, -0.25], [0.0, 0.45]], BONE, 0.06, [160, 0, 0]],
        ["cyl", [-0.24, -0.62, 0.75], [0.07, 0.13, 1.0], HIDE, [38, 0, 0]], ["cyl", [0.24, -0.62, 0.95], [0.07, 0.13, 1.0], HIDE, [52, 0, 0]],      # legs that hang
        ["cyl", [-0.24, -1.2, 1.2], [0.09, 0.05, 0.6], BONE, [18, 0, 0]], ["cyl", [0.24, -1.1, 1.55], [0.09, 0.05, 0.6], BONE, [30, 0, 0]],
        ["cyl", [-0.2, -0.5, -0.8], [0.05, 0.09, 0.7], HIDE, [46, 0, 0]], ["cyl", [0.2, -0.5, -0.8], [0.05, 0.09, 0.7], HIDE, [30, 0, 0]]]

# One half of a wing, a sheet of skin between bones. +y of the outline is forward. Both faces, because it is seen from below.
static func wing(side: float, outer: bool) -> Array:
    var o := [[0.0, -0.85], [0.95, -0.5], [REACH, -1.05], [REACH, 0.75], [0.0, 0.5]] if not outer else [[0.0, -1.05], [0.75, -0.42], [1.35, -1.0], [1.85, -0.2], [2.75, 0.05], [1.3, 1.0], [0.0, 0.75]]
    var top := o.map(func(q): return [q[0] * side, q[1]])
    var under := o.map(func(q): return [q[0] * side, -q[1]])
    if side < 0.0: top.reverse()
    else: under.reverse()
    var far := Vector2(REACH, 0.75) if not outer else Vector2(1.3, 1.0)
    var near := Vector2(0.0, 0.5) if not outer else Vector2(0.0, 0.75)
    var mid := (far + near) / 2.0
    var turn := rad_to_deg(atan2(far.y - near.y, far.x - near.x))
    var out := [["poly", [0, 0, 0], top, SKIN, 0.05, [-90, 0, 0]], ["poly", [0, 0, 0], under, SKIN, 0.05, [90, 0, 0]], ["box", [mid.x * side, 0.0, -mid.y], [near.distance_to(far) + 0.1, 0.13, 0.13], BONE, [0, turn * side, 0]]]
    if outer: out.append(["box", [2.0 * side, 0.0, -0.52], [1.75, 0.09, 0.09], BONE, [0, -33.0 * side, 0]])
    return out
