extends RefCounted
# The trip test's checks of the gates and the boss fight (note N9). Run by scripts/trip_test.gd;  --only=boss  runs just these.
#   gates: a shut road is shut for everything and only one way, a win opens it for good, a loss tows to the right side, an old save is not trapped
#   fight: each part stops its attack, every way it can end does end it, nothing else turns up in it, and a test driver plays all six

const DT := 1.0 / 30.0

var t: Node

func _init(test: Node) -> void:
    t = test

func run() -> String:
    var before: Dictionary = Game.state.duplicate(true)
    for check in ["_gates", "_loads", "_old_save", "_map", "_tows", "_parts", "_ends", "_exit", "_mines", "_fights"]:
        Game.state = before.duplicate(true)
        Game.state.cargo = []
        Game.state.trip = ""
        Game.gates_changed()
        var error: String = await call(check)
        if error != "":
            Game.state = before
            return "boss: " + error
    Game.state = before
    Game.gates_changed()
    t.main.go("garage")
    await t._frames(3)
    return ""

func _depots() -> Array: return Game.towns.keys().filter(func(id): return Game.towns[id].depot)
func _region(id: String) -> String: return Game.regions.of_town(id).id

func _shut_all() -> void:
    Game.state.gates = []
    Game.gates_changed()

func _car(share: float) -> void:
    for slot in Game.slots():
        var n := int(round((Game.CFG.slots[slot].parts.size() - 1) * share))
        Game.state.owned[slot] = range(n + 1)
        Game.state.fit[slot] = n
    Game.state.health = Game.max_health()
    Game.state.gas = Game.tank_gal()
    Game.state.ammo = Game.ammo_max()
    Game.state.day = 1.0

# Every closed way a route drives, as [road, to].
func _through(r: Dictionary) -> bool:
    return r.get("legs", []).any(func(l): return Game.gate_closed(int(l.road), l.to))

# ----- what is shut, for whom, and which way
func _gates() -> String:
    var wrong: Array = Game.regions.problems()
    if not wrong.is_empty(): return ", ".join(wrong)
    _shut_all()
    var guarded: Array = Game.regions.guarded()
    for r in Game.regions.list:
        if guarded.has(r.id) != (int(r.tier) >= 3): return "%s is guarded the wrong way round" % r.name
    for at in _depots():
        for to in _depots():
            if at == to: continue
            var way: Dictionary = Game.route(at, to)
            if guarded.has(_region(to)) and _region(at) != _region(to):
                if not way.is_empty(): return "%s to %s is open with every gate shut" % [at, to]
            elif not guarded.has(_region(to)):
                if way.is_empty() and not guarded.has(_region(at)): return "%s to %s: shut, with no boss at either end" % [at, to]
                if _through(way): return "%s to %s goes through a gate" % [at, to]
    # wherever a car can have got to, it can get home from: only the bosses on the way there are beaten, and the gates never stop it going back
    for at in _depots():
        if not guarded.has(_region(at)): continue
        _shut_all()
        var ends := []
        for leg in Game._as_if_open("*", func(): return Game.route(Game.start_town, at)).legs:
            var g: String = Game.gate_on(int(leg.road), leg.to)
            if g != "" and not ends.has(g): ends.append(g)
        Game.state.gates = ends
        Game.gates_changed()
        if Game.route(at, Game.start_town).is_empty(): return "there is no way home from %s" % at
    _shut_all()
    # the board
    for at in ["FLG", "ABQ", "OKC", "DFW", "IND", "SLC", "MEM", "BOS"]:
        if not Game.towns.has(at) or not Game.towns[at].depot: continue
        Game.state.at = at
        for i in range(4):
            Game.refresh_board()
            if Game.state.board.is_empty(): return "an empty board at %s with the gates shut" % at
            for j in Game.state.board:
                if guarded.has(_region(j.dest)) and _region(j.dest) != _region(at): return "a job from %s to %s goes through a gate" % [at, j.dest]
    # the map's highlighter stops there
    Game.state.at = "FLG"
    for id in MapRange.reach("FLG", 99999.0).depots if MapRange.reach("FLG", 99999.0).has("depots") else []:
        if guarded.has(_region(id)): return "the map marks %s as in reach" % id
    # one boss opens all of his own, and nobody else's
    Game.open_gate("heartland")
    for i in Game.regions.on_road:
        for g in Game.regions.on_road[i]:
            if Game.gate_on(i, g.into) == "heartland": return "a road into the Heartland is still shut"
    if not Game.held("south") or Game.held("heartland"): return "beating one boss did not open just his region"
    Game.save_game()
    Game.state.gates = []
    if not Game.load_game() or not Game.state.gates.has("heartland") or Game.held("heartland") or not Game.held("south"): return "a beaten boss is lost in the save"
    # and the switch
    Game.state.gates = []
    Game.CFG.boss.gates = false
    Game.gates_changed()
    var open: bool = not Game.route("FLG", "BOS").is_empty()
    Game.CFG.boss.gates = true
    Game.gates_changed()
    if not open: return "CFG.boss.gates off does not open the roads"
    print("TRIP gates: %d gates on the roads into %d regions: shut for routes, boards and the map, open the other way; a win opens all of one region and is in the save" % [Game.regions.gates.size(), guarded.size()])
    return ""

# ----- a load whose depot is cut off goes somewhere it can be delivered
func _loads() -> String:
    Game.state.at = "FLG"
    Game.state.gates = Game.regions.guarded()
    Game.gates_changed()
    Game.state.cargo = [t._test_job(t._spots()[0], "MEM"), t._test_job(t._spots()[1], "BOS")]
    _shut_all()
    for j in Game.state.cargo:
        if Game.depot_miles("FLG", j.dest) == INF: return "a load is stranded behind a gate (%s)" % j.dest
    return ""

# ----- a save from before the gates: nobody is locked in, no load cut off
func _old_save() -> String:
    var n := 0
    for pair in [["FLG", ""], ["BOS", ""], ["MEM", "BOS"], ["FLG", "CHI"], ["MIA", "FLG"], ["SEA", "FLG"], ["DEN", "MIA"]]:
        if not Game.towns.has(pair[0]) or not Game.towns[pair[0]].depot or (pair[1] != "" and (not Game.towns.has(pair[1]) or not Game.towns[pair[1]].depot)): continue
        n += 1
        Game.state.gates = Game.regions.guarded()
        Game.gates_changed()
        Game.state.at = pair[0]
        Game.state.cargo = [t._test_job("trunk", pair[1])] if pair[1] != "" else []
        Game.refresh_board()
        var old: Dictionary = JSON.parse_string(JSON.stringify(Game.state))
        old.erase("gates")
        old.erase("gates_known")
        var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
        f.store_string(JSON.stringify(old))
        f.close()
        if not Game.load_game(): return "a save from before the gates does not load"
        if Game.held(_region(pair[0])): return "an old save in %s is behind a gate that is still shut" % pair[0]
        if Game.depot_miles(pair[0], Game.start_town) == INF or Game.depot_miles(Game.start_town, pair[0]) == INF: return "an old save in %s cannot get home and back" % pair[0]
        if pair[1] != "" and (Game.state.cargo[0].dest != pair[1] or Game.depot_miles(pair[0], pair[1]) == INF): return "an old save's load from %s to %s is cut off" % pair
        for j in Game.state.board:
            if Game.depot_miles(pair[0], j.dest) == INF: return "an old save's board at %s leads through a gate" % pair[0]
        if pair[0] == "FLG" and pair[1] == "" and not Game.state.gates.is_empty(): return "an old save at home got gates for nothing"
        if Game.state.gates_known.size() != Game.regions.guarded().size(): return "an old save has not met the gates"
        # the second time it loads nothing more is given away
        var gave: Array = Game.state.gates.duplicate()
        Game.save_game()
        Game.load_game()
        if Game.state.gates != gave: return "loading a save again opens more gates"
    if n < 4: return "too few old saves were tried (%d)" % n
    print("TRIP old saves: %d saves from before the gates load with their region, the way home and their loads open" % n)
    return ""

# ----- the map: a shut depot shows who holds it, and Challenge sets off
func _map() -> String:
    _shut_all()
    _car(0.45)
    Game.state.at = "IND" if Game.towns.has("IND") and Game.towns.IND.depot and not Game.regions.guarded().has(_region("IND")) else "OKC"
    var plan: Dictionary = {}
    var region := ""
    for id in Game.regions.guarded():
        var p: Dictionary = Game.plan_challenge(id)
        if not p.is_empty() and p.kind != "far" and p.run.has("gate") and (plan.is_empty() or float(p.run.miles) < float(plan.run.miles)):
            plan = p
            region = id
    if plan.is_empty(): return "no boss can be challenged from %s" % Game.state.at
    Game.state.cash = 5000.0
    t.main.go("map")
    await t._frames(3)
    t.main.current._select(plan.to, false)
    await t._frames(4)
    if t._press("Drive here"): return "a shut depot can simply be driven to"
    if not t._press("Challenge"): return "no Challenge button for %s" % plan.to
    await t._past_along()
    await t._frames(4)
    if t.main.screen != "run" or not t.main.current.run.has("gate") or t.main.current.run.gate.region != region: return "Challenge did not set off to the boss"
    var r: Node = t.main.current
    if r.boss.state != "ahead": return "the boss is not on the road"
    # his stretch is his alone, and his extra road is not on the map
    if float(r.race.at_miles) >= float(r.boss.G.pad0) - 60.0 and r.exits.at_part == 0 and r.boss.holds(0) and float(r.race.at_miles) >= 0.0: return "a race waits on the boss's stretch"
    var real := 0.0
    for l in plan.run.legs: real += float(l.miles)
    if absf(r.miles_left(r.miles) - real) > 0.5: return "the extra road counts as miles (%.1f for %.1f)" % [r.miles_left(r.miles), real]
    return ""

# ----- a wreck behind or before a gate that is shut tows to this side of it
func _tows() -> String:
    var n := 0
    for region in Game.regions.guarded():
        _car(0.4)
        var trip: Dictionary = BossBot.stage(region)
        if trip.is_empty(): return "there is no way to the boss of %s" % region
        var from: String = Game.state.at
        for where in [float(trip.gate.at) - 1.0, float(trip.gate.at) + 1.0]:
            Game.state.at = from
            Game.state.cargo = [t._test_job("trunk", from)]
            Game.pending_run = trip
            Game.state.health = 0.0
            Game.state.cash = 1000.0
            var sum: Dictionary = Game.finish_run("wreck", {"driven": where})
            if _region(sum.at) == region: return "a wreck before %s was towed past him" % Game.regions.boss(region).name
            if not Game.held(region): return "a lost fight opened %s" % region
            if Game.state.cargo.size() != 0: return "a lost fight keeps the cargo"
            if Game.plan_challenge(region).is_empty(): return "no rematch after a loss at %s" % region
            n += 1
    print("TRIP tows: %d wrecks by the gates all towed to this side, the road still shut and a rematch on the map" % n)
    return ""

# ---------- the fight
func _fight(region: String, share: float) -> Node:
    _car(share)
    Game.pending_run = BossBot.stage(region)
    t.main.go("run")
    await t._frames(3)
    var r: Node = t.main.current
    BossBot.skip_to_fight(r, 90.0)
    for i in range(300):
        if r.boss.state == "fight": break
        await t._frames(1)
    return r

func _whole() -> void: Game.state.health = Game.max_health()

func _mend(b: RunBoss) -> void:      # (your crew shoots all by itself: what is not shot out yet stays whole)
    if b.hauler == null: return
    for k in b.hauler.spots:
        if b.hauler.alive(k): b.hauler.spots[k].hp = b.hauler.spots[k].max

# ----- each part that is shot out ends its attack, then and for the rest of the fight; then the driver, the crash, the pay, the open road
func _parts() -> String:
    var r: Node = await _fight("heartland", 0.45)
    var b: RunBoss = r.boss
    if b.state != "fight": return "the fight does not start"
    if b.bar == null or not b.bar.visible: return "there is no boss bar"
    var bot := BossBot.new(r)
    bot.fight = false
    var kills := {"zombies": ["Trailer_Door_L"], "bikes": ["Trailer_Door_R"], "gunmen": ["Release_Hatch"], "mines": ["Mine_Dropper"], "swing": ["Wheel_T1L", "Wheel_T2L", "Wheel_T1R", "Wheel_T2R"]}
    for what in kills:
        # it happens ...
        for i in range(600):
            _whole()
            _mend(b)
            if what == "mines": b.mine_next = minf(b.mine_next, 0.1)
            elif b.act == "":
                b.lead_left = [what]
                b.next = minf(b.next, 0.1)
            bot.hands(DT)
            await t._frames(1)
            if b.mine_t >= 0.0 if what == "mines" else (b.act == what and b.act_t > 0.3): break
        if not (b.mine_t >= 0.0 if what == "mines" else b.act == what): return "his %s never came" % what
        # ... and stops when the part goes
        for k in kills[what]:
            if not b.hauler.alive(k): return "%s was gone before it was shot" % k
            b.hauler.hurt_spot(k, 99999.0)
            if b.hauler.alive(k) or b.hauler.spots[k].look != "destroyed": return "%s does not break" % k
        if b.hauler.can(what): return "%s goes on without its part" % what
        for i in range(12):
            _whole()
            _mend(b)
            await t._frames(1)
        if b.act == what or (what == "mines" and b.mine_t >= 0.0): return "breaking its part did not stop the %s" % what
        var was: int = b.used.get(what, 0)
        if b.state == "fight":
            for i in range(150):
                _whole()
                _mend(b)
                b.next = minf(b.next, 0.2)
                bot.hands(DT)
                await t._frames(1)
            if int(b.used.get(what, 0)) != was: return "%s came back after its part was gone" % what
    if b.state != "last": return "eight parts gone and the driver is not next (%s)" % b.state
    if r.zs.filter(func(z): return z.has("boss") and z.get("spot", "") != "" and z.st != "dead").size() > 1: return "a broken part can still be aimed at"
    for i in range(240):
        _whole()
        bot.hands(DT)
        await t._frames(1)
        if not b.hauler.driver.is_empty(): break
    if b.hauler.driver.is_empty(): return "the armor stays on the cab"
    var cash: float = Game.state.cash
    b.hauler._hurt_driver(999999.0)
    if b.state != "crash" or not b.safe(): return "the driver's death does not end him"
    var hp: float = Game.state.health
    r._hurt(50.0, "ram_big", 0.0)
    if float(Game.state.health) != hp: return "the car can be hurt while he crashes"
    for i in range(400):
        await t._frames(1)
        if b.state == "won": break
    if b.state != "won" or r.takeover.is_valid(): return "the crash does not end"
    if Game.held("heartland") or float(Game.state.cash) < cash + Game.boss_bounty("heartland") - 1.0: return "the win did not open the road and pay"
    var here: Dictionary = Game.state.duplicate(true)
    Game.load_game()
    if Game.held("heartland"): return "the win was not saved on the spot"
    Game.state = here
    Game.gates_changed()
    # the rest of the trip: the spare road is gone, everything still in order, and it arrives behind the gate
    if (float(b.G.pad1) - float(r.prog)) * r.ramps.mpm > float(Game.CFG.boss.road.haze) + 450.0: return "the spare road is still there after the win"
    var at := 0.0
    for q in r.track.towns:
        if float(q.at) < at - 0.001: return "the towns ahead are out of order after the win"
        at = float(q.at)
    for i in range(60 * 30):
        _whole()
        Game.state.gas = Game.tank_gal()
        if float(r.prog) < float(b.G.pad1): t._bot(r, DT)
        else: r.prog = maxf(r.prog, r.miles - r.mi_per_sec * 14.0)
        for s in [r.exits]:
            if float(r.prog) >= float(b.G.pad1) and r.over == "": r.car_tx = r.LANES[3]
        await t._frames(1)
        if r.over != "" and r.hud.has("done"): break
    if r.over != "arrive" and r.over != "wreck": return "the trip does not end after the win (%s)" % r.over
    if r.over == "arrive" and _region(Game.state.at) != "heartland": return "the trip after the win ended in %s" % Game.state.at
    print("TRIP boss parts: each of the 8 parts ends its own attack for good; then the driver, the crash, $%d, every road open and saved; the trip went on to %s" % [int(b.paid), Game.state.at])
    return ""

# ----- every way it can end does end it
func _ends() -> String:
    # 1. hang back and he is gone: round with the load
    var r: Node = await _fight("south", 0.45)
    Game.state.cargo = [t._test_job("trunk", Game.state.at)]
    for i in range(60 * 30):
        _whole()
        r.brake = 1.0
        r.boss.hauler.own = maxf(r.boss.hauler.own, 34.0)
        r.boss.hauler.z = minf(r.boss.hauler.z, -90.0 if i > 30 else 0.0)
        await t._frames(1)
        if r.over != "": break
    if r.over != "turn": return "hanging back does not end the fight (%s)" % r.over
    for i in range(400):
        await t._frames(1)
        if r.hud.has("done"): break
    if Game.state.cargo.size() != 1 or not Game.held("south") or _region(Game.state.at) == "south": return "letting him go lost the load, opened the road or crossed it"
    # 2. a car that only drives: he has had enough after a while
    r = await _fight("lakes", 1.0)
    var bot := BossBot.new(r)
    bot.fight = false
    var most: float = Game.CFG.boss.patience[r.boss.tier - 1]
    var busiest := 0
    var bikes := 0
    for i in range(int((most + 10.0) * 30.0)):
        _whole()
        Game.state.ammo = 0.0
        _mend(r.boss)
        bot.hands(DT)
        busiest = maxi(busiest, r.zs.filter(func(z): return not z.has("veh") and z.st != "dead").size())
        bikes = maxi(bikes, r.raiders.cars.size())
        if r.raiders.cars.any(func(q): return q.kind not in ["bike", "bike_smg"]): return "another raider came into the fight"
        if r.race.state != "" and r.race.state != "idle" and r.boss.busy(): return "a race came into the fight"
        await t._frames(1)
        if r.over != "": break
    if r.over != "turn" or r.boss.fight_secs > most + 1.0: return "the fight goes on for ever (%s after %.0f s)" % [r.over, r.boss.fight_secs]
    if bikes > int(Game.CFG.boss.bikes.most) or busiest > 16 or r.boss.mines.items.size() > int(Game.CFG.boss.mines.most): return "too much at once: %d zombies, %d bikes" % [busiest, bikes]
    # 3. lost: the usual wreck, with a word on why
    r = await _fight("lakes", 0.0)
    Game.state.cargo = [t._test_job("trunk", Game.state.at)]
    for i in range(30): await t._frames(1)
    r._hurt(99999.0, "ram_big", 0.0)
    await t._frames(3)
    if r.over != "wreck" or r.boss.busy() or r.boss.bar.visible: return "a wreck does not end the fight"
    if not r.boss.hint().contains("8 parts") or not r.boss.hint().contains("Bring"): return "no hint why it was lost: " + r.boss.hint()
    for i in range(500):
        await t._frames(1)
        if r.hud.has("done"): break
    if not Game.held("lakes") or _region(Game.state.at) == "lakes" or not Game.state.cargo.is_empty(): return "the lost fight did not end as a wreck on this side"
    print("TRIP boss ends: let go, worn out after %d s, and lost each end it; at most %d zombies and %d bikes at once, nobody else turns up" % [int(most), busiest, bikes])
    return ""

# ----- the last exit: out with everything
func _exit() -> String:
    _car(0.3)
    Game.pending_run = BossBot.stage("heartland")
    Game.state.cargo = [t._test_job("trunk", Game.state.at)]
    var from: String = Game.state.at
    t.main.go("run")
    await t._frames(3)
    var r: Node = t.main.current
    if r.boss.exit.is_empty(): return "there is no exit before him"
    r.prog = (float(r.boss.exit.from) - 60.0) / r.ramps.mpm
    for s in [r.scenery, r.signs, r.ramps, r.depots, r.exits]: s.jump()
    r.speed = 1.0
    r.cool = 1e9
    for i in range(900):
        if r.over == "" and r.exits.metre() > float(r.boss.exit.from) + 30.0: r.car_tx = 12.0
        await t._frames(1)
        if r.hud.has("done"): break
    if r.over != "turn": return "the last exit does not turn the car round (%s)" % r.over
    if Game.state.at != from or Game.state.cargo.size() != 1 or not Game.held("heartland"): return "turning back at the exit lost something"
    print("TRIP boss exit: the last exit leads back to %s with the load on board" % Game.towns[from].name)
    return ""

# ----- a mine: hurts the front, cuts a tire, and a gap is a gap
func _mines() -> String:
    var r: Node = await _fight("heartland", 0.2)
    var m: RunMines = r.boss.mines
    r.boss.mine_next = 999.0
    r.boss.next = 999.0
    for side in [0.0, 3.2]:
        m.clear()
        _whole()
        r.raiders.cars.clear()
        var hits: int = m.hits
        var hp: float = Game.state.health
        m.drop(Vector3(r.car_x + side, 1.0, -20.0), clampf(r.car_x + side, -6.0, 6.0) if side == 0.0 else (r.car_x + side if r.car_x < 2.0 else r.car_x - side), 0.0)
        var x: float = r.car_x
        for i in range(60):
            r.car_tx = x
            r.boss.mine_next = 999.0
            await t._frames(1)
            if m.hits > hits: break
        if side == 0.0 and (m.hits != hits + 1 or float(Game.state.health) >= hp): return "a mine under the car does nothing"
        if side > 0.0 and m.hits != hits: return "a mine in the next lane goes off"
    return ""

# ----- the six of them, played by the test driver on a car that is ready
func _fights() -> String:
    var said := []
    var won := 0
    var n := 0
    for region in Game.regions.guarded():
        var share: float = [0.2, 0.3, 0.45, 0.65][int(Game.regions.by_id[region].tier) - 1]      # an even car the boss card calls ready
        var r: Node = await _fight(region, share)
        while BossReady.chance(region) < 2 and share < 0.95 and Game.state.car != Cars.FIRST:      # (a car that takes less has to be further along for it)
            share += 0.05
            r = await _fight(region, share)
        if BossReady.chance(region) < 2: return "a car with %d%% of every slot is not ready for %s (%.2f)" % [int(share * 100.0), region, BossReady.odds(region)]
        if n % 2 == 1: r._swap_seat()
        n += 1
        var bot := BossBot.new(r)
        for i in range(200 * 30):
            if not bot.hands(DT) and r.boss.state != "crash": t._bot(r, DT)
            await t._frames(1)
            if r.over != "" or r.boss.state == "won": break
        if r.over == "" and r.boss.state != "won": return "the fight with %s does not end" % r.boss.who.name
        if r.boss.state == "won": won += 1
        for lead in r.boss.who.leads:
            if int(r.boss.used.get(lead, 0)) == 0: return "%s never used his %s" % [r.boss.who.name, lead]
        said.append("%s %s %d s" % [r.boss.who.name, "beaten in" if r.boss.state == "won" else "held out", int(r.boss.fight_secs)])
    if won < 3: return "the test driver beats only %d of 6 with a car that is ready: %s" % [won, ", ".join(said)]
    print("TRIP boss fights: " + ", ".join(said))
    return ""
