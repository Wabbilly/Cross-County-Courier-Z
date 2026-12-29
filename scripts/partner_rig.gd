class_name PartnerRig
extends RefCounted
# A partner on his feet with a rifle in his hands, for a car whose gun is of the kind "partner" (the convertible). Brought over from its Dev Tool page (convertible/partner.js):
# the same poses, to the millimetre (tools/car_pipeline/convertible/check_partner.gd compares them).
# The game says what is going on: nothing around, something to shoot at, a finger on the gun, an empty magazine, a hard turn. What he does about it is in here: when he gets up and when he
# stays low, how he rests, ducks and holds on, and how low he can aim without pointing the rifle at the car or the driver. Nothing in here decides who gets hit.
# Headings are degrees: 0 = ahead, 90 = his door, 180 = behind, 270 = over the driver. His own space: the soles of his boots at y 0, x ahead of him, z to his right.
# What belongs to the car (where he stands, what he holds on to, the rifles) is in its file, "gun". How low he can aim over which part is in partner.json beside the model.

# three ways to stand, and everything between them
#   x y z: his hips; py pt: how the pelvis is turned and tipped; yaw roll lean: how his chest is turned off his line of fire, and leans into it; nod tilt: his head; bx by bz: where the butt sits off his shoulder joint; bt: the slope of his belt
enum {X, Y, Z, PY, PT, YAW, ROLL, LEAN, NOD, TILT, BX, BY, BZ, BT}
const UP := [0.0, 0.9, 0.0, -0.524, 0.052, -0.7, 0.07, 0.15, 0.2, 0.38, 0.06, 0.04, -0.052, 0.0]
const LOW := [-0.105, 0.715, 0.0, -0.593, 0.244, -0.72, 0.09, 0.47, 0.0, 0.38, 0.058, 0.052, -0.052, 0.1]
const DUCK := [-0.16, 0.595, 0.0, -0.48, 0.4, -0.62, 0.06, 0.8, 0.0, 0.38, 0.058, 0.052, -0.052, 0.24]
# his build, as the model has it: the pelvis, then hip, knee and ankle of the left leg and the right one as he stands straight; the shoulders; upper arm, forearm, hand
const PELVIS := Vector3(0, 0.93, 0)
const LEGS := [[Vector3(0, 0.93, -0.092), Vector3(0.012, 0.51, -0.098), Vector3(-0.02, 0.085, -0.1)], [Vector3(0, 0.93, 0.092), Vector3(0.012, 0.51, 0.098), Vector3(-0.02, 0.085, 0.1)]]
const FEET := [[Vector3(0.07, 0.085, -0.122), 0.12, Vector3(1, 0, -0.08)], [Vector3(-0.158, 0.085, 0.11), -0.66, Vector3(0.82, 0, 0.57)]]      # where they stand, and which way toes and knees point
const CHEST := Vector3(0, -0.95, 0)      # from where his chest turns down to his soles
const SHOULDER := Vector3(0, 1.445, 0.185)
const ARM := [0.3, 0.28, 0.075]
# how each hand lies on what it holds: the hand's direction, and its palm's
const GRAB := 0.0547                     # from the wrist to the middle of what the right hand holds, and the left one
const GRAB_L := 0.06
const GUARD := [Vector3(0.1, 0.40776, 0.913089), Vector3(0, 0.913089, -0.40776)]
const MAG := [Vector3(-0.15, 0.1, 0.983), Vector3(-0.985, 0, -0.15)]
const BELT_PT := [[2.45, 2.55], [-2.35, -2.45]]      # the straps: where on the belt, where on the floor (round him, radians)
const BELT_HIP := Vector3(0.1, 0.175, -0.225)        # where the fresh magazine comes from
# changing the magazine, as shares of the time it takes: hand to it, out, away, a fresh one from the belt, in, back to the front grip
const MAG_OUT := [0.03, -0.108, -0.012, 0.26]
const BOW := [0.05, -0.2]                # how far the hand swings out past his chest on the way, ahead and down
const TUCK := Vector3(0.015, -0.185, 0.045)
const ELBOW := 10.0                      # the fastest an elbow swings round, radians a second
const CALM := 0.8                        # seconds he keeps aiming after the last one is gone
# out of rifle ammo: where the rifle hangs on his back (its middle, from where his chest turns; which way barrel and side lie), how far out it swings on the way there, and the handgun in both hands, ahead of where his chest turns
const SLUNG := [Vector3(-0.2, 0.27, 0.02), Vector3(0, 0.94, -0.342), Vector3(-1, 0, 0)]
const SWING := 0.2
const HOLD := Vector3(0.47, 0.565, 0.035)
const HIP := Vector3(-0.08, 0.02, 0.225)

static var tables := {}                  # car -> partner.json

# a value that moves the way something with weight does: it speeds up and slows down. t = about how long it takes, top = its top speed
class Glide:
    var x := 0.0
    var v := 0.0
    func _init(at := 0.0) -> void: x = at
    func to(goal: float, t: float, dt: float, top := 1e9) -> float:
        var w := 2.0 / t
        var k := w * dt
        var e := 1.0 / (1.0 + k + 0.48 * k * k + 0.235 * k * k * k)
        var c := clampf(x - goal, -top * t, top * t)
        var q := (v + w * c) * dt
        v = (v - w * q) * e
        x = x - c + (c + q) * e
        return x
    func put(at: float) -> void:
        x = at
        v = 0.0

class Pose:                              # one way to hold the rifle: how the chest is turned, where the rifle is, which way his head looks (his own space)
    var r := Vector3.ZERO
    var p := Vector3.ZERO
    var q := Quaternion.IDENTITY
    var h := Quaternion.IDENTITY

class Arm:
    var s := 1.0
    var up: Node3D
    var lo: Node3D
    var hand: Node3D
    var shapes := {}
    var sh := Vector3.ZERO
    var tgt := Vector3.ZERO
    var hd := Vector3.RIGHT
    var pn := Vector3.RIGHT
    var pole := Vector3.DOWN
    var on := true
    var el := Vector3.ZERO
    var wrist := Vector3.ZERO
    var fall := 0.0                      # how much too far away the target is
    var bend := Vector3.ZERO             # which way his elbow points, seen from the plate he stands on

# ---------- what the game tells him, before each update()
var mode := "rest"                       # "rest" nothing to shoot at, "aim" there is, "hand" you are on the gun
var heading := 0.0                       # where the rifle has to point now, and
var goal := 0.0                          # where it is turning to: his eyes are there first
var elev := 0.0                          # how far up, radians. By himself he works that out from
var target := Vector3.INF                # what he shoots at, in the car's space, and
var tall := 0.0                          # how much higher he may hit it (aim_at)
var hard := 0.0                          # a hard turn throws him: -1 to 1. He gets down and holds on
var sway := 0.0                          # the same while he shoots on: it only leans him
var pistol := false                      # there is nothing left for the rifle: he shoots a handgun
var pistol_kick := 0.0
var under := false                       # the car is going over: he gets down as deep as he can
var still := false                       # no looking round: the trunk is open, a picture is taken
var gloves := false
var shades := false
# ---------- what he tells the game
var pitch := 0.0                         # how far up the rifle points, radians
var hunch := 0.0                         # the driver pulls his head in: he fires over him
var h := Glide.new(0.0)                  # 0 low, 1 up
var d := Glide.new(0.0)                  # 1 ducked
var c := Glide.new(1.0)                  # 1 rifle at rest, muzzle up
var g := Glide.new(0.0)                  # 1 left hand on the bar over the windshield
var turn := Glide.new(12.0)              # where he faces, without end: a full turn is 360 more
var ok := false

var C: Dictionary                        # the car's "gun"
var rig: Node3D
var rifle := 0                           # which one, 0 to 3
var R: Dictionary                        # its numbers
var _grip_dir := Vector3.RIGHT
var _front := GUARD
var _low := [PackedFloat32Array(), PackedFloat32Array()]      # up and low: how low he can aim, radians, every STEP degrees
var _look_is := ""
var _table: Dictionary
var _step := 3.0
var _muz := [[], []]                     # up and low, for every tilt from -40 to 50 degrees: where the rifle is from the spot he turns on (ahead, height over the road, to the right)
var _zone := [65.0, 240.0]               # he stays low from here to there
var _guarded := false                    # there is a guard on his door: he ducks a little less

var _S := PackedFloat32Array()
var _t := 0.0
var _dt := 0.0                           # 0 = this one pose, with nothing before it
var _look := Glide.new()
var _nod := Glide.new()
var _pull := Glide.new()
var _hunch := Glide.new()
var _side := Glide.new()                 # 0 the rifle in his hands, 1 the handgun
var _lead := 0.0
var _kick := 0.0
var _flash := 0.0
var _quick := 0.15
var _w := {"h": 0.0, "d": 0.0, "c": 1.0, "g": 1.0, "look": 0.0, "nod": 0.0, "pull": 0.0, "el": 0.0}      # what he wants
var _up := false
var _up_t := 0.0
var _calm := 0.0
var _rest_t := 0.0
var _looks := false
var _eyes_t := 0.0
var _change := -1.0                      # the magazine: how far along (0 to 1), less than 0 = nothing is being changed
var _left := 0.0                         # and how many seconds there are for it
var _here := false                       # he changes it where he stands
var _dice := RandomNumberGenerator.new()

var _turn_n: Node3D
var _upper: Node3D
var _head: Node3D
var _gun: Node3D
var _mags: Array = []
var _fresh: Array = []
var _belt: Node3D
var _straps: Array = []
var _bones: Skeleton3D
var _bone: Array = []
var _arms: Array = []
var _shades_n: Node3D
var _aim := Pose.new()
var _rest := Pose.new()
var _load := Pose.new()
var _turret := Transform3D.IDENTITY      # in the car's space: the plate he stands on, his boots, his chest, the rifle
var _feet := Transform3D.IDENTITY
var _leg := []                           # both legs: [thigh, shin, the thigh as built turned back, the shin]
static var _up_q := frame(Vector3(-0.86, 0.5, 0.05), Vector3(0.5, 0.86, 0.1))
static var _load_q := Quaternion(Vector3(0, 0, 1), 0.74) * Quaternion(Vector3(1, 0, 0), -0.46)

static func ease3(x: float) -> float: return x * x * (3.0 - 2.0 * x)
static func soft(a: float, b: float, x: float) -> float:
    var k := clampf((x - a) / (b - a), 0.0, 1.0)
    return k * k * k * (k * (6.0 * k - 15.0) + 10.0)
static func round_to(a: float, b: float) -> float: return fposmod(b - a + 540.0, 360.0) - 180.0      # from one heading to another, the short way
static func zxy(x: float, y: float, z: float) -> Quaternion: return Quaternion(Vector3(0, 0, 1), z) * Quaternion(Vector3(1, 0, 0), x) * Quaternion(Vector3(0, 1, 0), y)
static func yzx(x: float, y: float, z: float) -> Quaternion: return Quaternion(Vector3(0, 1, 0), y) * Quaternion(Vector3(0, 0, 1), z) * Quaternion(Vector3(1, 0, 0), x)
static func frame(up: Vector3, front: Vector3) -> Quaternion:
    var y := up.normalized()
    var f := (front - y * y.dot(front)).normalized()
    return Quaternion(Basis(f, y, f.cross(y)))

# ---------- setting up
# rig: the car's model with find("name"). Without a model (a run on its own numbers) he still knows how low he can aim.
func setup(gun: Dictionary, car_id: String, find := Callable()) -> bool:
    C = gun
    _S.resize(14)
    _dice.seed = 70
    for l in LEGS: _leg.append([l[0].distance_to(l[1]), l[1].distance_to(l[2]), frame(l[0] - l[1], Vector3.RIGHT).inverse(), frame(l[1] - l[2], Vector3.RIGHT).inverse()])
    if not tables.has(car_id): tables[car_id] = JSON.parse_string(FileAccess.get_file_as_string(String(gun.table)))
    _table = tables[car_id].low
    _step = float(tables[car_id].step)
    take(0)
    if not find.is_valid(): return true
    _turn_n = find.call("Partner_Turn")
    _upper = find.call("Crew_Gunner_Upper")
    _head = find.call("Crew_Gunner_Head")
    _gun = find.call("Rifle")
    _belt = find.call("Safety_Belt")
    if _turn_n == null or _upper == null or _head == null or _gun == null: return false
    rig = _turn_n
    _shades_n = find.call("Crew_Gunner_Sunglasses")
    _straps = [find.call("Safety_Strap_R"), find.call("Safety_Strap_L")]
    for i in range(1, 5):
        var m: Node3D = find.call("Mag_T%d" % i)
        _mags.append(m)
        var f: Node3D = m.duplicate()
        f.name = "MagFresh_T%d" % i
        f.visible = false
        m.get_parent().add_child(f)
        _fresh.append(f)
    var legs: Node = find.call("Crew_Gunner_Legs")
    _bones = legs.get_parent() as Skeleton3D
    if _bones:
        for id in ["pelvis", "thighL", "shinL", "footL", "thighR", "shinR", "footR"]: _bone.append(_bones.find_bone("Leg_" + id))
    for s in ["L", "R"]:
        var a := Arm.new()
        a.s = -1.0 if s == "L" else 1.0
        a.up = find.call("Crew_Gunner_Arm%s_Up" % s)
        a.lo = find.call("Crew_Gunner_Arm%s_Lo" % s)
        a.hand = find.call("Crew_Gunner_Arm%s_Hand" % s)
        for k in ["Bare", "Bare_Open", "Gloved", "Gloved_Open"]: a.shapes[k] = find.call("Crew_Gunner_Arm%s_Hand_%s" % [s, k])
        _arms.append(a)
    ok = true
    return true

# Another rifle in his hands: how his hands lie on it, where it fires from.
func take(i: int) -> void:
    if R == C.rifles[i] and not _muz[0].is_empty(): return
    rifle = i
    R = C.rifles[i]
    _grip_dir = Vector3(R.grip_dir[0], R.grip_dir[1], 0.0).normalized()
    _front = [Vector3(R.hold[0][0], R.hold[0][1], R.hold[0][2]).normalized(), Vector3(R.hold[1][0], R.hold[1][1], R.hold[1][2]).normalized()] if R.has("hold") else GUARD
    for k in range(2):
        _stance(1.0 - k, 0.0)
        _muz[k] = []
        for e in range(-40, 51, 10):
            _aim_pose(deg_to_rad(e), 0.0, 0.0, _aim)
            _muz[k].append(Vector3(_aim.p.x, _aim.p.y + float(C.plate), _aim.p.z))
    _look_is = ""

# What is on the car, for how low he can aim: {"cage": 0 to 4, "win", "wing", "engine", "tow": 0, 1 flatbed, 2 box, "stance": 0 to 2, "gun": 0 to 3}. A wing that was torn off counts as 0.
func wears(look: Dictionary) -> void:
    var key := str(look)
    if key == _look_is: return
    take(int(look.get("gun", rifle)))
    _look_is = key
    _guarded = int(look.get("win", 0)) > 0
    var on := ["bare"]
    for s in ["cage", "win", "wing"]:
        if int(look.get(s, 0)) > 0: on.append("%s%d" % [s, int(look[s])])
    if int(look.get("engine", 1)) > 2: on.append("engine%d" % int(look.engine))
    if int(look.get("tow", 0)) > 0: on.append("tow%d%d" % [int(look.tow), int(look.get("stance", 1))])
    for k in range(2):
        var out := PackedFloat32Array()
        for i in range(int(360.0 / _step)):
            var deg := -900.0
            for part in on: deg = maxf(deg, float(_table[part][rifle][k][i]) / 10.0)
            out.append(deg_to_rad(deg))
        _low[k] = out
    # where he stays low by himself: as far round from his own door as a low rifle still hits within 70 cm of where a high one does
    _zone = [65.0, 240.0]
    if on.any(func(p): return p.begins_with("cage") or p.begins_with("wing")):
        var fits := func(a: float) -> bool: return nearest(a, 1) <= nearest(a, 0) + 0.7
        var a := 95.0
        var b := 95.0
        while a > 40.0 and fits.call(a - 1.0): a -= 1.0
        while b < 250.0 and fits.call(b + 1.0): b += 1.0
        _zone = [a, b]

# ---------- where he can shoot: all the way round. What is in the way he lifts the barrel over
# the lowest he may point on this heading, up (0) or low (1); halfway, a straight line between the two is always on the safe side
func low_at(deg: float, k: int) -> float:
    var i := fposmod(deg, 360.0) / _step
    var n := int(i)
    var l: PackedFloat32Array = _low[k]
    return lerpf(l[n % l.size()], l[(n + 1) % l.size()], i - n)
func lowest(deg: float) -> float: return lerpf(low_at(deg, 1), low_at(deg, 0), clampf(h.x, 0.0, 1.0))
# where the rifle starts when it points this far up: ahead of the spot he turns on, over the road, to the right
func from(k: int, el: float) -> Vector3:
    var i := clampf(rad_to_deg(el) / 10.0 + 4.0, 0.0, 8.999)
    var n := int(i)
    return (_muz[k][n] as Vector3).lerp(_muz[k][n + 1], i - n)
# how far from where he stands a round first comes down to chest height (1 m)
func nearest(deg: float, k: int) -> float:
    var p := low_at(deg, k)
    var m := from(k, p)
    return m.x + (m.y - 1.0) / tan(-p) if p < -0.0005 else 1e3
# what it takes to hit a place in the car's space: which way to face, how high to hold up and low, whether he can at all, and whether he has to get up for it (must) or down (bow)
# tall: how much higher than p it still counts, for somebody who hangs on the car right under him: then the rifle points as low as it goes, at his head
func aim_at(p: Vector3, tall := 0.0) -> Dictionary:
    var dx := p.x - float(C.stand[0])
    var dz := p.z - float(C.stand[1])
    var far := maxf(0.3, Vector2(dx, dz).length())
    var to := fposmod(rad_to_deg(atan2(dz, dx) - asin(clampf((_muz[0][4] as Vector3).z / far, -1.0, 1.0))), 360.0)
    var el := [0.0, 0.0]
    var can := [false, false]
    for k in range(2):
        for i in range(4):
            var m := from(k, el[k])
            el[k] = atan2(p.y - m.y, far - m.x)
        var least := low_at(to, k)
        can[k] = el[k] > least + 0.004 * k
        if tall > 0.0 and not can[k]:
            var m := from(k, least)
            can[k] = m.x < far and m.y + (far - m.x) * tan(least) < p.y + tall
    return {"far": far, "head": to, "up": el[0], "low": el[1], "can": can[0] or (tall > 0.0 and can[1]), "must": not can[1], "bow": can[1] and not can[0]}

# ---------- what he does and when
# The rule: his angle decides. The windshield and the driver are in the way of a low rifle, so ahead and over the driver he gets up. His own door and the trunk are not, so there he stays low,
# and hits just as close. On top of that he gets up for anything close, over a trailer, and now and then to look around. He ducks to change the magazine, and holds on in a hard turn.
func _high(deg: float) -> bool:
    var off := absf(round_to((_zone[0] + _zone[1]) / 2.0, deg))
    _up = off > (_zone[1] - _zone[0]) / 2.0 - (10.0 if _up else 1.0)      # once up he goes low only when he is well past the line, so he never bobs on it
    return _up

# The magazine is empty: he has this long for a fresh one. here = he changes it where he stands (you are on the gun, or look through his eyes).
func change(secs: float, here := false) -> void:
    _change = 0.0
    _left = secs
    _here = here
func changing() -> bool: return _change >= 0.0
func changed() -> void: _change = -1.0
func shot(kick := 1.0) -> void:
    _kick = 0.016 * kick
    _flash = 0.045
# something hit the car on that side (-1 or 1)
func jolt(side: float, how: float) -> void: _pull.v += 4.0 * side * how
func pistol_out() -> bool: return _side.x > 0.62
func pistol_ready() -> bool: return _side.x > 0.97 and absf(_lead) < 6.0
func right_hand() -> Array: return [(_arms[1] as Arm).wrist, (_arms[1] as Arm).hd]

func _think(dt: float) -> void:
    _w.pull = 0.4 * sway
    _quick = 0.15
    _up_t -= dt
    if under:
        _w.merge({"h": 0.0, "d": 1.0, "c": 1.0, "g": 0.0, "el": 0.0, "look": 0.0, "nod": 12.0}, true)
        _change = -1.0
        return
    if pistol and (mode != "rest" or _side.x > 0.5):      # he stands up for it, whichever way he shoots
        _w.merge({"h": 1.0, "d": 0.0, "c": 0.0, "g": 0.0, "el": elev}, true)
        if mode == "aim" and target != Vector3.INF: _w.el = aim_at(target).up
        _quick = 0.05 if mode == "hand" else 0.08
        _change = -1.0
        return
    if _change >= 0.0:
        _w.g = 0.0
        if _here:
            _w.merge({"h": 1.0, "d": 0.0, "c": 0.0, "el": elev}, true)
            _quick = 0.05
        else:      # muzzle up, away from the driver, down behind the windshield, and only then the change
            var near := absf(round_to(float(C.duck), turn.x)) < 12.0
            _w.merge({"h": 0.0, "c": 1.0, "d": (float(C.duck_less) if _guarded else 1.0) if near and _change <= 0.84 else 0.0}, true)
        return
    if mode == "hand" and not still:
        if not _high(heading) and elev < low_at(heading, 1) - 0.015 and low_at(heading, 0) < low_at(heading, 1) - 0.02: _up_t = 0.9
        _w.merge({"h": 1.0 if _up or _up_t > 0.0 else 0.0, "d": 0.0, "c": 0.0, "g": 0.0, "el": elev}, true)
        _quick = 0.05
        return
    if absf(hard) > 0.05 and not still:
        _w.merge({"h": 0.0, "d": 0.0, "c": 1.0, "g": 1.0, "el": 0.0, "look": -28.0 * hard, "nod": 0.0, "pull": hard}, true)
        _looks = false      # (and he stays down for a while)
        _rest_t = maxf(_rest_t, 1.2)
        return
    if mode == "aim" and not still:
        _calm = CALM
        _w.merge({"d": 0.0, "c": 0.0, "g": 0.0}, true)
        _quick = 0.06
        if target != Vector3.INF:
            var a := aim_at(target, tall)
            var close: bool = a.far < float(C.close)
            var up: bool = (_high(a.head) or a.must or close) and not (a.bow and tall > 0.0)
            if up: _up_t = 1.1 if close else 0.3
            elif a.bow and tall > 0.0: _up_t = 0.0
            _w.h = 1.0 if up or _up_t > 0.0 else 0.0
            _w.el = lerpf(a.low, a.up, clampf(h.x, 0.0, 1.0))
        else:
            _w.h = 1.0 if _high(heading) else 0.0
            _w.el = elev
        return
    _calm -= dt
    if _calm > 0.0 and not still: return
    # nothing to shoot at: low with a hand on the windshield, or up for a look. The eyes keep moving
    _w.merge({"h": 0.0, "d": 0.0, "c": 1.0, "g": 1.0, "el": 0.0}, true)
    if still:
        _w.merge({"look": 0.0, "nod": 0.0}, true)
        return
    _rest_t -= dt
    if _rest_t <= 0.0:
        _looks = not _looks
        _rest_t = _dice.randf_range(3.0, 3.8) if _looks else _dice.randf_range(3.4, 7.0)
    if _looks: _w.h = 1.0
    _eyes_t -= dt
    if _eyes_t <= 0.0:
        var l := [-62.0, -20.0, 24.0, 70.0, 96.0, -80.0] if _looks else [-40.0, 8.0, 42.0, 74.0, -12.0]
        l = l.filter(func(v): return absf(v - float(_w.look)) >= 18.0)
        _w.look = float(l[_dice.randi() % l.size()]) + _dice.randf_range(-5.0, 5.0)
        _w.nod = _dice.randf_range(-1.0, 3.0) if _looks else _dice.randf_range(-2.0, 4.0)
        _eyes_t = _dice.randf_range(0.7, 1.3) if _looks else _dice.randf_range(0.9, 2.2)

# where he faces: with the rifle up that is what the game says, otherwise where he rests, or where there is room to duck
func _facing() -> float:
    if _change >= 0.0 and not _here: return float(C.duck)
    if (mode == "hand" or _change >= 0.0 or (mode == "aim" and absf(hard) <= 0.05)) and not still: return heading
    if _calm > 0.0 and not still and mode != "rest": return heading
    if still: return 30.0
    return turn.x if _calm > 0.0 else float(C.frame_head)

# From what he wants to what he does: nothing jumps, everything has weight.
func _move(dt: float) -> void:
    h.to(_w.h, 0.2 if _w.h > h.x else 0.22, dt)
    d.to(_w.d, 0.21, dt)
    c.to(_w.c, 0.25 if _w.c > c.x else 0.14, dt)
    _look.to(_w.look, 0.13, dt, 420.0)
    _nod.to(_w.nod, 0.16, dt)
    _pull.to(_w.pull, 0.17, dt)
    var to := _facing()
    turn.to(turn.x + round_to(turn.x, to), _quick, dt, 560.0 if _quick < 0.1 else 330.0)
    _lead = round_to(turn.x, goal if mode == "aim" and _change < 0.0 else to)
    _side.to(1.0 if pistol and (mode != "rest" or _side.x > 0.5) else 0.0, 0.3, dt)
    g.to(1.0 if _w.g > 0.0 and absf(round_to(float(C.frame_head), turn.x)) < 7.0 and c.x > 0.8 and _change < 0.0 else 0.0, 0.13, dt)
    _flash -= dt
    _hunch.to(1.0 if _flash > 0.0 and absf(round_to(268.0, turn.x)) < 46.0 else 0.0, 0.05 if _flash > 0.0 else 0.3, dt)
    hunch = _hunch.x
    # he lifts the barrel before he gets to what is in the way, not when he is over it
    var least := lowest(turn.x)
    var soon := least
    for i in range(1, 6): soon = maxf(soon, lowest(turn.x + turn.v * 0.03 * i))
    var aim := maxf(soon, _w.el)
    pitch = maxf(least, lerpf(pitch, aim, 1.0 - exp(-(26.0 if soon > pitch else 13.0) * dt)))
    _kick *= exp(-15.0 * dt)
    if _change >= 0.0:
        var ready := h.x > 0.8 if _here else absf(round_to(float(C.duck), turn.x)) < 8.0 and d.x > 0.55 and c.x > 0.9
        _left -= dt
        if ready or _change > 0.0 or _left < 1.6: _change += (1.0 - _change) * minf(1.0, dt / maxf(dt, _left + dt))      # (what getting down cost him he makes up while changing it)
        if _left <= 0.0: _change = -1.0

# He is not in the car (it stands in the depot): his rifle leans against the wall behind the seats, the butt on the plate he stands on.
func park() -> void:
    if not ok: return
    var lean: Array = C.park      # where the butt stands, and how far back it leans
    var q := Quaternion(Vector3(0, 0, 1), PI / 2.0 + float(lean[1]))
    _turn_n.rotation = Vector3.ZERO
    _gun.transform = Transform3D(Basis(q), (lean[0] as Vector3) - Vector3(C.stand[0], C.plate, C.stand[1]) - q * Vector3(R.butt[0], R.butt[1], 0.0))
    turn.put(float(C.frame_head))
    _change = -1.0
    _set_mag()

func update(dt: float) -> void:
    if not ok: return
    _t += dt
    _dt = dt
    _think(dt)
    _move(dt)
    pose(_t)
    _dt = 0.0

# ---------- one pose, put together
func _stance(up: float, down: float) -> void:
    for i in range(14): _S[i] = lerpf(lerpf(LOW[i], UP[i], up), DUCK[i], down)

func _shoulder(o: Pose) -> Vector3: return zxy(o.r.x, o.r.y, o.r.z) * (SHOULDER + CHEST) + Vector3(_S[X] - 0.012, _S[Y] + 0.02, _S[Z])

# shooting: butt at the shoulder, cheek on the stock. The whole upper body goes with the barrel: he leans in to shoot down, straightens up to shoot high
func _aim_pose(el: float, kick: float, b: float, o: Pose) -> void:
    o.r = Vector3(_S[ROLL], _S[YAW], -(_S[LEAN] - 0.42 * el) + b + kick * 0.9)
    var j := _shoulder(o)
    var co := cos(el)
    var si := sin(el)
    var ux: float = R.butt[0]
    var uy: float = R.butt[1]
    o.p = Vector3(j.x + _S[BX] * co - _S[BY] * si - (ux * co - uy * si) - kick * co, j.y + _S[BX] * si + _S[BY] * co - (ux * si + uy * co) - kick * si, j.z + _S[BZ])
    o.q = Quaternion(Vector3(0, 0, 1), el)
    o.h = zxy(_S[TILT], 0.0, el * 0.82 - _S[NOD])

# resting: the rifle upright in his right hand, muzzle ahead of him and out past his shoulder, chest ahead, eyes wherever he looks
func _rest_pose(b: float, o: Pose) -> void:
    var l := deg_to_rad(clampf(_look.x, -95.0, 95.0))
    o.r = Vector3(-0.03, -0.1 - l * 0.26 * (1.0 - absf(_pull.x)), -lerpf(lerpf(0.4, 0.07, h.x), 0.8, d.x) + b)
    o.q = _up_q
    o.p = _shoulder(o) - _up_q * Vector3(R.grip[0], R.grip[1], 0.0) + Vector3(lerpf(0.11, 0.18, g.x) - 0.02 * d.x + float(R.rest[0]), lerpf(-0.235, -0.335, g.x) + 0.15 * d.x + float(R.rest[1]), lerpf(0.005, 0.07, g.x) + float(R.rest[2]))
    o.h = yzx(0.0, -l, deg_to_rad(_nod.x))

# changing the magazine: the rifle tucked under his right arm, muzzle up over everything, turned so the magazine faces his left hand, eyes on it
func _load_pose(b: float, o: Pose) -> void:
    o.r = Vector3(0.04, -0.54, -lerpf(lerpf(0.42, 0.2, h.x), 0.8, d.x) + b)
    o.q = _load_q
    o.p = _shoulder(o) - _load_q * Vector3(R.butt[0], R.butt[1], 0.0) + TUCK + Vector3(R.tuck[0], R.tuck[1], R.tuck[2])
    o.h = yzx(0.1, 0.1, -0.62)

func pose(t: float) -> void:
    var wave := func(at: float, per: float) -> float: return sin((t + at) * TAU / per)
    var pull := _pull.x * lerpf(0.4, 1.0, g.x)
    var tip := soft(0.0, 0.12, _change) * (1.0 - soft(0.8, 0.96, _change)) if _change >= 0.0 else 0.0
    var breath: float = wave.call(1.3, 3.9)
    var b := breath * 0.006
    # how he stands right now. With the hand on the frame he sways, and in a turn his hips swing out while the chest stays
    _stance(clampf(h.x, 0.0, 1.0), clampf(d.x, 0.0, 1.0))
    _S[Z] = -pull * 0.045 + wave.call(0.4, 5.3) * 0.006 * c.x
    _S[Y] += breath * 0.003
    _set_legs(Vector3(_S[X], _S[Y], _S[Z]), _S[PY] + c.x * 0.24, _S[PT])
    _set_belt()
    _aim_pose(pitch, _kick, b, _aim)
    _rest_pose(b + wave.call(0.0, 2.7) * 0.004, _rest)
    # the rifle tips up first and comes down after, and the other way round on the way back, so it never sweeps through the windshield
    var w := ease3(clampf(c.x, 0.0, 1.0))
    var r := _aim.r.lerp(_rest.r, w) - Vector3(pull * 0.17, 0, 0)
    var at := _aim.p.lerp(_rest.p, w * w)
    var q := _aim.q.slerp(_rest.q, 1.0 - (1.0 - w) * (1.0 - w))
    # his head is on the stock while he aims. Turning to something new, the eyes get there first
    var early := soft(14.0, 40.0, absf(_lead)) * (1.0 - w) * (1.0 - tip)
    var hd := _aim.h
    if early > 0.0: hd = hd.slerp(yzx(0.1, -deg_to_rad(clampf(_lead, -70.0, 70.0)), -0.04), early)
    hd = hd.slerp(_rest.h, w)
    if tip > 0.0:
        _load_pose(b, _load)
        r = r.lerp(_load.r - Vector3(pull * 0.17, 0, 0), tip)
        at = at.lerp(_load.p, tip * tip)
        q = q.slerp(_load.q, 1.0 - (1.0 - tip) * (1.0 - tip))
        hd = hd.slerp(_load.h, tip)
    var hips := Vector3(_S[X] - 0.012, _S[Y] + 0.02, _S[Z])
    var hand := clampf(_side.x, 0.0, 1.0)      # 1 = the rifle hangs on his back and he has the handgun up in both hands
    var held := Transform3D(Basis(q), at)
    if hand > 0.0:
        var by := soft(0.0, 0.62, hand)
        r = r.lerp(Vector3(0.0, -0.1, -(0.1 - 0.42 * pitch) + b), soft(0.2, 0.95, hand))
        hd = hd.slerp(yzx(0.0, 0.0, pitch * 0.9 - 0.05), soft(0.2, 0.9, hand))
        var on_back := Transform3D(Basis(zxy(r.x, r.y, r.z)), hips) * Transform3D(Basis(SLUNG[1], (SLUNG[2] as Vector3).cross(SLUNG[1]), SLUNG[2]), SLUNG[0] - (SLUNG[1] as Vector3) * 0.2)
        at = at.lerp(on_back.origin, by) + Vector3(0.04, 0.12, SWING) * sin(by * PI)
        q = q.slerp(on_back.basis.get_rotation_quaternion(), by)
    var chest := zxy(r.x, r.y, r.z)
    _upper.transform = Transform3D(Basis(chest), hips)
    _head.quaternion = (chest.inverse() * hd).normalized()
    _gun.transform = Transform3D(Basis(q), at)
    _turn_n.rotation = Vector3(0.0, -deg_to_rad(turn.x), 0.0)
    _turret = Transform3D(Basis(Vector3.UP, -deg_to_rad(turn.x)), Vector3(C.stand[0], 0.0, C.stand[1]))
    _feet = _turret * Transform3D(Basis.IDENTITY, Vector3(0, C.plate, 0))
    _set_mag()
    if _shades_n: _shades_n.visible = shades
    # the hands: the right one stays on the grip, the left one is on the front grip, on the bar over the windshield, or goes where the magazine goes
    var body_i := _feet * Transform3D(Basis(chest), hips) * Transform3D(Basis.IDENTITY, CHEST)
    var gun := _feet * _gun.transform
    for a in _arms: a.sh = body_i * Vector3(SHOULDER.x, SHOULDER.y, SHOULDER.z * a.s)
    var right: Arm = _arms[1]
    if hand > 0.0: return _two_hands(hand, gun, _feet * held, hips, chest)
    right.tgt = gun * (Vector3(R.grip[0], R.grip[1], 0.0) - _grip_dir * GRAB)
    right.hd = gun.basis * _grip_dir
    right.pn = gun.basis * Vector3(0, 0, -1)
    right.pole = _turret.basis * Vector3(-0.45, -1.0, 0.55).normalized()
    right.on = true
    _reach(right)
    var guard := _spot(gun, Vector3(R.guard[0], R.guard[1], 0.0), _front)
    if _change < 0.0:
        var f := ease3(clampf(g.x, 0.0, 1.0))
        if f <= 0.0: _between(guard, guard, 0.0, 0.0, true, Vector3(-0.05, -0.5, -0.95))
        else: _between(guard, _spot(Transform3D.IDENTITY, Vector3(C.frame[0][0], C.frame[0][1], C.frame[0][2]), [Vector3(C.frame[1][0], C.frame[1][1], C.frame[1][2]), Vector3(C.frame[2][0], C.frame[2][1], C.frame[2][2])]), f, 0.07, f < 0.06 or f > 0.94,
            Vector3(lerpf(-0.05, -0.1, f), lerpf(-0.5, -0.52, f), lerpf(-0.95, -0.85, f)))
        return
    var k := _change
    var m: Node3D = _mags[rifle] if k < 0.26 else _fresh[rifle]
    var grab := Vector3(R.grab[0], R.grab[1], R.grab[2])
    var on_mag := _spot(gun * m.transform, grab, MAG)
    var from_a := guard
    var to_b := on_mag
    var mix := 1.0
    if k < 0.12: mix = ease3(k / 0.12)
    elif k < 0.26: pass
    elif k < 0.48:
        from_a = _spot(gun, Vector3(0.262, -0.3, -0.02), MAG)
        mix = ease3((k - 0.26) / 0.21)
    elif k >= 0.78:
        from_a = _spot(gun * _mags[rifle].transform, grab, MAG)
        to_b = guard
        mix = ease3(clampf((k - 0.78) / 0.13, 0.0, 1.0))
    var e := soft(0.0, 0.14, k) * (1.0 - soft(0.82, 0.98, k))
    var bag := k >= 0.26 and k < 0.48
    _between(from_a, to_b, mix, BOW[1] if bag else -0.05, not (k > 0.27 and k < 0.47) and not (k > 0.02 and k < 0.1) and not (k > 0.8 and k < 0.89),
        Vector3(lerpf(-0.05, lerpf(0.02, 0.15, d.x), e), lerpf(-0.5, lerpf(-0.9, -0.28, d.x), e), lerpf(-0.95, lerpf(-0.5, -0.95, d.x), e)), BOW[0] if bag else 0.0)

# from the rifle to the handgun: the right hand lets go of the rifle once that hangs, takes the handgun from his hip, and both hands bring it up
func _two_hands(k: float, gun: Transform3D, held: Transform3D, hips: Vector3, chest: Quaternion) -> void:
    var right: Arm = _arms[1]
    var along := Vector3(cos(pitch), sin(pitch), 0.0)
    var up := soft(0.62, 1.0, k)
    var hip := _feet * (hips + chest * HIP)
    var hold := _feet * (hips + Vector3(0.0, HOLD.y, HOLD.z) + along * (HOLD.x - 0.045 * pistol_kick) + Vector3(0, 0.03 * pistol_kick, 0))
    var off := soft(0.36, 0.62, k)
    var grip := gun * (Vector3(R.grip[0], R.grip[1], 0.0) - _grip_dir * GRAB)
    var down := _feet.basis * Vector3(0.45, -0.89, 0.0)
    right.tgt = grip.lerp(hip, off).lerp(hold, up)
    right.hd = (gun.basis * _grip_dir).lerp(down, off).lerp(_feet.basis * along, up).normalized()
    right.pn = (gun.basis * Vector3(0, 0, -1)).lerp(_feet.basis * Vector3(0, 0, -1), maxf(off, up)).normalized()
    right.pole = _turret.basis * Vector3(-0.45, -1.0, 0.55).normalized()
    right.on = k < 0.36 or k > 0.6
    _reach(right)
    var left: Arm = _arms[0]
    var guard := _spot(held, Vector3(R.guard[0], R.guard[1], 0.0), _front)      # (where the rifle was when he let go of it)
    var by := soft(0.08, 0.92, k)
    left.tgt = (guard[0] as Vector3).lerp(right.wrist + _feet.basis * (along * 0.012 + Vector3(0, -0.03, -0.05)), by) - Vector3(0, 0.1 * sin(by * PI), 0)
    left.hd = (guard[1] as Vector3).lerp(_feet.basis * (along * 0.93 + Vector3(0, 0, 0.36)), by).normalized()
    left.pn = (guard[2] as Vector3).lerp(_feet.basis * Vector3(-0.36, 0, 0.93), by).normalized()
    left.pole = _turret.basis * Vector3(-0.3, -1.0, -0.6).normalized()
    left.on = by < 0.03 or by > 0.96
    _reach(left)

# a place for the left hand on a part: where the wrist goes, which way the hand points, which way its palm looks
func _spot(on: Transform3D, p: Vector3, how: Array) -> Array: return [on * (p - (how[0] as Vector3) * GRAB_L), (on.basis * (how[0] as Vector3)).normalized(), (on.basis * (how[1] as Vector3)).normalized()]

# the left hand on its way from one thing to another. bow: how far it swings out in front of him on the way
func _between(a: Array, b: Array, k: float, lift: float, on: bool, pole: Vector3, bow := 0.0) -> void:
    var l: Arm = _arms[0]
    k = clampf(k, 0.0, 1.0)
    l.tgt = (a[0] as Vector3).lerp(b[0], k)
    if k > 0.0 and k < 1.0:
        var s := _bow(k) if bow != 0.0 else sin(k * PI)
        l.tgt.y += lift * s
        l.tgt += Vector3(cos(deg_to_rad(turn.x)), 0.0, sin(deg_to_rad(turn.x))) * bow * s
    l.hd = (a[1] as Vector3).lerp(b[1], k).normalized()
    l.pn = (a[2] as Vector3).lerp(b[2], k).normalized()
    l.pole = _turret.basis * pole.normalized()
    l.on = on
    _reach(l)

static func _bow(k: float) -> float: return sin(PI * pow(clampf(k, 0.0, 1.0), 2.4))

# two-bone reach: shoulder to wrist, elbow bent toward the pole, hand pointing along hd with its palm facing pn
func _reach(a: Arm) -> void:
    var l1: float = ARM[0]
    var l2: float = ARM[1]
    var rd := a.tgt - a.sh
    a.fall = maxf(0.0, rd.length() - (l1 + l2 - 0.003))
    var far := clampf(rd.length(), 0.06, l1 + l2 - 0.003)
    rd = rd.normalized()
    var x := (l1 * l1 - l2 * l2 + far * far) / (2.0 * far)
    var out := a.pole - rd * a.pole.dot(rd)
    if out.length_squared() < 1e-6: out = Vector3(0.01, -1.0, 0.01) + rd * rd.y
    out = out.normalized()
    if _dt > 0.0 and a.bend != Vector3.ZERO:      # an elbow swings round, it does not flip over
        var had := _turret.basis * a.bend
        had = (had - rd * had.dot(rd)).normalized()
        var off := had.angle_to(out)
        if off > ELBOW * _dt and off < 3.1: out = had.slerp(out, ELBOW * _dt / off)
    a.bend = _turret.basis.inverse() * out
    a.el = a.sh + rd * x + out * sqrt(maxf(0.0, l1 * l1 - x * x))
    a.wrist = a.sh + rd * far
    _bone_at(a.up, a.sh, a.el, l1)
    _bone_at(a.lo, a.el, a.wrist, l2)
    var hw := a.hd.normalized() if a.hd.length_squared() > 1e-4 else (a.wrist - a.el).normalized()
    var hx := a.pn - hw * a.pn.dot(hw)
    if hx.length_squared() < 1e-6: hx = Quaternion(Vector3.UP, hw) * Vector3.RIGHT
    hx = hx.normalized()
    a.hand.transform = Transform3D(Basis(hx, hw, hx.cross(hw)), a.wrist + hw * (float(ARM[2]) / 2.0))
    if a.fall > 0.06: a.on = false      # a hand that falls well short of what it reaches for stays open
    var shape := ("Gloved" if gloves else "Bare") + ("" if a.on else "_Open")
    for id in a.shapes:
        if a.shapes[id]: a.shapes[id].visible = id == shape

func _bone_at(n: Node3D, a: Vector3, b: Vector3, long: float) -> void:
    var way := b - a
    var far := maxf(1e-3, way.length())
    n.transform = Transform3D(Basis(Quaternion(Vector3.UP, way / far)).scaled_local(Vector3(1.0, far / long, 1.0)), (a + b) / 2.0)

# his legs: the hips go where the pose says, the feet stay on the plate, the knees follow. A bone's pose says how its part has moved since he stood straight.
func _set_legs(hips: Vector3, yaw: float, tilt: float) -> void:
    if _bones == null: return
    var pq := yzx(0.0, yaw, -tilt)
    _set_bone(0, pq, PELVIS, hips)
    for i in range(2):
        var l: Array = LEGS[i]
        var how: Array = _leg[i]
        var F: Array = FEET[i]
        var hip := pq * ((l[0] as Vector3) - PELVIS) + hips
        var foot: Vector3 = F[0]
        var way := foot - hip
        var far := way.length()
        way /= far
        if far > float(how[0]) + float(how[1]) - 1e-3:
            far = float(how[0]) + float(how[1]) - 1e-3
            foot = hip + way * far
        var x := (float(how[0]) * float(how[0]) - float(how[1]) * float(how[1]) + far * far) / (2.0 * far)
        var out := ((F[2] as Vector3) - way * way.dot(F[2])).normalized()
        var knee := hip + way * x + out * sqrt(maxf(0.0, float(how[0]) * float(how[0]) - x * x))
        _set_bone(1 + i * 3, frame(hip - knee, out) * (how[2] as Quaternion), l[0], hip)
        _set_bone(2 + i * 3, frame(knee - foot, out) * (how[3] as Quaternion), l[1], knee)
        _set_bone(3 + i * 3, Quaternion(Vector3.UP, F[1]), l[2], foot)

func _set_bone(i: int, q: Quaternion, was: Vector3, is_at: Vector3) -> void:
    _bones.set_bone_pose_rotation(_bone[i], q)
    _bones.set_bone_pose_position(_bone[i], is_at - q * was)

# his safety belt goes with his hips, and a strap runs from each side of it down to a ring in the floor plate
func _set_belt() -> void:
    if _belt == null: return
    _belt.transform = Transform3D(Basis(yzx(0.0, _S[YAW] * 0.75, -_S[BT])), Vector3(_S[X], _S[Y], _S[Z]))
    for i in range(2):
        var n: Node3D = _straps[i]
        if n == null: continue
        var a: float = BELT_PT[i][0]
        var b: float = BELT_PT[i][1]
        var ring := Vector3(cos(b) * 0.235, 0.022, sin(b) * 0.235)
        var up := _belt.transform * Vector3(0.004 + cos(a) * 0.146, 0.045, sin(a) * 0.196) - ring
        var side := Vector3(-sin(b), 0.0, cos(b))
        side = (side - up * side.dot(up) / up.length_squared()).normalized()
        n.transform = Transform3D(Basis(side, up, side.cross(up).normalized()), ring)

func _set_mag() -> void:
    var home := Vector3(R.mag[0], R.mag[1], R.mag[2])
    var k := _change
    for i in range(4):
        _mags[i].visible = i == rifle and (k < 0.26 or k >= 0.78)
        _fresh[i].visible = i == rifle and k >= 0.47 and k < 0.78
    var m: Node3D = _mags[rifle]
    var out := soft(0.12, 0.25, k) if k >= 0.0 and k < 0.26 else 0.0
    m.transform = Transform3D(Basis(Vector3(0, 0, 1), MAG_OUT[3] * out), home + Vector3(MAG_OUT[0], MAG_OUT[1], MAG_OUT[2]) * out)
    if k < 0.24 or k >= 0.78: return
    out = 1.0 - soft(0.68, 0.775, k)
    var at := home + Vector3(MAG_OUT[0], MAG_OUT[1], MAG_OUT[2]) * out
    var bent: float = MAG_OUT[3] * out
    var hip := 1.0 - ease3(clampf((k - 0.49) / 0.2, 0.0, 1.0))
    if hip > 0.0:
        var s := _bow(hip)
        at = (_gun.transform * at).lerp(Vector3(_S[X] + BELT_HIP.x, _S[Y] + BELT_HIP.y, BELT_HIP.z), hip) + Vector3(BOW[0] * s, BOW[1] * s, 0.0)
        at = _gun.transform.affine_inverse() * at
        bent += hip * 0.5
    _fresh[rifle].transform = Transform3D(Basis(Vector3(0, 0, 1), bent), at)

# how far up the rifle has to point to hit a place in the car's space, from how high he holds it now
func up_to(p: Vector3) -> float:
    var a := aim_at(p, tall)
    return maxf(lowest(turn.x), lerpf(a.low, a.up, clampf(h.x, 0.0, 1.0)))

# ---------- for the rest of the game, in the car's space
# on the line he looks down when he aims, over the back end of the rifle, whether or not he has it at his shoulder right now: this far back along it, over it and to his right
func sight(back := 0.0, over := 0.0, side := 0.0) -> Vector3: return _feet * (_aim.p + _aim.q * Vector3(-back, float(R.sight) + over, side)) if ok else Vector3(C.stand[0], C.high, C.stand[1])
func muzzle() -> Transform3D: return _feet * _gun.transform * Transform3D(Basis.IDENTITY, Vector3(R.muzzle, 0, 0)) if ok else Transform3D(Basis(Vector3.UP, -deg_to_rad(heading)), Vector3(C.stand[0], C.high, C.stand[1]))
func brass() -> Transform3D: return _feet * _gun.transform * Transform3D(Basis.IDENTITY, Vector3(R.eject[0], R.eject[1], R.eject[2]))
