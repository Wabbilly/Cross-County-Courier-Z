class_name CrewRig
extends RefCounted
# The people in the car, animated the way the Dev Tool's Animations tab does it (garage.html: rigBase, the CL clips, solveAll),
# but driven by what is happening in the game instead of by looping clips.
# Car space (the Body node's own space), metres: x forward, y up, z toward the gun side.
# Every frame: everyone goes back to a resting pose, the game's state adds onto it (steering, the gun, handguns, hits),
# then each hand is put on its target with two-bone IK. A hand target is a point and a hand direction in some node's
# own space, so the hand rides whatever it is holding. Timings are in Game.CFG.crew.
# How the people are built, where their hands rest and what their elbows go round is in the car's file ("crew", and "gun" for its grips).

const THIRD := PI / 3.0          # where the hands rest on the rim, either side of the top
const REL := 0.18                # share of a hand's move spent lifting off, or coming onto, something it holds
const OFF := 0.04                # how far the hand stands off it meanwhile, away from its palm

# ----- from the car's file
var C: Dictionary                # its "crew"
var G: Dictionary                # its "gun"
var l1 := 0.3                    # upper arm, forearm, hand
var l2 := 0.28
var hand_long := 0.075
var fat: Array = []              # half the thickness of his upper arm and forearm, with a little to spare
var skull := 0.105               # his head and cap
var shoulder: Vector3            # the gun side's; z is mirrored for the left arm
var hips_in: Vector3             # the Dev Tool's torso points are measured from the seat; the torso node pivots at the hips
var rim := 0.15                  # the steering wheel
var drop := 0.37                 # how far a side window goes down
var door := {}                   # what the gunner's arms go round
var door_top: Array = []
var pillar: Array = []
var rail: Vector2

var rig: CarRig
var body: Node3D
var ok := false
var t := 0.0
var to_body := Transform3D.IDENTITY
var DR := {}
var GN := {}
var CP := {}
var AR := {}
var crew: Array = []
var guns := {}                   # driver, gunner, armed -> {node, flash, up, k, arm, rest, flash_t}
var wheel: Node3D
var wheel_rest := Transform3D.IDENTITY
var wheel_base: Node3D           # a fixed frame where the wheel sits, for hand targets on the rim
var front_wheels: Array = []
var road_wheels: Array = []
var crank: Node3D
var boost_btn: Node3D
var pitch: Node3D
var yaw: Node3D
var carriage: Node3D
var seat: Node3D
var seat_x0 := 0.05
var pitch_x0 := 0.0
var pitch_y0 := 0.0
var win_fl: Node3D
var win_rl: Node3D
var win_y := {}
var flash_mg: Node3D
var flash_mg_t := 0.0

# ----- what the game tells it (set these, or call the event functions, before the frame's update)
var steer := 0.0                 # -1..1, + = toward the gun side
var steer_goal := 0.0            # where the steering is heading; the driver's head goes there first
var player_drives := true
# you are on the gun (scripts/run_gunview.gd sets all of these): his whole body goes behind the gun, whichever way it points
var lean_k := 0.0                # 0 = he sits as the AI gunner does, 1 = he is in your hands
var lean := {"push": 0.0, "behind": 0.34, "y": 0.86, "z0": 0.3, "z1": 0.86, "fwd": 0.1, "out": 0.1, "dip": 0.0}      # how he sits for the view (the car's file, gunner.views)
var lean_aim := Vector2.ZERO     # run.aim: x = swing toward the front, y = up
var lean_x := 0.0                # where along the car he is
var eye := Vector3.INF           # where you look from when that is his own seat (car space); his arms keep out of the middle of your picture
var pistol_k := 0.0              # 1 = out of belt ammo: his handgun is up in both hands instead
var climbing := false            # the camera is on its way out of the driver's own window (to a gunner in the open), so that is down
var from_seat := false          # the camera is in the driver's head
var brace := 0.0                 # 0..1: something big is about to hit
var has_driver_gun := false
var has_gloves := false          # driving gloves fitted: both leads show their gloved hands
var has_shades := false          # sunglasses fitted

# ----- its own state
var wheel_a := 0.0
var lag := 0.0
var lag2 := 0.0
var calm := 0.0
var idle_u := 0.0
var drive_mix := 1.0             # 1 = the player has the wheel, 0 = the AI drives one-handed
var swap_v := 99.0
var boost_v := 99.0
var boost_hold := 0.0
var dg := 0.0                    # driver's handgun: how far through crank, holster, draw, aim he is (seconds)
var dg_want := 0.0
var dg_th := 0.0
var gg := 0.0                    # gunner's handgun: jacket, chest, out of the window
var gg_want := 0.0
var gg_th := 0.0
var am := 0.0                    # armed passenger: 0 gun on the lap, 1 aimed out of the window
var am_want := 0.0
var am_th := 0.0
var duck_v := 99.0
var recoil := 0.0
var rumble := 0.0
var fired_v := 99.0
var nose_v := 99.0               # since the headlight guns fired, and how hard they kick
var nose_m := 0.0
var grips := 0.0
var hit_v := 99.0
var hit_sz := 0.0
var hit_sx := 0.0
var hit_m := 0.0
var whip_v := 99.0
var whip_m := 0.0
var br := 0.0

# ---------- eases (the Dev Tool's) ----------
static func sat(x: float) -> float: return clampf(x, 0.0, 1.0)
static func ss(a: float, b: float, x: float) -> float:
    var k := sat((x - a) / (b - a))
    return k * k * (3.0 - 2.0 * k)
static func sq(a: float, b: float, x: float) -> float:
    var k := sat((x - a) / (b - a))
    return k * k * k * (k * (6.0 * k - 15.0) + 10.0)
static func hold(a: float, b: float, c: float, d: float, x: float) -> float: return sq(a, b, x) * (1.0 - sq(c, d, x))
static func wob(x: float, f: float, d: float) -> float: return 0.0 if x <= 0.0 else exp(-d * x) * sin(f * x)
static func kik(x: float, rise: float, fall: float) -> float:
    if x <= 0.0: return 0.0
    return x / rise if x < rise else exp(-(x - rise) / fall)
static func bmp(x: float, a: float, w: float) -> float:
    var k := (x - a) / w
    return 0.0 if (k <= 0.0 or k >= 1.0) else pow(sin(k * PI), 2.0)
static func nz(a: float) -> float: return a / (absf(a) + 1.0)

# ---------- setup ----------
func setup(car: CarRig, find: Callable) -> bool:
    rig = car
    C = rig.car.crew
    G = rig.car.gun
    l1 = C.arm[0]
    l2 = C.arm[1]
    hand_long = C.hand
    fat = C.fat
    skull = C.skull
    shoulder = C.shoulder
    hips_in = C.hips
    rim = C.driver.rim
    drop = C.window_drop
    door = C.get("door", {})      # (a car whose gunner stands clear of everything has none)
    if not door.is_empty():
        door_top = door.top
        pillar = door.pillar
        rail = door.rail
    body = find.call("Body")
    DR = _person(find, "Crew_Driver")
    GN = _person(find, "Crew_Gunner")
    CP = _person(find, "BackSeat_Captive")
    AR = _person(find, "BackSeat_Armed")
    wheel = find.call("Steering_Wheel")
    pitch = find.call("Gun_Pitch")
    yaw = find.call("Gun_Yaw")
    carriage = find.call("Gun_Carriage")
    seat = find.call("Seat_Gunner_Track")
    if body == null or DR.is_empty() or GN.is_empty() or wheel == null or pitch == null or yaw == null or seat == null:
        return false
    crew = [DR, GN, CP, AR]
    wheel_rest = wheel.transform
    wheel_base = Node3D.new()
    wheel_base.name = "Wheel_Base"
    wheel.get_parent().add_child(wheel_base)
    wheel_base.transform = wheel_rest
    crank = find.call("Window_Crank_FL")
    boost_btn = find.call("Boost_Button")
    seat_x0 = seat.position.x
    pitch_x0 = pitch.position.x
    pitch_y0 = pitch.position.y
    win_fl = find.call("Window_FL")
    win_rl = find.call(C.armed.glass)
    for w in [win_fl, win_rl]:
        if w: win_y[w] = w.position.y
    flash_mg = find.call("Flash_Gun")
    for id in ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"]:
        var w: Node3D = find.call(id)
        if w:
            var entry := {"node": w, "rest": w.transform, "turn": 0.0, "side": 1.0 if w.transform.basis.z.z >= 0.0 else -1.0}
            road_wheels.append(entry)
            if id.begins_with("Wheel_F"): front_wheels.append(entry)
    for g in [["driver", "Driver_Handgun", "Flash_DriverHandgun"], ["gunner", "Gunner_Handgun", "Flash_GunnerHandgun"], ["armed", "BackSeat_Armed_Handgun", "Flash_BackSeat"]]:
        var n: Node3D = find.call(g[1])
        if n:
            guns[g[0]] = {"node": n, "flash": find.call(g[2]), "up": Vector3.UP, "k": 0.0, "arm": null, "rest": null, "flash_t": 0.0}
    ok = true
    return true

func _person(find: Callable, id: String) -> Dictionary:
    var p: Node3D = find.call(id)
    var u: Node3D = find.call(id + "_Upper")
    var h: Node3D = find.call(id + "_Head")
    if p == null or u == null or h == null:
        return {}
    u.rotation_order = EULER_ORDER_XYZ      # the Dev Tool adds its lean, turn and nod onto x, y and z in this order
    h.rotation_order = EULER_ORDER_XYZ
    var person := {"P": p, "U": u, "H": h, "u0": u.rotation, "up0": u.position, "h0": h.rotation, "arms": [], "shades": find.call(id + "_Sunglasses")}
    for s in [-1.0, 1.0]:
        var tag := "L" if s < 0.0 else "R"
        var arm := {"s": s, "up": find.call("%s_Arm%s_Up" % [id, tag]), "lo": find.call("%s_Arm%s_Lo" % [id, tag]), "hand": find.call("%s_Arm%s_Hand" % [id, tag]),
            "A": {"n": body, "p": Vector3.ZERO, "d": Vector3.RIGHT, "u": null, "g": 0}, "B": {"n": body, "p": Vector3.ZERO, "d": Vector3.RIGHT, "u": null, "g": 0},
            "mix": 0.0, "arc": 0.0, "gun": null, "follow": null, "pole": Vector3.DOWN,
            "wrist": Vector3.ZERO, "el": Vector3.ZERO, "hdw": Vector3.RIGHT, "pn": Vector3.RIGHT, "on": true, "short": 0.0,
            # the baked leads' hands are a node holding four meshes, of which one shows: closed in a grip or open, bare or gloved
            "bare": find.call("%s_Arm%s_Hand_Bare" % [id, tag]), "open": find.call("%s_Arm%s_Hand_Bare_Open" % [id, tag]),
            "glove": find.call("%s_Arm%s_Hand_Gloved" % [id, tag]), "glove_open": find.call("%s_Arm%s_Hand_Gloved_Open" % [id, tag])}
        if arm.up == null or arm.lo == null or arm.hand == null:
            return {}
        arm.scale = [arm.up.scale, arm.lo.scale, arm.hand.scale]
        person.arms.append(arm)
    return person

# ---------- small helpers, named as in the Dev Tool ----------
func torso(p: Dictionary, fwd: float, right: float, yaw_r: float) -> void:
    p.U.rotation += Vector3(right, -yaw_r, -fwd)

func head(p: Dictionary, nod: float, tilt: float, look_r: float) -> void:
    p.H.rotation += Vector3(tilt, -look_r, -nod)

func alive(p: Dictionary, at: float, per: float, amt: float) -> void:
    var b := sin(at * TAU / per)
    p.U.position.y += 0.0035 * amt * b
    p.U.rotation.z += 0.012 * amt * b
    p.H.rotation.z -= 0.01 * amt * b - 0.006 * amt * sin(at * TAU / per * 0.37 + 1.0)

func put(it: Dictionary, n: Node3D, p: Vector3, d: Vector3) -> void:
    it.n = n
    it.p = p
    it.d = d
    it.u = null
    it.g = 0

# ...and, where it matters how the hand is turned about its own length, the way the palm faces, in the same node's space.
func palm(it: Dictionary, u: Vector3) -> void:
    it.u = u

# Whether the hand closes on its target: 1 = a hold (closed, and the hand lifts clear of it, away from its palm, before it
# travels, and comes onto it the same way), 2 = a closed hand with no lift-off (a fist on a button).
func grip(it: Dictionary, kind: int) -> void:
    it.g = kind

# A point given in the Dev Tool's "torso" frame, on the torso node.
func put_torso(it: Dictionary, who: Dictionary, p: Vector3, d: Vector3) -> void:
    put(it, who.U, p + hips_in, d)

# phi: 0 = top of the rim, + = toward the gun side.
func on_wheel(it: Dictionary, phi: float, lift := 0.0, rr := 1.0) -> void:
    var s := sin(phi)
    var c := cos(phi)
    var r := rim * rr + 0.014
    put(it, wheel_base, Vector3(s * r, c * r, 0.045 + lift), Vector3(-s * 0.014, -c * 0.014, -0.045))
    palm(it, Vector3(-s, -c, 0.0))      # the palm faces the hub: fingers over the front of the rim, thumb on the driver's side
    grip(it, 0 if lift > 0.004 else 1)

func on_grip(it: Dictionary, s: float) -> void:
    put(it, pitch, Vector3(float(G.grips[0]), float(G.grips[1]), s * float(G.grips[2])), Vector3.RIGHT)
    palm(it, Vector3(0.0, 0.0, -s))     # palms face each other across the two upright grips
    grip(it, 1)

func on_lap(it: Dictionary, p: Dictionary, s: float) -> void:
    put(it, p.P, Vector3(C.lap.x, C.lap.y, s * C.lap.z), Vector3(1, -0.15, 0))

func _resolve(it: Dictionary) -> Array:
    var g: Transform3D = to_body * (it.n as Node3D).global_transform
    return [g * (it.p as Vector3), (g.basis * (it.d as Vector3)).normalized()]

# Keyed hand moves: keys = [start, arrive, pose, ...]. The hand travels to each pose between its start and arrive times.
func track(a: Dictionary, x: float, keys: Array, pose: Callable, th := 0.0) -> void:
    var from := 0
    var to := 0
    var m := 0.0
    var i := 0
    while i < keys.size():
        if x < float(keys[i]): break
        from = to
        to = int(keys[i + 2])
        m = sq(float(keys[i]), float(keys[i + 1]), x)
        i += 3
    var pa: Vector3 = pose.call(a.A, from, th)
    var pb: Vector3 = pose.call(a.B, to, th)
    a.mix = m
    a.pole = pa.lerp(pb, m)

# ---------- the frame ----------
func update(dt: float) -> void:
    if not ok:
        return
    t += dt
    _base()
    var flinch_d := _reactions(dt)
    _driver(dt, flinch_d)
    _gunner(dt)
    _back_seat(dt)
    _solve(dt)
    for p in [DR, GN]:
        if p.shades: (p.shades as Node3D).visible = has_shades

# Everyone's resting pose.
func _base() -> void:
    for p in crew:
        if p.is_empty(): continue
        p.U.rotation = p.u0
        p.U.position = p.up0
        p.H.rotation = p.h0
        for a in p.arms:
            a.mix = 0.0
            a.arc = 0.0
            a.gun = null
            a.follow = null
    for k in guns:
        guns[k].arm = null
        guns[k].rest = null
        guns[k].up = Vector3.UP
    alive(DR, t, 4.2, 1.0)
    alive(GN, t + 1.3, 4.8, 1.0)
    if not CP.is_empty(): alive(CP, t + 0.6, 3.1, 1.4)
    if not AR.is_empty(): alive(AR, t + 2.1, 4.5, 1.0)

# ---------- driver ----------
func _driver(dt: float, flinch: float) -> void:
    var c: Dictionary = Game.CFG.crew
    var left: Dictionary = DR.arms[0]
    var right: Dictionary = DR.arms[1]
    var quiet: bool = player_drives and dg <= 0.0 and absf(steer) < 0.15 and br < 0.05
    calm = move_toward(calm, 1.0 if quiet else 0.0, dt * (0.7 if quiet else 4.0))
    idle_u = fmod(idle_u + dt, float(c.idle_check) * 4.0) if calm > 0.0 else 0.0
    var a: float = steer * float(c.wheel_turn) + (deg_to_rad(3.0) * sin(t * 0.45) + deg_to_rad(2.0) * sin(t * 1.05 + 1.0)) * calm
    wheel_a = a
    var n := nz(a)
    var nl := nz(steer_goal * float(c.wheel_turn))      # the head goes first
    lag = lerpf(lag, n, minf(1.0, dt * 7.0))
    lag2 = lerpf(lag2, n, minf(1.0, dt * 3.5))
    wheel.transform = Transform3D(wheel_rest.basis * Basis(Vector3(0, 0, 1), -a), wheel_rest.origin)
    for w in front_wheels:
        w.turn = -clampf(a / 13.0 * float(c.road_wheel_gain), -0.6, 0.6)      # the real ratio is 13 to 1; the gain makes it readable from the chase camera
    torso(DR, 0.03 + 0.03 * absf(n), 0.12 * n, 0.08 * n)
    head(DR, -0.02, 0.08 * nl, 0.34 * nl)
    left.pole = Vector3(0.1, -1, -0.3)
    right.pole = Vector3(0.1, -1, 0.3)
    # who has the wheel: the AI drives with one hand, the other on his thigh
    drive_mix = move_toward(drive_mix, 1.0 if player_drives else 0.0, dt / maxf(0.05, float(c.swap_beat)))
    var slide: float = 0.35 * sat(flinch * 1.5) + 0.5 * br      # hit or bracing: he clamps down toward nine and three
    var stroke := _stroke(float(c.wheel_turn))
    var k0 := _hoh(left, a - slide, stroke, lerpf(-0.4, -THIRD, drive_mix))
    var k1 := _hoh(right, a + slide, stroke, THIRD)
    torso(DR, 0.0, 0.0, 0.06 * (k0 - k1))
    put(right.B, DR.P, C.driver.thigh, Vector3(1, -0.15, -0.1))
    right.mix = 1.0 - drive_mix
    right.arc = 0.05
    torso(DR, 0.07 * drive_mix - 0.04 * (1.0 - drive_mix), 0.0, 0.0)
    # the seat swap beat: a look across, a nod, a roll of the shoulders
    swap_v += dt
    var be: float = c.swap_beat
    var lk := hold(0.0, 0.26, 0.32 + be * 0.4, 0.32 + be * 0.95, swap_v)
    var nodv := bmp(swap_v, 0.29, minf(0.4, be * 0.6))
    var wig := sin((swap_v - 0.32) / be * PI * 3.0) * bmp(swap_v, 0.32, be)
    head(DR, 0.12 * nodv - 0.05 * drive_mix, 0.0, 0.85 * lk + 0.12 * (1.0 - drive_mix) * (1.0 - lk) * sin(t * 0.9))
    torso(DR, 0.0, 0.02 * lk + 0.045 * wig, 0.12 * lk + 0.1 * wig)
    head(GN, 0.12 * nodv, 0.0, -0.85 * lk)
    torso(GN, 0.0, -0.02 * lk - 0.045 * wig, -0.12 * lk - 0.1 * wig)
    # nothing going on: he checks the door mirror, the gun side, the mirror again, the gauges
    if calm > 0.0:
        var check: float = c.idle_check
        var k := int(idle_u / check)
        var v := idle_u - k * check
        var c0 := check * 0.5
        var gz := hold(c0, c0 + 0.26, c0 + 0.8, c0 + 1.15, v) * calm
        var pre := hold(c0 - 0.14, c0 + 0.1, c0 + 0.72, c0 + 1.0, v) * calm
        if k == 0 or k == 2:
            head(DR, 0.08 * pre, -0.05 * pre, -0.8 * pre)
            torso(DR, 0.0, -0.02 * gz, -0.1 * gz)
        elif k == 1:
            head(DR, 0.02 * pre, 0.04 * pre, 0.95 * pre)
            torso(DR, 0.0, 0.03 * gz, 0.16 * gz)
        else:
            head(DR, 0.3 * pre, 0.0, 0.1 * pre)
    # the others lean out of the turn, a beat late
    torso(GN, 0.0, -0.08 * lag, 0.0)
    head(GN, 0.0, -0.07 * lag2, 0.12 * nl)
    if not CP.is_empty():
        torso(CP, 0.0, -0.1 * lag, 0.0)
        head(CP, 0.0, -0.12 * lag2, 0.0)
    if not AR.is_empty():
        torso(AR, 0.0, -0.07 * lag, 0.0)
        head(AR, 0.0, -0.06 * lag2, 0.0)
    _nose_guns(dt)
    _boost(dt, a)
    _driver_gun(dt, a)

# A headlight gun fired: the driver leans into it with his arms braced on the rim, and the pulse of it runs up to his head.
func nose_shot(tier: int) -> void:
    nose_v = 0.0
    nose_m = 0.35 + 0.22 * tier

func _nose_guns(dt: float) -> void:
    nose_v += dt
    if nose_v > 1.5:
        return
    var on := 1.0 - ss(0.25, 0.9, nose_v)
    var beat := exp(-nose_v * 16.0) * nose_m
    torso(DR, 0.05 * on - 0.022 * beat, 0.004 * beat * sin(t * 71.0), 0.0)
    head(DR, 0.05 * on + 0.03 * beat, 0.01 * beat * sin(t * 59.0), 0.0)
    torso(GN, -0.008 * beat, 0.0, 0.0)

func _stroke(turn: float) -> float:      # how far the rim turns between re-grips; 0 = he never lets go
    return 0.0 if turn <= deg_to_rad(70.0) else 2.0 * turn / ceilf(turn / (PI / 2.0))

# Hand over hand: each hand works its own arc of the rim. Near the end of the arc it lets go, lifts, crosses and re-grips.
func _hoh(a: Dictionary, ang: float, stroke: float, home: float) -> float:
    if stroke <= 0.0:
        on_wheel(a.A, home + ang)
        return 0.0
    var s: float = a.s
    var lo: float = home - (0.75 if s > 0.0 else 0.25) * stroke
    var blend := 0.3
    var u: float = (home + ang - lo) / stroke
    u -= floorf(u)
    if u > 1.0 - blend / 2.0 or u < blend / 2.0:
        var tau: float = (u - (1.0 - blend / 2.0)) / blend if u > 0.5 else (u + blend / 2.0) / blend
        var k := sin(tau * PI)
        var e := tau * tau * (3.0 - 2.0 * tau)
        on_wheel(a.A, lo + stroke * lerpf(1.0 - blend / 2.0, blend / 2.0, e), 0.07 * k, 1.0 + 0.28 * k)      # the free hand swings round the outside of the rim, open
        a.pole.y += 0.9 * k
        return k
    on_wheel(a.A, lo + stroke * u)
    return 0.0

# The boost button: the right hand leaves the wheel, punches it, and everyone is shoved back while it burns.
func boost(seconds: float) -> void:
    boost_v = 0.0
    boost_hold = seconds

func _boost(dt: float, a: float) -> void:
    boost_v += dt
    if boost_btn == null or boost_v > boost_hold + 3.0:
        return
    var rc: float = Game.CFG.crew.boost_reach
    var tp := 1.2 * rc + 0.07
    var mb := hold(0.0, 1.2 * rc, tp + 0.1, tp + 0.1 + rc, boost_v)
    var press := hold(tp - 0.07, tp, tp + 0.09, tp + 0.2, boost_v)
    var right: Dictionary = DR.arms[1]
    if mb > 0.0:
        put(right.B, boost_btn, Vector3(-0.11 + 0.012 * press, 0, 0), Vector3.RIGHT)
        grip(right.B, 2)
        right.mix = maxf(right.mix * (1.0 - mb), mb)
        right.arc = 0.04
        on_wheel(DR.arms[0].A, lerpf(-0.4, -THIRD, drive_mix) - 0.3 * mb + a)
        torso(DR, 0.24 * mb, 0.04 * mb, -0.26 * mb)
        head(DR, -0.2 * mb, 0.0, 0.2 * mb)
    var push := hold(tp, tp + 0.14, tp + boost_hold, tp + boost_hold + 0.5, boost_v)
    var pch := kik(boost_v - tp, 0.09, 0.22)
    var pch_h := kik(boost_v - tp - 0.06, 0.1, 0.26)
    var rel := bmp(boost_v, tp + boost_hold + 0.1, 0.55)
    for p in crew:
        if p.is_empty(): continue
        var w := 1.25 if p == GN else 1.0
        torso(p, (-0.06 * push - 0.05 * pch + 0.035 * rel) * w, 0.0, 0.0)
        head(p, (0.03 * push - 0.14 * pch_h + 0.04 * rel) * w, 0.0, 0.0)

# The driver's handgun. Call every frame there is something for it to shoot at, with the target in world space.
# Returns true once the gun is out of the window and on aim.
func driver_gun(target: Vector3) -> bool:
    dg_want = float(Game.CFG.crew.gun_linger)
    var p: Vector3 = to_body * target
    var at: Array = C.driver.window
    dg_th = lerp_angle(dg_th, clampf(atan2(p.x - float(at[0]), -(p.z - float(at[2]))), -0.5, 0.9), 0.25)
    return dg >= _dg_times()[4]

func _dg_times() -> Array:      # a = start, b = hand on the crank, c = window down, d = hand on the holster, e = on aim
    var c: Dictionary = Game.CFG.crew.driver_gun
    var b: float = c.to_crank
    var cc: float = b + float(c.crank)
    var d: float = cc + float(c.to_holster)
    return [0.0, b, cc, d, d + 0.14 + float(c.draw)]

func _driver_pose(it: Dictionary, k: int, th: float) -> Vector3:
    match k:
        1:
            put(it, crank, C.driver.crank, Vector3(0, 0, -1))
            return Vector3(-0.3, -1, -0.1)
        2:
            put(it, DR.P, C.driver.holster[0], C.driver.holster[1])
            return Vector3(-0.25, 0.45, -1)
        3:
            if from_seat:      # looking through his eyes: his hand stays inside, in the front corner of the window, where he sees his own gun without looking away from the road
                var g: Array = rig.car.cabin.pistol
                th = maxf(th, float(rig.car.cabin.pistol_ahead))
                put(it, body, Vector3(float(g[0]), float(g[1]), float(g[2])), Vector3(sin(th), -0.03, -cos(th)))
                return Vector3(-0.3, -1.0, -0.3)      # (his elbow hangs down between his leg and the door)
            var out: Array = C.driver.window
            put(it, body, Vector3(float(out[0]) + 0.1 * sin(th), float(out[1]), float(out[2])), Vector3(sin(th), -0.03, -cos(th)))
            return Vector3(-0.9, 0.25, -0.2)
    on_wheel(it, lerpf(-0.4, -THIRD, drive_mix) + wheel_a)
    return Vector3(0.1, -1, -0.3)

func _driver_gun(dt: float, a: float) -> void:
    if win_fl and climbing: win_fl.position.y = float(win_y[win_fl]) - drop
    var gun = guns.get("driver")
    if gun == null or crank == null:
        return
    gun.node.visible = has_driver_gun
    if not has_driver_gun:
        dg = 0.0
        if win_fl and not climbing: win_fl.position.y = win_y[win_fl]
        return
    var tm := _dg_times()
    dg_want -= dt
    dg = clampf(dg + (dt if dg_want > 0.0 else -dt), 0.0, float(tm[4]) + 0.01)
    var u := dg
    var left: Dictionary = DR.arms[0]
    var right: Dictionary = DR.arms[1]
    if u > 0.0:
        var one := sq(tm[0], tm[1], u)      # the right hand slides up to drive one-handed
        on_wheel(right.A, THIRD - 0.5 * one + a, 0.012 * sin(one * PI))
        track(left, u, [tm[0], tm[1], 1, tm[2], tm[3], 2, tm[3] + 0.14, tm[4], 3], _driver_pose, dg_th)
        left.arc = 0.035
    var dn := sq(tm[1], tm[2], u)
    crank.rotation.z = -PI * 4.0 * dn
    if win_fl: win_fl.position.y = float(win_y[win_fl]) - drop * (1.0 if climbing else dn)
    var aimed := sq(tm[3] + 0.14, tm[4], u)
    gun.up = Vector3(-1.0 + aimed, aimed, 0.0)
    if u > tm[3] + 0.07:
        gun.arm = left
        left.gun = gun
    else:
        gun.rest = {"n": DR.P, "p": C.driver.holster[0], "d": C.driver.holster[1]}
    var on_cr := hold(tm[0], tm[1], tm[2], tm[2] + 0.2, u)
    var hol := hold(tm[2] + 0.1, tm[3], tm[3] + 0.2, tm[4] - 0.1, u)
    var aim_h := sq(tm[3] + 0.02, tm[4] - 0.12, u)      # the look goes out of the window before the gun does
    var k: float = gun.k
    torso(DR, 0.03 * on_cr - 0.01 * k, -0.04 * on_cr + 0.05 * hol - 0.09 * aimed, -0.1 * hol - 0.2 * aimed - 0.05 * k)
    head(DR, 0.1 * on_cr - 0.02 * aimed, -0.04 * aimed, -0.22 * on_cr - 0.72 * aim_h)

# A handgun went off: "driver", "gunner" or "armed".
func shot(who: String) -> void:
    var gun = guns.get(who)
    if gun:
        gun.k = 1.0
        gun.flash_t = 0.06

# ---------- gunner ----------
func mg_shot(kick := 1.0) -> void:      # kick: how hard this gun shoves, 1 = the first one
    recoil = 0.035 * kick
    if flash_mg: flash_mg.scale = Vector3.ONE * (0.75 + 0.25 * kick)
    fired_v = 0.0
    flash_mg_t = 0.05

func _gunner(dt: float) -> void:
    if G.kind == "ring": return _gunner_in_ring(dt)
    var c: Dictionary = Game.CFG.crew
    var left: Dictionary = GN.arms[0]
    var right: Dictionary = GN.arms[1]
    var g := sat(-yaw.rotation.y / (PI / 2.0))                  # 0 sat back, 1 turned to the window
    var a := clampf(-yaw.rotation.y - PI / 2.0, -1.0, 1.0) * g    # aim, + = rearward
    fired_v += dt
    grips = move_toward(grips, 1.0 if fired_v < 0.5 else 0.0, dt * 5.0)      # firing the stowed gun: he reaches for the grips anyway
    var h := maxf(ss(0.15, 0.9, g), grips)
    torso(GN, (0.16 + 0.1 * absf(a)) * g, 0.1 * g, (1.0 + 0.3 * a) * g)
    GN.U.position.z += 0.07 * g
    head(GN, 0.03 * g, 0.0, (0.5 + 0.5 * a) * g)
    on_lap(left.A, GN, -1.0)
    on_lap(right.A, GN, 1.0)
    on_grip(left.B, -1.0)
    on_grip(right.B, 1.0)
    left.mix = h
    right.mix = h
    left.arc = 0.07
    right.arc = 0.07
    left.pole = Vector3(0.3 * g, -1, -0.35 + 0.1 * g)
    right.pole = Vector3(-0.5 * g, -1, 0.35 - 0.2 * g)
    var cx: float = carriage.position.x if carriage else 0.5
    var S: Dictionary = C.gunner.seat
    seat.position.x = lerpf(seat_x0, clampf(cx - float(S.behind) + float(S.swung) * sin(a), float(S.track[0]), float(S.track[1])), g)
    var push := _on_the_gun(left, right, cx)
    # recoil up the arms and into the chest and head
    recoil *= pow(0.8, dt * 60.0)
    rumble = move_toward(rumble, 1.0 if fired_v < 0.15 else 0.0, dt * (14.0 if fired_v < 0.15 else 5.0))
    torso(GN, -(recoil * 1.5 + rumble * 0.02), 0.0, rumble * 0.012 * sin(t * 83.0))
    head(GN, recoil * 1.4 - rumble * 0.03, rumble * 0.012 * sin(t * 67.0), 0.0)
    GN.U.position.x -= recoil * 0.35
    pitch.position.x = pitch_x0 - recoil + push
    pitch.rotation.z = lean_aim.y * lean_k * (1.0 - pistol_k)      # the barrel goes up and down with your aim
    # aiming down it sinks, or from the seat it would hide what you shoot at; but never so low that his hands are in the top of the door
    var low: float = minf(0.0, lean_aim.y) * float(lean.dip)
    pitch.position.y = pitch_y0 + maxf(low, grips_over(pitch.rotation.z)) * lean_k * (1.0 - pistol_k) if lean_k > 0.0 else pitch_y0
    flash_mg_t -= dt
    if flash_mg: flash_mg.visible = flash_mg_t > 0.0
    # nothing to do: he looks out of his window now and then
    if calm > 0.0 and g <= 0.0:
        var check: float = c.idle_check
        var gv := fmod(idle_u + check * 0.5, check * 4.0)
        var gk := int(gv / check)
        var g2 := gv - gk * check
        var c0 := check * 0.5
        var gp := hold(c0 - 0.12, c0 + 0.25, c0 + 1.1, c0 + 1.5, g2) * calm
        var gg2 := hold(c0, c0 + 0.4, c0 + 1.2, c0 + 1.65, g2) * calm
        if gk % 2 == 0:
            head(GN, 0.03 * gp, 0.03 * gp, 0.9 * gp)
            torso(GN, 0.02 * gg2, 0.04 * gg2, 0.22 * gg2)
        elif gk == 1:
            head(GN, 0.0, 0.0, -0.65 * gp)
            torso(GN, 0.0, 0.0, -0.1 * gg2)
    # bracing: left hand to the dash, right to the window ledge, face turned away
    if br > 0.0 and h < 0.5 and gg <= 0.0:
        put(left.B, body, C.gunner.brace[0], Vector3(1, -0.25, 0))
        put(right.B, body, C.gunner.brace[1], Vector3(0.3, -0.2, 1))
        left.mix = br
        right.mix = br
        left.arc = 0.06
        right.arc = 0.06
    _gunner_gun(dt)

# On a ring in the bed: seat, man and gun are one piece that turns, so he sits behind his gun whichever way it points, and never lets go of it for long. Which way it points and how far up
# (tilt, lifted over the cab already) is up to scripts/run_guns.gd.
var tilt := 0.0                  # the barrel, radians, + = up
func _gunner_in_ring(dt: float) -> void:
    var left: Dictionary = GN.arms[0]
    var right: Dictionary = GN.arms[1]
    fired_v += dt
    recoil *= pow(0.8, dt * 60.0)
    rumble = move_toward(rumble, 1.0 if fired_v < 0.15 else 0.0, dt * (14.0 if fired_v < 0.15 else 5.0))
    var up := _ring_pistol(dt, left, right)
    pitch.position.x = pitch_x0 - recoil
    pitch.position.y = pitch_y0
    pitch.rotation.z = lerpf(tilt, maxf(0.0, minf(tilt, 0.12)), up)      # (empty: it lies level, out of the way of his handgun)
    flash_mg_t -= dt
    if flash_mg: flash_mg.visible = flash_mg_t > 0.0
    var bent := over(C.gunner.over, tilt) * (1.0 - up)
    torso(GN, 0.03 - (recoil * 1.5 + rumble * 0.02) - maxf(0.0, tilt) * 0.12 + bent.x * 0.8, 0.0, rumble * 0.012 * sin(t * 83.0))
    GN.U.position += Vector3(bent.x * 0.6, bent.y, 0.0)
    head(GN, -0.02 - tilt * 0.55 + recoil * 1.4 - rumble * 0.03, rumble * 0.012 * sin(t * 67.0), 0.0)
    GN.U.position.x -= recoil * 0.35
    for a in [left, right]:
        on_grip(a.A, a.s)
        a.pole = yaw.global_transform.basis.orthonormalized() * Vector3(-0.15, -1.0, 0.55 * float(a.s))
        a.pole = to_body.basis * (a.pole as Vector3)
        if br > 0.0 and up <= 0.0:      # something big is about to hit: both hands on the rail in front of him, and his head down
            var hold_on: Vector3 = C.gunner.brace[0 if a.s < 0.0 else 1]
            put(a.B, yaw, hold_on, Vector3(0.5, -0.3, 0.2 * float(a.s)))
            a.mix = br
            a.arc = 0.05

# How far he bends over his gun to see past it when it points down: [ahead, up], metres.
static func over(by: Array, down: float) -> Vector2: return Vector2(by[0], by[1]) * maxf(0.0, -down - 0.05)

# The belts are empty: he lets go of the grips and holds his handgun over the gun in both hands. By himself he draws it first (gunner_gun), in your hands (pistol_k) it is simply up.
# Returns how far up it is.
func _ring_pistol(dt: float, left: Dictionary, right: Dictionary) -> float:
    var gun = guns.get("gunner")
    if gun == null: return 0.0
    var tm := _gg_times()
    gg_want -= dt
    gg = clampf(gg + (dt if gg_want > 0.0 else -dt), 0.0, float(tm[3]) + 0.01)
    if lean_k > 0.5: gg = 0.0
    var up := maxf(pistol_k if lean_k > 0.5 else 0.0, sq(tm[1] + 0.1, tm[3], gg))
    var in_jacket := hold(tm[0], tm[1], tm[1] + 0.1, tm[2], gg)
    gun.node.visible = up > 0.3 if lean_k > 0.5 else gg > tm[1] + 0.05
    if gun.node.visible:
        gun.arm = right
        right.gun = gun
    if up <= 0.0 and in_jacket <= 0.0: return 0.0
    var at := Vector3(float(G.pistol[0]) - 0.05 * float(gun.k), float(G.high) + float(G.pistol[1]) + sin(tilt) * 0.3, 0.02)
    put(right.B, yaw, at, Vector3(cos(tilt), sin(tilt), 0.0))
    if up < 0.02: put_torso(right.B, GN, Vector3(0.05, 1.0, -0.06), Vector3(-0.25, -0.35, -0.9))
    right.mix = maxf(up, in_jacket)
    right.arc = 0.04
    left.follow = right      # the other hand comes up under it
    left.mix = up
    left.arc = 0.03
    head(GN, 0.12 * up, 0.0, 0.0)
    return up

# You are on the gun: his hips go behind it (on the window's edge, or in the seat), his chest over it, his hands on its grips or round his
# handgun. Returns how far the gun is run forward on its mount, so that his arms reach it from outside the window too.
func _on_the_gun(left: Dictionary, right: Dictionary, cx: float) -> float:
    if lean_k <= 0.0: return 0.0
    var sw := lerp_angle(-yaw.rotation.y, PI / 2.0 - lean_aim.x, pistol_k)      # 0 = along the car to the front, PI/2 = straight out
    var f := Vector3(cos(sw), 0.0, sin(sw))
    var side := f.cross(Vector3.UP)
    var grip_at := Vector3(lerpf(cx, lean_x, pistol_k), float(G.pivot[0]), float(G.pivot[1])) + f * (float(lean.push) + float(G.grips[0]))
    var hips := grip_at - f * float(lean.behind)
    hips.y = float(lean.y)
    hips.z = clampf(hips.z, float(lean.z0), float(lean.z1))
    var par: Node3D = GN.U.get_parent()
    var was: Array = [GN.U.rotation, GN.H.rotation]
    GN.U.position = GN.U.position.lerp(par.global_transform.affine_inverse() * (body.global_transform * hips), lean_k)
    GN.U.rotation = GN.u0
    GN.H.rotation = GN.h0
    torso(GN, float(lean.fwd) - maxf(0.0, lean_aim.y) * 0.4, float(lean.out) * cos(sw), sw * 0.94)
    head(GN, -float(lean.fwd) * 0.7 - lean_aim.y * 0.5, 0.0, sw * 0.06)
    GN.U.rotation = (was[0] as Vector3).lerp(GN.U.rotation, lean_k)
    GN.H.rotation = (was[1] as Vector3).lerp(GN.H.rotation, lean_k)
    for a in [left, right]:
        a.mix = maxf(a.mix, lean_k)
        # elbows down and out; with the gun along the car the rail runs right under it, so there they spread and go over it
        var over := smoothstep(0.15, 0.6, absf(f.x))
        a.pole = (a.pole as Vector3).lerp(Vector3.DOWN * lerpf(1.0, 0.22 - 2.5 * maxf(lean_aim.y, -0.45 * lean_aim.y), over) + side * lerpf(0.6, 1.0, over) * float(a.s), lean_k)
    if pistol_k > 0.0:
        on_grip(left.A, -1.0)
        on_grip(right.A, 1.0)
        var along := Vector3(f.x * cos(lean_aim.y), sin(lean_aim.y), f.z * cos(lean_aim.y))
        var at := hips + Vector3(0, 0.29, 0) + along * 0.43
        at.y = maxf(at.y, float(door.get("hand", 0.0)))      # not down into the top of the door
        put(right.B, body, at, along)
        right.mix = pistol_k
        left.mix = pistol_k
        left.follow = right
        left.pole = Vector3.DOWN * lerpf(1.0, 0.1, smoothstep(0.15, 0.6, absf(f.x))) - side * 0.9      # (over the rail when it runs under him)
    return float(lean.push) * lean_k

# The gunner's handgun (machine gun out of ammo). Same use as driver_gun.
func gunner_gun(target: Vector3) -> bool:
    gg_want = float(Game.CFG.crew.gun_linger)
    if G.kind == "ring": return gg >= _gg_times()[3]      # (his whole seat turns to it, scripts/run_ring.gd)
    var p: Vector3 = to_body * target
    gg_th = lerp_angle(gg_th, clampf(atan2(p.x - seat.position.x, p.z - float(C.gunner.window[2])), -0.8, 0.9), 0.25)
    return gg >= _gg_times()[3]

func _gg_times() -> Array:      # b = hand in the jacket, c = gun up at the chest, d = leant out and on aim
    var c: Dictionary = Game.CFG.crew.gunner_gun
    var b: float = c.to_jacket
    var cc: float = b + 0.1 + float(c.draw)
    return [0.0, b, cc, cc + float(c.lean)]

func _gunner_pose(it: Dictionary, k: int, th: float) -> Vector3:
    match k:
        1:
            put_torso(it, GN, Vector3(0.05, 1.0, -0.06), Vector3(-0.25, -0.35, -0.9))
            return Vector3(-0.1, -0.7, 1)
        2:
            put_torso(it, GN, Vector3(0.24, 1.1, 0.06), Vector3(1, 0.05, 0.25))
            return Vector3(0, -1, 0.5)
        3:
            var out: Array = C.gunner.window
            put(it, body, Vector3(seat.position.x + float(out[0]) + 0.1 * sin(th), float(out[1]), float(out[2])), Vector3(sin(th), -0.04, cos(th)))
            return Vector3(-1, 0.3, 0)
    on_lap(it, GN, 1.0)
    return Vector3(0, -1, 0.35)

func _gunner_gun(dt: float) -> void:
    var gun = guns.get("gunner")
    if gun == null:
        return
    var tm := _gg_times()
    gg_want -= dt
    gg = clampf(gg + (dt if gg_want > 0.0 else -dt), 0.0, float(tm[3]) + 0.01)
    if lean_k > 0.5:      # in your hands: _on_the_gun has placed them
        gg = 0.0
        gun.node.visible = pistol_k > 0.4
        if gun.node.visible:
            gun.arm = GN.arms[1]
            GN.arms[1].gun = gun
        return
    var u := gg
    gun.node.visible = u > tm[1] + 0.05
    if u <= 0.0:
        return
    var left: Dictionary = GN.arms[0]
    var right: Dictionary = GN.arms[1]
    var lo := sq(tm[2], tm[3], u)
    var rd := sq(tm[1] + 0.1, tm[2], u)
    var in_j := hold(tm[0], tm[1], tm[1] + 0.1, tm[2], u)
    var s := sin(gg_th)
    torso(GN, 0.58 * lo + 0.04 * rd, 0.03 * lo, 1.25 * lo + 0.2 * rd - 0.25 * s * lo)
    GN.U.position.z += 0.16 * lo
    GN.U.position.y += 0.05 * lo
    head(GN, -0.5 * lo, 0.0, 0.3 * lo - 0.2 * s * lo)
    track(right, u, [tm[0], tm[1], 1, tm[1] + 0.1, tm[2], 2, tm[2], tm[3], 3], _gunner_pose, gg_th)
    right.arc = 0.02
    if gun.node.visible:
        right.gun = gun
        gun.arm = right
    left.follow = right      # the support hand comes up under the gun hand
    left.mix = maxf(lo, rd)
    left.arc = 0.03
    left.pole = Vector3(lo, -1.0 + 1.3 * lo, -0.35 + 0.35 * lo)
    var k: float = gun.k
    torso(GN, -0.035 * k, 0.0, -0.03 * k)
    head(GN, 0.2 * in_j, 0.0, -0.3 * in_j)

# ---------- back seat ----------
# (he can sit on either side: what is written for the driver's side is mirrored for the other)
func armed_side() -> float: return signf(float(C.armed.window[2]))      # -1 = the driver's side, 1 = the gun side

func armed_gun(target: Vector3) -> bool:
    am_want = float(Game.CFG.crew.gun_linger)
    var p: Vector3 = to_body * target
    var at: Array = C.armed.window
    am_th = lerp_angle(am_th, clampf(atan2(p.x - float(at[0]), armed_side() * (p.z - float(at[2]))), -0.5, 0.9), 0.25)
    return am >= 0.98 and duck_v > float(Game.CFG.crew.armed.duck) + 0.6

func _armed_pose(it: Dictionary, k: int, th: float) -> Vector3:
    var side := armed_side()
    match k:
        1:
            var out: Array = C.armed.window
            put(it, body, Vector3(float(out[0]) + 0.1 * sin(th), float(out[1]), float(out[2])), Vector3(sin(th), -0.03, side * cos(th)))
            return Vector3(-0.9, 0.25, 0.2 * side)
        2:
            put_torso(it, AR, Vector3(0.22, 0.98, 0.05 * side), Vector3(1, 0.2, 0))
            return Vector3(0, -1, 0.6 * side)
    put(it, AR.P, Vector3(0.14, 0.955, 0.1 * side), Vector3(1, -0.1, 0.15 * side))
    return Vector3(0, -1, 0.5 * side)

func _back_seat(dt: float) -> void:
    if not CP.is_empty() and CP.P.visible:
        _captive()
    if AR.is_empty() or not AR.P.visible:
        return
    var c: Dictionary = Game.CFG.crew.armed
    var gun = guns.get("armed")
    am_want -= dt
    am = move_toward(am, 1.0 if am_want > 0.0 else 0.0, dt / float(c.raise))
    duck_v += dt
    var duck: float = c.duck
    var dk := ss(0.0, 0.22, duck_v) - sq(0.22 + duck, 0.6 + duck, duck_v)
    var pk := bmp(duck_v, 0.22 + duck * 0.4, duck * 0.5) * dk
    var up := sq(0.0, 1.0, am) * (1.0 - dk)
    var side := armed_side()
    var near: Dictionary = AR.arms[0 if side < 0.0 else 1]      # the arm at the window has the gun
    var far: Dictionary = AR.arms[1 if side < 0.0 else 0]
    var pa := _armed_pose(near.A, 0 if dk <= 0.0 else (1 if am > 0.5 else 0), am_th)
    var pb := _armed_pose(near.B, 2 if dk > 0.0 else 1, am_th)
    near.mix = dk if dk > 0.0 else sq(0.0, 1.0, am)
    near.pole = pa.lerp(pb, near.mix)
    near.arc = 0.03
    on_lap(far.A, AR, -side)
    put_torso(far.B, AR, Vector3(0.05, 1.31, -0.07 * side), Vector3(-0.6, -0.2, 0.7 * side))      # ducked: a hand over the head
    far.mix = dk
    far.arc = 0.03
    far.pole = Vector3(0, -1, -0.5 * side).lerp(Vector3(0.3, 0.2, -side), dk)
    var k := 0.0
    if gun:
        near.gun = gun
        gun.arm = near
        k = gun.k
    if br > 0.0:      # bracing: curled up with the arms over the head
        put_torso(near.B, AR, Vector3(0.06, 1.3, 0.08 * side), Vector3(-0.6, -0.2, -0.7 * side))
        put_torso(far.B, AR, Vector3(0.06, 1.3, -0.08 * side), Vector3(-0.6, -0.2, 0.7 * side))
        near.mix = maxf(near.mix * (1.0 - br), br)
        far.mix = maxf(far.mix, br)
    torso(AR, 0.9 * dk - 0.12 * pk - 0.02 * k, side * (0.1 * up - 0.2 * dk), side * (0.45 * up + 0.04 * k))
    head(AR, 0.45 * dk - 0.55 * pk, 0.0, side * (0.55 * up + 0.3 * pk))
    AR.U.position.y -= 0.02 * dk
    if win_rl: win_rl.position.y = float(win_y[win_rl]) - drop * sq(0.0, 0.6, am)

# The armed passenger ducks below the glass (his side just got hit).
func armed_duck() -> void:
    if duck_v > float(Game.CFG.crew.armed.duck) + 1.5:
        duck_v = 0.0

func _captive() -> void:
    var rest_t: float = Game.CFG.crew.captive_rest
    var end := 6.2 + rest_t
    var v := fmod(t, end)
    var left: Dictionary = CP.arms[0]
    var right: Dictionary = CP.arms[1]
    var s1 := hold(0.05, 0.3, 1.9, 2.2, v)       # thrash
    var s2 := hold(2.2, 2.5, 3.1, 3.3, v)        # listen
    var s3 := hold(3.2, 3.55, 4.15, 4.4, v)      # work at the sack
    var s4 := bmp(v, 4.45, 0.5)                  # lunge
    var s4a := bmp(v, 4.28, 0.26)
    var s4b := bmp(v, 4.9, 0.32)
    var s5 := sq(5.0, 5.6, v) * (1.0 - sq(end - 0.5, end, v))      # slump
    torso(CP, 0.1 * s1 * sin(v * 7.3) + 0.5 * s4 - 0.1 * s4a - 0.08 * s4b + 0.16 * s3 + 0.14 * s5 + 0.035 * s5 * sin(t * 2.7),
        0.16 * s1 * sin(v * 9.1) + 0.05 * s2, 0.2 * s1 * sin(v * 5.7 + 1.0))
    head(CP, 0.2 * s1 * sin(v * 11.0) + 0.25 * s4 - 0.1 * s2 + 0.35 * s3 + 0.45 * s5, 0.15 * s1 * sin(v * 8.3) + 0.28 * s2 + 0.1 * s5,
        0.45 * s1 * sin(v * 6.1) + 0.35 * s3 * sin(v * 19.0) + 0.5 * s2 * sin(v * 1.6))
    var off := Vector3(0.12 * s4, 0.04 * s1 * sin(v * 13.0) + 0.05 * s4, 0.03 * s1 * sin(v * 10.0))
    for a in [left, right]:
        put(a.A, CP.P, Vector3(0.17 + off.x, 0.955 + off.y, float(a.s) * 0.035 + off.z), Vector3(1, -0.2, -float(a.s) * 0.15))      # wrists tied in front, on the lap
        a.pole = Vector3(-0.2, -0.6, float(a.s))
        put_torso(a.B, CP, Vector3(0.08, 1.13 + 0.02 * sin(v * 19.0), float(a.s) * 0.03), Vector3(-0.4, 0.9, 0))      # up to the sack
        a.mix = s3
        a.arc = 0.02

# ---------- reactions ----------
# Something hit the car. side: + = the gun side, - = the driver side, 0 = front or rear. front = it came from ahead.
func hit(side: float, front: bool, amount: float) -> void:
    var c: Dictionary = Game.CFG.crew
    if amount < float(c.flinch_from):
        return
    hit_v = 0.0
    hit_sz = signf(side)
    hit_sx = 1.0 if front else 0.0
    hit_m = clampf(amount / float(c.flinch_full), 0.35, 1.5)
    if side * armed_side() > 0.0:
        armed_duck()
    if amount >= float(c.whip_from):
        whip_v = 0.0
        whip_m = clampf(amount / float(c.whip_full), 0.4, 1.3)

func _flinch(p: Dictionary, v: float, m: float) -> float:
    if p.is_empty():
        return 0.0
    var f := kik(v, 0.07, 0.4) * m
    var f2 := kik(v - 0.06, 0.09, 0.5) * m
    torso(p, (0.16 + 0.1 * hit_sx) * f, -0.14 * hit_sz * f, 0.0)
    p.U.position.y -= 0.018 * f
    head(p, 0.32 * f2, -0.2 * hit_sz * f2, -0.3 * hit_sz * f2)
    return f

func _reactions(dt: float) -> float:
    hit_v += dt
    whip_v += dt
    br = move_toward(br, brace, dt * (4.0 if brace > br else 1.0))
    var fd := 0.0
    if hit_v < 3.0:
        fd = _flinch(DR, hit_v - 0.05, hit_m)
        _flinch(GN, hit_v - 0.02, hit_m * 1.1)
        _flinch(CP, hit_v - 0.13, hit_m * 1.5)
        _flinch(AR, hit_v - 0.04, hit_m)
    # braced for it, then the whip forward and back with the head trailing
    var w := whip_m * 0.34 * wob(whip_v, 11.5, 4.2)
    var wh := whip_m * 0.5 * wob(whip_v - 0.05, 10.5, 3.8)
    if br > 0.0 or whip_v < 2.5:
        torso(DR, -0.07 * br + w * 0.75, 0.0, 0.0)
        head(DR, 0.16 * br + wh * 0.8, 0.0, 0.0)
        torso(GN, 0.14 * br + w, 0.0, 0.0)
        head(GN, 0.2 * br + wh, 0.0, -0.35 * br)
        if not AR.is_empty():
            torso(AR, 0.75 * br + w * 0.5, 0.2 * br, 0.0)
            head(AR, 0.4 * br + wh * 0.5, 0.0, 0.0)
        if not CP.is_empty():
            torso(CP, w * 1.3, 0.0, 0.0)
            head(CP, wh * 1.3, 0.0, 0.0)
    return fd

# ---------- wheels on the road ----------
func roll(metres: float) -> void:
    for w in road_wheels:
        var n: Node3D = w.node
        var size: Vector3 = n.scale              # the stance sets each wheel's size and height; keep them
        var at: Vector3 = n.position
        w.spin = float(w.get("spin", 0.0)) - metres / maxf(0.2, at.y) * float(w.side)
        n.transform = Transform3D(Basis(Vector3.UP, float(w.turn)) * (w.rest.basis as Basis).orthonormalized() * Basis(Vector3(0, 0, 1), float(w.spin)), at)
        n.scale = size

# Where a handgun's muzzle is in the world (for tracers).
func mg_tip() -> Vector3:      # the end of the machine gun's barrel
    return pitch.global_transform * Vector3(rig.mg_reach(), 0.0, 0.0)

func muzzle(who: String) -> Vector3:
    var gun = guns.get(who)
    return (gun.node as Node3D).global_transform * Vector3(0.2, 0.028, 0.0) if gun else body.global_position

func swap() -> void:
    swap_v = 0.0

# ---------- IK ----------
func _solve(dt: float) -> void:
    to_body = body.global_transform.affine_inverse()
    for p in crew:
        if p.is_empty() or not p.P.visible:
            continue
        var a: Dictionary = p.arms[0]
        var b: Dictionary = p.arms[1]
        _solve_pair(p, a, b)
        # the driver's shoulder follows a hand that cannot reach (the far side of the rim, hand over hand):
        # his torso turns and leans, then his arms are solved again
        for n in range(2):
            if p != DR or (float(a.short) < 0.0001 and float(b.short) < 0.0001):
                break
            p.U.rotation.y += clampf((float(b.short) - float(a.short)) * 4.4, -0.2, 0.2)
            p.U.rotation.z -= clampf(maxf(float(a.short), float(b.short)) * 2.4, 0.0, 0.15)
            _solve_pair(p, a, b)
    for k in guns:
        var g: Dictionary = guns[k]
        g.k = float(g.k) * exp(-8.0 * dt)
        g.flash_t = float(g.flash_t) - dt
        if g.flash: g.flash.visible = float(g.flash_t) > 0.0 and g.node.visible
        if not g.node.visible:
            continue
        if g.arm != null:
            _gun_pose(g, g.arm.wrist, g.arm.hdw, float(g.k))
        elif g.rest != null:
            var r := _resolve(g.rest)
            _gun_pose(g, r[0], r[1], 0.0)

func _solve_pair(p: Dictionary, a: Dictionary, b: Dictionary) -> void:
    if a.follow != null:
        _solve_arm(p, b)
        _solve_arm(p, a)
    else:
        _solve_arm(p, a)
        _solve_arm(p, b)

# With nothing said about the palm, a hand turns the shortest way from pointing straight up (what the capsule hands always did).
func _palm_def(dir: Vector3) -> Vector3:
    if dir.length_squared() < 0.00000001:
        return Vector3.RIGHT
    var along := dir.normalized()
    var d := along.dot(Vector3.UP)
    if d < -0.9999:
        return Vector3.RIGHT
    if d > 0.9999:
        return Vector3.RIGHT
    return Quaternion(Vector3.UP, along) * Vector3.RIGHT

func _palm_of(it: Dictionary, dir: Vector3) -> Vector3:
    if it.u == null:
        return _palm_def(dir)
    var g: Transform3D = to_body * (it.n as Node3D).global_transform
    return (g.basis * (it.u as Vector3)).normalized()

# ----- the gunner's elbows and the door (seen from close by when you are on the gun, and through the window when you drive)
func grips_over(up: float) -> float: return float(G.sink) - float(G.grips[0]) * sin(up)      # the least the gun has to rise when it is aimed this far up, or its grips come down into the door

const ELBOW_RATE := 0.2          # the most an elbow swings round in a frame (radians)
func head_at() -> Vector3: return to_body * (GN.H.global_transform * Vector3(0.0, 0.1, 0.0))

# How high the top of the door is there with the window down, and the feet of the gun's rail that stand across it (-1 = beside the door).
func _door_top(x: float, z: float) -> float:
    if z < door_top[0].x or z > door_top[-1].x or x < float(door.along[0]) or x > float(door.along[1]): return -1.0
    var y: float = door_top[-1].y
    for i in range(1, door_top.size()):
        if z <= door_top[i].x:
            y = lerpf(door_top[i - 1].y, door_top[i].y, inverse_lerp(door_top[i - 1].x, door_top[i].x, z))
            break
    var foot: Array = door.foot
    if z > float(foot[0]) and door.feet.any(func(f): return absf(x - f) < float(foot[1])): y = maxf(y, float(foot[2]))
    return y

# Turns the elbow about the line from shoulder to hand, as little as possible, until neither half of the arm is in the door or the rail.
func _clear_of_door(a: Dictionary, sh: Vector3, rd: Vector3, reach: float, x: float, hgt: float, want: Vector3, share := 1.0) -> Vector3:
    var best := 0.0
    var least := INF
    var hand := sh + rd * reach
    var head_mid := head_at()
    var high := float(door.elbow)
    var bar_from := float(door.pillar_from)
    # angles about that line, from straight down: how he holds it by himself, and where the elbow was a moment ago (right there if he only just took the gun)
    var down := (Vector3.DOWN + rd * rd.y).normalized()
    var own := down.signed_angle_to(want, rd)
    var fresh: bool = t - float(a.get("turn_t", -9.0)) > 0.2
    var had: float = own if fresh else a.turn
    var gaze := Vector3(sin(lean_aim.x) * cos(lean_aim.y), sin(lean_aim.y), cos(lean_aim.x) * cos(lean_aim.y))
    for i in range(33):
        var turn := deg_to_rad(10.0 * ((i + 1) / 2) * (1.0 if i % 2 == 1 else -1.0))
        var cost := absf(turn) * 0.25
        if cost >= least: break      # (nothing further round can be better)
        # each elbow stays on its own side, or it would have to swing through his chest or his head on the way
        if i > 0 and wrapf(own + turn, -PI, PI) * -float(a.s) < 0.0: continue
        if not fresh: cost += absf(angle_difference(own + turn, had)) * 0.15      # staying where it was keeps it from jumping about
        var el := sh + rd * x + want.rotated(rd, turn) * hgt
        cost += maxf(0.0, el.y - high) * 18.0      # no higher than it must: it is in front of what he shoots at
        for k in range(10):
            if cost >= least: break
            var upper := k < 5
            var q := sh.lerp(el, 0.2 + 0.2 * k) if upper else el.lerp(hand, 0.2 * (k - 5) + 0.1)
            var thick: float = fat[0 if upper else 1]
            var bad := maxf(0.0, _door_top(q.x, q.z) + thick - q.y)
            if q.x > bar_from: bad += maxf(0.0, thick - 0.012 - q.distance_to(Geometry3D.get_closest_point_to_segment(q, pillar[0], pillar[1])))
            if k < 9: bad += maxf(0.0, thick + 0.015 - Vector2(q.y, q.z).distance_to(rail))
            bad += maxf(0.0, skull + thick - q.distance_to(head_mid))
            if eye != Vector3.INF and k < 8:
                var off := q - eye
                bad += maxf(0.0, 0.22 - off.length()) * 0.5 + maxf(0.0, 0.5 - off.angle_to(gaze)) * 0.1
            cost += bad * 60.0
        if cost < least:
            least = cost
            best = turn
    a.turn = own + best if fresh else had + clampf(angle_difference(had, own + best) * 0.35, -ELBOW_RATE, ELBOW_RATE)
    a.turn_t = t
    a.own = own
    return down.rotated(rd, own + wrapf(a.turn - own, -PI, PI) * share)

func _solve_arm(p: Dictionary, a: Dictionary) -> void:
    var r := _resolve(a.A)
    var tgt: Vector3 = r[0]
    var hd: Vector3 = r[1]
    var pn := _palm_of(a.A, hd)
    var m: float = a.mix
    var ga := int(a.A.g)
    var on := ga > 0
    if ga == 1 and m > 0.0:
        tgt -= pn * OFF * sat(m / REL)
    if m > 0.0:
        var p2: Vector3
        var d2: Vector3
        var pn2: Vector3
        var gb := 0
        var hi := 1.0
        if a.follow != null:
            p2 = a.follow.wrist + a.follow.hdw * 0.015
            p2.y -= 0.03
            d2 = a.follow.hdw
            pn2 = _palm_def(d2)
            gb = 2
        else:
            var r2 := _resolve(a.B)
            p2 = r2[0]
            d2 = r2[1]
            pn2 = _palm_of(a.B, d2)
            gb = int(a.B.g)
            if gb == 1:
                p2 -= pn2 * OFF * sat((1.0 - m) / REL)
                hi = 1.0 - REL
        var lo := REL if ga == 1 else 0.0
        var mm := sat((m - lo) / (hi - lo))
        tgt = tgt.lerp(p2, mm)
        hd = hd.lerp(d2, mm)
        pn = pn.lerp(pn2, mm)
        if a.arc != 0.0:
            tgt.y += float(a.arc) * maxf(0.0, sin(m * PI))
        # on the way between two things the hand is open, unless it is a fist at both ends
        if m >= 0.98:
            on = gb > 0
        elif m > 0.02:
            on = ga == 2 and gb == 2
    if a.gun != null:
        var k: float = a.gun.k
        tgt -= hd * 0.045 * k
        tgt.y += 0.03 * k
        on = true
        # a hand with a pistol in it closes round the grip: thumb side up the gun
        var gp: Vector3 = hd.cross(a.gun.up as Vector3)
        if float(a.s) > 0.0: gp = -gp
        if gp.length_squared() > 0.0001: pn = gp.normalized()
    # two-bone reach: shoulder to wrist, elbow bent toward the pole, hand along hd
    var sh: Vector3 = to_body * ((p.U as Node3D).global_transform * (Vector3(shoulder.x, shoulder.y, shoulder.z * float(a.s)) + hips_in))
    var rd: Vector3 = tgt - sh
    a.short = maxf(0.0, rd.length() - (l1 + l2 - 0.003))
    var reach := clampf(rd.length(), 0.06, l1 + l2 - 0.003)
    rd = rd.normalized() if rd.length() > 0.0001 else Vector3.RIGHT
    var x := (l1 * l1 - l2 * l2 + reach * reach) / (2.0 * reach)
    var hgt := sqrt(maxf(0.0, l1 * l1 - x * x))
    var pole: Vector3 = a.pole
    var rp: Vector3 = pole - rd * pole.dot(rd)
    if rp.length_squared() < 0.000001:
        rp = Vector3(0.01, -1, 0.01) + rd * rd.y
    rp = rp.normalized()
    if p == GN and not door.is_empty():      # (with nobody's thumb on the gun too: as soon as a hand goes out over the door)
        var hand := sh + rd * reach
        var at: Array = door.over
        var over := maxf(smoothstep(0.5, 0.6, lean_k), smoothstep(float(at[0][0]), float(at[0][1]), hand.z) * smoothstep(float(at[1][0]), float(at[1][1]), hand.y))
        if over > 0.0: rp = _clear_of_door(a, sh, rd, reach, x, hgt, rp, over)
    a.sh = sh
    a.el = sh + rd * x + rp * hgt
    a.wrist = sh + rd * reach
    a.hdw = hd.normalized() if hd.length_squared() > 0.0001 else (a.wrist - a.el).normalized()
    _seg(a.up, sh, a.el, a.scale[0])
    _seg(a.lo, a.el, a.wrist, a.scale[1])
    # the hand: its length along hdw, its palm facing pn (the side of the hand that closes on what it holds)
    var hy: Vector3 = a.hdw
    var hx: Vector3 = pn - hy * pn.dot(hy)
    if hx.length_squared() < 0.000001:
        hx = _palm_def(hy)
        hx = hx - hy * hx.dot(hy)
    hx = hx.normalized()
    a.pn = hx
    (a.hand as Node3D).transform = Transform3D(Basis(hx, hy, hx.cross(hy)) * Basis.from_scale(a.scale[2]), a.wrist + hy * (hand_long * 0.5))
    a.on = on and float(a.short) <= 0.06       # a hand that falls well short of what it reaches for stays open
    _hand_shape(a)

# Which of a hand's meshes shows: the grip only while the hand is on something it holds, gloved when the driving gloves are fitted.
# The stand-in crew and the back-seat passengers have plain hands and none of these.
func _hand_shape(a: Dictionary) -> void:
    if a.bare == null:
        return
    var gl: bool = has_gloves and a.glove != null
    var on: bool = bool(a.on) or a.open == null
    (a.bare as Node3D).visible = not gl and on
    if a.open: (a.open as Node3D).visible = not gl and not on
    if a.glove: (a.glove as Node3D).visible = gl and (on or a.glove_open == null)
    if a.glove_open: (a.glove_open as Node3D).visible = gl and not on

func _seg(n: Node3D, from: Vector3, to: Vector3, scale: Vector3) -> void:
    var along := (to - from).normalized()
    var turn := Quaternion.IDENTITY
    var d := along.dot(Vector3.UP)
    if d < -0.9999:
        turn = Quaternion(Vector3.RIGHT, PI)
    elif d < 0.9999:
        turn = Quaternion(Vector3.UP, along)
    n.transform = Transform3D(Basis(turn) * Basis.from_scale(scale), (from + to) * 0.5)

# A pistol in a hand: barrel along the hand, grip in the palm. k flips the muzzle up on recoil.
func _gun_pose(g: Dictionary, wrist: Vector3, dir: Vector3, k: float) -> void:
    var gx := dir.normalized()
    var pos := wrist + gx * 0.04
    var up: Vector3 = g.up
    var gy := up - gx * up.dot(gx)
    if gy.length_squared() < 0.000001:
        gy = Vector3.UP - gx * gx.y
    gy = gy.normalized()
    if k != 0.0:
        var c := cos(k * 0.45)
        var s := sin(k * 0.45)
        var t1 := gx * c + gy * s
        gy = gy * c - gx * s
        gx = t1
    var gz := gx.cross(gy)
    pos += gx * 0.035 + gy * 0.045
    (g.node as Node3D).transform = Transform3D(Basis(gx, gy, gz), pos)
