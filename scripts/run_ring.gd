class_name RunRing
extends RefCounted
# A main gun on a ring in the open (kind "ring" in the car's file, note N58): floor, seat, man, gun and shield turn as one piece, all the way round. scripts/run_guns.gd plays it through this.
# run.aim means the same as for a gun in the window: x = 0 is straight out to the passenger's side and PI/2 ahead, y = up. Only that x goes round and round here, and y is what is asked for:
# over the cab the ring lifts the gun clear of the roof by itself, like the cam on a real one, and lets it down again behind it. Where it really points is swing and tilt.

const SLICES := 240             # the table of how low the gun gets, by heading
const RAMP := 8.0               # how steeply the cam lifts it, radians up for each radian round
const SOFT := 18.0              # and how quickly your eyes follow that, so the picture does not jump
const OWED := 0.35              # how far, in radians, a finger can get ahead of the ring: a quick flick turns it on that much further
const FACE := 14.0              # how quickly it settles on what he has turned to

var run: Node
var guns: RunGuns:              # (asked of the run and not kept: they would hold on to each other for ever)
    get: return run.guns
var G: Dictionary
var swing: float:               # radians from straight ahead, + = toward the passenger's side
    get: return wrapf(PI / 2.0 - run.aim.x, -PI, PI) if run.mode == "gun" else own
    set(v): own = v
var tilt: float:                # radians, + = up
    get: return maxf(up + lifted, low_at(swing)) if run.mode != "gun" else maxf(run.aim.y + lifted, low_at(swing))
var own := 0.0                  # where he has turned it, and how far up he wants it, while it is his
var up := 0.0
var lifted := 0.0               # how much of the tilt is the cam's
var soft := 0.0                 # the same as it is drawn
var owed := 0.0                 # what your finger has asked for and the ring has not turned yet
var speed := 0.0                # how fast it is turning by itself
var high := 2.0                 # the gun above the road, as the car stands
var low := PackedFloat32Array()
var towed: Node = null          # the trailer the table was made for
var idle := 0.0                 # seconds he has had nothing to shoot at
var look := 0.0                 # where he looks meanwhile
var dice := RandomNumberGenerator.new()      # his own: where he looks never changes how a run plays out

func setup(g: RunGuns) -> void:
    run = g.run
    G = g.G
    high = float(G.high) + run.rig.stand(int(Game.state.stance)).z
    _measure()

# ---------- where it is and where it points
# Where the gun turns up and down, in the car's own space, with the gun this way round.
func pivot(h: float) -> Vector3: return Vector3(float(G.ring.x) + cos(h) * float(G.arm), high, sin(h) * float(G.arm))

# The same on the straight road of the rules: where the rounds leave. An empty gun is left alone, and his handgun is held over it.
func from() -> Vector3:
    var p := pivot(swing)
    return Vector3(run.car_x + p.z, p.y + (float(G.pistol[1]) if float(Game.state.ammo) <= 0.0 else 0.0), -p.x)

func dir() -> Vector3: return _along(tilt)
func _along(way: float) -> Vector3: return Vector3(sin(swing) * cos(way), sin(way), -cos(swing) * cos(way))

# The gun as it is drawn, and where you look with it: a moment behind when the cam lifts it.
func drawn() -> float: return (run.aim.y if run.mode == "gun" else up) + soft
func gaze() -> Vector3: return _along(drawn())

# The way to something, as the player sees it: [heading, tilt, how far it is from the gun].
func way_to(at: Vector3) -> Array:
    var x := -at.z - float(G.ring.x)
    var z: float = at.x - run.car_x
    var far := maxf(0.1, Vector2(x, z).length() - float(G.arm))
    return [atan2(z, x), atan2(at.y - high, far), far]

# ---------- how low it gets: the barrel has to pass over the car itself, and over what is towed
static func lowest(h: float, G: Dictionary, boxes: Array) -> float:
    var c := cos(h)
    var s := sin(h)
    var px := float(G.ring.x) + c * float(G.arm)
    var pz := s * float(G.arm)
    var out := float(G.tilt[0])
    for q in boxes:
        var a := 0.0
        var b := 40.0
        for axis in [[px, c, q[0], q[1]], [pz, s, q[2], q[3]]]:
            if absf(axis[1]) < 0.000001:
                if axis[0] < axis[2] or axis[0] > axis[3]: b = -1.0
                continue
            var t0: float = (axis[2] - axis[0]) / axis[1]
            var t1: float = (axis[3] - axis[0]) / axis[1]
            a = maxf(a, minf(t0, t1))
            b = minf(b, maxf(t0, t1))
        if b <= a: continue
        var over: float = float(q[4]) + float(G.clear) - float(G.high)
        out = maxf(out, -atan(-over / b) if over < 0.0 else atan(over / maxf(a, 0.25)))
    return out

func _measure() -> void:
    towed = run.trailer
    var boxes: Array = G.over.duplicate()
    if towed:
        for q in towed.tops(): boxes.append([-towed.ball - float(q[1]), -towed.ball - float(q[0]), -float(q[2]), float(q[2]), float(q[3]) - (high - float(G.high))])
    var bare := PackedFloat32Array()
    for i in range(SLICES): bare.append(lowest(TAU * i / SLICES, G, boxes))
    low.resize(SLICES)
    var step := TAU / SLICES * RAMP
    for i in range(SLICES):      # the cam starts to lift a little before it has to be up
        low[i] = bare[i]
        for k in range(1, int(1.4 / step) + 1):
            low[i] = maxf(low[i], maxf(bare[(i + k) % SLICES], bare[posmod(i - k, SLICES)]) - step * k)

func low_at(h: float) -> float:
    var at := fposmod(h, TAU) / TAU * SLICES
    var i := int(at) % SLICES
    return lerpf(low[i], low[(i + 1) % SLICES], at - floorf(at))

# Can he get the gun down to it? give = how much further up a round may pass and still count (someone hanging on to the trailer shows his head and shoulders).
func reaches(at: Vector3, give := 0.0) -> bool:
    var way := way_to(at)
    return tan(low_at(way[0])) * float(way[2]) + high <= at.y + give + 0.001

# ---------- in your hands
func by_hand(rel: Vector2) -> void:      # how far your finger went, in radians: + = to the right, + = down
    owed = clampf(owed - rel.x, -OWED, OWED)
    var y: float = run.aim.y
    if rel.y < 0.0:      # up, from where it really is
        soft += y - maxf(y, tilt)
        y = maxf(y, tilt) - rel.y
        lifted = 0.0
    else: y = maxf(y - rel.y, minf(y, low_at(swing)))      # down, and no further than it goes here: so it does not drop by itself once it is past the cab
    run.aim.y = clampf(y, float(G.tilt[0]), float(G.tilt[1]))

# You take the gun as he leaves it, and he goes on from where you leave it.
func change_hands() -> void:
    owed = 0.0
    speed = 0.0
    idle = 0.0
    if run.mode == "gun": run.aim = Vector2(wrapf(PI / 2.0 - own, -PI, PI), clampf(up, -0.1, 0.1))
    else: own = wrapf(PI / 2.0 - run.aim.x, -PI, PI)

# ---------- each frame
func tick(dt: float, firing: bool) -> void:
    if towed != run.trailer: _measure()
    var out_of_ammo: bool = float(Game.state.ammo) <= 0.0
    if run.mode == "gun":
        var most := float(G.turns[1]) * dt
        var step := clampf(owed, -most, most)
        owed -= step
        run.aim.x = wrapf(run.aim.x + step, -PI, PI)
        if out_of_ammo: guns.handgun_by_hand(from(), dir())
        elif (run.aim_down or firing) and guns.mg_ready(): guns.round_by_hand(from(), dir())
    elif out_of_ammo: up = _handgun(dt)
    elif firing and not guns.has_nose(): up = _to(_ahead(dt), dt)      # without headlight guns FIRE takes the main gun for the front, as in the first car
    else: up = _to(_by_himself(dt, firing), dt)
    lifted = maxf(maxf(0.0, low_at(swing) - (run.aim.y if run.mode == "gun" else up)), lifted * exp(-FACE * dt))      # the cam: up at once, down again in its own time
    soft = lerpf(soft, lifted, 1.0 - exp(-SOFT * dt))
    run.rig.crew.tilt = drawn()
    if run.gun_yaw: run.gun_yaw.rotation.y = -swing - run.rig.rotation.y      # (the car turns a little in a lane change, the gun stays on its line)

func _to(want: float, dt: float) -> float: return lerpf(up, want, 1.0 - exp(-FACE * dt))

# Turns by itself, no faster than the ring allows, and comes to rest without a jerk.
func _turn_to(h: float, dt: float, share := 1.0) -> float:
    var off := angle_difference(swing, h)
    var top := float(G.turns[0]) * share
    speed = move_toward(speed, clampf(off * FACE, -top, top), top * 12.0 * dt)
    var step := speed * dt
    if absf(step) > absf(off): step = off
    own = wrapf(own + step, -PI, PI)
    return absf(angle_difference(swing, h))

# What he turns to: whoever is near, those at the trailer first, and rather one he does not have to turn far for. Nothing the gun does not get down to.
func pick(reach: float):
    var tgt = null
    var best := INF
    for z in run.zs:
        if z.st in ["wait", "dead", "grab"] or z.get("idle", false): continue
        var at: Vector3 = run.bend.point(guns._mid(z))
        var way := way_to(at)
        var d: float = float(way[2]) + float(G.arm)
        if d > reach or not reaches(at, 0.65 if z.st == "grabT" else 0.0): continue
        var score := d - (float(guns.R.grabber_first) if z.st == "grabT" else 0.0) + 2.5 * absf(angle_difference(swing, way[0]))
        if score < best:
            best = score
            tgt = z
    return tgt

# firing: FIRE is held and the headlight guns have the front. So he looks everywhere, and joins in when he finds nobody, as in the other cars (note N8). Until Dec 30 he then did nothing, and with
# headlight guns on it took twice as long to shoot down a boss as without.
func _by_himself(dt: float, firing := false) -> float:
    var tgt = pick(Game.gun_range() * float(guns.R.ai_gunner_reach)) if run.over == "" else null
    if tgt == null: return _ahead(dt) if firing and run.over == "" else _nothing_to_do(dt)
    idle = 0.0
    var at: Vector3 = run.bend.point(guns._mid(tgt))
    var way := way_to(at)
    if _turn_to(way[0], dt) < 0.03 + atan2(float(tgt.r), float(way[2])) and guns.mg_ready():
        run._mg_shot()
        var hit := randf() < Game.gun_hit()
        var end: Vector3 = at if hit else run.bend.point(Vector3(tgt.x, 0.05, tgt.z))
        run._tracer(run.rig.crew.mg_tip(), end, guns.look_color(), true, guns.look_wide())
        run.shots.landed(end, tgt if hit else null)
        if hit: run.shots.strike(tgt, Game.gun_damage(), from())
    return way[1]

# He keeps an eye on the road: ahead, and now and then to a side or behind.
func _nothing_to_do(dt: float) -> float:
    idle += dt
    if run.over != "" or idle < 1.2: look = 0.0 if run.over != "" else swing
    elif fmod(idle, 4.0) < dt: look = [0.0, 0.0, 0.7, -0.7, 2.4, -2.4][dice.randi_range(0, 5)] + dice.randf_range(-0.15, 0.15)
    _turn_to(look, dt, 0.2)
    return 0.0

# FIRE from the driver's seat: he turns to the front and shoots along the car's own lane, at whatever is far enough off to be seen over the hood.
func _ahead(dt: float) -> float:
    idle = 0.0
    var goes := 0.0
    var hit = null
    var best := Game.gun_range() * float(Game.CFG.stowed_range_mult)
    var lean := randf_range(-0.05, 0.05)
    for z in run.zs:
        if z.z > -1.0 or -z.z > best: continue
        if absf(z.x - run.car_x - lean * -z.z) < z.r + 0.6 or (z.z > -float(G.cross) and absf(z.x - run.car_x) < run.size.wide + z.r * 0.5):
            if not reaches(guns._mid(z)): continue
            best = -z.z
            hit = z
    var end := Vector3(run.car_x + lean * best, 0.05, -best) if hit == null else guns._mid(hit)
    var way := way_to(end)
    if hit != null: goes = way[1]
    if _turn_to(0.0, dt) < 0.1 and guns.mg_ready():
        run._mg_shot()
        var gun := from()
        var line := end - gun
        var wall: float = run.hazards.stops(gun, line.normalized(), line.length(), false) if hit == null else line.length()      # a round that hits nobody ends on a wreck
        end = run.bend.point(gun + line.normalized() * wall)
        run._tracer(run.rig.crew.mg_tip(), end, guns.look_color(), true, guns.look_wide())
        run.shots.landed(end, hit if wall >= line.length() - 0.01 else guns.METAL)
        if hit != null: run.shots.strike(hit, Game.gun_damage(), gun)
    return goes

# The belts are empty: he turns to whoever is near and uses his handgun, which gets down to those right beside the car as well.
func _handgun(dt: float) -> float:
    var g: Dictionary = Game.CFG.gunner_handgun
    var tgt = run._nearest(0.0, float(g.range), run.car_x, false, true) if run.over == "" else null
    if tgt == null:
        _nothing_to_do(dt)
        return _to(0.0, dt)
    idle = 0.0
    var at: Vector3 = run.bend.point(guns._mid(tgt))
    var way := way_to(at)
    guns.handgun_by_himself(tgt, _turn_to(way[0], dt) < 0.2)
    return _to(way[1], dt)
