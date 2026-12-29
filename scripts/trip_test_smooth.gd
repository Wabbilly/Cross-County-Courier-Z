extends RefCounted
# The trip test's checks of what the chat "smooth-start" fixed or built (batch B14, Dec 28).
#   -- --trip-test --only=smooth      or one of them:  --only=smooth_bikes  _puffs  _bottle  _shove  _rails  _short  _banks  _quick  _boss  _letters  _dash  _ahead

var t: Node

func _init(test: Node) -> void: t = test

func run(one := "") -> String:
    var before: Dictionary = Game.state.duplicate(true)
    for check in ["bikes", "puffs", "bottle", "shove", "rails", "short", "banks", "quick", "boss", "letters", "dash", "ahead"]:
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

# ----- the ram truck, beside the car on the side it does not want to be on: it goes round, and never pushes the car off the road in front of it
func _shove() -> String:
    var most := 0.0
    for tow in [false, true]:
        for side in [-1.0, 1.0]:      # the side it wants
            for move in ["swipe", "block", "after"]:
                for z in [-2.0, 0.0, 2.5]:
                    var run: Node = await t._stage()
                    if tow:
                        t._rule_job(990030, "trailer", "", false)
                        run = await _again(run)
                    run.raiders.force("rammer")
                    await t._frames(2)
                    var e: RaiderRammer = run.raiders.first()
                    e.node.visible = true
                    e.move = move if move != "after" else "swipe"
                    e.side = side
                    e.x = run.car_x - side * 1.6
                    e.z = z
                    e.own = float(Game.CFG.world_speed) * run.speed
                    e.go_to("line" if move != "after" else "after", 6.0)
                    var from: float = run.car_x
                    for i in range(200):
                        Game.state.health = Game.max_health()
                        e.tg.hp = 1000.0
                        await t._frames(1)
                        if run.raiders.first() != e or not e.st in ["line", "after"]: break
                        most = maxf(most, absf(run.car_x - from))
                        if absf(run.car_x - from) > 2.6 or absf(run.car_x) > run.ROAD_HALF + 0.7:
                            return "the ram truck pushes the car %.1f m across the road, to %.1f m from its middle (%s, it wants to be on the %s, %.1f m behind the car's middle%s)" % [absf(run.car_x - from), run.car_x, move, "right" if side > 0.0 else "left", z, ", towing" if tow else ""]
                    Game.state.cargo.clear()
    # and at the very edge of the shoulder it is the truck that gives way
    for side in [-1.0, 1.0]:
        var run: Node = await t._stage()
        run.raiders.force("rammer")
        await t._frames(2)
        var e: RaiderRammer = run.raiders.first()
        e.node.visible = true
        run.car_x = side * (run.ROAD_HALF + 0.5)
        run.car_tx = run.car_x
        e.z = 0.0
        for i in range(30):
            e.x = run.car_x - side * 0.9
            e.go_to("station", 5.0)
            Game.state.health = Game.max_health()
            await t._frames(1)
            if absf(run.car_x) > run.ROAD_HALF + 0.7: return "the ram truck pushes the car off the shoulder, to %.1f m from the middle of the road" % run.car_x
    print("TRIP smooth: beside the car on the wrong side the ram truck drops back and goes round, it moves the car %.1f m at most" % most)
    return ""

# ----- beside a car in the outer lane a raider rides next to the road, where rails, lamps and wrecks stand: it moves in for them, and drives through none
func _rails() -> String:
    var said := []
    for q in [["technical", 1.0], ["flatbed", 1.0], ["flatbed", -1.0], ["bike", 1.0], ["bike", -1.0]]:
        Game.new_game("PIT")
        t._open_gates()
        Game.pending_run = Game.route("PIT", "CRW")      # (something stands close to the road on two thirds of it)
        t.main.go("run")
        await t._frames(3)
        var run: Node = await _again(t.main.current)
        run.raiders.force(q[0])
        await t._frames(2)
        var bikes: bool = q[0] == "bike"
        var half: float = Game.CFG.raiders.squeeze.half[0 if bikes else 1] - 0.05
        var long := 1.0 if bikes else 2.5
        var met := 0
        var wide := 0.0
        var tight := 0.0      # seconds that two bikes rode inside each other, because one of them could not go aside
        for i in range(900):
            run.car_x = q[1] * 5.55
            run.car_tx = run.car_x
            Game.state.health = Game.max_health()
            for e in run.raiders.cars:
                if not bikes: e.side = q[1]
                e.t = 5.0
                e.tg.hp = 1000.0
            await t._frames(1)
            if run.raiders.cars.is_empty(): return "the raider %s is gone after %d pictures, so nothing was checked" % [q[0], i]
            if bikes:
                for a in run.raiders.cars: for b in run.raiders.cars: if a.number < b.number and maxf(absf(a.x - b.x) / 0.7, absf(a.z - b.z) / 1.9) < 1.0: tight += 1.0 / 30.0
            for e in run.raiders.cars:
                if absf(e.z) > 12.0 or e.x * q[1] < 5.55: continue
                var m: float = float(run.prog) * run.scenery.metres_per_mile - e.z
                wide = maxf(wide, (e.x - run.car_x) * q[1])
                if run.scenery.room_beside(q[1], m - 4.0, m + 4.0) < 10.5: met += 1
                var box := PackedVector2Array([Vector2(e.x - half, m - long), Vector2(e.x + half, m - long), Vector2(e.x + half, m + long), Vector2(e.x - half, m + long)])
                for thing in run.scenery.strung + run.scenery.parked:
                    if absf(thing[2].y - m) > float(thing[3]) + 4.0: continue
                    for bit in Geometry2D.intersect_polygons(thing[1], box):      # in square metres (a rail through the middle of a bike: 0.6)
                        if RunScenery._size(bit) > 0.1: return "a raider %s drives through what stands %.1f m from the middle of the road (mile %.1f, the car is in the outer lane on the %s)" % [q[0], absf(thing[2].x), run.prog, "right" if q[1] > 0.0 else "left"]
        if met < 150: return "only %d of 900 pictures had something close beside the road for the raider %s" % [met, q[0]]
        if tight > 2.5: return "beside what stands there bikes ride inside each other for %.1f of 30 seconds" % tight
        if not bikes and wide < 3.7: return "the raider %s never rides further off than %.1f m, also where nothing stands" % [q[0], wide]
        said.append("%s %d" % [q[0], met])
    print("TRIP smooth: beside the outer lane raiders move in for what stands there and drive through nothing (pictures with something close by: %s)" % ", ".join(said))
    return ""

func _again(run: Node) -> Node:      # the same quiet run, with what is on board now
    var plan: Dictionary = run.run
    Game.pending_run = plan
    t.main.go("run")
    await t._frames(3)
    var r: Node = t.main.current
    r.calm = true
    r.race.at_miles = -1.0
    r.roadblock.at_miles = -1.0
    r.packs.at_miles = -1.0
    r.raiders.plan.clear()
    r.hazards.clear()
    for k in r.pickups.timers: r.pickups.timers[k] = 1e9
    r.speed = Game.top_speed()
    r.cool = 1e9
    r.bend.flat = true
    return r

# ----- while it builds, the scenery only looks at what is near a place, and works each place out once (RunScenery._remember). That has to say what looking at everything says,
# on roads with many exits, rivers, a highway on legs and banks. Whoever makes something reach further than the 60 m of a window finds out here.
func _quick() -> String:
    var asked := 0
    var yes := [0, 0, 0]
    for road in [["HOU", "ABQ"], ["MSY", "MOB"], ["DEN", "SLC"], ["PIT", "NYC"]]:
        Game.new_game(road[0])
        t._open_gates()
        seed(asked + 5)
        Game.pending_run = Game.route(road[0], road[1])
        t.main.go("run")
        await t._frames(2)
        var run: Node = t.main.current
        var sc: Node = run.scenery
        var rng := RandomNumberGenerator.new()
        rng.seed = 77
        var places := []
        var from := rng.randf_range(0.0, run.miles * sc.metres_per_mile * 0.4)
        for i in range(900): places.append(from + i * 4.0 + rng.randf_range(-70.0, 70.0))      # down the road, with jumps to and fro as it builds
        var spots: Array = places.map(func(_d): return [rng.randf_range(-60.0, 60.0), rng.randf_range(1.0, 10.0)])
        var got := []
        for quick in [false, true]:
            var said := []
            sc._remember(quick)
            for i in range(places.size()):
                var d: float = places[i]
                var x: float = spots[i][0]
                if not quick:
                    sc.land._ctx_d = -1e9
                    sc.near_at = INF
                var all: Dictionary = sc.land._at(d)
                var clear: bool = sc._clear(x, d, spots[i][1]) if quick else not sc.spots.any(func(q): return not bool(q.across) and absf(float(q.d) - d) <= 90.0 and absf(float(q.d) - d) < float(q.long) - 2.0 + spots[i][1] and absf(float(q.mid) - x) < float(q.deep) + 2.0 + spots[i][1])
                said.append([hash(all), run.ramps.takes(d, x, spots[i][1]), clear, sc.land.bridge(d)])
            sc._remember(false)
            got.append(said)
        for i in range(places.size()):
            if got[0][i] != got[1][i]: return "%s to %s, metre %.1f, %.1f m out: looking at what is near says %s, looking at everything %s" % [road[0], road[1], places[i], spots[i][0], got[1][i], got[0][i]]
            for k in range(3): yes[k] += int(got[0][i][k + 1] == (k != 1))
            if got[0][i][3] and not sc.land.decks(places[i] - 12.0, places[i] + 12.0): return "%s to %s, metre %.1f: a bridge, and decks() says there is none" % [road[0], road[1], places[i]]
        asked += places.size()
    if yes.any(func(n): return n < 20): return "the places looked at say nothing: %s of %d in a ramp, not clear, on a bridge" % [str(yes), asked]
    print("TRIP the quick way: %d places on four roads, %d in a ramp, %d with something big, %d on a bridge, and what is near says the same as everything" % [asked, yes[0], yes[1], yes[2]])
    return ""

# ----- a short stretch of country has what always stands in it, also when no set of things begins on it (a set lasts 230 to 420 m; until Dec 28 a mountain of 160 m came without a tree)
func _short() -> String:
    var roads := []
    for r in Game.roads:
        var least := INF
        for q in Game.trip_track(Game.route(r.a, r.b)).looks: least = minf(least, float(q.to) - float(q.from))
        roads.append([least, r.a, r.b])
    roads.sort()
    var without := 0
    for r in roads.slice(0, 8):
        Game.new_game(r[1])
        t._open_gates()
        Game.pending_run = Game.route(r[1], r[2])
        t.main.go("run")
        await t._frames(3)
        var s: RunScenery = t.main.current.scenery
        for q in s.track.looks:
            if not s.sets.any(func(one): return one.look == q.look): without += 1
            for p in s._props_of(q.look, "") + s._rows_of(q.look, ""): if not s.pools.has(p.shape): return "%s to %s: no %s in %.0f m of %s, though it always stands there" % [r[1], r[2], p.shape, (float(q.to) - float(q.from)) * s.metres_per_mile, q.look]
    if without == 0: return "no stretch without a set of things among the eight roads with the shortest ones, so nothing was checked"
    print("TRIP smooth: on the eight roads with the shortest stretches of country, %d without a set of things, everything stands that always does" % without)
    return ""

# ----- the bank of a climbing ramp on the side the sun does not reach: in the shade, but not black beside pale land
func _banks() -> String:
    var high := INF
    for id in Game.CFG.scenery.looks: high = minf(high, float(Game.CFG.scenery.looks[id].get("sun_high", -float(Game.CFG.scenery.sun_angle[0]))))
    Game.new_game("TWF")
    t._open_gates()
    Game.pending_run = Game.route("TWF", "SLC")
    t.main.go("run")
    await t._frames(3)
    var run: Node = t.main.current
    var least := 1.0
    var corners := 0
    for r in run.ramps.list:
        if float(r.rise) <= 0.0: continue
        var built: MeshInstance3D = run.ramps._build(r)
        var a: Array = built.mesh.surface_get_arrays(0)
        var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
        for i in range(0, at.size(), 3):
            var n: Vector3 = a[Mesh.ARRAY_NORMAL][i]
            if absf(n.x) < 0.1 or n.y < 0.3 or (at[i + 1] - at[i]).cross(at[i + 2] - at[i]).length() < 1.0: continue      # the road on top, the rails, and slivers where a bank begins
            corners += 1
            least = minf(least, (n.y * sin(high) - Vector2(n.x, n.z).length() * cos(high)) / sin(high))
        built.queue_free()
        if corners > 0: break
    if corners < 40: return "no climbing ramp from Twin Falls to Salt Lake City, so nothing was checked"
    if least < 0.25: return "the bank of a climbing ramp gets %.0f%% of the sun that level land gets, on the side away from it: nearly black" % (maxf(0.0, least) * 100.0)
    print("TRIP smooth: the shady bank of a climbing ramp gets %.0f%% of the light of level land under the lowest sun of a day" % (least * 100.0))
    return ""

# ----- with you on a gun that turns all the way round, your driver goes behind whatever is still whole on the boss. Beside him, as it is right for the window gun, his
# far wheels could not be hit, and the fight ran out
func _boss() -> String:
    var ids: Array = Cars.ready().filter(func(id): return id == Cars.FIRST or String(Cars.of(id).gun.kind) != "side")
    for id in ids:
        t.main.go("garage")      # (nobody changes cars on the road)
        await t._frames(3)
        MyCars.add(id)
        MyCars.take(id)
        Game.pending_run = BossBot.stage("lakes")
        t.main.go("run")
        await t._frames(3)
        var run: Node = t.main.current
        var b: RunBoss = run.boss
        BossBot.skip_to_fight(run, 90.0)
        for i in range(300):
            if b.state == "fight": break
            await t._frames(1)
        if b.state != "fight": return "the fight with the boss does not start in the %s" % id
        if run.mode == "drive": run._swap_seat()
        for side in ["R", "L"]:
            for k in b.hauler.spots: b.hauler.spots[k].hp = float(b.hauler.spots[k].max) if String(k).begins_with("Wheel") and String(k).ends_with(side) else 0.0
            var at := b.line_up() - b.hauler.x
            if id == Cars.FIRST and at > -1.0: return "with the window gun your driver no longer keeps the boss on the gun side"
            if id != Cars.FIRST and (at < 0.5 if side == "R" else at > -0.5): return "only his %s wheels are left, and your driver in the %s stays %.1f m to the other side of him" % ["right" if side == "R" else "left", id, absf(at)]
    t.main.go("garage")
    await t._frames(3)
    print("TRIP smooth: on the gun, %d cars line up with what is left of a boss" % ids.size())
    return ""

# ----- everything a first run shows was drawn beforehand (scripts/trip_test_ahead.gd)
func _ahead() -> String: return await load("res://scripts/trip_test_ahead.gd").new(t).run()
func _letters() -> String: return await load("res://scripts/trip_test_letters.gd").new(t).run()
func _dash() -> String: return await load("res://scripts/trip_test_dash.gd").new(t).run()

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
