extends RefCounted
# The trip test's checks of what lies in the road (note N56): wrecks to steer round, small stuff, the fuel in front of some, and what a rocket may call.
#   -- --trip-test --only=hazards      or one of them:  --only=hazards_shapes  _roll  _crash  _small  _fuel  _rocket  _crew  _crowd  _events

var t: Node

func _init(test: Node) -> void: t = test

func run(one := "") -> String:
    var before: Dictionary = Game.state.duplicate(true)
    for check in ["shapes", "roll", "crash", "small", "fuel", "rocket", "crew", "crowd", "events"]:
        if one != "" and one != check: continue
        Game.new_game("FLG")      # the same new car every time, whatever the checks before this one left
        Game.state.settings = before.settings.duplicate(true)
        t._open_gates()
        var error: String = await call("_" + check)
        Game.state = before.duplicate(true)
        t._open_gates()
        if error != "": return "hazards, %s: %s" % [check, error]
    Game.save_game()
    t.main.go("garage")
    await t._frames(3)
    return ""

# A run at full speed on an empty road, a third of the way in, with nothing planned.
func _road(from := "FLG", to := "ABQ", runs := 50, cargo := []) -> Node:
    Game.state.at = from
    Game.state.cargo = cargo
    Game.state.runs = runs
    Game.state.health = Game.max_health()
    Game.state.gas = Game.tank_gal()
    Game.state.ammo = Game.ammo_max()
    Game.pending_run = Game.route(from, to)
    t.main.go("run")
    await t._frames(3)
    var r: Node = t.main.current
    _clear(r)
    r.speed = Game.top_speed()
    r.prog = r.miles * 0.33
    for x in [r.scenery, r.signs, r.ramps, r.depots, r.exits]: x.jump()
    return r

func _finish() -> void:      # every part there is: faster, and hit twice as hard
    Game.state.cash = 999999.0
    for slot in Game.slots(): for k in range(1, Game.CFG.slots[slot].parts.size()): Game.buy_part(slot, k)

func _clear(r: Node) -> void:
    r.zs.clear()
    r.race.at_miles = -1.0
    r.roadblock.at_miles = -1.0
    r.packs.at_miles = -1.0
    r.raiders.plan.clear()
    r.hazards.clear()
    r.hazards.last = {true: -INF, false: -INF}
    r.heat = 0.0      # (and the gun ready to fire)
    r.cool = 0.0
    r.spawn_small = 1e9
    r.spawn_big = 1e9
    for k in r.pickups.timers: r.pickups.timers[k] = 1e9

func _one(kind: String, sd: int, look := "red_rock") -> Dictionary:
    return {"d": 0.0, "big": Game.CFG.hazards.kinds.has(kind), "kind": kind, "seed": sd, "look": look}

# ---------- every one of them, in every row, many times: a lane is free, what shuts a lane shuts it, nothing floats or is buried, every model is there
func _shapes() -> String:
    var r: Node = await _road()
    r.set_process(false)
    var h: RunHazards = r.hazards
    var C: Dictionary = h.C
    var n := 0
    var again := 0
    var fuel := 0
    var used := {}
    for kind in C.kinds:
        var lanes: int = C.kinds[kind].lanes
        for a in range(0, 5 - lanes):
            for k in range(24):
                var row := range(a, a + lanes)
                var e := _one(kind, 7919 * k + 31 * a + 5)
                var sd: int = e.seed
                var g := h.put(e, -200.0, {"row": row, "barrel": true, "crowd": false})
                if g.is_empty(): return "%s in lanes %s leaves no lane free (seed %d)" % [kind, row, sd]
                n += 1
                again += int(e.seed != sd)
                if g.open.size() < 4 - lanes: return "%s in lanes %s leaves only %s free" % [kind, row, g.open]
                for l in g.open:      # driven down the middle of a free lane, the car touches nothing, big or small
                    for p in g.parts:
                        if p.x + p.wide.y > RunHazards.LANES[l] - 1.0 - 0.3 and p.x + p.wide.x < RunHazards.LANES[l] + 1.0 + 0.3: return "%s: %s is %.1f m from the middle of free lane %d" % [kind, p.id, p.x - RunHazards.LANES[l], l]
                var shut := range(4).filter(func(l): return not g.open.has(l))
                if shut.is_empty(): return "%s in lanes %s shuts none" % [kind, row]
                for p in g.parts:
                    used[p.id] = true
                    var box: AABB = p.box
                    if box.position.y > 0.12: return "%s floats %.2f m over the road" % [p.id, box.position.y]
                    if p.big and box.end.y < 0.35: return "%s is only %.2f m high" % [p.id, box.end.y]
                    if p.big and p.z + p.near > -200.0 + 0.01: return "%s of a %s stands nearer than the edge of it" % [p.id, kind]
                if g.drums == null: return "no fuel in front of a %s" % kind
                fuel += 1
                if g.open.has(g.lane): return "the fuel in front of a %s stands in a free lane" % kind
                if g.drums.position.z < -200.0 + 3.0 and lanes == 1: return "the fuel stands in the %s" % kind
                for p in g.parts:      # nothing in it, and nothing hides it
                    if absf(p.x - g.drums.position.x) < 0.7 and absf(p.z - g.drums.position.z) < 0.7: return "%s stands in the fuel (%s)" % [p.id, kind]
                h.clear()
    for kind in C.bits:
        for k in range(20):
            var g := h.put(_one(kind, 104729 * k + 3), -200.0)
            for p in g.parts:
                used[p.id] = true
                if p.big: return "%s counts as big" % p.id
                if absf(p.x) > 6.9: return "small stuff lies off the road (%s at %.1f m)" % [p.id, p.x]
            h.clear()
    var never := RoadProp.road().keys().filter(func(id): return not used.has(id) and not id.begins_with("shrapnel"))
    if not never.is_empty(): return "models nobody ever meets: %s" % ", ".join(never)
    print("TRIP hazards: %d wrecks of %d kinds in every row of lanes: always a free lane, the fuel always in a shut one, all %d models in use (%d were laid again because they reached too far over)" % [n, C.kinds.size(), used.size(), again])
    return ""

# ---------- how often, where, and for whom
func _roll() -> String:
    var C: Dictionary = Game.CFG.hazards
    var told := []
    for trip in [["FLG", "ABQ", 50], ["FLG", "AMA", 50], ["FLG", "ABQ", 1]]:
        var r: Node = await _road(trip[0], trip[1], trip[2])
        r.set_process(false)
        var h: RunHazards = r.hazards
        var parts: Array = r.exits.parts
        var n := {true: 0, false: 0}
        var secs := 0.0
        for k in range(30):
            for s in parts:
                h.roll(float(s.from), float(s.to))
                secs += (float(s.to) - float(s.from)) / r.mi_per_sec
                var was := {true: -INF, false: -INF}
                for e in h.plan:
                    n[e.big] += 1
                    if float(e.d) < float(s.from) * h.mpm + float(C.first if s.from <= 0.0 else C.after) - 0.1: return "one lies in the first metres of a stretch"
                    if float(e.d) - float(was[e.big]) < 0.7 * float((C.big if e.big else C.small).gap[0]): return "two lie %.0f m apart" % (float(e.d) - float(was[e.big]))
                    was[e.big] = float(e.d)
                    var K: Dictionary = C.kinds[e.kind] if e.big else C.bits[e.kind]
                    if float(K.often) <= 0.0 and not e.look in K["in"]: return "%s in %s" % [e.kind, e.look]
                    if trip[2] < C.new.size() and e.big and int(K.lanes) > int(C.new[trip[2]].wide): return "a new player meets a %s" % e.kind
        told.append("%s to %s after %d runs: %.1f wrecks and %.1f small ones a minute" % [trip[0], trip[1], trip[2], n[true] / secs * 60.0, n[false] / secs * 60.0])
        if trip[2] == 50 and (n[true] / secs * 60.0 < 0.8 or n[true] / secs * 60.0 > 1.8): return "%.1f wrecks a minute" % (n[true] / secs * 60.0)
        if n[false] < n[true]: return "fewer small things than wrecks"
    # none on a guided run, on a boss's road or on the title's road
    var r: Node = await _road()
    r.guide.on = true
    r.hazards.roll(0.0, r.miles)
    if not r.hazards.plan.is_empty(): return "something lies in the road of a guided run"
    r.guide.on = false
    Game.pending_run = BossBot.stage("heartland")
    t.main.go("run")
    await t._frames(3)
    var b: Node = t.main.current
    for s in b.exits.parts:
        b.hazards.roll(float(s.from), float(s.to))
        if b.boss.holds(b.exits.parts.find(s)) and not b.hazards.plan.is_empty(): return "something lies in the road where the boss comes"
    print("TRIP hazards: %s" % "; ".join(told))
    return ""

# ---------- hitting one
func _past(r: Node, g: Dictionary, each := Callable(), most := 700) -> void:      # until it lies behind the car
    for i in range(most):
        if each.is_valid(): each.call()
        await t._frames(1)
        if g.parts.is_empty() or g.parts.all(func(p): return p.node.position.z + p.far > 5.0 or p.hit and p.node.position.z > 3.0): return

func _at_wheel(r: Node, lane: int) -> void:
    if r.prog > r.miles * 0.45:      # (never as far as the next exit)
        r.prog = r.miles * 0.33
        for x in [r.scenery, r.signs, r.ramps, r.depots, r.exits]: x.jump()
    r.bend.flat = true
    r.car_x = r.LANES[lane]
    r.car_tx = r.car_x
    r.car_vx = 0.0
    r.speed = Game.top_speed()
    r.mode = "drive"
    Game.state.health = Game.max_health()
    Game.state.gas = Game.tank_gal()

func _crash() -> String:
    var r: Node = await _road()
    var h: RunHazards = r.hazards
    var costs := {}
    for kind in ["car", "semi_side", "bale", "rockfall", "pile"]:
        for lane in [0, 1]:
            _clear(r)
            _at_wheel(r, lane)
            var g := h.put(_one(kind, 4001), -60.0, {"row": range(0, int(h.C.kinds[kind].lanes)), "barrel": false, "crowd": false})
            if not g.open.has(lane) and kind == "car" and lane == 1: return "a single car shuts two lanes"
            var free: bool = g.open.has(lane)
            if not free and not g.parts.any(func(p): return h.shuts(p, lane, 0.9)): continue      # (it only reaches into the edge of that lane)
            var was := float(Game.state.health)
            await _past(r, g, func(): r.car_tx = r.LANES[lane])
            var lost := was - float(Game.state.health)
            if free and (lost > 0.0 or g.parts.any(func(p): return p.hit)): return "the car in the free lane %d beside a %s was hit (%.1f)" % [lane, kind, lost]
            if free: continue
            if not g.parts.any(func(p): return p.big and p.hit): return "the car drove through a %s: car at %.2f, %s" % [kind, r.car_x, str(g.parts.map(func(p): return [p.id, snappedf(p.x + p.wide.x, 0.01), snappedf(p.x + p.wide.y, 0.01), snappedf(p.z, 0.1), p.hit, p.beside]))]
            if lost < 2.0 or lost > 30.0: return "a %s costs %.1f" % [kind, lost]
            costs[kind] = maxf(float(costs.get(kind, 0.0)), lost)
    if float(costs.car) >= float(costs.semi_side) or float(costs.bale) >= float(costs.car): return "a semi, a car and a bale cost %s" % str(costs)
    # braking softens it, and one crash is one crash however many pieces there are
    var hard := []
    for braking in [false, true]:
        var each := []
        for off in range(8):      # a little further on each time, so every one is met in another moment of its frame: the same crash has to cost the same
            _clear(r)
            _at_wheel(r, 0)
            var g := h.put(_one("car", 4001), -70.0 - off * 0.19, {"row": [0], "barrel": false, "crowd": false})
            await _past(r, g, func():
                r.car_tx = r.LANES[0]
                r.brake = 1.0 if braking else 0.0)
            each.append(Game.max_health() - float(Game.state.health))
            r.brake = 0.0
        if not braking and each.max() > each.min() * 1.15: return "the same crash costs %.1f or %.1f, whichever moment its first picture catches" % [each.min(), each.max()]
        hard.append(each.reduce(func(a, b): return a + b) / each.size())
    if hard[1] >= hard[0] * 0.95: return "braking before a wreck saves nothing (%.1f and %.1f)" % hard
    # along the side of one, in a new car and in a finished one: it stays outside, it costs little, and it wipes off who hangs there
    var rubbed := []
    for finished in [false, true]:
        if finished:
            _finish()
            r = await _road()
            h = r.hazards
        _clear(r)
        _at_wheel(r, 2)
        h.met_with.scrape = 0
        var side := h.put(_one("semi_side", 4001), -40.0, {"row": [0, 1], "barrel": false, "crowd": false})
        r._spawn(false, "L")
        var z: Dictionary = r.zs[-1]
        z.z = 0.5
        z.x = r.car_x - 1.2
        r._grab(z, Game.CFG.small, -1.0)
        z.grip = 1e9
        var inside := [0.0]
        var before := float(Game.state.health)
        await _past(r, side, func():
            if side.parts[0].z + side.parts[0].near > -3.0: r.car_tx = r.LANES[1]
            for p in side.parts:
                if p.big and not p.hit and absf(p.z) < 6.0:
                    var s := RunHazards.span(p.corners, 0.3 - r.size.long - p.z, r.size.long - 0.3 - p.z)
                    if s.x <= s.y: inside[0] = maxf(inside[0], minf(r.car_x + r.size.wide, p.x + s.y) - maxf(r.car_x - r.size.wide, p.x + s.x)))
        rubbed.append(before - float(Game.state.health))
        var car := "a finished car" if finished else "a new car"
        if h.met_with.scrape == 0: return "%s cannot lean on a wreck" % car
        if inside[0] > 0.45: return "%s gets %.2f m into the side of a wreck" % [car, inside[0]]
        if z.st != "dead": return "who hangs on the side of %s that scrapes along a wreck stays on" % car
        if rubbed[-1] <= 0.0 or rubbed[-1] > float(costs.car): return "scraping along a semi costs %s %.1f, hitting a car %.1f" % [car, rubbed[-1], costs.car]
    # the trailer in tow swings into one
    Game.state.cargo = [{"id": 990003, "name": "Test trailer", "slot": "trailer", "trailer": "Box", "person": "", "fragile": false, "from": "FLG", "dest": "ABQ", "miles": 300.0, "pay": 100.0, "due": 99.0, "cond": 100.0}]
    Game.pending_run = Game.route("FLG", "ABQ")
    t.main.go("run")
    await t._frames(3)
    r = t.main.current
    _clear(r)
    r.prog = r.miles * 0.33
    _at_wheel(r, 1)
    var tow: Dictionary = r.hazards.put(_one("semi_up", 4001), -30.0, {"row": [0], "barrel": false, "crowd": false})
    await _past(r, tow, func(): if tow.parts[0].z + tow.parts[0].near > 3.0: r.trailer.axle_x = r.car_x - 3.0)
    if float(Game.state.cargo[0].cond) >= 100.0: return "a trailer in tow goes through a wreck"
    print("TRIP hazards: a car costs %.1f (braking %.1f), a semi %.1f, a bale of hay %.1f, a pile-up %.1f, scraping along a semi %.1f (a finished car %.1f); a free lane costs nothing; a trailer that swings into one takes %.1f" % [hard[0], hard[1], costs.semi_side, costs.bale, costs.pile, rubbed[0], rubbed[1], 100.0 - float(Game.state.cargo[0].cond)])
    return ""

# ---------- the small stuff
func _small() -> String:
    var r: Node = await _road()
    r.director.C = Game.CFG.director.duplicate(true)      # (nobody it brings forward: now and then a zombie walked into the car just then, and his hit counted as the rock's)
    r.director.C.on = false
    var h: RunHazards = r.hazards
    var most := 0.0
    var dear := ""
    for id in RoadProp.road().keys().filter(func(k): return k.begins_with("small_") or k.begins_with("pothole")):
        _clear(r)
        _at_wheel(r, 1)
        var e := _one(id.substr(0, id.rfind("_")), 11)
        var g := h.put(e, -50.0, {"row": [1]})
        while g.parts.size() > 1: g.parts.pop_back().node.queue_free()      # this one alone, right under a wheel
        var p: Dictionary = g.parts[0]
        p.node.queue_free()
        g.parts = [h._part(id, r.car_x + (0.84 if "pothole" in id else 0.2), -50.0, 0.3, "", false, "red_rock", h.rng)]
        h._lay(g.parts[0])
        p = g.parts[0]
        var had: float = r.speed
        await _past(r, g, func(): r.car_tx = r.LANES[1])
        var lost := Game.max_health() - float(Game.state.health)
        if h.met_with.bump == 0 or (not p.hit and not "pothole" in id): return "the car drives through %s" % id
        if lost > 4.0: return "%s costs %.1f" % [id, lost]
        if r.speed < had * 0.85: return "%s takes %.0f%% of the speed" % [id, 100.0 - 100.0 * r.speed / had]
        if lost > most:
            most = lost
            dear = id
        h.met_with.bump = 0
    # a hole between the wheels does nothing
    _clear(r)
    _at_wheel(r, 1)
    var g := h.put(_one("pothole", 11), -40.0, {"row": [1]})
    g.parts[0].x = r.car_x
    g.parts[0].corners = PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)])
    g.parts[0].wide = Vector2(-0.5, 0.5)
    await _past(r, g, func(): r.car_tx = r.LANES[1])
    if h.met_with.bump > 0 or float(Game.state.health) < Game.max_health(): return "a hole between the wheels hurts the car"
    print("TRIP hazards: small stuff hops off the bumper; the dearest is %s at %.1f, a hole between the wheels costs nothing" % [dear, most])
    return ""

# ---------- the fuel in front of one: shoot it and the way behind it is open. Nobody says a word about it.
func _fuel() -> String:
    var r: Node = await _road()
    var h: RunHazards = r.hazards
    Game.state.settings.hints = true
    var opened := 0
    for kind in h.C.kinds:
        for k in range(2):
            _clear(r)
            var lanes: int = h.C.kinds[kind].lanes
            var g := h.put(_one(kind, 6007 + 17 * k), -120.0, {"row": range(1, 1 + mini(lanes, 3)) if k == 0 else range(0, lanes), "barrel": true, "crowd": false})
            _at_wheel(r, g.lane)
            for i in range(60):      # nobody shoots it for you
                r.car_tx = r.LANES[g.lane]
                r.zs = r.zs.filter(func(z): return z.has("drums"))
                if g.drums == null: return "the fuel in front of a %s went up by itself" % kind
                if g.drums.position.z > -46.0: break
                await t._frames(1)
            var far: float = g.tg.z
            for near in [far, -2.0, 2.0]:      # (right beside the car is where they mark things)
                g.tg.z = near
                if r.hud_ctl.threats().size() > 0: return "the gauges mark the fuel in front of a %s" % kind
            g.tg.z = far
            r.fire_held = true
            await _past(r, g, func():
                r.car_tx = r.LANES[g.lane]
                if g.drums == null: r.fire_held = false)
            r.fire_held = false
            if not r.hud.msg.lines.is_empty(): return "the run says \"%s\" about a %s" % [r.hud.msg.lines[0].text, kind]
            if h.met_with.blown <= opened: return "the fuel in front of a %s was shot at and did not go up" % kind
            opened += 1
            if float(Game.state.health) < Game.max_health(): return "the way through a %s (lane %d, seed %d) is not open after the fuel went up: it cost %.1f" % [kind, g.lane, 6007 + 17 * k, Game.max_health() - float(Game.state.health)]
    if not r.events.is_empty(): return "the summary tells about it: %s" % str(r.events)
    for lane in [0, 2, 3]:      # driven past without a shot of yours, on either side: your gunner leaves it alone too
        _clear(r)
        var by := h.put(_one("car", 6007), -90.0, {"row": [lane], "barrel": true, "crowd": false})
        _at_wheel(r, 1)
        var had: int = h.met_with.blown
        await _past(r, by, func(): r.car_tx = r.LANES[1])
        if h.met_with.blown != had: return "your crew shoots the fuel in lane %d for you" % lane
    # run into, it goes off under the car
    _clear(r)
    var g := h.put(_one("car", 6007), -40.0, {"row": [1], "barrel": true, "crowd": false})
    _at_wheel(r, 1)
    await _past(r, g, func(): r.car_tx = r.LANES[1])
    var burnt := Game.max_health() - float(Game.state.health)
    if burnt < 4.0 or burnt > 20.0: return "driving into the fuel costs %.1f" % burnt
    # not a word: no line of the game mentions it
    for f in ["run_hazards.gd", "hazards_cfg.gd"]:
        var code := FileAccess.get_file_as_string("res://scripts/" + f)
        if "_say(" in code or "hints" in code or "events.append" in code: return "%s says something to the player" % f
    print("TRIP hazards: fuel shot in front of %d wrecks: the lane behind it was clear every time, and nothing was said; driven into it costs %.1f" % [opened, burnt])
    return ""

# ---------- what a rocket may call
func _rocket() -> String:
    var r: Node = await _road()
    var h: RunHazards = r.hazards
    for kind in h.C.kinds:
        _clear(r)
        _at_wheel(r, 0)
        var g := h.put(_one(kind, 9001), -70.0, {"row": range(0, int(h.C.kinds[kind].lanes)), "barrel": false, "crowd": false})
        var shut := range(4).filter(func(l): return not g.open.has(l))
        for l in shut:
            var from := Vector3(RunHazards.LANES[l], 0.9, -3.0)
            var hit := h.met(from, from + Vector3(0, 0, -120.0), 0.4)
            if hit.is_empty() and not g.parts.any(func(p): return p.big and not p.hit): continue
            if hit.is_empty():      # (it lies beside the middle of that lane)
                if g.parts.any(func(p): return p.big and not p.hit and p.x + p.wide.x < from.x and p.x + p.wide.y > from.x and RoadProp.info(p.id).solid[4] > 0.9 and p.turn == 0.0): return "a rocket down lane %d flies through a %s" % [l, kind]
                continue
            if hit.at.z > -60.0 or hit.at.z < -110.0: return "a rocket hits a %s at %.0f m" % [kind, -hit.at.z]
            if h.blast(hit.at, 5.0) < 1: return "a rocket that hits a %s moves nothing" % kind
        if not g.parts.any(func(p): return p.big and p.hit): return "nothing of a %s was blown away" % kind
        for l in g.open:
            if not h.met(Vector3(RunHazards.LANES[l], 0.9, -3.0), Vector3(RunHazards.LANES[l], 0.9, -120.0), 0.3).is_empty(): return "a rocket down the free lane beside a %s hits something" % kind
    # fuel near it goes up too, and a roadblock opens
    _clear(r)
    var g := h.put(_one("pile", 9001), -70.0, {"row": [0, 1, 2], "barrel": true, "crowd": false})
    var n: int = h.met_with.blown
    h.blast(g.drums.position + Vector3(0, 0, 2.0), 4.0)
    if h.met_with.blown != n + 1 or g.drums != null: return "a rocket beside the fuel does not set it off"
    _clear(r)
    r.roadblock.C = Game.CFG.roadblock.duplicate(true)
    r.roadblock.C.fuel.chance = 0.0
    r.roadblock.state = "idle"
    r.roadblock.at_miles = r.prog
    for i in range(30):
        await t._frames(1)
        if r.roadblock.active(): break
    if not r.roadblock.active(): return "no roadblock to shoot at"
    var lane := range(4).filter(func(l): return not r.roadblock.open_lanes.has(l))[0] as int
    var at := h.met(Vector3(r.LANES[lane], 0.9, -3.0), Vector3(r.LANES[lane], 0.9, -400.0), 0.4)
    if at.is_empty(): return "a rocket flies through a roadblock"
    if h.blast(at.at, 5.0) < 1 or not r.roadblock.blockers.any(func(b): return b.hit and b.lanes.has(lane)): return "a rocket does not open a roadblock"
    _clear(r)
    print("TRIP hazards: a rocket's line meets every kind of wreck and its blast clears it, sets off fuel beside it and opens a roadblock")
    return ""

# ---------- whoever drives while you are on the gun
func _crew() -> String:
    var n := 0
    var shaken := 0
    var stayed := 0
    for car in ["a new car", "a new car with a trailer", "a finished car"]:
        if car == "a finished car": _finish()
        Game.state.cargo = []
        var r: Node = await _road("FLG", "ABQ", 50, [{"id": 990003, "name": "Test trailer", "slot": "trailer", "trailer": "Box", "person": "", "fragile": false, "from": "FLG", "dest": "ABQ", "miles": 300.0, "pay": 100.0, "due": 99.0, "cond": 100.0}] if "trailer" in car else [])
        var h: RunHazards = r.hazards
        for kind in h.C.kinds:
            for a in range(0, 5 - int(h.C.kinds[kind].lanes)):
                _clear(r)
                _at_wheel(r, (a + int(h.C.kinds[kind].lanes) - 1) if a % 2 == 0 else a)
                r.mode = "gun"
                r.ai_lane = r._nearest_lane(r.car_x)
                var g := h.put(_one(kind, 3001 + a), -210.0, {"row": range(a, a + int(h.C.kinds[kind].lanes)), "barrel": a % 2 == 0, "crowd": false})
                await _past(r, g)
                n += 1
                if h.met_with.crash > 0: return "the AI driver of %s runs into a %s in lanes %d and on" % [car, kind, a]
                if h.met_with.scrape > 0: return "the AI driver of %s scrapes along a %s in lanes %d and on" % [car, kind, a]
                if h.met_with.blown > 0: return "the crew shoots the fuel in front of a %s for you" % kind
                if r.trailer and float(Game.state.cargo[0].cond) < 100.0: return "the AI driver pulls the trailer into a %s in lanes %d and on" % [kind, a]
        # and he does not swerve into one to shake somebody off
        for k in range(8):
            _clear(r)
            _at_wheel(r, 1 + k % 2)
            r.mode = "gun"
            r.ai_lane = r._nearest_lane(r.car_x)
            var g := h.put(_one(["semi_side", "car", "bus", "pile"][k % 4], 3301 + k), -90.0, {"row": range(0, int(h.C.kinds[["semi_side", "car", "bus", "pile"][k % 4]].lanes)), "barrel": false, "crowd": false})
            await _past(r, g, func():
                if not r.zs.any(func(z): return z.st == "grab"):
                    r._spawn(false, "R")
                    r.zs[-1].z = 0.4
                    r.zs[-1].x = r.car_x + 1.2
                    r._grab(r.zs[-1], Game.CFG.small, 1.0)
                    r.zs[-1].grip = 1e9
                    r.zs[-1].held = 5.0)
            shaken += 1
            if h.met_with.crash > 0: return "the AI driver of %s swerves into a %s while he shakes somebody off" % [car, g.kind]
        # nor cut across in front of one at the last moment, because a big one comes at him in the lane he is in
        for k in range(12):
            _clear(r)
            var lane: int = [0, 3][k % 2]
            _at_wheel(r, lane)
            r.mode = "gun"
            r.ai_lane = lane
            var g := h.put(_one(["works2", "two", "bus"][k % 3], 3401 + k), [-24.0, -32.0, -40.0, -52.0][k / 3], {"row": [1, 2], "barrel": false, "crowd": false})
            if not g.open.has(lane): continue
            r._spawn(true, "F")
            r.zs[-1].x = r.LANES[lane] + [0.8, -0.8][k % 2]
            r.zs[-1].z = -16.0
            await _past(r, g)
            stayed += 1
            if h.met_with.crash + h.met_with.scrape > 0: return "the AI driver of %s cuts across in front of a %s because a big one comes at him" % [car, g.kind]
        r.mode = "drive"
    Game.state.cargo = []
    print("TRIP hazards: the AI driver got past %d wrecks without touching one, past %d more while throwing somebody off and past %d with a big one coming at him, in a new car, with a trailer and in a finished car" % [n, shaken, stayed])
    return ""

# ---------- who waits behind one
func _crowd() -> String:
    var r: Node = await _road()
    var h: RunHazards = r.hazards
    _at_wheel(r, 3)
    r.calm = true      # (nobody else comes)
    var clock: float = r.spawn_small
    var g := h.put(_one("bus_across", 5005), -240.0, {"row": [0, 1, 2], "barrel": false, "crowd": true})
    var due: int = g.crowd
    if due < 1: return "nobody waits"
    for i in range(120):
        await t._frames(1)
        if g.crowd == 0: break
    var them: Array = r.zs.filter(func(z): return not z.has("veh"))
    if them.size() != due: return "%d wait, not %d" % [them.size(), due]
    if r.spawn_small - clock < 0.5 * due: return "those who wait are not taken off the ones to come"
    var through := [0]
    await _past(r, g, func():
        r.car_tx = r.LANES[3]
        for z in them:
            if z.st != "walk": continue
            for p in g.parts:
                if not p.big or p.hit: continue
                var s := RunHazards.span(p.corners, z.z - p.z, z.z - p.z)
                if s.x < s.y and z.x > p.x + s.x + 0.5 and z.x < p.x + s.y - 0.5: through[0] += 1)
    if through[0] > 12: return "they walk through a wreck (%d frames)" % through[0]
    for kind in ["semi_side", "pile", "bus"]:      # and one who was already on his way, right behind it
        _clear(r)
        _at_wheel(r, 3)
        var w := h.put(_one(kind, 5005), -150.0, {"row": range(0, int(h.C.kinds[kind].lanes)), "barrel": false, "crowd": false})
        var last: Dictionary = w.parts.filter(func(p): return p.big).reduce(func(a, b): return a if a.z + a.far < b.z + b.far else b)
        r._spawn(false, "F")
        var z: Dictionary = r.zs[-1]
        z.x = last.x + (last.wide.x + last.wide.y) / 2.0 + 0.3
        z.z = last.z + last.far + 0.6
        var inside := [0, 0]
        await _past(r, w, func():
            r.car_tx = r.LANES[3]
            if z.st != "walk": return
            inside[1] += 1
            for p in w.parts:
                if not p.big or p.hit or z.z > p.z + p.near or z.z < p.z + p.far: continue
                var s := RunHazards.span(p.corners, z.z - p.z, z.z - p.z)
                if s.x < s.y and z.x > p.x + s.x + 0.3 and z.x < p.x + s.y - 0.3: inside[0] += 1)
        if inside[1] < 30: return "nobody came down the road behind a %s" % kind
        if inside[0] > 15: return "one who comes down the road walks through a %s (%d frames)" % [kind, inside[0]]
    print("TRIP hazards: %d waited behind a bus, taken off the ones to come, and walked round it (%d frames in it)" % [due, through[0]])
    return ""

# ---------- they and the road events keep out of each other's way, and pickups lie beside them. Whole runs, driven by the AI
func _events() -> String:
    var r: Node = await _road()
    var h: RunHazards = r.hazards
    for what in ["raiders", "race", "roadblock"]:
        _clear(r)
        _at_wheel(r, 3)
        var g := h.put(_one("two", 8111), -260.0, {"row": [0, 1], "barrel": false, "crowd": false})
        if what == "raiders": r.raiders.force("technical")
        elif what == "race":
            r.race.state = "idle"
            r.race.at_miles = r.prog
            r.race.stake = 60.0
        else:
            r.roadblock.state = "idle"
            r.roadblock.at_miles = r.prog
        if r.director.next_event() != "": return "the director brings a %s while a wreck is on the road ahead" % what
        var on := func() -> bool: return r.raiders.busy() or r.race.busy() or r.roadblock.active()
        for i in range(500):
            r.car_tx = r.LANES[3]
            await t._frames(1)
            if g.passed: break
            if on.call(): return "%s start while a wreck is on the road ahead" % what
        if not g.passed: return "the car never got past it"
        for i in range(4): await t._frames(1)
        if not on.call(): return "%s do not start once the car is past a wreck" % what
        for c in r.raiders.cars.duplicate(): c.leave("", false)
        r.race.state = "idle"
        t.main.go("garage")
        await t._frames(3)
        r = await _road()
        h = r.hazards
    # two that would have come during a raid: one waits for its end just out of sight, the other stays away
    _at_wheel(r, 3)
    r.raiders.force("technical")
    for i in range(60):
        await t._frames(1)
        if r.raiders.busy(): break
    var here: float = r.prog * h.mpm
    h.plan = [h.draw(here + 500.0, true), h.draw(here + 540.0, true)]
    for i in range(90):
        r.car_tx = r.LANES[3]
        await t._frames(1)
    if not h.groups.is_empty(): return "a wreck is put down during a raid"
    if h.plan.size() != 1: return "%d wrecks wait for the end of a raid" % h.plan.size()
    for c in r.raiders.cars.duplicate():
        c.leave("", false)
        r.raiders.cars.erase(c)
    for i in range(20):
        await t._frames(1)
        if not h.groups.is_empty(): break
    if h.groups.is_empty() and h.plan.is_empty(): return "the wreck that waited for a raid to end never came"
    if not h.groups.is_empty() and -h.groups[0].parts[0].z < 400.0: return "the wreck that waited for a raid to end appears %.0f m ahead" % -h.groups[0].parts[0].z
    _clear(r)
    # pickups
    _at_wheel(r, 3)
    var g := h.put(_one("pile", 8111), -188.0, {"row": [0, 1, 2], "barrel": false, "crowd": false})
    for i in range(12):
        if absf(r.pickups._free_lane() - r.LANES[g.open[0]]) > 0.1: return "a pickup lies in a wreck"
    # two whole runs
    var told := []
    for k in range(2):
        Game.state.cargo = []
        Game.state.runs = 50 + k
        Game.state.health = Game.max_health()
        Game.state.gas = Game.tank_gal()
        Game.state.at = "FLG"
        Game.pending_run = Game.route("FLG", "ABQ")
        t.main.go("run")
        await t._frames(3)
        r = t.main.current
        h = r.hazards
        r.mode = "gun"
        r.view = 1.0
        var near := []
        var frames := 0
        while r.over == "" and frames < 9000:
            frames += 1
            Game.state.health = Game.max_health()
            Game.state.gas = Game.tank_gal()
            await t._frames(1)
            if not is_instance_valid(r) or t.main.current != r: break
            for q in h.groups:
                if q.has("seen"): continue
                q.seen = true
                var d: float = r.prog * h.mpm - q.parts[0].z
                for x in r.exits.depots: if d > float(x.at) - 300.0 and d < float(x.at) + 60.0: return "a %s lies %.0f m before a depot's exit" % [q.kind, float(x.at) - d]
                if q.big and (r.race.busy() or r.roadblock.active() or r.raiders.busy()): return "a %s is put on the road in the middle of an event" % q.kind
                if q.big and -q.parts[0].z < float(h.C.big.late) - 10.0: return "a %s appears %.0f m ahead" % [q.kind, -q.parts[0].z]
            if h.in_way() and (r.race.busy() or r.roadblock.active()): return "a wreck lies on the road of a race or a roadblock"
        told.append("%d wrecks, %d small in %.0f s (%d crashes, %d bumps)" % [h.met_with.big, h.met_with.small, frames / 30.0, h.met_with.crash, h.met_with.bump])
        if h.met_with.crash > 0: return "the AI driver ran into %d wrecks on a whole run" % h.met_with.crash
        if h.met_with.big == 0 and h.met_with.small == 0: return "nothing lay in the road of a whole run"
    print("TRIP hazards: no event starts before the car is past a wreck, none is put down during one; whole runs: %s" % "; ".join(told))
    return ""
