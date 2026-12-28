class_name RunDirector
extends Node3D
# The road director (note N42). It watches how long nothing has happened: no hit, kill, shot or swerve. Quiet road is part of the game, so a normal
# lull plays out. When one runs clearly long it brings the next thing forward that this run had coming anyway: a pickup, a few zombies, the raider,
# race or roadblock of this stretch. Or it only gives you something to look at. After a rough patch it does the opposite and keeps the road clear a moment.
#
# It changes WHEN things come, never how many or how hard:
#   - a pickup or zombie brought forward is taken off what was due later (the clock gets the time back),
#   - an event (a raider, a race, a roadblock, a pack) is only moved, never made, and only if it would have come anyway; the order of events stays,
#   - zombies held back in a breather come afterward.
# It leaves alone: the last seconds before a depot, a race, a roadblock, raiders on the road, and the whole stretch of a boss.
# It reads the road and nothing else: not ads, not purchases, not cash. Numbers: CFG.director (scripts/director_cfg.gd).

signal quiet_ended(secs: float, came: String)   # a quiet stretch is over, and what it brought in it, "" = nothing (the test app's log, tests and tuning listen; the game itself writes nothing down)
signal stepped_in(what: String, secs: float)    # it brought this forward after so many quiet seconds
signal was_hit(source: String, lost: float)     # the car lost this much health to this
signal breather_began(lost: float)

const EVENTS := ["raider", "race", "roadblock", "pack"]

var run: Node
var C: Dictionary = Game.CFG.director
var rng := RandomNumberGenerator.new()      # its own dice, so what it decides never shifts how the rest of a run rolls
var quiet := 0.0               # seconds since something last happened
var enough := 0.0              # how long this one may get
var since := INF               # seconds since it last stepped in
var came := ""                 # what it brought in the quiet stretch that is on now
var hurts: Array = []          # [when, health lost] of the last seconds
var clock := 0.0
var struck := false            # hit since the last look
var rough := false             # a breather is due as soon as the road allows one
var calm_t := 0.0              # seconds left of a breather
var calm_since := INF
var owed := 0.0                # zombies held back, in seconds of the usual crowd
var kills := 0
var ammo := 0.0
var guns := [0.0, 0.0, 0.0]
var wrecks: Array = []         # what it put on the shoulder: {node, own, side}

func setup(r: Node) -> void:
    run = r
    rng.seed = randi()
    ammo = float(Game.state.ammo)
    for i in range(1, int(RoadProp.info("dead_car").variants) + 1): RoadProp.mesh("dead_car", i)      # read while the run loads, not when one is wanted
    _draw_enough()

func _draw_enough() -> void: enough = rng.randf_range(float(C.long[0]), float(C.long[1]))

# ---------- what the run tells it
func hit(source: String, lost: float) -> void:
    if lost <= 0.0: return
    hurts.append([clock, lost])
    struck = true
    was_hit.emit(source, lost)

# How many zombies come right now, as a share of usual: none in a breather, a little more after it until those held back have come.
# usual = what the run would do by itself, dt = the frame.
func crowd(usual: float, dt: float) -> float:
    if hands_off(): return usual
    if calm_t > 0.0:
        owed += usual * dt
        return 0.0
    var back := minf(owed, usual * float(C.repay) * dt)
    owed -= back
    return usual + back / maxf(dt, 0.0001)

# ---------- what is going on
func _something() -> bool:
    var out := struck
    struck = false
    var shot: bool = run.kills != kills or float(Game.state.ammo) < ammo
    if run.thrown > float(Game.CFG.swerve_speed) or run.trailer_grabs > 0 or run.hazards.near(): out = true      # (getting round a wreck is something)
    var now := [run.guns.gun_t, run.guns.hand_t, run.guns.back_t]      # the handguns use no ammo, but their clocks jump up with a shot
    for i in range(3): if float(now[i]) > float(guns[i]) + 0.01: shot = true
    if shot and not _crew_only(): out = true
    guns = now
    kills = run.kills
    ammo = float(Game.state.ammo)
    return out

func _crew_only() -> bool: return not bool(C.crew_counts) and run.mode == "drive" and not run.fire_held and not Input.is_key_pressed(KEY_SPACE)      # (running one down is a hit, shaking one off a swerve: those always count)

func event_on() -> bool: return run.race.busy() or run.roadblock.active() or run.raiders.busy() or run.packs.busy() or run.boss.busy()

func hands_off() -> bool:      # not its business: a run that is over, a test that wants an empty road, a boss's stretch
    return not bool(C.on) or run.calm or run.over != "" or run.boss.holds(run.exits.at_part)

func road_secs(from := -1.0) -> float:      # seconds of road from a mile (or from here) to the next depot's lane
    var left: float = run.exits.road_left()
    return (left if from < 0.0 else run.prog + left - from) / run.mi_per_sec

func tick(dt: float) -> void:
    clock += dt
    since += dt
    calm_since += dt
    calm_t = maxf(0.0, calm_t - dt)
    _roll_wrecks(dt)
    var busy := _something() or event_on()
    if busy or run.over != "":
        if quiet > 0.0: quiet_ended.emit(quiet, came)
        quiet = 0.0
        came = ""
        _draw_enough()
    else: quiet += dt
    if hands_off(): return
    _breathe()
    if run.hud.hints.id != "": return      # a first-time hint is up (scripts/run_hints.gd): let it be read, above all the one about the roadblock ahead
    if quiet >= float(C.least) and quiet + ahead() >= enough: _step_in()

# ---------- too quiet
# Seconds until something happens by itself: the nearest zombie coming down the road, the next one due, the next event.
func ahead() -> float:
    var v: float = maxf(4.0, run.road_v())
    var out: float = run.hazards.ahead_secs()
    for z in run.zs:
        if z.has("veh") or z.z > 0.0 or (_crew_only() and run.guns.covers(z.x) and z.from != "F"): continue      # (the gunner sees to those on his side)
        out = minf(out, _secs_off(-float(z.z), run.guns.covers(z.x), float(z.k) if z.from != "F" else 1.0, v))
    var rate: float = float(Game.CFG.small_rate) * run.threat_n
    out = minf(out, (maxf(0.0, run.spawn_small) + (0.5 if _crew_only() else 0.0)) / maxf(0.01, rate) + _secs_off(150.0, true, 0.6, v))
    for k in EVENTS: if _event(k).due() >= run.prog: out = minf(out, (_event(k).due() - run.prog) / run.mi_per_sec)
    return out

# How long until one that far up the road is something happening: on the gun side when the gunner opens fire, on the other when the driver's handgun or the
# passenger does, and without those only once it gets to the car. share: one at the roadside runs along, so the car comes up on it slower.
func _secs_off(metres: float, gun_side: bool, share: float, v: float) -> float:
    var reach: float = Game.gun_range() * float(Game.CFG.run.ai_gunner_reach) if gun_side else (float(Game.CFG.handgun_range) if bool(Game.part("handgun").on) or run.armed_seat else 0.0)
    return maxf(0.0, metres - (reach if not _crew_only() else 0.0)) / (v * share)

func _step_in() -> void:
    if since < float(C.again if came != "" else C.apart) or calm_t > 0.0 or owed > 0.0 or run.exits.quiet() or road_secs() < float(C.end): return
    if came == "" and rng.randf() < float(C.lets_be):      # this one plays out
        since = float(C.apart) - float(C.long[1])
        return
    var can := choices()
    if came != "": can = can.filter(func(k): return k in ["zombies", "event"])      # something to see did not end it
    var sum := 0.0
    for k in can: sum += float(C.odds[k])
    if can.is_empty():      # nothing to bring right now: look again in a second
        since = (float(C.again) if came != "" else float(C.apart)) - 1.0
        return
    var dice := rng.randf() * sum
    for k in can:
        dice -= float(C.odds[k])
        if dice <= 0.0 or k == can[-1]:
            bring(k)
            return

# What there is to bring right now.
func choices() -> Array:
    var out := []
    if landmark() or not _shoulder().is_empty(): out.append("look")
    if _next_pickup() != "": out.append("pickup")
    if _room_for_zombies(int(C.zombies[1])): out.append("zombies")
    if next_event() != "": out.append("event")
    return out

func bring(what: String) -> void:
    var told := what
    match what:
        "look":
            if landmark(): told = "landmark"
            else:
                _wreck(_shoulder())
                told = "wreck"
        "pickup":
            told = _next_pickup()
            run.pickups.bring(told)
        "zombies": run.small_ones(rng.randi_range(int(C.zombies[0]), int(C.zombies[1])))
        "event":
            told = next_event()
            _event(told).bring()
    came = told
    stepped_in.emit(told, quiet)
    since = 0.0

# ---------- events: only the one that is next, only if it would have come by itself, only if it was due soon
func _event(what: String) -> Node: return {"raider": run.raiders, "race": run.race, "roadblock": run.roadblock, "pack": run.packs}[what]

func next_event() -> String:
    if run.hazards.in_way(): return ""      # (it could not start before the car is past that)
    var best := ""
    for k in EVENTS:
        if _event(k).due() >= 0.0 and (best == "" or _event(k).due() < _event(best).due()): best = k
    if best == "": return ""
    var at: float = _event(best).due()
    if at <= run.prog or at - run.prog > run.mi_per_sec * float(C.reach): return ""
    return best if road_secs(at) > _event(best).needs() and road_secs() > _event(best).needs() else ""

# ---------- pickups and zombies
func _next_pickup() -> String:
    var best := ""
    for k in run.pickups.timers:
        var left: float = run.pickups.due(k)
        if left < 0.0 or left > float(C.reach) or run.miles - run.prog < run.mi_per_sec * (left + float(run.pickups.LAST) + 1.0): continue      # (one that would have fallen away before the depot is not made up)
        if best == "" or left < run.pickups.due(best): best = k
    return best

# The next few were due anyway; there must be road enough for them to have come.
func _room_for_zombies(n: int) -> bool:
    return road_secs() > float(C.end) + float(n) / maxf(0.01, float(Game.CFG.small_rate) * run.threat_n)

# ---------- something to look at
func landmark() -> bool:      # one of the real places is about to come past
    var here: float = run.prog * run.scenery.metres_per_mile
    return run.scenery.spots.any(func(q): return q.name != "" and float(q.d) > here + 60.0 and float(q.d) < here + float(C.landmark))

# A clear bit of shoulder ahead: {side, x} or {}. No ramp, water, bridge, sign or big thing where the wreck rolls.
func _shoulder() -> Dictionary:
    var W: Dictionary = C.wreck
    if not wrecks.is_empty(): return {}
    var sc: RunScenery = run.scenery
    var a: float = run.prog * sc.metres_per_mile + float(W.from) - 10.0
    var b := a + float(W.own[1]) * float(W.own[1]) / (2.0 * float(W.brake)) + 25.0      # as far as it can roll
    if b > run.miles * sc.metres_per_mile or sc.land.busy(a, b) or sc.land.walled(a, b): return {}
    for side in ([1.0, -1.0] if rng.randf() < 0.5 else [-1.0, 1.0]):
        var x: float = side * (float(W.x[0]) + float(W.x[1])) / 2.0
        var clear := true
        var d := a
        while d < b and clear:
            clear = sc._clear(x, d, float(W.spare)) and not run.ramps.takes(d, x, float(W.spare)) and not run.boss.extra(d / sc.metres_per_mile, b / sc.metres_per_mile) > 0.0
            d += 12.0
        if clear: return {"side": side, "x": x}
    return {}

func _wreck(at: Dictionary) -> void:
    var W: Dictionary = C.wreck
    if at.is_empty(): return
    var n := Node3D.new()
    n.position = Vector3(at.side * rng.randf_range(float(W.x[0]), float(W.x[1])), 0.0, -float(W.from))
    n.rotation.y = rng.randf_range(-0.1, 0.1)
    add_child(n)
    run.bend.hold(n)
    var body := RoadProp.make("dead_car", rng.randi_range(1, 4), Color(String(W.tints[rng.randi() % W.tints.size()])), 0.2, float(W.burnt))
    n.add_child(body)
    Fx.smoke(n, Vector3(0, 1.1, -1.4), float(W.smoke), 30)
    if rng.randf() < float(W.burns): Fx.fire(n, Vector3(0, 0.9, -1.5), 1.2)
    wrecks.append({"node": n, "own": rng.randf_range(float(W.own[0]), float(W.own[1])), "side": at.side, "body": body, "t": 0.0})

func _roll_wrecks(dt: float) -> void:
    var W: Dictionary = C.wreck
    var v: float = run.road_v()
    for w in wrecks:
        w.own = maxf(0.0, float(w.own) - float(W.brake) * dt)
        w.t = float(w.t) + dt
        w.node.position.z += (v - float(w.own)) * dt
        if float(w.own) > 0.0:
            w.node.position.x += float(w.side) * float(W.drift) * dt
            w.body.rotation.z = sin(float(w.t) * 7.0) * 0.012 * minf(1.0, float(w.own) / 4.0)      # it rocks on flat tires
    for w in wrecks: if w.node.position.z > 40.0: w.node.queue_free()
    wrecks = wrecks.filter(func(w): return w.node.position.z <= 40.0)

# ---------- a breather
func _breathe() -> void:
    var R: Dictionary = C.rough
    hurts = hurts.filter(func(h): return float(h[0]) > clock - float(R.secs))
    var lost := 0.0
    for h in hurts: lost += float(h[1])
    if lost >= float(R.share) * Game.max_health() and calm_since > float(C.breather_apart) and calm_t <= 0.0: rough = true
    if not rough or event_on(): return      # (it waits until whoever did it is gone)
    var secs := float(C.breather)
    rough = false
    if road_secs() < secs + secs / float(C.repay) + float(C.end): return      # too close to the depot for the held-back ones to come after all: the arrival is the breather
    calm_t = secs
    calm_since = 0.0
    hurts.clear()
    for k in EVENTS:      # an event due in the middle of it waits, if there is still room for it then
        var at: float = _event(k).due()
        var later: float = run.prog + run.mi_per_sec * secs
        if at >= 0.0 and at < later and road_secs(later) > _event(k).needs() + secs: _event(k).put_off(later)
    breather_began.emit(lost)
