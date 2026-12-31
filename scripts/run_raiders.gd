class_name RunRaiders
extends Node3D
# Road event: raiders. One event at a time; an event owns a list of vehicles (cars), and each vehicle its people. Numbers are in
# Game.CFG.raiders. What each vehicle does is in its own file: raider_bike.gd (in packs, raider_pack.gd), raider_technical.gd,
# raider_flatbed.gd, raider_rammer.gd; what they share is in raider.gd.
# Each raider is also an entry in run.zs (marked "veh") so every gun on the car can aim at it like at a zombie.
# Anything else that wants to send raiders at the car (the boss) calls spawn() or spawn_pack().

# What each kind says about how far from the car's middle it keeps, rides or reaches (metres, kinds.*): for a car as wide as the first one. A narrower car is met that much closer in.
const ASIDE := ["gap", "reach", "contact", "width", "berth", "smg.gap", "kick.reach", "ram.gap"]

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
var test_drop := ""            # testing: "caltrops", "oil" or "bottle" for whoever rides ahead
var test_body := ""            # testing: the next ones have this body
static var last_body := ""     # the same one never comes twice in a row, also not in the next run
var test_pack := 0             # testing: so many bikes in the next pack
var test_moves: Array = []     # testing: the rammer's moves, in this order, over and over
var bar: RaiderBar
var packs: Array[RaiderPack] = []
var event: Array[Raider] = []  # everyone who came this time, for the health bar
var drops: RaiderDrops
var warn: RaiderWarn
var wrecks: Array[BikeWreck] = []
var boarders: Array[RaiderBoarder] = []
var ends: Array = []           # how each bike went down and when (tests and the playtest tools)
var off := 0                   # boarders got rid of (tests)
var pause_t := 0.0             # the moment everything stands still when the car hits a bike, seconds
var dolls: Array[RaiderDoll] = []      # raiders on the road, used again and again
var rng := RandomNumberGenerator.new()      # its own dice, so how someone falls never changes how a run plays out

# The numbers of one kind, for the car on the road.
var fits := {}
func fitted(kind: String) -> Dictionary:
    var of: Dictionary = C.kinds[kind]
    if run.size.extra == 0.0: return of
    if not fits.has(kind):
        fits[kind] = of.duplicate(true)
        for path in ASIDE:
            var at: Dictionary = fits[kind]
            if path.contains("."): at = at.get(path.get_slice(".", 0), {})
            var key: String = path.get_slice(".", path.get_slice_count(".") - 1)
            if at.has(key): at[key] = float(at[key]) + run.size.extra
    return fits[kind]

func setup(r: Node) -> void:
    run = r
    drops = RaiderDrops.new()
    add_child(drops)
    drops.setup(r, C.drops)
    warn = RaiderWarn.new()
    run.hud.mid.get_parent().add_child(warn)
    run.hud.mid.get_parent().move_child(warn, 0)
    var first: Dictionary = Game.stretches(run.run)[0]
    roll(float(first.from), float(first.to))

# Who comes on the stretch between two depots, miles of the trip. Rolled again for every stretch when the car gets to it (scripts/run_exits.gd).
func roll(from: float, to: float) -> void:
    var long := to - from
    var secs: float = Game.stretch_seconds(run.run, from, to)
    if secs < float(C.min_run_seconds) or randf() >= float(C.chance) * _tier(C.tier.often, from + long * 0.4):
        return
    var at: float = from + long * randf_range(float(C.at[0]), float(C.at[1]))
    _due(at)
    if secs >= float(C.second_min_seconds) and randf() < float(C.second_chance) * _tier(C.tier.often, from + long * 0.7):
        at += long * randf_range(0.2, 0.3)
        _due(at)

func _due(at: float) -> void:
    var kind := _pick(at)
    if kind != "": plan.append({"at": at, "kind": kind})

# A number that depends on how dangerous the country is there: one value per danger tier, 1 to 4.
func _tier(values: Array, mile: float) -> float:
    return float(values[clampi(Game.danger_tier(run.run, mile), 1, values.size()) - 1])

# Which raider comes: only kinds the player has driven far enough to meet, weighted (the weights shift with the danger tier). "" = he has met none yet, so nobody comes (until Dec 28 it
# was a bike then, in the very first run too). It rolls its one dice either way, so everything else about a run stays as it was.
func _pick(mile: float) -> String:
    var miles: float = float(Game.state.stats.miles)
    var weights := {}
    var total := 0.0
    for k in C.kinds:
        if miles < float(C.kinds[k].from_miles) or float(C.kinds[k].weight) <= 0.0: continue
        weights[k] = float(C.kinds[k].weight) * _tier(C.kinds[k].tier_weight, mile)
        total += weights[k]
    var roll := randf() * total
    for k in weights:
        roll -= weights[k]
        if roll <= 0.0: return k
    return weights.keys()[-1] if not weights.is_empty() else ""

# Testing and the trip test: send this raider now.
func force(kind: String) -> void:
    plan.push_front({"at": 0.0, "kind": kind})

# The road director (scripts/run_director.gd) may move the next one, never add one: the mile it is due (-1 = none), and the seconds of road it needs.
func due() -> float: return float(plan[0].at) if not plan.is_empty() else -1.0
func needs() -> float: return float(C.quiet_end_seconds)
func bring() -> void: plan[0].at = run.prog
func put_off(mile: float) -> void:
    for p in plan: p.at = maxf(float(p.at), mile)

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
    out.append_array(drops.lanes())
    return out

# How long somebody has been holding on to the car, seconds (0 = nobody): the AI driver shakes him off.
func boarded() -> float:
    var most := 0.0
    for b in boarders: most = maxf(most, b.held)
    return most

# The run's clock: it nearly stops for a moment when the car hits a bike. real = the frame's length.
func slow(real: float) -> float:
    if pause_t <= 0.0: return real
    pause_t -= real
    return real * float(C.crash.pause_speed)

# The bike a player would swerve into right now, or null (the test drivers ask).
func prey() -> Raider:
    var best: Raider = null
    for r in cars:
        if r is RaiderBike and absf(r.z) < 2.6 and absf(r.x - run.car_x) < 4.6 and r.st != "loose" and (best == null or absf(r.x - run.car_x) < absf(best.x - run.car_x)): best = r
    return best

# Should the AI driver hit the brakes? (A rammer leaning on the car is let past that way.)
func ai_brakes() -> bool:
    return cars.any(func(r): return r.ai_brakes())

func tick(dt: float, v: float) -> void:
    if cars.is_empty() and not plan.is_empty() and run.over == "" and run.prog >= float(plan[0].at):
        if run.exits.road_left() < run.mi_per_sec * float(C.quiet_end_seconds):
            plan.clear()      # too close to the depot to start anything
        elif not run.race.busy() and not run.roadblock.active() and not run.packs.busy() and not run.hazards.in_way():
            var kind: String = plan.pop_front().kind
            if kind == "bike": spawn_pack(test_pack if test_pack > 0 else _pack_size(run.prog))
            else: spawn(kind)
    for p in packs: p.tick(dt, v)
    packs = packs.filter(func(p): return not p.bikes.is_empty())
    look_t -= dt
    for r in cars.duplicate():
        r.t += dt
        r.since += dt
        r.at -= dt
        r.swipe_t -= dt
        if r.st == "loose": r._loose(dt, v)
        elif run.exits.breaks_off(): r.leave("Held off a %s all the way in" % r.title().to_lower())
        elif run.over != "": r.leave("Held off a %s all the way in" % r.title().to_lower() if run.over == "arrive" else "", false)
        else: r.tick(dt, v)
        if r.gone: cars.erase(r)
        else: r.settle(dt, v)
    if cars.is_empty(): _forget()
    if bar: bar.follow(event)
    warn.tick(dt)
    drops.tick(dt, v)
    for b in boarders.duplicate():
        if run.over != "": b.fall("end")
        else: b.tick(dt)
        if b.over: boarders.erase(b)
    wrecks = wrecks.filter(func(w): return w.tick(dt, v))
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

func _forget() -> void:
    for r in event: r.forget()
    event.clear()

func _exit_tree() -> void:
    _forget()
    for p in packs: p.bikes.clear()
    for b in boarders: b.tg.clear()

# Which body a raider comes with. Most kinds have one. want = this one.
func body_for(kind: String, want := "") -> String:
    var all: Dictionary = C.kinds[kind].get("bodies", {})
    if all.is_empty(): return kind
    if want == "": want = test_body
    if all.has(want): return want
    var can := all.keys().filter(func(b): return b != last_body and not all[b].get("not_with", []).has(MyCars.driven()))
    last_body = can[rng.randi() % can.size()]
    return last_body

# Puts a raider on the road. opts, all optional: x, z = where it starts (else it comes from where its kind comes from),
# body = which of its bodies, hp = share of its health, quiet = no horn and no message, side = -1 or 1 (bikes and the flatbed).
func spawn(kind: String, opts := {}) -> Raider:
    if C.kinds[kind].get("drives", kind) == "bike": return spawn_pack(1, opts.merged({"kinds": [kind]})).bikes[0]
    return _add(kind, opts)

# A pack of 1 to 5 bikes with a plan of its own. opts as for spawn(), and kinds = ["bike", "bike_smg", ...], one for each.
func spawn_pack(count: int, opts := {}) -> RaiderPack:
    var p := RaiderPack.new()
    packs.append(p)
    p.setup(self, count, opts)
    return p

func _pack_size(mile: float) -> int:
    var span: Array = C.pack.size[clampi(Game.danger_tier(run.run, mile), 1, 4) - 1]
    return randi_range(int(span[0]), int(span[1]))

func _add(kind: String, opts: Dictionary) -> Raider:
    var r: Raider = {"bike": RaiderBike, "technical": RaiderTechnical, "flatbed": RaiderFlatbed, "rammer": RaiderRammer}[C.kinds[kind].get("drives", kind)].new()
    cars.append(r)
    event.append(r)
    r.begin(self, kind, opts)
    seen.append(kind)
    if bar == null:
        bar = RaiderBar.new()
        run.hud.mid.add_child(bar)
        run.hud.mid.move_child(bar, run.hud.race.get_index() + 1)
    bar.follow(event)
    return r

# What is left of one is carried off by the road. own = how fast it still rolls, to = what it slows or speeds up to.
func husk(node: Node3D, own: float, to: float, brake: float, vx: float, life: float) -> void:
    husks.append({"node": node, "own": own, "to": to, "brake": brake, "vx": vx, "life": life})

# Called by run._kill when the guns (or a swerve) finish one.
func on_kill(tg: Dictionary) -> void:
    if tg.has("boss"): return      # (he falls apart by himself)
    if tg.has("board"):
        tg.board.fall("shot")
        return
    if tg.has("who"):
        if tg.who.alive: tg.car.person_down(tg.who, "shot")
        cars = cars.filter(func(r): return not r.gone)
        return
    if tg.has("car") and not tg.car.gone: tg.car.wreck()
    else: tg.st = "dead"
    cars = cars.filter(func(r): return not r.gone)

# Called by run._damage for a round (or anything else) that hits an entry of a raider.
func on_hit(tg: Dictionary, amount: float) -> void:
    if tg.has("boss"):      # a part of the boss's rig
        if tg.boss.hauler: tg.boss.hauler.shot(tg, amount)      # (a last round can land as he is taken off the road)
        return
    if tg.has("prop"):      # fuel in front of a wreck (scripts/run_hazards.gd)
        tg.prop.shot(tg, amount)
        return
    if tg.has("drums"):      # fuel in a roadblock
        run.roadblock.shot(amount)
        return
    if tg.has("board"):
        tg.board.hurt(amount)
        return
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
        "over":      # over the bars
            vel = Vector3(r.vx * 0.5 + rng.randf_range(-1.5, 1.5), float(F.over[0]) * up * rng.randf_range(0.8, 1.15), -float(F.over[1]) * rng.randf_range(0.6, 1.1))
            spin = Vector3(-rng.randf_range(4.0, 9.0), rng.randf_range(-3.0, 3.0), rng.randf_range(-2.0, 2.0))
        "thrown":      # the vehicle stops, he does not
            vel += Vector3(out * rng.randf_range(0.5, float(F.thrown[0])), float(F.thrown[1]) * up * rng.randf_range(0.7, 1.1), -rng.randf_range(0.4, 1.0) * float(F.thrown[2]))
            spin = Vector3(-rng.randf_range(3.0, 8.0), rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0))
    d.go(r.rig, vel, spin, push, rng)
    d.set_meta("of", r.rig.get_meta("cast", -1))      # (for the playtest recorder)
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

# The pillion lets go of his bike and jumps. lands = the car is still where he jumped to; otherwise he goes down on the road behind it.
func board(b: RaiderBike, man: RaiderPerson, lands: bool) -> void:
    man.gone()
    if not lands or b.rig == null:
        throw_person(b, man, "thrown")
        run.events.append("A raider jumped for the car and missed")
        run._say("HE MISSED", 1.6)
        off += 1
        return
    var d := _doll(b.rig, b.p_rig(man))
    d.set_meta("of", b.rig.get_meta("cast", -1))
    b.rig.lose(man.def.node)
    var held := b.rig.part(String(man.def.get("holds", "")))
    if held: held.visible = false
    boarders.append(RaiderBoarder.new(self, b, d))

func drop(kind: String, x: float, z: float, _wait := 0) -> void: drops.drop(kind, x, z)

func grip() -> float: return drops.grip()

# One round at the car from a raider's gun. m has hit_chance, swerve_dodge, round (damage) and cargo_per_hit; side = where it comes from.
func round_at_car(muzzle: Vector3, m: Dictionary, side: float) -> void:
    var swerving: bool = absf(run.car_vx) > float(Game.CFG.swerve_speed)
    if randf() < float(m.hit_chance) * (float(m.swerve_dodge) if swerving else 1.0):
        run._tracer(muzzle, Vector3(run.car_x + (run.size.wide - 0.05) * side, randf_range(0.7, 1.3), randf_range(run.size.hold[0] + 0.6, run.size.hold[1] - 0.6)), Color("ff9a6b"))
        run._hurt(float(m.round), "gunfire", side)
        run._hurt_cargo(float(m.cargo_per_hit), float(m.cargo_per_hit))
        Sfx.play("bullet_glass" if rng.randf() < 0.25 else "bullet_metal", 0.1, 0.04)
        Sfx.play("ricochet", 0.08, 0.45)
    else: run._tracer(muzzle, Vector3(run.car_x - 6.0 * side, randf_range(1.5, 2.6), randf_range(-6.0, 6.0)), Color("ff9a6b"))

# The panel that hit something gets a dent of its own, beyond what the hit cost. source as in _hurt, side "L" or "R".
func dent(source: String, side: String, amount: float) -> void:
    var zones: Array = Game.CFG.damage.sources.get(source, {}).get("zones", [])
    if zones.is_empty() or run.over != "": return
    var id: String = Game.zone_here(String(zones[0][0]).replace("?", side))
    if id == "": return
    Game.state.dmg[id] = clampf(float(Game.state.dmg.get(id, 0.0)) + amount, 0.0, 1.0 if not bool(Game.car().zones[id].bolt_on) else 0.97)      # (a bike alone never tears a part off)
    run.rig.show_damage(run, run.road_v())

# ---------- fire bottles
# at_x = where across the road it was meant for; a car that has moved off that line is missed (left out = wherever the car is now).
func throw_bottle(from: Vector3, to: Vector3, c: Dictionary, at_x := INF) -> void:
    var n: MeshInstance3D = run._box(self, Vector3(0.12, 0.28, 0.12), from, Color("ffb347"), true)
    bottles.append({"node": n, "from": from, "to": to, "t": 0.0, "fly": float(c.bottle_fly), "dmg": float(c.bottle), "aim": run.car_x if at_x == INF else at_x})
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
            if absf(run.car_x - float(b.aim)) < 1.3 and run.over == "":      # it lands where the car was when it was thrown
                run._hurt(float(b.dmg), "fire", side)
                var on_it: Vector3 = run.rig.car.size.fire      # (car space, at the driver's window: on the other side it is the mirror image)
                if side > 0.0 and run.mode == "gun": on_it.x += 1.7      # further to the front: at the gun's own window it would be all you see for a second and a half
                Fx.fire(run.rig, Vector3(on_it.z * -side, on_it.y, -on_it.x), 0.8, 1.6)
                run._say("FIRE BOTTLE · RAM THE BIKE", 1.8)
            else:      # missed: it burns on the road and is left behind
                var spot := Node3D.new()
                add_child(spot)
                run.bend.hold(spot)
                spot.position = Vector3(b.to.x, 0.1, b.to.z)
                Fx.fire(spot, Vector3.ZERO, 0.9)
                husk(spot, 0.0, 0.0, 0.0, 0.0, 4.0)
    bottles = bottles.filter(func(b): return float(b.t) < float(b.fly))
