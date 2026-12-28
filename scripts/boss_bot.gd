class_name BossBot
extends RefCounted
# A stand-in for a player in a boss fight, for the trip test and the playtest tools (never in the game). It sees what a person sees and is
# about as quick: it makes up its mind a few times a second, notices a ring, a mine or a red strip only after a moment, and its aim wanders.
#   BossBot.stage("heartland")   puts the car at the nearest depot outside that region with every other gate open; returns the run that meets its boss
#   var bot := BossBot.new(run); bot.hands(dt) every frame. False = not his business (no fight on): drive as on any road.

var run: Node
var think := 0.0
var to := 0.0
var brake := false
var seen := {}                 # ring or mine -> seconds it has been in sight
var shake_t := 0.0
var shake_dir := 1.0
var wander := Vector2.ZERO
var fight := true              # false: it only drives
var rng := RandomNumberGenerator.new()

static func stage(region: String) -> Dictionary:
    Game.state.gates = Game.regions.guarded().filter(func(id): return id != region)
    Game.gates_changed()
    var best := {}
    var from: String = Game.state.at
    for id in Game.towns:
        if not Game.towns[id].depot or Game.regions.of_town(id).id == region: continue
        Game.state.at = id
        var plan: Dictionary = Game.plan_challenge(region)
        if plan.is_empty() or plan.kind == "far" or not plan.run.has("gate") or plan.run.fuel.size() > 0: continue
        if best.is_empty() or float(plan.run.miles) < float(best.run.miles):
            best = plan
            from = id
    Game.state.at = from
    return best.get("run", {})

func _init(r: Node) -> void:
    run = r
    rng.seed = randi()

# Straight to the fight, past the drive there (as a run of its own it takes half a minute).
static func skip_to_fight(r: Node, before := 120.0) -> void:
    if r.boss.hauler: r.boss._drop()      # (a tool may have started the run beyond him)
    if r.boss.bar: r.boss.bar.queue_free()
    r.boss.bar = null
    r.boss.state = "ahead"
    r.prog = (float(r.boss.G.fight) - before) / r.ramps.mpm
    for s in [r.scenery, r.signs, r.ramps, r.depots, r.exits]: s.jump()
    r.speed = Game.top_speed()

func hands(dt: float) -> bool:
    var b: RunBoss = run.boss
    if b.hauler == null or not b.state in ["fight", "last"]: return false
    var h: BossHauler = b.hauler
    run.brake = 0.0
    for q in b.mines.rings + b.mines.items:
        var key: int = q.node.get_instance_id()
        seen[key] = float(seen.get(key, 0.0)) + dt
    think -= dt
    if think <= 0.0:
        think = rng.randf_range(0.16, 0.3)
        brake = b.ai_brakes()
        var best := INF
        for i in range(27):
            var x := -6.5 + i * 0.5
            var cost := absf(x - b.line_up()) + absf(x - run.car_x) * 0.12
            for q in b.mines.rings + b.mines.items:
                if float(seen.get(q.node.get_instance_id(), 0.0)) < 0.3: continue
                var at: float = q.get("to", q.x)
                if q.z < 3.0 and absf(x - at) < 2.1: cost += 60.0 * (2.3 - absf(x - at))
            if b.strip and b.strip.visible and b.swap_t < 0.8 and absf(x - b.strip.position.x) < b.strip.scale.x * 0.5 + 0.8: cost += 8.0
            if h.tail_z() > -7.0 and absf(x - h.x) < 2.7: cost += 60.0
            for z in run.zs:
                if not z.has("veh") and z.big and z.st in ["walk", "thrown"] and z.z < -3.0 and z.z > -35.0 and absf(z.x - x) < 1.7: cost += 8.0
            if cost < best:
                best = cost
                to = x + rng.randf_range(-0.25, 0.25)
        wander = Vector2(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.03, 0.03))
    if brake or (h.gap() < 4.0 and h.act_free()): run.brake = 1.0
    if h.gap() > 22.0 and run.boost_cool <= 0.0 and float(Game.part("boost").power) > 0.0: run._boost()
    if run.mode == "gun":
        _aim(dt)
        return true
    if run.zs.any(func(z): return z.st in ["grab", "grabT"]) or run.raiders.boarded() > 0.25:
        shake_t -= dt
        if shake_t <= 0.0:
            shake_t = 0.28
            shake_dir = -shake_dir
        run.car_tx = clampf(to + shake_dir * 2.2, -run.ROAD_HALF, run.ROAD_HALF)
    else:
        run.car_tx = to
        for it in run.pickups.items:      # rounds lying about, if he needs them
            if it.kind == "ammo" and float(Game.state.ammo) < float(Game.CFG.ammo_max) * 0.42 and it.node.position.z < 0.0 and it.node.position.z > -45.0 and not b.mines.items.any(func(m): return absf(m.to - it.node.position.x) < 2.0): run.car_tx = it.node.position.x
    run.fire_held = fight and (h.reached() != "" or h.driver_open() or not run.zs.all(func(z): return z.has("veh") or z.z > -4.0 or absf(z.x - run.car_x) > 1.5))
    return true

func _aim(dt: float) -> void:      # in the gunner's seat: at a gunman, then at the nearest part he can see
    var h: BossHauler = run.boss.hauler
    var at = null
    for z in run.zs:
        if not z.has("veh") and z.st in ["walk", "thrown"] and z.x > run.car_x + 0.5 and Vector2(z.x - run.car_x, z.z).length() < 9.0: at = z
    if at == null:
        var low := INF
        for m in run.boss.men:
            if m.up > 0.9: at = m.people[0].tg
        if at == null and not h.driver.is_empty(): at = h.driver.tg
        if at == null:
            for k in h.spots:
                if not h.alive(k): continue
                var tg: Dictionary = h.spots[k].tg
                if String(k).ends_with("R") and String(k).begins_with("Wheel") and h.tail_z() < -6.0 and h.x - run.car_x > 0.5: continue
                var far := Vector2(tg.x - run.car_x, tg.z).length() - (3.0 if h.spots[k].hp < h.spots[k].max else 0.0)
                if far < low and tg.x > run.car_x - 1.0:
                    low = far
                    at = tg
    run.aim_down = false
    if at == null: return
    var from: Vector3 = run.guns.muzzle_at(-run.carriage.position.x if run.carriage else 0.0)
    var d: Vector3 = run.bend.point(Vector3(at.x, at.y if at.has("y") else 1.0, at.z)) - from
    var want := Vector2(clampf(atan2(-d.z, maxf(0.02, d.x)), float(run.rig.car.gun.swing[0]), float(run.rig.car.gun.swing[1])), clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.25, 0.3)) + wander * 0.6
    run.aim = run.aim.move_toward(want, dt * 1.6)
    run.aim_down = fight and run.aim.distance_to(want) < 0.12
