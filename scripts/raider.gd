class_name Raider
extends RefCounted
# One raider vehicle on the road: where it is, how fast it goes, what it is doing (st), and the people on it. The kinds build on this:
# raider_bike.gd, raider_technical.gd, raider_rammer.gd. RunRaiders owns the list of them.
# Places are the run's: x across the road, z along it, the car at z = 0 and things ahead at negative z. side = -1 driver side, 1 gun side.

var half_car := 2.6            # the car's nose and tail, along the road (CarSize.solid)

var ev: RunRaiders
var run: Node
var kind := ""
var c: Dictionary              # its numbers: CFG.raiders.kinds[kind]
var look := ""                 # which body it has (CFG .. bodies), for a kind that comes in more than one
var rig: EnemyRig              # its model (null if the file is missing: then it is a plain box)
var node: Node3D
var tg := {}                   # its entry in run.zs
var hp_max := 1.0
var bounty := 0.0
var x := 0.0
var z := 300.0
var vx := 0.0                  # sideways speed
var own := 0.0                 # how fast it drives, m/s over the road
var side := 1.0
var st := "arrive"
var t := 0.0                   # seconds since it turned up
var next := 0.0
var gone := false              # off the list: wrecked or left
var swipe_t := 0.0
var people: Array[RaiderPerson] = []
var at := 0.0                  # seconds left of what it is doing
var since := 0.0               # seconds since st changed
var fury := false              # the shooter is dead: the driver has only his vehicle left to fight with
var drop := 12.0               # how far it pulls back to regroup, and which lane it picks there
var drop_x := 0.0
var veer := 1.0                # out of control: which way it goes
var paid := false
var out_of_it := false        # your crew leaves it alone: not here yet, or dropped back to regroup
var seen := false              # it has come close enough to be in the picture
var downs: Array = []          # who died when, for the tests and the playtest tools
var fall_how := "thrown"       # how whoever is still on it comes off when it wrecks (see RunRaiders.throw_person)

func begin(owner: RunRaiders, k: String, opts: Dictionary) -> void:
    ev = owner
    run = owner.run
    kind = k
    c = owner.fitted(k)
    half_car = run.size.solid
    look = owner.body_for(k, String(opts.get("body", "")))
    rig = EnemyRig.make(look)
    node = rig
    if rig == null:
        node = Node3D.new()
        run._box(node, Vector3(float(c.r) * 1.4, 1.4, float(c.r) * 3.0), Vector3(0, 0.8, 0), Color("6b5a3a"))
    owner.add_child(node)
    run.bend.hold(node)
    var mile: float = run.prog
    hp_max = float(c.hp) * owner._tier(owner.C.tier.tough, mile) * lerpf(1.0, float(c.get("with_car", 1.0)), Game.upgrade_share())
    bounty = roundf(float(c.bounty) * owner._tier(owner.C.tier.bounty, mile) * Game.perk("bounty") / 5.0) * 5.0
    tg = {"veh": true, "car": self, "kind": k, "big": bool(c.get("big", true)), "hp": hp_max * owner.test_hp * float(opts.get("hp", 1.0)), "st": "veh", "x": 0.0, "z": 300.0, "r": float(c.r), "node": node, "from": "V"}
    run.zs.append(tg)
    x = run.car_x
    own = run.road_v()
    start(opts)
    if opts.has("x"): x = float(opts.x)
    if opts.has("z"): z = float(opts.z)
    if not opts.get("quiet", false): Sfx.play(String(c.arrives), 0.03)
    node.position = Vector3(x, 0.0, z)
    var tough := owner._tier(owner.C.tier.tough, mile) * lerpf(1.0, float(c.get("with_car", 1.0)), Game.upgrade_share())
    for d in c.people:
        var p := RaiderPerson.new()
        p.setup(self, d, tough)
        people.append(p)
        if rig: RaiderDoll.welded(rig, p_rig(p))      # (made now, so nothing is built in the middle of a fight)

func p_rig(p: RaiderPerson) -> Dictionary:      # his entry in the rig file
    for e in rig.def.crew:
        if e.node == p.def.node: return e
    return {}

func go_to(to: String, secs := 0.0) -> void:
    st = to
    at = secs
    since = 0.0

# ---------- what each kind fills in
func start(_opts: Dictionary) -> void: pass
func tick(_dt: float, _v: float) -> void: pass
func camera() -> Vector2: return Vector2.ZERO
func bracing() -> bool: return false
func danger_lanes() -> Array: return []
func ai_brakes() -> bool: return false
func about_to_hit() -> bool: return bracing()      # (its badge in the bumper and driver's views blinks)
func view() -> Vector2:      # camera(), or a wide look at it while it is out of control
    if st != "loose": return camera()
    var L: Dictionary = ev.C.loose
    return Vector2(clampf((x - run.car_x) * 0.4, -float(L.camera[0]), float(L.camera[0])), float(L.camera[1]))

func title() -> String: return String(c.bodies[look].name if c.has("bodies") else c.name)
func called() -> String: return String(c.bodies[look].called if c.has("bodies") else "truck").to_upper()      # what the messages say

# ---------- every frame, after tick
func settle(_dt: float, v: float) -> void:
    tg.x = x
    tg.z = z
    if z < float(c.get("in_sight", ev.C.in_sight)): seen = true
    out_of_it = not seen or not node.visible or (st in ["react", "regroup"] and z > back_of_car() + 2.0)
    tg.idle = out_of_it      # the crew holds its fire until you have had a look at it; from the gunner's seat you can shoot whenever you like
    node.position = Vector3(x, 0.0, z)
    for p in people:
        if p.alive: p.follow()
    if rig and rig.state == "ok" and float(tg.hp) <= hp_max * float(ev.C.damaged_at):
        rig.set_state("damaged", run, v)
        Sfx.play("panel_tear", 0.1, 0.3, 1.1, Vector3(x, 1.0, z))

# Moves it sideways toward a spot; it picks up and loses sideways speed instead of jumping to it.
func steer_to(want_x: float, speed: float, dt: float, pull := 30.0) -> void:
    want_x = squeezed(want_x)
    if want_x > run.ROAD_HALF - 1.0: want_x = minf(want_x, maxf(run.ramps.blocks.room(float(run.prog) * run.ramps.mpm - z, 1.1), run.car_x + 2.2))      # a closed exit's blockade stands there (scripts/run_blocks.gd): squeeze past it, beside the car
    var to_go := want_x - x
    vx = move_toward(vx, signf(to_go) * minf(speed, absf(to_go) * 5.0), pull * dt)
    x += vx * dt

# It drives through nothing beside the road (RunScenery.room_beside): where a rail, a lamp or a wreck comes close it moves in, as far as the car leaves it room.
func squeezed(want_x: float) -> float:
    if absf(want_x) < run.ROAD_HALF - 1.0: return want_x
    var Q: Dictionary = ev.C.squeeze
    var out := signf(want_x)
    var here: float = float(run.prog) * run.scenery.metres_per_mile - z
    var room: float = run.scenery.room_beside(out, here - 4.0, here + maxf(own, 15.0) * float(Q.ahead)) - float(Q.half[1 if tg.big else 0])
    return out * minf(absf(want_x), maxf(room, out * run.car_x + float(c.contact) + float(Q.gap)))

# Drives it toward a place along the road. It has weight: it can only speed up and brake so hard, and only go so fast, so a car that
# brakes hard is overshot and one that boosts is lost. close and fall = how fast it gains on the car and drops back, m/s.
func drive_to(want_z: float, close: float, fall: float, top: float, dt: float, v: float) -> void:
    var want := clampf(v - clampf((want_z - z) * float(c.eager), -close, fall), 0.0, top)
    own = move_toward(own, want, float(c.accel if want > own else c.brakes) * dt)
    z += (v - own) * dt

# Flat out, without a run up to speed: the car's engine lifts it some of the way too, and when you push the wheel forward it floors it as well.
func top_speed() -> float:
    return float(Game.CFG.world_speed) * (float(c.top) + (Game.top_speed() - 1.0) * float(c.top_share) + run.floored())

func back_of_car() -> float:
    return run.trailer.z1 if run.trailer else half_car

# ---------- being shot at
func shooters_left() -> int:
    return people.filter(func(p): return p.alive and not p.is_driver()).size()

func driver() -> RaiderPerson:
    for p in people:
        if p.is_driver(): return p
    return null

# A round from one of the car's guns. who = the person it was aimed at, or null for the vehicle.
func shot_at(who: RaiderPerson, amount: float) -> void:
    if gone or st == "loose": return
    var got := _struck(who)
    if got == null: hurt_self(amount)
    else:
        got.hurt(amount)
        if float(got.def.cover) < 1.0 and not gone and st != "loose": hurt_self(amount * (1.0 - float(got.def.cover)))      # the rest stops in the door

# Who it hits. With you on the gun: whoever is in your line of fire. The crew's own shots scatter: each person has a share (CFG .. share),
# the rest go into the vehicle.
func _struck(who: RaiderPerson) -> RaiderPerson:
    if run.mode == "gun":
        var dir: Vector3 = run.guns.aim_dir()
        var from: Vector3 = run.guns.gun_at()
        var best := float(ev.C.person_size)
        var got: RaiderPerson = null
        for p in people:
            if not p.open_now(): continue
            var c0: Vector3 = run.bend.point(p.spot())
            var along := (c0 - from).dot(dir)
            var off := (from + dir * along).distance_to(c0)
            if along > 0.0 and off < best:
                best = off
                got = p
        return got
    var roll := randf()
    for p in people:
        if not p.open_now(): continue
        var share: float = float(p.def.share) if not (p.is_driver() and shooters_left() == 0) else float(p.def.get("share_alone", p.def.share))
        if p == who: share = maxf(share, 0.5)
        roll -= share
        if roll < 0.0: return p
    return null

# Someone is dead. how = shot, ram (the car hit the vehicle) or thrown (in a wreck).
func person_down(p: RaiderPerson, how: String) -> void:
    p.gone()
    downs.append([p.def.name, snappedf(t, 0.1)])
    ev.throw_person(self, p, how)
    if p.is_driver():
        lose_control()
        return
    if float(p.def.get("bounty", 0.0)) > 0.0:
        var money := roundf(float(p.def.bounty) * ev._tier(ev.C.tier.bounty, run.prog) / 5.0) * 5.0
        pay("Shot a raider %s" % p.def.name, "%s DOWN" % String(p.def.name).to_upper(), money)
    if shooters_left() == 0 and not gone: _react()

# ---------- the shooter is dead, the driver is not
# First he is startled: a wobble, the brake lights. Then he drops back a few car lengths to think about it, never the same way twice. Then
# he comes back angry: what he does then is up to each kind (st "fury").
func _react() -> void:
    var G: Dictionary = ev.C.regroup
    fury = true
    drop = randf_range(float(G.back[0]), float(G.back[1]))
    drop_x = randf_range(-1.0, 1.0) * float(G.lane)
    go_to("react", randf_range(float(G.startled[0]), float(G.startled[1])))
    if rig: rig.brake(true)
    Sfx.play("skid", 0.08, 0.0, 1.1, Vector3(x, 0.4, z))

# True while it is busy with that. v = the road's speed.
func regrouping(dt: float, v: float) -> bool:
    if not st in ["react", "regroup"]: return false
    var G: Dictionary = ev.C.regroup
    var behind: float = back_of_car() + drop
    match st:
        "react":
            steer_to(x + sin(since * float(G.wobble_rate)) * float(G.wobble) + side * 0.5, 6.0, dt, 50.0)
            drive_to(behind, 2.0, 7.0, v, dt, v)
            if at <= 0.0: go_to("regroup", randf_range(float(G.time[0]), float(G.time[1])))
        "regroup":
            var clear: bool = absf(x - run.car_x) > float(c.contact) + 0.5 or z > back_of_car() + 4.0
            var lane: float = run.car_x + drop_x if z > back_of_car() + 4.0 else run.car_x + side * (float(c.contact) + 1.6)
            steer_to(clampf(lane, -run.ROAD_HALF - 1.0, run.ROAD_HALF + 1.0), 4.0, dt)
            if clear: drive_to(behind, 4.0, 11.0, v + 3.0, dt, v)
            if rig: rig.brake(z < behind - 3.0)
            if z < behind - 2.0: at = maxf(at, 0.4)      # the wait starts once it is back there
            if at <= 0.0:
                if rig: rig.brake(false)
                come_back()
    return true

func come_back() -> void: go_to("fury")

# ---------- the driver is dead: it swerves or just rolls, and then it crashes. That is a kill, with the full bounty.
func lose_control() -> void:
    if gone or st == "loose": return
    var L: Dictionary = ev.C.loose
    tg.st = "dead"      # nobody needs to shoot at it any more
    _count()
    pay("Shot the driver of a %s" % title().to_lower(), "DRIVER DOWN", bounty)
    go_to("loose", randf_range(float(L.secs[0]), float(L.secs[1])))
    veer = signf(x - run.car_x) if randf() < float(L.away) else -signf(x - run.car_x)
    if rig: rig.brake(false)
    Sfx.play("skid", 0.08, 0.0, 0.9, Vector3(x, 0.4, z))

func _loose(dt: float, v: float) -> void:
    var L: Dictionary = ev.C.loose
    var k := since / maxf(0.1, since + at)
    vx = move_toward(vx, veer * float(L.swerve) * k + sin(since * 11.0) * 2.0 * (1.0 - k), 22.0 * dt)
    x += vx * dt
    own = move_toward(own, 0.0, float(L.slows) * dt)
    z += (v - own) * dt
    var near: float = float(c.contact)
    if absf(z) < half_car + float(c.r) and absf(x - run.car_x) < near:      # it rolls into the car: a knock, and it bounces off
        var away := signf(x - run.car_x) if x != run.car_x else 1.0
        x = run.car_x + away * near
        vx = away * 3.0
        veer = away
        if swipe_t <= 0.0:
            swipe_t = 1.0
            run._hurt(float(L.knock), "shove", away)
            Sfx.play("ram_metal", 0.06)
    if rig:
        rig.drive(dt, own * dt, clampf(vx * 0.2, -1.0, 1.0), clampf(vx * 0.05, -0.5, 0.5))
        rig.rotation.y = lerp_angle(rig.rotation.y, -atan2(vx, maxf(own, 6.0)) * 1.3, minf(1.0, dt * 6.0))
    if at <= 0.0 or absf(x) > run.ROAD_HALF + float(L.off_road) or own < 5.0: wreck()

# ---------- damage to the vehicle itself, whatever did it
func hurt_self(amount: float) -> void:
    tg.hp = float(tg.hp) - amount
    if float(tg.hp) <= 0.0 and not gone: run._kill(tg)

# ---------- how it ends
# It is done with the car without being wrecked. why "" = the run is over, say nothing.
func leave(why: String, say := true) -> void:
    tg.st = "dead"
    gone = true
    for p in people: p.tg.st = "dead"
    if rig: rig.brake(false)
    if why != "":
        run.events.append(why)
        if say: run._say(why.to_upper(), 2.2)
    ev.husk(node, own, float(Game.CFG.world_speed) * 0.45, 6.0, 0.0, 12.0)
    node.visible = true

# It and its people point at each other; once the event is over they let go, or nothing would ever free them.
func forget() -> void:
    tg.erase("car")
    for p in people:
        p.tg.erase("who")
        p.tg.erase("car")
        p.car = null
    people.clear()

func pay(why: String, shout: String, money: float) -> void:
    Game.state.cash = float(Game.state.cash) + money
    run.events.append("%s: +%s" % [why, UI.money(money)])
    run._say("%s · +%s" % [shout, UI.money(money)], 2.6)

func _count() -> void:
    paid = true
    ev.wrecked += 1
    Game.state.stats["raiders"] = int(Game.state.stats.get("raiders", 0)) + 1

func wreck() -> void:
    tg.st = "dead"
    if absf(z) < 14.0:
        ev.look_at_it = view()
        ev.look_t = float(ev.C.fall.look)
    gone = true
    if not paid:
        _count()
        pay("Wrecked a %s" % title().to_lower(), "%s WRECKED" % title().to_upper(), bounty)
    for p in people:      # whoever is still on it comes off, if the crash throws him clear
        if not p.alive: continue
        p.gone()
        if fall_how == "ram" or randf() < float(p.def.thrown): ev.throw_person(self, p, fall_how)
    Sfx.play(String(c.wreck.sound), 0.05, 0.0, 1.0, Vector3(x, 1.0, z))
    left_behind()

# What is left of it: a burnt hulk that rolls to a stop.
func left_behind() -> void:
    if rig: rig.set_state("wrecked", run, run.road_v())
    var away: float = -1.0 if x < run.car_x else 1.0
    var w: Dictionary = c.wreck
    ev.husk(node, own, 0.0, float(w.brake), away * float(w.aside), 14.0)
