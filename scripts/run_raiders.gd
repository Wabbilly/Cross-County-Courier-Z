class_name RunRaiders
extends Node3D
# Road event: raiders. One event at a time; an event owns a list of vehicles (cars), and each vehicle its people. Numbers are in
# Game.CFG.raiders. What each vehicle does is in its own file: raider_bike.gd, raider_technical.gd, raider_rammer.gd; what they
# share is in raider.gd.
# Each raider is also an entry in run.zs (marked "veh") so every gun on the car can aim at it like at a zombie.
# Anything else that wants to send raiders at the car (the boss) calls spawn().

const HALF_CAR := 2.6          # the car's nose and tail, along the road

var run: Node
var C: Dictionary = Game.CFG.raiders
var plan: Array = []           # [{"at": miles, "kind": "bike"}], in the order they will show up
var cars: Array[Raider] = []   # the raiders on the road now
var husks: Array = []          # wrecks, quitters and burning bottles, carried away by the road
var bottles: Array = []        # fire bottles in the air
var wrecked := 0
var seen: Array = []           # kinds that showed up this run
var look_t := 0.0              # the camera stays this much longer on a wreck
var look_at_it := Vector2.ZERO
var test_hp := 1.0             # testing: start the next raider at this share of its health
var test_dir := ""             # testing: "front" or "rear" for the rammer's first charge
var test_moves: Array = []     # testing: the rammer's moves, in this order, over and over
var bar: RaiderBar
var dolls: Array[RaiderDoll] = []      # raiders on the road, used again and again
var rng := RandomNumberGenerator.new()      # its own dice, so how someone falls never changes how a run plays out

func setup(r: Node) -> void:
    run = r
    var secs: float = Game.run_seconds(run.miles)
    if secs < float(C.min_run_seconds) or randf() >= float(C.chance) * _tier(C.tier.often, run.miles * 0.4):
        return
    var at: float = run.miles * randf_range(float(C.at[0]), float(C.at[1]))
    plan.append({"at": at, "kind": _pick(at)})
    if secs >= float(C.second_min_seconds) and randf() < float(C.second_chance) * _tier(C.tier.often, run.miles * 0.7):
        at += run.miles * randf_range(0.2, 0.3)
        plan.append({"at": at, "kind": _pick(at)})

# A number that depends on how dangerous the country is there: one value per danger tier, 1 to 4.
func _tier(values: Array, mile: float) -> float:
    return float(values[clampi(Game.danger_tier(run.run, mile), 1, values.size()) - 1])

# Which raider comes: only kinds the player has driven far enough to meet, weighted (the weights shift with the danger tier).
func _pick(mile: float) -> String:
    var miles: float = float(Game.state.stats.miles)
    var weights := {}
    var total := 0.0
    for k in C.kinds:
        if miles < float(C.kinds[k].from_miles): continue
        weights[k] = float(C.kinds[k].weight) * _tier(C.kinds[k].tier_weight, mile)
        total += weights[k]
    var roll := randf() * total
    for k in weights:
        roll -= weights[k]
        if roll <= 0.0: return k
    return "bike"

# Testing and the trip test: send this raider now.
func force(kind: String) -> void:
    plan.push_front({"at": 0.0, "kind": kind})

func busy() -> bool:
    return not cars.is_empty()

func first() -> Raider:      # the raider that matters most right now, or null
    return cars[0] if not cars.is_empty() else null

# How the chase camera should make room for the raiders: x = shift sideways (metres), y = pull back and up.
func camera() -> Vector2:
    var out := look_at_it if look_t > 0.0 else Vector2.ZERO      # (a moment longer on whatever just wrecked)
    for r in cars:
        var c := r.view()
        if absf(c.x) > absf(out.x): out.x = c.x
        out.y = maxf(out.y, c.y)
    return out

# 1 while something heavy is about to hit the car: the crew braces for it.
func brace() -> float:
    for r in cars:
        if r.bracing(): return 1.0
    return 0.0

# Lanes the AI driver should keep out of.
func danger_lanes() -> Array:
    var out := []
    for r in cars: out.append_array(r.danger_lanes())
    return out

# Should the AI driver hit the brakes? (A rammer leaning on the car is let past that way.)
func ai_brakes() -> bool:
    return cars.any(func(r): return r.ai_brakes())

func tick(dt: float, v: float) -> void:
    if cars.is_empty() and not plan.is_empty() and run.over == "" and run.prog >= float(plan[0].at):
        if run.miles - run.prog < run.mi_per_sec * float(C.quiet_end_seconds):
            plan.clear()      # too close to the depot to start anything
        elif not run.race.busy() and not run.roadblock.active():
            spawn(plan.pop_front().kind)
    look_t -= dt
    for r in cars.duplicate():
        r.t += dt
        r.since += dt
        r.at -= dt
        r.swipe_t -= dt
        if r.st == "loose": r._loose(dt, v)
        elif run.over != "": r.leave("Held off a %s all the way in" % r.title().to_lower() if run.over == "arrive" else "", false)
        else: r.tick(dt, v)
        if r.gone: cars.erase(r)
        else: r.settle(dt, v)
    if bar: bar.follow(cars)
    _bottles(dt, v)
    for d in dolls:
        if d.on: d.tick(dt, v, run)
    for h in husks:
        h.own = move_toward(float(h.own), float(h.to), float(h.brake) * dt)
        h.node.position.z += (v - float(h.own)) * dt
        h.node.position.x += float(h.vx) * dt
        h.vx = float(h.vx) * 0.97
        h.life = float(h.life) - dt
    husks = husks.filter(func(h):
        if h.node.position.z > 70.0 or h.node.position.z < -260.0 or float(h.life) <= 0.0:
            h.node.queue_free()
            return false
        return true)

# Puts a raider on the road. opts, all optional: x, z = where it starts (else it comes from where its kind comes from),
# hp = share of its health, quiet = no horn and no message.
func spawn(kind: String, opts := {}) -> Raider:
    var r: Raider = {"bike": RaiderBike, "technical": RaiderTechnical, "rammer": RaiderRammer}[C.kinds[kind].get("drives", kind)].new()
    cars.append(r)
    r.begin(self, kind, opts)
    seen.append(kind)
    if bar == null:
        bar = RaiderBar.new()
        run.hud.mid.add_child(bar)
        run.hud.mid.move_child(bar, run.hud.race.get_index() + 1)
    bar.follow(cars)
    return r

# What is left of one is carried off by the road. own = how fast it still rolls, to = what it slows or speeds up to.
func husk(node: Node3D, own: float, to: float, brake: float, vx: float, life: float) -> void:
    husks.append({"node": node, "own": own, "to": to, "brake": brake, "vx": vx, "life": life})

# Called by run._kill when the guns (or a swerve) finish one.
func on_kill(tg: Dictionary) -> void:
    if tg.has("who"):
        if tg.who.alive: tg.car.person_down(tg.who, "shot")
        cars = cars.filter(func(r): return not r.gone)
        return
    if tg.has("car") and not tg.car.gone: tg.car.wreck()
    else: tg.st = "dead"
    cars = cars.filter(func(r): return not r.gone)

# Called by run._damage for a round (or anything else) that hits an entry of a raider.
func on_hit(tg: Dictionary, amount: float) -> void:
    if tg.has("car") and not tg.car.gone: tg.car.shot_at(tg.get("who"), amount)

# ---------- people on the road
# He comes off the vehicle and falls. how: shot = he goes limp and drops, ram = the car hit the vehicle, thrown = the vehicle crashed.
func throw_person(r: Raider, p: RaiderPerson, how: String) -> void:
    if r.rig == null: return
    var crew := r.p_rig(p)
    var d := _doll(r.rig, crew)
    var v: float = run.road_v()
    var F: Dictionary = C.fall
    var out := signf(r.x - run.car_x) if r.x != run.car_x else 1.0
    var rel := clampf(v - r.own * r.rig.facing, -40.0, 60.0)      # he has the speed of what he was on
    var up := float(Game.CFG.zombies.throw_up)
    var vel := Vector3(r.vx, 0.0, rel)
    var spin := Vector3.ZERO
    var push := Vector3.ZERO
    match how:
        "shot":
            var over := -out if rng.randf() < 0.5 else out      # over the side or over the tailgate, never straight down through it
            push = Vector3(over * float(F.shot[0]), float(F.shot[1]), float(F.shot[2]))
            vel += Vector3(over * rng.randf_range(0.6, 1.6), float(F.shot[1]) * 1.4 * up, float(F.shot[2]) * rng.randf_range(0.8, 1.4))
            spin = Vector3(rng.randf_range(2.0, 4.0), rng.randf_range(-1.5, 1.5), -over * 1.5)
        "ram":
            vel += Vector3(out * rng.randf_range(float(F.ram[0]) * 0.7, float(F.ram[0])), float(F.ram[1]) * up, rng.randf_range(-1.0, 1.0) * float(F.ram[2]))
            spin = Vector3(rng.randf_range(-6.0, 4.0), rng.randf_range(-4.0, 4.0), -out * rng.randf_range(2.0, 6.0))
        "thrown":      # the vehicle stops, he does not
            vel += Vector3(out * rng.randf_range(0.5, float(F.thrown[0])), float(F.thrown[1]) * up * rng.randf_range(0.7, 1.1), -rng.randf_range(0.4, 1.0) * float(F.thrown[2]))
            spin = Vector3(-rng.randf_range(3.0, 8.0), rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0))
    d.go(r.rig, vel, spin, push, rng)
    var held := r.rig.part(String(p.def.get("holds", "")))
    if held: r.rig._drop(held, {"c0": [0.0, 0.0, r.side * r.rig.facing]}, run, v)      # and what he had in his hand
    r.rig.lose(p.def.node)
    run.crowd.splat(p.spot(), 14, vel * 0.3 + push)
    Sfx.soon(float(Game.SOUND_MIX.thud_after), "body_thud", 0.12, 0.08, 1.0, Vector3(r.x, 0.3, r.z))

# A free body for this person, or the one that has lain there longest. All ragdolls together, zombies too, stay under one cap.
func _doll(rig: EnemyRig, crew: Dictionary) -> RaiderDoll:
    var key := "%s %s" % [rig.kind, crew.node]
    run.crowd.make_room()
    for d in dolls:
        if not d.on and d.who == key: return d
    if dolls.size() >= int(Game.CFG.zombies.ragdolls):      # the pool is full of others: one of those that are not in use goes
        for d in dolls:
            if not d.on:
                dolls.erase(d)
                d.queue_free()
                break
    var n := RaiderDoll.new()
    add_child(n)
    n.build(rig, crew)
    dolls.append(n)
    return n

func ran_over(d: RaiderDoll) -> void:
    var F: Dictionary = C.fall
    run.feel.heave[1] += float(F.bump)
    run.feel.shake(float(F.shake))
    run.speed *= float(F.slow)
    run.crowd.splat(d.middle(), 10, Vector3(0, 1.6, 4.0))
    Sfx.play("body_thud", 0.08, 0.1, 0.85)

# ---------- fire bottles
func throw_bottle(from: Vector3, to: Vector3, c: Dictionary) -> void:
    var n: MeshInstance3D = run._box(self, Vector3(0.12, 0.28, 0.12), from, Color("ffb347"), true)
    bottles.append({"node": n, "from": from, "to": to, "t": 0.0, "fly": float(c.bottle_fly), "dmg": float(c.bottle)})
    Sfx.play("bottle_throw", 0.08, 0.0, 1.0, from)

func _bottles(dt: float, _v: float) -> void:
    for b in bottles:
        b.t = float(b.t) + dt
        var k: float = clampf(float(b.t) / float(b.fly), 0.0, 1.0)
        var p: Vector3 = b.from.lerp(b.to, k)
        p.y += sin(k * PI) * 1.6
        b.node.position = p
        b.node.rotation.x += dt * 14.0
        if k >= 1.0:
            b.node.queue_free()
            Sfx.play("bottle_burst", 0.05, 0.0, 1.0, b.to)
            var side := -1.0 if b.from.x < b.to.x else 1.0
            if absf(run.car_x + side * 0.7 - b.to.x) < 1.3 and run.over == "":      # it lands where the car was when it was thrown
                run._hurt(float(b.dmg), "fire", side)
                Fx.fire(run.rig, Vector3(-0.95, 1.25, 0.1 * -side), 0.8, 1.6)
                run._say("FIRE BOTTLE · SWERVE INTO THE BIKE", 1.8)
            else:      # missed: it burns on the road and is left behind
                var spot := Node3D.new()
                add_child(spot)
                run.bend.hold(spot)
                spot.position = Vector3(b.to.x, 0.1, b.to.z)
                Fx.fire(spot, Vector3.ZERO, 0.9)
                husk(spot, 0.0, 0.0, 0.0, 0.0, 4.0)
    bottles = bottles.filter(func(b): return float(b.t) < float(b.fly))
