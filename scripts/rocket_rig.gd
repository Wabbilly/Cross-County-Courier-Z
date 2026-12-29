class_name RocketRig
extends Node3D
# The rocket launcher under the nose (note N57), bolted on for good: the tubes run along under the car and come out through a saddle plate on the valance's
# lower edge, tucked up so that they hang as little as they can and still show from the front (Billy, Dec 27: "more snug", "a little smaller").
# Every front end leaves room for them: the first car's plow is the lowest, 0.30 m, and the tubes' tops are at 0.285. Car space: x forward, y up, z toward the gun side.
# Where they end on the car is all the rest of the game asks (mouths()): the rockets and their smoke start there. The launchers are the same on every car; where one hangs
# and how long its tubes are is in the car's file ("rockets", scripts/cars), measured as claude/new-car-playbook.md says under "Rockets".

const R := [0.0, 0.0505, 0.048, 0.075, 0.0715]       # tube radius by tier
const Z := [[], [0.0], [-0.112, 0.112], [0.0], [-0.13, 0.13]]
const NOSE := ["343436", "6b6f35", "93301f", "bdb6a2"]      # the rockets' tips by warhead

static var _made := {}

var arm: Node3D
var mesh: MeshInstance3D
var tier := 0
var k := 0.0                                         # how far it is still kicked back
var still := false                                   # in the garage: it never kicks
var out := false:                                    # in a run: it has just fired. In the garage: its page is open
    set(v):
        if v and not out and not still: k = 1.0
        out = v
var lamp: SpotLight3D

static func fit(rig: CarRig, look: Dictionary) -> RocketRig:
    var r: RocketRig = rig.get_meta("rockets") if rig.has_meta("rockets") else null
    var want := int(look.get("rocket", 0))
    var on: Dictionary = rig.car.rockets
    if r == null:
        if want == 0: return null
        r = RocketRig.new()
        rig.part("Body").add_child(r)
        r.position = on.at
        r.arm = Node3D.new()
        r.add_child(r.arm)
        r.mesh = MeshInstance3D.new()
        r.mesh.material_override = CarExtras.paint()
        r.mesh.layers = CarRig.ON_CAR | CarRig.ON_NOSE
        r.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        r.arm.add_child(r.mesh)
        r.still = rig.close_up
        if rig.close_up:      # a lamp on the garage floor while its page is open. (A spot, like the garage's own: with a light of another kind every surface of the car needs another shader)
            r.lamp = SpotLight3D.new()
            r.lamp.visible = false
            r.lamp.position = on.lamp - on.at
            r.lamp.basis = Basis.looking_at(-r.lamp.position)
            r.lamp.spot_range = 2.6
            r.lamp.spot_angle = 80.0
            r.lamp.spot_angle_attenuation = 0.05      # (as bright everywhere in front of it)
            r.lamp.light_energy = 1.5
            r.lamp.light_color = Color("ffdcb0")
            r.add_child(r.lamp)
        rig.set_meta("rockets", r)
    r.tier = want
    r.visible = want > 0
    if want > 0: r.mesh.mesh = _mesh(rig.car, want, clampi(int(look.get("warhead", 0)), 0, 3), _top(on, int(look.get("front", 0))))
    return r

func _process(dt: float) -> void:      # it kicks back when it fires, and settles
    if k > 0.0:
        k = move_toward(k, 0.0, dt / 0.3)
        arm.position.x = -0.045 * k * k
    if lamp: lamp.visible = out

# How high the tops of the tubes are: the same for every front end, or one number for each.
static func _top(on: Dictionary, front: int) -> float: return float(on.top[front]) if on.top is Array else float(on.top)

# Where the tubes of the launcher in this look end, seen from the middle of the car as a run counts: x = to the gun side, y = up, z = ahead (negative).
static func mouths(car: Dictionary, look: Dictionary) -> Array:
    var t := int(look.rocket)
    var y := _top(car.rockets, int(look.get("front", 0))) - float(R[t])
    return Z[t].map(func(z): return Vector3(z, y, -float(car.rockets.tip)))

static func _mesh(car: Dictionary, t: int, head: int, top: float) -> ArrayMesh:
    var key := "%s %d%d %.3f" % [car.id, t, head, top]
    if _made.has(key): return _made[key]
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var on: Dictionary = car.rockets
    var from: Vector3 = on.at      # what its parts are measured from
    var r: float = R[t]
    var y: float = top - r - from.y
    var x1: float = float(on.tip) - from.x
    var x0 := x1 - float(on.long)
    var skin: String = ["", "6e4430", "535d40", "3b3e41", "8a7a5b"][t]
    var dark: String = ["", "3f281c", "353d2a", "232527", "5c4f3a"][t]
    for z in Z[t]:
        CarExtras._tube(st, [Vector3(x0, y, z), Vector3(x1, y, z)], r, skin, 16)
        CarExtras._tube(st, [Vector3(x1 - 0.05, y, z), Vector3(x1 + 0.004, y, z)], r * 1.13, dark, 16)                   # muzzle ring
        CarExtras._tube(st, [Vector3(x1 + 0.004, y, z), Vector3(x1 + 0.006, y, z)], r * 0.94, "0d0c0b", 16)             # the bore
        var n := r * 0.8                                                                                                 # the rocket's tip in it
        CarExtras._tube(st, [Vector3(x1 - 0.02, y, z), Vector3(x1 + r * 0.35, y, z), Vector3(x1 + r * 0.95, y, z), Vector3(x1 + r * 1.25, y, z)], [n, n * 0.86, n * 0.42, n * 0.08], NOSE[head], 14)
        if head > 0: CarExtras._tube(st, [Vector3(x1 + r * 0.2, y, z), Vector3(x1 + r * 0.42, y, z)], n * 0.93, ["", "b8921f", "c9bfa6", "35608f"][head], 14)
        for k in ([0.1, 0.48, 0.82] if t == 1 else [0.16, 0.82]):                                                      # clamps, so far along the tube
            var x: float = x0 + float(k) * float(on.long)
            CarExtras._tube(st, [Vector3(x, y, z), Vector3(x + 0.03, y, z)], r * 1.14, "77736a" if t == 1 else dark, 16)
            CarExtras._bolt(st, Vector3(x + 0.015, y - r * 1.14, z), Vector3.DOWN, 1.0)
        if t >= 3:
            CarExtras._tube(st, [Vector3(x1 - 0.17, y, z), Vector3(x1 - 0.1, y, z)], r * 1.02, "b58d22" if t == 3 else "8c2f20", 16)
            CarExtras._tube(st, [Vector3(x0 - 0.07, y, z), Vector3(x0, y, z)], [r * 1.25, r * 1.05], dark, 16)            # the breech
    var wide: float = absf(float(Z[t][-1])) + r + 0.01
    var lip: float = float(on.lip) - from.y                   # the valance's lower edge
    var plate: float = float(on.plate) - from.x
    # the saddle plate on the valance, over the tubes
    CarExtras._box(st, Vector3(plate, lip + 0.036, 0), Vector3(0.014, 0.098, wide * 2.0 + 0.07), "4c4a46", Vector3(0, 0, -0.32))
    for s in [-1.0, 1.0]:
        for h in [0.012, 0.066]: CarExtras._bolt(st, Vector3(plate + 0.008 + (h - 0.036) * 0.33, lip + h, s * (wide + 0.018)), Vector3(1, -0.3, 0).normalized(), 1.0)
    # two hangers up to the crossmember, and a rail down either side
    for at in on.hangers:
        var x: float = float(at) - from.x
        CarExtras._box(st, Vector3(x, y - r * 1.06, 0), Vector3(0.045, 0.01, wide * 2.0 + 0.016), "4c4a46")
        for s in [-1.0, 1.0]: CarExtras._box(st, Vector3(x, (y - r + 0.05) * 0.5, s * (wide + 0.003)), Vector3(0.045, absf(y - r - 0.05), 0.01), "4c4a46")
    var rail: float = float(on.rail[0]) - from.x
    var long := float(on.rail[1])
    for s in [-1.0, 1.0]: CarExtras._box(st, Vector3(rail, y - 0.004, s * (wide + 0.004)), Vector3(long, 0.028, 0.012), "57544e")
    if t == 4: CarExtras._box(st, Vector3(rail - 0.05, y, 0), Vector3(long, r * 1.3, 0.08), "6d5d42")      # what holds the two together
    if t == 2: CarExtras._box(st, Vector3(rail - 0.05, y - 0.01, 0), Vector3(long * 0.88, 0.014, 0.16), "4d5a38")
    _made[key] = st.commit()
    return _made[key]

# A rocket on its own: for the road and for the pegboard. Lies along +x, its middle at 0. big = the wide one.
static func rocket(big: bool, head: int) -> ArrayMesh:
    var key := "r%d%d" % [int(big), head]
    if _made.has(key): return _made[key]
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var r := 0.07 if big else 0.044
    var l := 0.62 if big else 0.56
    var body: String = ["5d5b54", "535d40", "6e3526", "97917f"][head]
    CarExtras._tube(st, [Vector3(-l * 0.5, 0, 0), Vector3(l * 0.24, 0, 0)], r, body, 14)
    CarExtras._tube(st, [Vector3(l * 0.24, 0, 0), Vector3(l * 0.4, 0, 0), Vector3(l * 0.52, 0, 0), Vector3(l * 0.58, 0, 0)], [r * 1.12, r * 0.95, r * 0.45, r * 0.06], NOSE[head], 14)
    CarExtras._tube(st, [Vector3(l * 0.1, 0, 0), Vector3(l * 0.16, 0, 0)], r * 1.03, ["7a766c", "b8921f", "c9bfa6", "35608f"][head], 14)
    CarExtras._tube(st, [Vector3(-l * 0.56, 0, 0), Vector3(-l * 0.5, 0, 0)], [r * 0.62, r * 0.8], "2a2826", 12)
    for i in range(4):
        var a := TAU * i / 4.0 + PI / 4.0
        CarExtras._box(st, Vector3(-l * 0.42, cos(a) * r * 1.6, sin(a) * r * 1.6), Vector3(l * 0.17, r * 1.5, 0.007), "3c3a36", Vector3(a, 0, 0))
    _made[key] = st.commit()
    return _made[key]
