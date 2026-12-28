extends RefCounted
# The trip test's checks of what the chat "smooth-start" fixed or built (batch B14, Dec 28).
#   -- --trip-test --only=smooth      or one of them:  --only=smooth_bikes  _puffs  _bottle

var t: Node

func _init(test: Node) -> void: t = test

func run(one := "") -> String:
    var before: Dictionary = Game.state.duplicate(true)
    for check in ["bikes", "puffs", "bottle"]:
        if one != "" and one != check: continue
        var error: String = await call("_" + check)
        Game.state = before.duplicate(true)
        t._open_gates()
        if error != "": return "smooth, %s: %s" % [check, error]
    Game.save_game()
    t.main.go("garage")
    await t._frames(3)
    return ""

# ----- no raider before the first of them is unlocked, and the dice roll as they did, so no other run changes
func _bikes() -> String:
    var first := INF
    for k in Game.CFG.raiders.kinds:
        if float(Game.CFG.raiders.kinds[k].weight) > 0.0: first = minf(first, float(Game.CFG.raiders.kinds[k].from_miles))
    var run: Node = await t._stage()
    var R: RunRaiders = run.raiders
    var came := [0, 0, 0]
    var two := 0
    for n in range(600):
        var dice := []
        var plans := []
        for miles in [0.0, first - 1.0, first + 1.0]:
            Game.state.stats.miles = miles
            R.plan.clear()
            seed(n)
            R.roll(0.0, run.miles * (1.0 if n % 2 == 0 else 1.6))      # (long enough for a second one too)
            dice.append(randi())
            plans.append(R.plan.duplicate(true))
        for i in range(3): came[i] += plans[i].size()
        if plans[2].size() > 1: two += 1
        if dice[0] != dice[2] or dice[1] != dice[2]: return "a new player's run rolls other dice than before (roll %d)" % n
    if came[0] + came[1] > 0: return "%d raiders are planned for somebody who has driven less than %d miles" % [came[0] + came[1], int(first)]
    if came[2] < 150 or two < 20: return "past %d miles only %d raiders are planned in 600 stretches, %d times two" % [int(first), came[2], two]
    # and none turns up on the road either, whoever asks: the plan's own clock, the road director, the hints
    Game.state.stats.miles = 0.0
    R.plan.clear()
    for n in range(40): R.roll(0.0, run.miles)
    if R.due() >= 0.0: return "the road director is told that a raider is due"
    run.calm = false
    run.director.quiet = 100.0
    for i in range(300):
        Game.state.health = Game.max_health()
        await t._frames(1)
        if R.busy() or not R.seen.is_empty(): return "a %s turns up in the first run" % R.seen[0]
        if run.director.next_event() == "raider": return "the road director wants to bring a raider"
        if run.hud.hints.id == "raider": return "the hint about raiders shows without one"
    print("TRIP smooth: no raider before mile %d (%d planned right after it in 600 stretches), with the same dice" % [int(first), came[2]])
    return ""

# ----- no black disc where smoke and dust come from: a puff that is not born yet has no size and is black, so its size must count; and what is switched off at the start lets nothing go
func _puffs() -> String:
    var run: Node = await t._stage()
    for who in ["dust", "tire"]:
        var p: CPUParticles3D = run.feel.get(who)
        if p.emitting: return "the %s is on at the start of a run" % who
        if p.is_processing_internal(): return "the %s lets a puff go at the start of a run, in the middle of the road" % who
    var stand := Node3D.new()
    run.add_child(stand)
    Fx.smoke(stand, Vector3.ZERO)
    Fx.fire(stand, Vector3.ZERO)
    Fx.cloud(stand, Vector3.ZERO)
    Fx.dust(stand, Vector3.ZERO, 20.0, Color.WHITE)
    Fx.sparks(stand, Vector3.ZERO, 20.0)
    Fx.scrape(stand)
    run.blast.boom(Vector3(0, 0, -20), 6.0)
    await t._frames(2)
    var n = _emitters(run)
    if typeof(n) == TYPE_STRING: return n
    if int(n) < 10: return "only %d things that smoke were looked at" % n
    t.main.go("title")
    await t._frames(20)
    var on_title = _emitters(t.main.current)
    if typeof(on_title) == TYPE_STRING: return on_title
    print("TRIP smooth: %d things that smoke, burn or throw dust, none shows its unborn puffs" % (int(n) + int(on_title)))
    return ""

# ----- a fire bottle burns on the side it was thrown from, and never right in front of somebody on the gun
func _bottle() -> String:
    for seat in ["drive", "gun"]:
        for side in [-1.0, 1.0]:
            var run: Node = await t._stage()
            if seat == "gun":
                run._swap_seat()
                await t._frames(40)
            Game.state.health = Game.max_health()
            run.raiders.throw_bottle(Vector3(run.car_x + side * 3.0, 1.4, 0.0), Vector3(run.car_x + side * 0.7, 1.3, 0.2), {"bottle_fly": 0.1, "bottle": 1.0})
            await t._frames(6)
            var fire: Array = run.rig.get_children().filter(func(c): return c is FxPuffs and c.emitting)
            if fire.size() != 1: return "a fire bottle lights %d fires on the car" % fire.size()
            var at: Vector3 = fire[0].spot      # (as the car stands on the road: x across, the gun side is plus)
            var own: Vector3 = Game.car().size.fire
            if at.x * side < 0.2: return "a bottle thrown from the %s side burns on the other one (%.2f m across)" % ["gun" if side > 0.0 else "driver's", at.x]
            if seat == "drive" and absf(-at.z - own.x) > 0.01: return "the fire stands %.2f m along the car, its file says %.2f" % [-at.z, own.x]
            if seat == "gun":
                var off: float = run.cam.global_position.distance_to(run.rig.global_transform * at)
                if off < 1.4: return "a bottle burns %.1f m from the eyes of whoever is on the gun" % off
    print("TRIP smooth: a fire bottle burns on the side it came from, and not in the gunner's eyes")
    return ""

func _emitters(at: Node):      # how many there are, or what is wrong with one
    var n := 0
    for c in at.get_children():
        var sub = _emitters(c)
        if typeof(sub) == TYPE_STRING: return sub
        n += int(sub)
    if not at is CPUParticles3D: return n
    var m: Material = at.material_override if at.material_override else (at.mesh.surface_get_material(0) if at.mesh else null)
    if m is StandardMaterial3D and m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED and not m.billboard_keep_scale and m.blend_mode != BaseMaterial3D.BLEND_MODE_ADD:
        return "%s shows a black disc until each of its puffs has been born once (billboard_keep_scale is off)" % at.get_path()
    return n + 1
