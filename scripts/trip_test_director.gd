extends RefCounted
# The trip test's checks of the road director (note N42) and its log in the test app, and of Save the load (note N43).
#   -- --trip-test --only=director      or one of them:  --only=director_rules  _moves  _crowd  _breather  _wreck  _acts  _log  _save  _button

var t: Node

func _init(test: Node) -> void: t = test

func run(one := "") -> String:
    var before: Dictionary = Game.state.duplicate(true)
    for check in ["rules", "moves", "crowd", "breather", "wreck", "acts", "log", "save", "button"]:
        if one != "" and one != check: continue
        var error: String = await call("_" + check)
        Game.state = before.duplicate(true)
        t._open_gates()
        if error != "": return "director, %s: %s" % [check, error]
    Game.save_game()
    t.main.go("garage")
    await t._frames(3)
    return ""

# A run at full speed on an empty road, a third of the way in, with nothing planned.
func _road(from := "FLG", to := "ABQ") -> Node:
    Game.state.at = from
    Game.state.cargo = []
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

func _clear(r: Node) -> void:
    r.zs.clear()
    r.race.at_miles = -1.0
    r.roadblock.at_miles = -1.0
    r.packs.at_miles = -1.0
    r.raiders.plan.clear()
    r.hazards.clear()
    r.spawn_small = 1e9
    r.spawn_big = 1e9
    for k in r.pickups.timers: r.pickups.timers[k] = 1e9
    var d: RunDirector = r.director
    d.quiet = 0.0
    d.since = INF
    d.calm_t = 0.0
    d.owed = 0.0
    d.rough = false
    d.hurts.clear()

# Does it step in when the road has been quiet for ever? Asked often, because it lets some stretches be.
func _tries(r: Node, n := 60) -> int:
    var d: RunDirector = r.director
    var steps := [0]
    var count := func(_w, _s): steps[0] += 1
    d.stepped_in.connect(count)
    for i in range(n):
        d.quiet = 100.0
        d.since = INF
        d.came = ""
        d.tick(0.0)
        for w in d.wrecks: w.node.queue_free()
        d.wrecks.clear()
    d.stepped_in.disconnect(count)
    return steps[0]

# ---------- when it keeps its hands off
func _rules() -> String:
    var r: Node = await _road()
    var d: RunDirector = r.director
    r.set_process(false)
    var fill := func():      # something to bring at any time
        _clear(r)
        r.spawn_small = 1.0
        for k in r.pickups.timers: r.pickups.timers[k] = 20.0
    fill.call()
    var free := _tries(r)
    if free < 20: return "on an empty road it stepped in only %d times of 60" % free
    if free > 58: return "it steps in every single time (%d of 60)" % free
    fill.call()
    r.race.state = "racing"
    if _tries(r) > 0: return "it steps in during a race"
    r.race.state = "idle"
    fill.call()
    r.roadblock.state = "warned"
    if _tries(r) > 0: return "it steps in during a roadblock"
    r.roadblock.state = "idle"
    fill.call()
    r.raiders.cars.append(RaiderBike.new())
    if _tries(r) > 0: return "it steps in while a raider is on the road"
    r.raiders.cars.clear()
    fill.call()
    r.hud.hints.id = "roadblock"
    if _tries(r) > 0: return "it steps in while a first-time hint is being read"
    r.hud.hints.id = ""
    var was: float = r.prog
    for secs in [1.0, 8.0, 15.0, 19.0]:      # before the depot's lane opens
        fill.call()
        r.prog = float(r.exits.next.from) / r.ramps.mpm - r.mi_per_sec * secs
        if _tries(r) > 0: return "it steps in %d seconds before the depot" % int(secs)
    r.prog = was
    fill.call()
    r.calm = true
    if _tries(r) > 0: return "it steps in on a road that is meant to be empty"
    r.calm = false
    r.over = "gas"
    if _tries(r) > 0: return "it steps in when the run is over"
    r.over = ""
    # it knows about the road and nothing else
    for word in ["Store.", ".cash", "no_ads", "settings", "upgrade_share", "armor_share"]:
        if FileAccess.get_file_as_string("res://scripts/run_director.gd").contains(word): return "it looks at %s" % word
    # a boss's road is his
    if Game.CFG.boss.gates:
        var keep: Dictionary = Game.state.duplicate(true)
        Game.state.gates = []
        Game.gates_changed()
        Game.pending_run = BossBot.stage("heartland")
        t.main.go("run")
        await t._frames(3)
        r = t.main.current
        r.set_process(false)
        BossBot.skip_to_fight(r)
        fill = func(): pass
        r.spawn_small = 1.0
        if not r.boss.holds(r.exits.at_part): return "the fight is not on the boss's stretch"
        if _tries(r) > 0: return "it steps in on a boss's road"
        if r.director.crowd(1.0, 0.1) != 1.0: return "it changes the crowd in a boss fight"
        Game.state = keep
        t._open_gates()
    print("TRIP director: steps in %d of 60 times on a quiet road; never in a race, a roadblock, with raiders about, on a boss's road or in the last 20 seconds before a depot, and it reads only the road" % free)
    return ""

# ---------- events and pickups are moved, never made
func _moves() -> String:
    var r: Node = await _road()
    var d: RunDirector = r.director
    r.set_process(false)
    var mps: float = r.mi_per_sec
    var here: float = r.prog
    r.raiders.plan = [{"at": here + mps * 20.0, "kind": "bike"}, {"at": here + mps * 50.0, "kind": "bike"}]
    if d.next_event() != "raider": return "a raider due in 20 seconds cannot be brought forward"
    d.bring("event")
    if r.raiders.plan.size() != 2 or absf(float(r.raiders.plan[0].at) - here) > 0.001 or float(r.raiders.plan[1].at) < here + mps * 49.0: return "bringing a raider forward changed the plan to %s" % str(r.raiders.plan)
    if d.next_event() != "": return "an event that is about to start is brought forward again"
    _clear(r)
    r.raiders.plan = [{"at": here + mps * (float(d.C.reach) + 5.0), "kind": "bike"}]
    if d.next_event() != "": return "an event far off is brought forward"
    # the order stays: only what is next
    r.raiders.plan = [{"at": here + mps * 20.0, "kind": "bike"}]
    r.roadblock.at_miles = here + mps * 10.0
    if d.next_event() != "roadblock": return "the raider would overtake the roadblock"
    d.bring("event")
    if absf(r.roadblock.at_miles - here) > 0.001 or float(r.raiders.plan[0].at) < here + mps * 19.0: return "the wrong event was brought forward"
    # one that would have been dropped for want of road stays dropped
    var lane: float = float(r.exits.next.from) / r.ramps.mpm
    Game.state.fit.rocket = 1      # (a pack only comes for who has a rocket)
    Game.state.rockets = 1
    for k in RunDirector.EVENTS:
        _clear(r)
        var need: float = d._event(k).needs()
        for more in [-2.0, 2.0]:
            var at: float = lane - mps * (need + more)
            if k == "raider": r.raiders.plan = [{"at": at, "kind": "bike"}]
            else: d._event(k).at_miles = at
            r.prog = at - mps * 10.0
            if (d.next_event() == k) != (more > 0.0): return "a %s with %d seconds to spare: %s" % [k, int(more), "made up" if more < 0.0 else "not brought"]
    Game.state.fit.rocket = 0
    r.prog = here
    if float(r.raiders.needs()) < 16.0: return "raiders may come in the last %d seconds" % int(r.raiders.needs())
    # pickups: brought forward or not, a run gets the same ones
    for kind in ["gas", "ammo"]:
        for left in [3.0, 14.0, 40.0]:
            var got := []
            for bring in [false, true]:
                seed(int(left) + 7)
                _clear(r)
                r.prog = r.miles - mps * 120.0
                r.pickups.timers[kind] = left
                var n := 0
                if bring:
                    if d._next_pickup() != kind: return "the %s due in %d seconds is not found" % [kind, int(left)]
                    d.bring("pickup")
                for i in range(1200):      # two minutes, a tenth of a second at a time
                    r.prog += mps * 0.1
                    r.pickups.tick(0.1, 30.0)
                    for it in r.pickups.items:
                        if not it.has("seen"):
                            it.seen = true
                            n += 1
                got.append(n)
            if got[0] != got[1]: return "%s: %d pickups as rolled, %d with one brought forward" % [kind, got[0], got[1]]
    _clear(r)
    r.prog = r.miles - mps * 12.0      # would fall in the last seconds, where none is put down
    r.pickups.timers["gas"] = 8.0
    if d._next_pickup() != "": return "a pickup that would never have come is brought"
    print("TRIP director moves: only the next event, only if it was coming, never past another; the same number of events and pickups either way")
    return ""

# ---------- a few zombies early are as many fewer later
func _crowd() -> String:
    var r: Node = await _road()
    var d: RunDirector = r.director
    r.set_process(false)
    var few: Array = d.C.zombies
    var before := 0
    for i in range(40):
        r.spawn_small = 0.7
        r.zs.clear()
        var n: int = few[i % 2]
        r.small_ones(n)
        if r._nearest_lane(r.zs[0].x) != r._nearest_lane(r.car_x): return "the first one is not in the way"
        if r.zs.size() != n or r.zs.any(func(z): return z.big): return "asked for %d small ones, got %d" % [n, r.zs.size()]
        before += n
        if r.spawn_small < 0.7 + 0.6 * n or r.spawn_small > 0.7 + 1.4 * n: return "%d early ones cost %.1f of the clock" % [n, r.spawn_small - 0.7]
        for z in r.zs: if z.z > -100.0: return "one appears right in front of the car"
    # and they come from the same sides all in all
    var sides := {"plain": {}, "moved": {}}
    var dead_ahead := {"plain": 0, "moved": 0}
    for kind in sides:
        seed(11)
        r.small_later.clear()
        for i in range(3000):
            r.zs.clear()
            if kind == "moved" and i % 30 == 0:
                r.small_ones(3)
                for z in r.zs: if z.from != "F": return "one brought early comes from %s" % z.from
            else: r._small_one()
            for z in r.zs: if z.from == "F" and r._nearest_lane(z.x) == r._nearest_lane(r.car_x): dead_ahead[kind] += 1
            for z in r.zs: sides[kind][z.from] = int(sides[kind].get(z.from, 0)) + 1
        if r.small_later.size() > 12: return "%d swaps are never settled" % r.small_later.size()
    if float(dead_ahead.moved) / 3200.0 - float(dead_ahead.plain) / 3000.0 > 0.02: return "more of them are dead ahead with the director: %s" % str(dead_ahead)
    for k in sides.plain:
        var share := float(sides.moved.get(k, 0)) / 3200.0 - float(sides.plain[k]) / 3000.0
        if absf(share) > 0.03: return "%s: %.0f%% more of them with the director" % [k, share * 100.0]
    r.prog = float(r.exits.next.from) / r.ramps.mpm - r.mi_per_sec * 22.0
    if d._room_for_zombies(int(few[1])): return "zombies are brought early where the later ones would never have come"
    print("TRIP director zombies: two or three early, and the clock gives as many back")
    return ""

# ---------- after a rough patch
func _breather() -> String:
    var r: Node = await _road()
    var d: RunDirector = r.director
    r.set_process(false)
    var began := [0]
    d.breather_began.connect(func(_l): began[0] += 1)
    d.hit("ram", Game.max_health() * float(d.C.rough.share) * 0.7)
    d.tick(0.1)
    if began[0] > 0: return "one ordinary hit gives a breather"
    d.hit("ram_big", Game.max_health() * float(d.C.rough.share) * 0.5)
    r.raiders.cars.append(RaiderBike.new())
    d.tick(0.1)
    if began[0] > 0: return "a breather with a raider still on the car"
    r.raiders.cars.clear()
    var mps: float = r.mi_per_sec
    r.raiders.plan = [{"at": r.prog + mps * 3.0, "kind": "bike"}]
    d.tick(0.1)
    if began[0] != 1: return "no breather after a rough patch"
    if float(r.raiders.plan[0].at) < r.prog + mps * (float(d.C.breather) - 0.5) or r.raiders.plan.size() != 1: return "a raider comes in the middle of a breather"
    # held back, then all of them after all
    var usual := 0.0
    var got := 0.0
    var none := 0.0
    for i in range(900):
        var u := 1.0 + 0.3 * sin(i * 0.1)
        var c: float = d.crowd(u, 0.05)
        if c == 0.0: none += 0.05
        if c > u * (1.0 + float(d.C.repay)) + 0.001: return "after a breather they come %.1f times as thick" % (c / u)
        usual += u * 0.05
        got += c * 0.05
        r.prog += mps * 0.05
        d.tick(0.05)
    if absf(none - float(d.C.breather)) > 0.2: return "the breather lasted %.1f s" % none
    if absf(usual - got) > 0.01: return "a breather changes how many zombies come: %.2f of %.2f" % [got, usual]
    d.hit("ram_big", Game.max_health())
    d.tick(0.05)
    if began[0] != 2 and d.calm_since > float(d.C.breather_apart): return "no second breather later on"
    _clear(r)
    d.calm_since = INF
    r.prog = float(r.exits.next.from) / r.ramps.mpm - mps * 30.0
    d.hit("ram_big", Game.max_health())
    began[0] = 0
    d.tick(0.05)
    if began[0] > 0: return "a breather where those held back could not come any more"
    print("TRIP director breather: %d s without new zombies after losing %d%% in a rough patch, the raider waits, and every one held back still comes" % [int(d.C.breather), roundi(float(d.C.rough.share) * 100.0)])
    return ""

# ---------- the burnt car on the shoulder: only to look at
func _wreck() -> String:
    var n := 0
    for pair in [["FLG", "ABQ"], ["MSY", "HOU"], ["DEN", "SLC"], ["CHI", "IND"]]:
        if Game.route(pair[0], pair[1]).is_empty(): continue
        var r: Node = await _road(pair[0], pair[1])
        r.set_process(false)
        var d: RunDirector = r.director
        var most: float = r.ROAD_HALF + 0.6 + 1.0      # how far out the side of the car can get
        for i in range(60):
            r.prog = r.miles * (0.05 + 0.9 * i / 60.0)
            for x in [r.ramps, r.exits]: x.jump()
            var at: Dictionary = d._shoulder()
            if at.is_empty(): continue
            d._wreck(at)
            var w: Dictionary = d.wrecks[0]
            n += 1
            var m0: float = r.prog * r.scenery.metres_per_mile
            for k in range(400):
                d._roll_wrecks(0.05)
                if d.wrecks.is_empty(): break
                var x: float = w.node.position.x
                if absf(x) - 0.95 < most: return "the wreck rolls where the car can hit it (%.1f m out)" % absf(x)
                if absf(x) > RunLand.FLAT - 0.9: return "the wreck rolls off the level ground"
                r.prog += r.road_v() * 0.05 / r.scenery.metres_per_mile
                var there: float = r.prog * r.scenery.metres_per_mile - w.node.position.z
                if there > m0 and r.ramps.takes(there, x, 0.5): return "%s to %s: the wreck rolls across a ramp" % pair
            if not d.wrecks.is_empty(): return "the wreck never goes away"
            r.prog = r.miles * (0.05 + 0.9 * i / 60.0)
    if n < 20: return "only %d places for a wreck on four roads" % n
    print("TRIP director wreck: %d of them on four roads, out of the car's reach, off the ramps, gone once passed" % n)
    return ""

# ---------- and in a real run: it steps in, and everything that shows up was rolled
func _acts() -> String:
    var steps := []
    for go in range(6):
        seed(go * 31 + 5)
        var r: Node = await _road()
        r.spawn_small = 4.0
        r.pickups.timers.gas = 25.0
        r.raiders.plan = [{"at": r.prog + r.mi_per_sec * 40.0, "kind": "bike"}]
        r.raiders.test_pack = 1
        r.director.stepped_in.connect(func(what, secs): steps.append([what, secs]))
        for i in range(30 * 45):
            if r.over != "": break
            r._ai_drive()
            await t.get_tree().process_frame
            if steps.size() > 0 and String(steps[-1][0]) == "raider" and r.raiders.seen.size() > 0: break
        if r.raiders.seen.size() + r.raiders.plan.size() != 1: return "one raider was planned, %d came and %d wait" % [r.raiders.seen.size(), r.raiders.plan.size()]
    if steps.is_empty(): return "it did not step in once in six quiet drives"
    if steps.any(func(s): return float(s[1]) < float(Game.CFG.director.least)): return "it stepped in after %s quiet seconds" % str(steps)
    print("TRIP director drives: stepped in %d times in six drives with a quiet start (%s)" % [steps.size(), ", ".join(steps.map(func(s): return s[0]))])
    return ""

# ---------- the log: only where the phone test is
func _log() -> String:
    var has: bool = t.main.has_node("PhoneTest")
    var path := "user://perf/log-runs.txt"
    if not has and FileAccess.file_exists(path): DirAccess.remove_absolute(path)
    for f in DirAccess.get_files_at("res://scripts"):
        if f.ends_with(".gd") and not f.begins_with("trip_test") and FileAccess.get_file_as_string("res://scripts".path_join(f)).contains("log-runs"): return "%s in the game writes the log of runs" % f
    if not has:
        var r: Node = await _road()
        r.prog = r.miles - r.mi_per_sec * 0.5
        r.over = "gas"
        await t._frames(5)
        r._summary()
        await t._frames(3)
        if FileAccess.file_exists(path): return "the normal game wrote a log of the run"
    if not ResourceLoader.exists("res://phone_test/run_log.gd"): return ""      # (a pack of the normal game does not even have it)
    var phone: Node = null
    if not has:
        t.main.go("garage")
        await t._frames(2)
        phone = load("res://phone_test/phone_test.gd").new()
        t.main.add_child(phone)
    var runs0 := FileAccess.get_file_as_string(path).split("\n\n", false).size() if FileAccess.file_exists(path) else 0
    for how in ["gas", "wreck"]:
        var r: Node = await _road()
        await t._frames(10)
        r._hurt(20.0, "ram_big", 0.0)
        r.director.quiet = 12.0
        r.kills += 1
        r.director.struck = true
        if how == "wreck":      # (a launcher on the car, and a pack: the log says how the phone did meanwhile)
            for slot in ["rocket", "rack"]: Game.state.fit[slot] = 1
            r.packs.form(200.0, 12)
            await t._frames(12)
        await t._frames(3)
        if how == "wreck": Game.state.health = 0.01
        if how == "wreck": r._hurt(5.0, "gunfire", 1.0)
        else: Game.state.gas = 0.0
        await t._frames(6)
        if r.over != how: return "the run did not end with %s" % how
        t.main.go("garage")
        await t._frames(3)
    var text := FileAccess.get_file_as_string(path)
    var runs := text.split("\n\n", false)
    if runs.size() != runs0 + 2: return "%d runs in the log after two" % (runs.size() - runs0)
    for want in ["out of gas", "ram_big", "Flagstaff to Albuquerque", "last town", "longest 12"]: if not runs[-2].contains(want): return "the log does not say %s:\n%s" % [want, runs[-2]]
    if not runs[-1].contains("wrecked") or not runs[-1].contains("last hit: gunfire"): return "the log does not say why the car was lost:\n%s" % runs[-1]
    if not runs[-2].contains("rockets: no launcher") or not runs[-1].contains("1 packs met with 12 in them") or not runs[-1].contains("While one was out"): return "the log does not say how a pack went:\n%s" % runs[-1]
    if not "log-runs.txt".match("log-*"): return "the Mac does not fetch it"
    if phone:
        for i in range(20): FileAccess.open("user://perf/log-9%02d.csv" % i, FileAccess.WRITE).store_string("x")
        phone._tidy()
        if not FileAccess.file_exists(path): return "the oldest logs take the log of runs with them"
        phone.queue_free()
        await t._frames(3)
    print("TRIP run log: the normal game writes none; the test app says how each run went: %s" % runs[-1].replace("\n", " |"))
    return ""

# ---------- Save the load
func _save() -> String:
    var mode: String = Store.mode
    var cap: float = Game.CFG.store.save_load.cond
    var tried := 0
    var back := 0
    for to in ["AMA", "ABQ", "DEN"]:
        for share in [0.02, 0.3, 0.55, 0.8, 0.98]:
            for board in [[t._spots()[0], 90.0, 45.0], [t._spots()[0], 30.0, 12.0]]:
                Game.new_game("FLG")
                t._open_gates()
                Game.state.cash = 1000.0
                Game.pending_run = Game.route("FLG", to)
                var a: Dictionary = t._test_job(board[0], to)
                a.cond = board[1]
                var p: Dictionary = t._test_job(t._spots()[1], to)
                p.merge({"id": 990011, "person": "helpless", "cond": board[2]}, true)
                Game.state.cargo = [a, p]
                Game.state.board = []
                var driven: float = Game.pending_run.miles * share
                var day: float = Game.state.day
                var sum: Dictionary = Game.finish_run("wreck", {"driven": driven, "lost": [{"name": "Eggs", "why": "destroyed on the road"}]})
                if not Game.state.cargo.is_empty() or sum.lost.size() != 3: return "without the ad a wreck does not lose everything"
                var closest: String = Game.state.at
                var cash: float = Game.state.cash
                var hp: float = Game.state.health
                Game.load_game()      # closing the game on the wreck screen counts as no
                if not Game.state.cargo.is_empty() or Game.state.at != closest: return "closing the game on the wreck screen saves the load"
                Store.mode = "off"
                if SaveLoad.offered(sum): return "offered with the store off"
                Store.mode = "mock"
                Store.in_run = false
                for bought in [false, true]:
                    Game.state.settings["no_ads"] = bought
                    if not SaveLoad.offered(sum): return "not offered%s" % (" to someone who bought Remove ads" if bought else "")
                if absf(SaveLoad.pay(sum) - float(a.pay) - float(p.pay)) > 0.5: return "the wrong pay on the button"
                if not SaveLoad.take(sum): return "the load was not saved"
                tried += 1
                var stops: Array = Game.route_depots(Game.pending_run)
                var at: float = INF
                for s in stops: if s.town == Game.state.at: at = float(s.at)
                if at > driven + 0.01: return "a saved load went forward: %s, %d miles into the trip, wrecked at %d" % [Game.state.at, int(at), int(driven)]
                if Game.state.at != Game.last_depot(Game.pending_run, driven).town: return "the load went to %s, not to the last depot passed" % Game.state.at
                if closest != Game.state.at: back += 1
                if Game.state.cargo.size() != 2: return "%d of 2 loads came back" % Game.state.cargo.size()
                for i in range(2):
                    if absf(float(Game.state.cargo[i].cond) - minf(cap, board[1 + i])) > 0.01: return "a load at %d%% came back at %d%%" % [int(board[1 + i]), int(Game.state.cargo[i].cond)]
                if Game.cond_share({"cond": cap}) >= 1.0: return "a saved load pays in full"
                if float(Game.state.cash) != cash or float(Game.state.health) != hp or float(Game.state.day) != day + 0.5: return "saving the load changed the fee, the damage or the day"
                if sum.lost.size() != 1 or sum.lost[0].name != "Eggs": return "what broke before the wreck came back too"
                if SaveLoad.offered(sum) or SaveLoad.take(sum) or Game.state.cargo.size() != 2: return "one wreck saves the load twice"
                if Game.state.board.is_empty(): return "no jobs where the car was towed"
                var flat := func(): return str([Game.state.at, Game.state.trip, Game.state.cargo.map(func(j): return [String(j.name), String(j.dest), float(j.cond), float(j.pay)])])
                var now: String = flat.call()
                Game.load_game()
                if flat.call() != now: return "a saved load is not in the save"
                if Game.plan_drive(String(Game.drops()[0].town)).is_empty(): return "no way on with the saved load"
    if back == 0: return "no wreck in the test was towed forward, so the test shows nothing"
    # nothing to save, nothing offered
    for kind in ["wreck", "gas", "arrive", "quit"]:
        Game.new_game("FLG")
        t._open_gates()
        Game.pending_run = Game.route("FLG", "ABQ")
        if kind != "wreck": Game.state.cargo = [t._test_job("trunk", "PHX")]
        if SaveLoad.offered(Game.finish_run(kind, {"driven": 50.0})): return "offered after %s with nothing lost" % kind
    # after losing to a boss: back on this side of him, and his road stays shut
    Game.new_game("FLG")
    var bosses := 0
    if Game.CFG.boss.gates:
        for region in Game.regions.guarded():
            Game.new_game("FLG")
            Game.state.stats.miles = 2000.0
            var trip: Dictionary = BossBot.stage(region)
            Game.pending_run = trip
            Game.state.cargo = [t._test_job("trunk", Game.state.at)]
            var sum: Dictionary = Game.finish_run("wreck", {"driven": float(trip.gate.at) + 1.0})
            if not SaveLoad.take(sum): return "nothing saved after losing to the boss of %s" % region
            if Game.regions.of_town(Game.state.at).id == region: return "the load was towed past the boss of %s" % region
            if not Game.held(region): return "saving the load opened %s" % region
            bosses += 1
    # an older save loads as before: there is no new field in it
    Game.save_game()
    if FileAccess.get_file_as_string(Game.SAVE_PATH).contains("aboard"): return "the wreck's load is written into the save"
    Store.mode = mode
    print("TRIP save the load: %d wrecks, %d of them towed to a depot ahead without it; with it always back to the last one passed, at %d%% at most, once, never by closing the game; also after losing to %d bosses" % [tried, back, int(cap), bosses])
    return ""

# The button for it on the wreck screen, pressed as a player would: only after a wreck with a load on board, the store on and an ad ready; the only ad
# there; Service stays the big one; the board says what came back and where the car is.
func _button() -> String:
    var mode: String = Store.mode
    var seconds: float = Game.CFG.store.mock_seconds
    Game.CFG.store.mock_seconds = 0.2
    var error: String = await _button_ways()
    Store.mode = mode
    Game.CFG.store.mock_seconds = seconds
    if error == "": print("TRIP save the load, the button: one to three loads, on a phone's screen; asleep until the total has counted up, one ad, never beside the bigger take, none with the store off, no ad ready or nothing on board")
    return error

func _button_ways() -> String:
    var rows := {}
    for case in [["off", "wreck", 1, false], ["mock", "wreck", 1, false], ["mock", "wreck", 3, true], ["mock", "wreck", 3, true, 3], ["mock", "wreck", 3, true, 5], ["mock", "wreck", 0, false], ["mock", "gas", 1, false], ["mock", "arrive", 1, false], ["busy", "wreck", 2, false]]:
        var n: int = mini(case[2], t._spots().size())
        var what := "%s with %d loads, store %s" % [case[1], n, case[0]]
        Store.mode = "off" if case[0] == "off" else "mock"
        Game.new_game("FLG")
        t._open_gates()
        Game.state.cash = 900.0
        Game.state.settings["no_ads"] = bool(case[3])
        var all: Array = t._spots().map(func(s): return t._test_job(s, "AMA"))
        for i in range(all.size()): all[i].merge({"id": 990020 + i, "name": ["Medicine crate", "Night nurse", "Lumber"][i], "cond": [90.0, 30.0, 100.0][i]}, true)
        Game.state.cargo = all.slice(0, n)
        Store.showing = case[0] == "busy"      # no ad to be had
        var s: RunSummary = await _over(String(case[1]), case[4] if case.size() > 4 else 1)
        var b := _find(s, "Save the load")
        var take := _find(s, "your take")
        if take == null: take = _find(s, "x1.")
        if case[0] == "mock" and case[1] == "wreck" and n > 0:
            if b == null: return "%s: no button" % what
            if not b.disabled: return "%s: it can be pressed before the total has counted up" % what
            if take != null: return "%s: two ad buttons on one screen" % what
            await t._frames(60)
            if b.disabled or b.modulate.a < 0.9: return "%s: it never wakes up" % what
            if _find(s, "Service") == null or _find(s, "Service").custom_minimum_size.y <= b.custom_minimum_size.y: return "%s: Service is not the big one" % what
            if s.frame.rail.get_global_rect().end.y > s.get_viewport_rect().size.y + 1.0: return "%s, %d events: the tabs are pushed off the screen by %d" % [what, case[4] if case.size() > 4 else 1, int(s.frame.rail.get_global_rect().end.y - s.get_viewport_rect().size.y)]
            rows["beside" if b.get_parent() == s.below else ("no tag" if is_instance_valid(s.extras) and not s.extras.visible else "own row")] = true
            var bad: String = t._menu_ok("save the load", s.frame.sheet, Rect2(0, 0, 390, 200))
            if bad != "": return bad
            if t._small_text(s) != "": return "too small to read: " + t._small_text(s)
            var closest: String = Game.state.at
            var cash: float = Game.state.cash
            var ads: int = Store.shown.rewarded
            b.pressed.emit()
            if not Game.state.cargo.is_empty(): return "%s: the load is back before the ad was watched" % what
            await t.get_tree().create_timer(0.6).timeout
            Store.card.get_child(0).get_child(0).get_child(0).get_child(2).pressed.emit()
            await t._frames(4)
            if Store.shown.rewarded != ads + 1: return "%s: %d ads" % [what, Store.shown.rewarded - ads]
            if Game.state.cargo.size() != n or float(Game.state.cash) != cash: return "%s: %d came back, cash %+.0f" % [what, Game.state.cargo.size(), float(Game.state.cash) - cash]
            if Game.state.at != "FLG" or closest == "FLG": return "%s: towed from %s to %s" % [what, closest, Game.state.at]
            if _find(s, "Save the load") != null or _find(s, "your take") != null or _find(s, "x1.") != null: return "%s: another ad after it" % what
            var words: String = " ".join(_says(s.list))
            if not words.contains(String(Game.towns.FLG.name)) or words.contains("lost") or words.count("saved") != n: return "%s: the board says %s" % [what, words]
            bad = t._menu_ok("the load saved", s.frame.sheet, Rect2(0, 0, 390, 200))
            if bad != "": return bad
            _find(s, "Drive on").pressed.emit()
            await t._frames(4)
            if t.main.screen != "map": return "%s: no way on from there" % what
        else:
            await t._frames(60)
            if b != null and not b.disabled or _find(s, "Save the load") != null: return "%s: offered" % what
            if case[0] == "mock" and case[1] == "wreck" and take == null: return "%s: the bigger take is gone as well" % what
        Store.showing = false
    if not rows.has("own row"): return "the button never has a row of its own (%s)" % str(rows.keys())
    print("TRIP save the load, where the button stands: ", ", ".join(rows.keys()))
    return ""

func _over(kind: String, events := 1) -> RunSummary:
    var r: Dictionary = Game.plan_drive("AMA").run      # (by way of Albuquerque, which is the closest depot by then)
    r.gas_paid = 0.0
    Game.pending_run = r
    t.main.go("run")
    await t._frames(3)
    var run: Node = t.main.current
    _clear(run)
    run.prog = 300.0
    if kind == "arrive": run.prog = run.miles
    run.over = kind
    run.events = ["Wrecked a rammer: +$160", "Won the street race: +$80", "Wrecked a raider bike: +$40", "Paint can: Taxi yellow (2 of 3)", "Blew a hole in a roadblock"].slice(0, events)
    Game.state.cash = float(Game.state.cash) + 160.0
    run._summary()
    await t._frames(2)
    for c in run.hud.mid.get_parent().get_children():
        if c is RunSummary: return c
    return null

func _find(n: Node, text: String) -> Button:
    for b in t._all_buttons(n, []):
        if (b.text + " " + b.accessibility_name).to_lower().contains(text.to_lower()): return b
    return null

func _says(n: Node) -> Array:
    var out := []
    if n is Label: out.append(n.text)
    for c in n.get_children(): out.append_array(_says(c))
    return out
