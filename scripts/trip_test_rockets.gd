extends RefCounted
# The trip test's checks of the rockets, of what blows up, and of the packs of zombies (note N57).
#   -- --trip-test --only=rockets      or one of them:  --only=rockets_shop  _save  _button  _flight  _blast  _wrecks  _seats  _crate  _bodies  _packs  _events  _ready

const NAMES := ["shop", "save", "button", "flight", "blast", "wrecks", "seats", "crate", "bodies", "packs", "events", "ready"]

var t: Node

func _init(test: Node) -> void: t = test

func run(one := "") -> String:
    var before: Dictionary = Game.state.duplicate(true)
    for check in NAMES:
        if one != "" and one != check: continue
        Game.new_game("FLG")      # the same new car every time, whatever the checks before this one left
        Game.state.settings = before.settings.duplicate(true)
        t._open_gates()
        var error: String = await call("_" + check)
        Quality.level = 0
        Game.state = before.duplicate(true)
        t._open_gates()
        if error != "": return "rockets, %s: %s" % [check, error]
    Game.save_game()
    t.main.go("garage")
    await t._frames(3)
    return ""

func _kit(launcher: int, head := 0, rack := 3, left := -1) -> void:
    for q in [["rocket", launcher], ["warhead", head], ["rack", rack]]:
        Game.state.owned[q[0]] = range(int(q[1]) + 1)
        Game.state.fit[q[0]] = int(q[1])
    Game.state.rockets = Game.rack() if left < 0 else left

# A run at full speed on an empty road, a third of the way in, with nothing planned, and with this launcher on the car.
func _road(launcher := 1, head := 0, from := "FLG", to := "ABQ") -> Node:
    Game.state.at = from
    Game.state.cargo = []
    Game.state.runs = 50
    Game.state.health = Game.max_health()
    Game.state.gas = Game.tank_gal()
    Game.state.ammo = Game.ammo_max()
    Game.state.settings.hints = false
    _kit(launcher, head)
    Game.pending_run = Game.route(from, to)
    t.main.go("run")
    await t._frames(3)
    var r: Node = t.main.current
    r.director.C = Game.CFG.director.duplicate(true)      # (nobody it brings forward: only who a check puts there)
    r.director.C.on = false
    _clear(r)
    r.speed = Game.top_speed()
    r.prog = r.miles * 0.33
    for x in [r.scenery, r.signs, r.ramps, r.depots, r.exits]: x.jump()
    return r

func _clear(r: Node) -> void:
    r.zs.clear()
    r.rockets.fires.clear()
    r.race.at_miles = -1.0
    r.roadblock.at_miles = -1.0
    r.packs.at_miles = -1.0
    r.raiders.plan.clear()
    r.hazards.clear()
    r.spawn_small = 1e9
    r.spawn_big = 1e9
    for k in r.pickups.timers: r.pickups.timers[k] = 1e9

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
    r.rockets.load_t = 0.0
    Game.state.rockets = Game.rack()
    Game.state.health = Game.max_health()
    Game.state.gas = Game.tank_gal()

func _hold_fire(r: Node, on: bool) -> void:      # nobody shoots by himself: a man on his feet with a rifle gets whoever hangs on the car within half a second, and the driver does on his side
    if r.guns.partner: r.cool = 999.0 if on else 0.0
    r.guns.hand_t = 999.0 if on else 0.5

func _stand(r: Node, x: float, z: float, big := false) -> Dictionary:      # one zombie that stands there
    r._spawn(big, "W", x, z)
    return r.zs[-1]

func _until_off(r: Node, most := 90) -> bool:      # until the shot that is in the air has gone off
    for i in range(most):
        await t._frames(1)
        if r.rockets.flights.is_empty(): return true
    return false

# ---------- what is on sale, in what order, and what Service makes of it
func _shop() -> String:
    var all := 0
    var dear := 0.0
    for slot in Game.slots(): all += Game.CFG.slots[slot].parts.size() - 1
    for slot in ["rocket", "warhead", "rack"]: for p in Game.CFG.slots[slot].parts: dear += float(p.cost)
    if Game.state.car == Cars.FIRST and all != 58 or dear != 13100.0: return "%d upgrades, and those for the rockets cost %d" % [all, int(dear)]
    var few := roundi(2 * float(Game.car().share.rockets))      # what this car's first rack holds, and the next one
    var more := roundi(4 * float(Game.car().share.rockets))
    Game.state.cash = 99999.0
    if Depot.rows().size() != 3 or Game.rack() != 0: return "Service has a row for rockets without a launcher"
    for slot in ["warhead", "rack"]:
        if Game.part_state(slot, 1) != "locked" or Game.buy_part(slot, 1): return "a %s can be bought without a launcher" % slot
    Savings.toggle({"slot": "warhead", "i": 2})      # saving up for something that goes into a launcher counts the launcher, and leads to it
    if Savings.cost(Savings.pin()) != 300.0 + 1000.0 + 320.0 or Savings.opens().slot != "rocket" or Savings.afford(5000.0).slot != "rocket": return "saving for a warhead forgets the launcher (%s)" % str(Savings.opens())
    Savings.toggle({"slot": "warhead", "i": 2})
    if not Game.buy_part("rocket", 1) or Game.rockets_left() != few: return "a new launcher comes with %d shots" % Game.rockets_left()
    if Game.part_state("warhead", 1) != "buy" or Game.part_state("rack", 1) != "buy" or Game.part_state("rocket", 3) != "locked": return "a launcher opens the wrong parts"
    Game.state.rockets = 0
    if not Game.buy_part("rack", 1) or Game.rockets_left() != more: return "a new rack comes with %d shots" % Game.rockets_left()
    # the row in Service: what it costs, bought in part, free for an ad once a visit, and never a reason to worry
    Game.state.rockets = 1
    var row: Dictionary = Depot.rows()[-1]
    if row.id != "rockets" or row.cost != (more - 1.0) * Game.shot_price() or absf(row.share - 1.0 / more) > 0.001: return "Service's row for rockets says %s" % str(row)
    Game.state.cash = 2.5 * Game.shot_price()
    Depot.fill("rockets")
    if Game.rockets_left() != 3 or absf(float(Game.state.cash) - 0.5 * Game.shot_price()) > 0.01: return "with cash for two shots %d are in the rack" % Game.rockets_left()
    Game.state.rockets = 0
    Game.state.health = Game.max_health()
    Game.state.gas = Game.tank_gal()
    Game.state.ammo = Game.ammo_max()
    if ScreenFrame.needs_service() or not Depot.rough().is_empty(): return "an empty rack makes the game worry"
    Game.state.free_used = []
    Depot.fill_free("rockets")
    if Game.rockets_left() != more or not Game.state.free_used.has("rockets"): return "the free fill gives %d shots" % Game.rockets_left()
    # a smaller rack leaves the others in the garage, and they are still there when the larger one goes back on
    Game.fit_part("rack", 0)
    if Game.rockets_left() != few or Depot.rows()[-1].cost != 0.0: return "the small rack holds %d" % Game.rockets_left()
    Game.fit_part("rack", 1)
    if Game.rockets_left() != more: return "swapping racks loses rockets"
    # the price of a shot: what the part says at an average depot, more where ammo is dear
    var prices := {}
    for id in Game.towns:
        if Game.towns[id].depot:
            Game.state.at = id
            prices[Game.shot_price()] = true
    if prices.keys().min() < 5.0 or prices.keys().max() > 20.0: return "a shot costs %s" % str(prices.keys())
    Game.state.at = "FLG"
    # without one, the pages of what goes into it lead to the launchers
    _kit(0, 0, 0)
    t.main.go("garage", {"tab": "custom"})
    await t._frames(3)
    t.main.current._pick("rockets")
    for slot in ["warhead", "rack"]:
        t.main.current.sub["rockets"] = slot
        t.main.current.refresh()
        await t._frames(2)
        if not t._press("See the launchers") or t.main.current._open_slot("rockets") != "rocket": return "the page of the %s does not lead to the launchers" % slot
        await t._frames(2)
    # every page of it, in a new player's garage and in a finished one
    for owned in [0, 4]:
        _kit(owned, 0 if owned == 0 else 3, 0 if owned == 0 else 3)
        t.main.go("garage", {"tab": "custom"})
        await t._frames(3)
        var g: Node = t.main.current
        g._pick("rockets")
        for slot in ["rocket", "warhead", "rack"]:
            g.sub["rockets"] = slot
            for i in range(Game.CFG.slots[slot].parts.size()):
                g.choice[slot] = i
                g.refresh()
                await t._frames(1)
                if GarageParts.changes(slot, i).size() > 2: return "too many lines for %s %d" % [slot, i]
                if GarageParts.picture(slot, i) == null and GarageParts.number(slot, i)[1] == "" and i > 0: return "%s %d has neither a picture nor a number on its tag" % [slot, i]
    print("TRIP rockets: ten upgrades for $13,100, warheads and racks wait for a launcher, both come loaded; Service sells shots for $%d to $%d and never frets about them" % [int(prices.keys().min()), int(prices.keys().max())])
    return ""

# ---------- saves from before there were rockets, and broken ones
func _save() -> String:
    var old: Dictionary = Game.state.duplicate(true)
    old.erase("rockets")
    for slot in ["rocket", "warhead", "rack"]:
        old.owned.erase(slot)
        old.fit.erase(slot)
    old.cash = 1234.0
    var back: Dictionary = Game._repaired(old)
    if back.rockets != 0 or back.fit.rocket != 0 or back.owned.rack != [0] or back.cash != 1234.0: return "a save from before the rockets comes back with %s" % str([back.rockets, back.fit.rocket, back.owned.rack])
    Game.state = back
    t.main.go("garage", {"tab": "custom"})
    await t._frames(3)
    if not t.main.current.pins.has("rockets"): return "that save has no Rockets in Customize"
    Game.pending_run = Game.route("FLG", "ABQ")
    t.main.go("run")
    await t._frames(10)
    var r: Node = t.main.current
    if r.rockets.has() or r.rockets.ribbon != null or r.packs.due() >= 0.0: return "a car without a launcher has rockets or meets a pack"
    for bad in [-3, 99, 4.0]:      # (JSON knows only one kind of number)
        _kit(2, 0, 1, 0)
        Game.state.rockets = bad
        if Game.rockets_left() < 0 or Game.rockets_left() > roundi(4 * float(Game.car().share.rockets)): return "a save with %s rockets has %d" % [str(bad), Game.rockets_left()]
    _kit(3, 1, 2)
    Game.save_game()
    Game.state.rockets = 0
    if not Game.load_game() or Game.rockets_left() != roundi(6 * float(Game.car().share.rockets)) or Game.fitted("rocket") != 3: return "the save forgets the rockets"
    print("TRIP rockets: a save from before them loads with none, and one with them keeps what is in the rack")
    return ""

# ---------- the button: a place of its own on every screen, a touch counts a little inside it, and what it does
func _button() -> String:
    var r: Node = await _road(1)
    var hud: RunHud = r.hud_ctl
    var keep: Vector2 = hud.size
    var smallest := INF
    for screen in [Vector2(390, 844), Vector2(375, 667), Vector2(390, 693), Vector2(430, 932), Vector2(633, 844), Vector2(844, 1125)]:
        for launcher in [0, 1]:
            _kit(launcher)
            hud.size = screen
            var fire := hud._c_fire()
            var seen := hud.rocket.shape(0.0)
            var hits := {}
            for y in range(int(fire.y) - 160, int(fire.y) + 60, 2):
                for x in range(0, 180, 2):
                    var w := hud.widget_at(Vector2(x, y))
                    hits[w] = int(hits.get(w, 0)) + 4
                    if w == "rocket" and not Geometry2D.is_point_in_polygon(Vector2(x, y), seen): return "a touch beside the button counts (%d, %d)" % [x, y]
                    if w == "rocket" and Vector2(x, y).distance_to(fire) < 48.0: return "it takes a touch from FIRE"
            for w in ["rocket", "fire", "nos", "swap", "wheel"]: if int(hits.get(w, 0)) < 900: return "%s has %d square pixels on a %s screen" % [w, int(hits.get(w, 0)), str(screen)]
            var middle: Vector2 = hud.rocket.middle()
            for q in seen:
                var rim: Vector2 = q.move_toward(middle, 1.5)      # (nobody fires one by touching its rim: Billy asked for that)
                if Geometry2D.is_point_in_polygon(rim, seen) and hud.widget_at(rim) == "rocket": return "a touch on its rim counts (%s)" % str(rim)
                if q.x < 4.0 or q.y > screen.y or q.distance_to(hud._c_nos()) < 33.0 or q.distance_to(hud._c_swap()) < 28.0 or q.distance_to(fire) < 42.0: return "it touches something at %s on a %s screen" % [str(q), str(screen)]
            smallest = minf(smallest, float(hits.rocket))
    hud.size = keep
    # what a tap does
    _kit(1, 0, 0, 2)
    var spot: Vector2 = hud.get_viewport().get_screen_transform() * hud.get_global_transform_with_canvas() * hud.rocket.middle()
    var tap := func() -> void:
        t._touch(0, spot, true)
        await t._frames(2)
        t._touch(0, spot, false)
        await t._frames(2)
    await tap.call()
    if r.rockets.log.fired != 1 or Game.rockets_left() != 1: return "a tap on the button fires %d" % r.rockets.log.fired
    await tap.call()
    if r.rockets.log.fired != 1: return "it fires again while it reloads"
    r.rockets.load_t = 0.0
    await tap.call()
    r.rockets.load_t = 0.0
    await tap.call()
    if r.rockets.log.fired != 2 or not r.hud.msg.text.contains("NO ROCKETS LEFT"): return "out of rockets it says \"%s\"" % r.hud.msg.text
    Game.state.rockets = 2
    r.race.state = "racing"
    if r.rockets.fire() or not r.rockets.locked(): return "it fires in a street race"
    r.race.state = "idle"
    _kit(0)
    await t._frames(2)
    r.hud.msg.clear()
    await tap.call()
    if r.rockets.log.fired != 2 or not r.hud.msg.text.contains("NO ROCKETS FITTED"): return "the empty socket says \"%s\"" % r.hud.msg.text
    # every look of it can be drawn, and none is worked out twice
    for launcher in range(5):
        for left in [0, 1, 8]:
            _kit(launcher, 0, 3, left)
            for wait in [0.0, 3.3]:
                r.rockets.load_t = wait
                await t._frames(2)
                if hud.rocket.kept.is_empty() or launcher > 0 and not hud.rocket.kept.keys().any(func(k): return k is Array and k[0] is int and k[0] == launcher and k[1] == Game.rockets_left()): return "launcher %d with %d shots is not drawn" % [launcher, left]
    if hud.rocket.kept.size() > 160: return "%d pictures of the button are kept" % hud.rocket.kept.size()
    print("TRIP rockets: the button keeps clear of FIRE, NOS, the seat swap and the edge on six screens, takes a touch only inside itself (%d square pixels at the least), and says why it does not fire" % int(smallest))
    return ""

# ---------- how it flies and where it goes off, at any frame rate
func _flight() -> String:
    var r: Node = await _road(1)
    var ends := {}
    for launcher in [1, 2, 3, 4]:
        for lane in [0, 3]:
            _clear(r)
            _kit(launcher)
            _at_wheel(r, lane)
            r.rockets.fire()
            if r.rockets.flights.size() != int(Game.part("rocket").tubes): return "launcher %d throws %d" % [launcher, r.rockets.flights.size()]
            var out: Array = r.rockets.flights.map(func(f): return absf(f.x - r.car_x))
            if launcher in [1, 3] and r.rockets.flights[0].to != r.car_x: return "a single one does not fly down the middle"
            if out.max() > 0.2: return "a rocket starts %.2f m beside its tube" % out.max()
            var far := 0.0
            var aside := 0.0
            for i in range(90):
                await t._frames(1)
                for f in r.rockets.flights:
                    far = maxf(far, -f.z)
                    aside = maxf(aside, absf(f.x - r.car_x))
                if r.rockets.flights.is_empty(): break
            if far < 78.0 or far > 88.0: return "a rocket with nothing in its way flies %.0f m" % far
            if absf(aside - float(Game.part("rocket").apart) * 0.5) > 0.2: return "launcher %d spreads %.1f m" % [launcher, aside]
            if Game.state.health < Game.max_health(): return "it hurts its own car"
    # one alone, dead ahead: a pair never goes by on both sides of it
    for launcher in [1, 2, 3, 4]:
        _clear(r)
        _kit(launcher)
        _at_wheel(r, 1)
        _stand(r, r.car_x, -45.0)
        var had: int = r.rockets.log.killed
        r.rockets.fire()
        await _until_off(r)
        if r.rockets.log.killed != had + 1: return "launcher %d misses one who stands right in front of the car" % launcher
    # into a pack, at 20, 60 and 120 frames a second: the same place, and it never misses what is in its lane
    r.set_process(false)
    for step in [20.0, 60.0, 120.0]:
        for z0 in [-14.0, -30.0, -60.0]:
            _clear(r)
            _kit(1)
            _at_wheel(r, 1)
            for i in range(5): _stand(r, r.car_x + 0.3 * (i - 2), z0 - i)
            r.rockets.fire()
            var at := INF
            for i in range(int(3.0 * step)):
                r._process(1.0 / step)
                if r.rockets.log.blasts > 0 and at == INF and r.rockets.flights.is_empty(): at = r.blast.marks[posmod(r.blast.next_mark - 1, r.blast.marks.size())].p.z
                if at < INF: break
            if at == INF: return "at %d frames a second a rocket does not go off" % int(step)
            if r.zs.any(func(z): return z.st != "dead"): return "at %d frames a second a pack %d m off lives through it: it goes off at %.1f, they are at %s" % [int(step), int(-z0), at, str(r.zs.map(func(z): return [z.st, snappedf(z.x, 0.1), snappedf(z.z, 0.1), snappedf(z.hp, 0.1)]))]
            ends["%d" % int(-z0)] = ends.get("%d" % int(-z0), []) + [at]
            await t._frames(1)
    r.set_process(true)
    for k in ends: if absf(ends[k].max() - ends[k].min()) > 3.6: return "a pack %s m off is hit at %s, depending on the frame rate" % [k, str(ends[k])]
    # nothing right in front of the car sets it off
    _clear(r)
    _at_wheel(r, 1)
    _stand(r, r.car_x, -5.0)
    r.rockets.fire()
    await t._frames(4)
    if r.rockets.flights.is_empty(): return "it goes off right in front of the car"
    print("TRIP rockets: all four launchers fly down the lane and 85 m far, the pair 3.7 m apart; into a pack at 14, 30 and 60 m they go off at the same place at 20, 60 and 120 frames a second")
    return ""

# ---------- what a blast does to whom
func _blast() -> String:
    var r: Node = await _road(1)
    var told := []
    for launcher in [1, 2, 3, 4]:
        for head in [0, 3]:
            _clear(r)
            _kit(launcher, head)
            _at_wheel(r, 1)
            var reach := Game.blast()
            var inside := []
            var outside := []
            var apart := float(Game.part("rocket").apart) * 0.5
            for i in range(24):      # a ring of them well inside its reach, and another well outside. Who stands in the lane, in front of them, sets it off
                var a := TAU * i / 24.0
                inside.append(_stand(r, r.car_x + cos(a) * reach * 0.7, -50.0 - reach * 0.4 + sin(a) * reach * 0.35))
                if absf(cos(a)) * (reach + apart + 4.0) > apart + 2.0: outside.append(_stand(r, r.car_x + cos(a) * (reach + apart + 4.0), -50.0 - reach * 0.4 + sin(a) * (reach + 4.0)))
            var first := _stand(r, r.car_x - apart, -50.0 + reach * 0.05)
            r.hud.msg.clear()
            var noted: int = r.events.size()
            if apart > 0.0: _stand(r, r.car_x + apart, -50.0 + reach * 0.05)
            r.rockets.fire()
            if not await _until_off(r): return "it never goes off"
            var left: int = inside.filter(func(z): return z.st != "dead").size()
            var more: int = outside.filter(func(z): return z.st == "dead").size()
            if left > 2 or first.st != "dead": return "launcher %d, warhead %d: %d of 24 inside its reach (%.1f m) live. It went off at %s, they are at %s" % [launcher, head, left, reach, str(r.blast.marks[posmod(r.blast.next_mark - 1, r.blast.marks.size())].p), str(inside.map(func(z): return [z.st, snappedf(z.x, 0.1), snappedf(z.z, 0.1)]))]
            if more > 2: return "launcher %d, warhead %d: %d of %d outside its reach (%.1f m) die" % [launcher, head, more, outside.size(), reach]
            if r.hud.msg.text != "" or r.events.size() > noted: return "a shot is talked about (\"%s\", %s): Billy wants no counting and no cheering" % [r.hud.msg.text, str(r.events.slice(noted))]
    # a big one takes more than the smallest gives at its edge; the largest takes any
    for q in [[1, 0, false], [4, 3, true]]:
        _clear(r)
        _kit(q[0], q[1])
        _at_wheel(r, 1)
        var b := _stand(r, r.car_x + Game.blast() * 0.85, -40.0 - Game.blast() * 0.4, true)
        _stand(r, r.car_x, -40.0)
        r.rockets.fire()
        await _until_off(r)
        if (b.st == "dead") != q[2]: return "launcher %d %s a big one at the edge of its blast" % [q[0], "kills" if b.st == "dead" else "does not kill"]
    # a raider takes it once, and the men on him do not take it again
    _clear(r)
    _kit(3)
    _at_wheel(r, 1)
    r.raiders.force("bike")
    await t._frames(4)
    var bike = r.raiders.first()
    if bike == null: return "no bike to shoot at"
    for i in range(60):
        bike.x = r.car_x
        bike.z = -30.0
        await t._frames(1)
        if i == 3: r.rockets.fire()
        if bike.gone or r.rockets.log.dealt > 0.0: break
    if r.rockets.log.dealt <= 0.0: return "a rocket goes past a raider"
    # who hangs on the car: a fuel-air shell shakes them off, the others leave them be
    for head in [2, 3]:
        _clear(r)
        _kit(1, head)
        _at_wheel(r, 1)
        r._spawn(false, "L")
        var z: Dictionary = r.zs[-1]
        z.z = 0.5
        z.x = r.car_x - 1.2
        r._grab(z, Game.CFG.small, -1.0)
        z.grip = 1e9
        _hold_fire(r, true)
        _stand(r, r.car_x, -30.0)
        r.rockets.fire()
        await _until_off(r)
        _hold_fire(r, false)
        if (z.st == "dead") != (head == 3): return "warhead %d and who hangs on the car: %s" % [head, z.st]
    # the road burns after thermite: who walks into it later dies as well, and it goes out
    _clear(r)
    _kit(1, 2)
    _at_wheel(r, 1)
    _stand(r, r.car_x, -60.0)
    r.rockets.fire()
    await _until_off(r)
    if r.rockets.fires.size() != 1: return "thermite does not burn"
    var late := _stand(r, float(r.rockets.fires[0].x), float(r.rockets.fires[0].z))
    r.speed = 0.0
    for i in range(130): await t._frames(1)
    if late.st != "dead" or not r.rockets.fires.is_empty(): return "the road burns %s, and who stands in it is %s" % [str(r.rockets.fires), late.st]
    # a boss: only the part next to it
    Game.pending_run = BossBot.stage("heartland")
    _kit(4, 3)
    t.main.go("run")
    await t._frames(3)
    var gate: Node = t.main.current
    BossBot.skip_to_fight(gate, 90.0)
    for i in range(900):
        if gate.boss.state == "fight" and gate.boss.hauler and gate.zs.any(func(z): return z.has("boss") and z.z > -80.0 and z.z < -12.0): break
        Game.state.health = Game.max_health()
        Game.state.gas = Game.tank_gal()
        await t._frames(1)
    var parts: Array = gate.zs.filter(func(z): return z.has("boss"))
    if parts.is_empty(): return "no boss to shoot at"
    var spot: Dictionary = parts[0]
    gate.set_process(false)
    var had: float = gate.rockets.log.dealt
    var f := {"trail": {"pts": [], "tip": Vector3.ZERO, "on": true}, "hold": gate.rockets.pool[0].hold, "x": spot.x, "mid": spot.x, "volley": {"left": 1, "killed": 0}, "body": gate.rockets.pool[0].body, "flames": gate.rockets.pool[0].flames}
    gate.rockets._go_off(f, float(spot.z))
    if absf(gate.rockets.log.dealt - had - Game.rocket_damage()) > 0.1: return "a boss takes %.0f from one rocket of %.0f" % [gate.rockets.log.dealt - had, Game.rocket_damage()]
    print("TRIP rockets: every launcher takes who is in its reach and leaves the rest; a big one at the edge lives through the smallest; fuel-air shakes riders off, thermite burns for 3 s, a boss takes it on one part")
    return ""

# ---------- wrecks, fuel and roadblocks: after one shot down the lane the car gets through without a scratch, also with the smallest launcher
func _wrecks() -> String:
    var r: Node = await _road(1)
    var h: RunHazards = r.hazards
    var n := 0
    for launcher in [1, 2, 4]:
        for kind in h.C.kinds:
            var lanes: int = h.C.kinds[kind].lanes
            for a in ([0] if launcher != 1 else range(0, 5 - lanes)):
                _clear(r)
                _kit(launcher)
                var g := h.put({"d": 0.0, "big": true, "kind": kind, "seed": 5003 + 7 * a, "look": "red_rock"}, -75.0, {"row": range(a, a + lanes), "barrel": false, "crowd": false})
                var shut := range(4).filter(func(l): return not g.open.has(l))
                var lane: int = shut[(a + launcher) % shut.size()]
                for p in g.parts:      # (the small stuff round it costs a little: not what this is about)
                    if not p.big: p.z = 60.0
                _at_wheel(r, lane)
                await t._frames(2)
                if r.rockets.aimed.get("what", "") != "wreck" and g.parts.any(func(p): return h._in_line(p, r.car_x) and absf(p.x + (p.wide.x + p.wide.y) / 2.0 - r.car_x) < 0.8): return "no ring for a %s in lane %d (the car is at %.1f; %s)" % [kind, lane, r.car_x, str(g.parts.filter(func(p): return p.big).map(func(p): return [p.id, snappedf(p.x, 0.1), snappedf(p.z, 0.1), p.wide, p.thing.has("low")]))]
                r.rockets.fire()
                for i in range(130):
                    r.car_tx = r.LANES[lane]
                    r.car_x = r.car_tx
                    await t._frames(1)
                    if g.parts.is_empty() or g.parts.all(func(p): return p.node.position.z + p.far > 5.0 or p.hit and p.node.position.z > 3.0): break
                n += 1
                if float(Game.state.health) < Game.max_health(): return "launcher %d into a %s, lane %d (row %d): the way is not clear, it cost %.1f" % [launcher, kind, lane, a, Game.max_health() - float(Game.state.health)]
    # fuel beside where it lands goes up with it
    _clear(r)
    _kit(1)
    var pile := h.put({"d": 0.0, "big": true, "kind": "pile", "seed": 9001, "look": "red_rock"}, -70.0, {"row": [0, 1, 2], "barrel": true, "crowd": false})
    _at_wheel(r, pile.lane)
    var blown: int = h.met_with.blown
    r.rockets.fire()
    await _until_off(r)
    if h.met_with.blown != blown + 1: return "a rocket into fuel does not set it off"
    # roadblocks: the smallest opens the lane it is fired down, the largest more; the lanes that are open turn green, and it is said
    var lanes_open := {}
    for launcher in [1, 4]:
        for k in range(6):
            _clear(r)
            _kit(launcher)
            r.roadblock.C = Game.CFG.roadblock.duplicate(true)
            r.roadblock.C.fuel.chance = 1.0 if k % 3 == 2 else 0.0
            _at_wheel(r, 1)
            r.roadblock.state = "idle"
            r.roadblock.at_miles = r.prog
            for i in range(30):
                await t._frames(1)
                if r.roadblock.active(): break
            if not r.roadblock.active(): return "no roadblock to shoot at"
            var shut := range(4).filter(func(l): return not r.roadblock.open_lanes.has(l))
            var lane: int = shut[k % shut.size()]
            _at_wheel(r, lane)
            r.zs = r.zs.filter(func(z): return z.has("veh"))
            await t._frames(2)
            while r.roadblock.active() and r.roadblock.blockers[0].node.position.z < -58.0:
                r.car_x = r.LANES[lane]
                r.car_tx = r.car_x
                await t._frames(1)
            r.rockets.fire()
            await _until_off(r)
            var clear := range(4).filter(func(l): return not r.roadblock.blockers.any(func(b): return not b.hit and b.lanes.has(l)))
            if not clear.has(lane): return "launcher %d does not open lane %d of a roadblock" % [launcher, lane]
            if r.hud.msg.text.contains("BLOWN"): return "a rocket into a roadblock is talked about (%s)" % r.hud.msg.text
            if r.roadblock.strips.size() != clear.size() - r.roadblock.open_lanes.size(): return "%d lanes are open and %d are green" % [clear.size(), r.roadblock.strips.size() + r.roadblock.open_lanes.size()]
            lanes_open[launcher] = int(lanes_open.get(launcher, 0)) + clear.size()
            while r.roadblock.active():
                r.car_x = r.LANES[lane]
                r.car_tx = r.car_x
                r.zs = r.zs.filter(func(z): return z.has("veh"))
                await t._frames(1)
            if float(Game.state.health) < Game.max_health(): return "the lane a rocket opened in a roadblock costs %.1f" % (Game.max_health() - float(Game.state.health))
    if lanes_open[4] < lanes_open[1]: return "the largest launcher opens fewer lanes than the smallest"
    print("TRIP rockets: %d wrecks of %d kinds shot at with three launchers, and the car drove through without a scratch every time; the smallest opens its own lane of a roadblock (%.1f of 4 open after it), the largest %.1f" % [n, h.C.kinds.size(), lanes_open[1] / 6.0, lanes_open[4] / 6.0])
    return ""

# ---------- only you fire it, from both seats
func _seats() -> String:
    var r: Node = await _road(2)
    r._swap_seat()
    if not r.rockets.fire(): return "it does not fire from the gunner's seat"
    await _until_off(r)
    var fired: int = r.rockets.log.fired
    for mode in ["gun", "drive"]:
        r.mode = mode
        r.rockets.load_t = 0.0
        for i in range(90):
            if i % 30 == 0: for k in range(6): _stand(r, r.car_x + k - 3.0, -60.0)
            Game.state.health = Game.max_health()
            await t._frames(1)
        if r.rockets.log.fired != fired: return "your crew fires a rocket while you are in %s" % mode
    if r.rockets.ring.visible and r.mode == "gun": return "the ring shows from the gunner's seat"
    # the launcher on the car: there for every tier, gone without one, and the rockets start at its mouths
    for launcher in range(5):
        _kit(launcher)
        r.rig.apply()
        var rig: RocketRig = r.rig.get_meta("rockets")
        if rig.visible != (launcher > 0): return "launcher %d is %s on the car" % [launcher, "seen" if rig.visible else "not seen"]
        if launcher == 0: continue
        var box: AABB = rig.mesh.mesh.get_aabb()
        box.position += r.rig.car.rockets.at
        for m in RocketRig.mouths(r.rig.car, r.rig.look):
            if absf(-m.z - float(r.rig.car.rockets.tip)) > 0.001 or m.y < 0.1 or m.y > RocketRig._top(r.rig.car.rockets, Game.fitted("front")) or absf(m.x) > 0.25: return "launcher %d ends at %s" % [launcher, str(m)]
        if box.position.y < 0.09 or box.end.x > 3.0: return "launcher %d hangs to %.2f m over the road and reaches %.2f m forward" % [launcher, box.position.y, box.end.x]
    print("TRIP rockets: fired from both seats, never by the crew; all four launchers hang on the car, the lowest %d cm over the road" % 9)
    return ""

# ---------- an ammo crate holds one too
func _crate() -> String:
    var r: Node = await _road(1)
    var full := roundi(8 * float(Game.car().share.rockets))
    for q in [[1, 0, 1], [1, full - 1, full], [1, full, full], [0, 0, 0]]:
        _kit(q[0], 0, 3, q[1])
        r.hud.msg.clear()
        r.pickups._take({"kind": "ammo"})
        if Game.rockets_left() != q[2]: return "a crate makes %d out of %d" % [Game.rockets_left(), q[1]]
        if r.hud.msg.text.contains("ROCKET") != (q[2] > q[1]): return "a crate says \"%s\"" % r.hud.msg.text
    print("TRIP rockets: an ammo crate on the road holds one, if there is a launcher and room for it")
    return ""

# ---------- a hundred bodies at once: no more physics than before, none that vanishes, and gone when they are behind
func _bodies() -> String:
    var r: Node = await _road(4, 3)
    var crowd: ZombieCrowd = r.crowd
    var kit := ZombieCrowd.kit
    if kit.falls.size() != 2 or kit.falls.any(func(f): return f.blown.size() < 5 or f.drop.size() < 3): return "falls are missing"
    var rows: int = kit.poses.get_height()
    if rows >= ZombieCrowd.LIVE: return "%d rows of poses, and the ragdolls start at %d" % [rows, ZombieCrowd.LIVE]
    for b in range(2):
        for kind in kit.falls[b]:
            for f in kit.falls[b][kind]:
                if int(f.start) + int(f.frames) > rows or f.path.size() != int(f.frames): return "a fall reaches out of the picture"
                if f.path[-1].y > 0.4 or f.path[0].y < 0.6: return "a fall begins %.1f m up and ends %.1f m up" % [f.path[0].y, f.path[-1].y]
        for lv in range(4):
            var m: ArrayMesh = kit.mesh[b][lv]
            if lv > 0 and m.surface_get_array_index_len(0) >= kit.mesh[b][lv - 1].surface_get_array_index_len(0): return "level %d of a zombie is no lighter than the one before" % lv
    var most := 0
    for far in [-60.0, -20.0]:
        _clear(r)
        _at_wheel(r, 1)
        r.packs.state = "idle"
        for d in crowd.dolls: d.stop()
        crowd.flung.clear()
        r.packs.form(-far, 90)
        for i in range(14): await t._frames(1)
        var who: Array = r.packs.who.filter(func(z): return z.st != "dead")
        if who.size() < 80: return "%d of 90 are there" % who.size()
        var had: int = r.kills
        r.blown(who, Vector3(r.car_x, 0.0, r.packs.front - 5.0), 14.0)
        if r.kills - had != who.size(): return "%d die and %d count" % [who.size(), r.kills - had]
        if crowd.flung.size() + crowd.bodies() < who.size(): return "%d die and %d bodies fly" % [who.size(), crowd.flung.size() + crowd.bodies()]
        most = maxi(most, crowd.bodies())
        if crowd.bodies() > int(Game.CFG.zombies.ragdolls): return "%d limp bodies at once" % crowd.bodies()
        await t._frames(2)
        var drawn := 0
        for b in range(2): for l in range(4): drawn += crowd.mm[b][l].visible_instance_count if crowd.node_of[crowd.mm[b][l]].visible else 0
        if drawn < who.size() * 0.8: return "%d die in sight and %d are drawn" % [who.size(), drawn]
        for i in range(60):
            await t._frames(1)
            for q in crowd.flung: if q.t > 1.9 and q.t < 6.0 and q.f.path[-1].y > 0.4: return "a body stops in the air"
        for i in range(110): await t._frames(1)
        if not crowd.flung.is_empty(): return "%d bodies are still about when the car is long past" % crowd.flung.size()
    # the coarsest level is only for far off, and in a crowd the middle one reaches less far
    print("TRIP rockets: a pack of 90 goes up in one frame, at most %d of them as physics, every body is drawn and gone once passed" % most)
    return ""

# ---------- the packs: for whom, how large, where, and what else is on the road meanwhile
func _packs() -> String:
    var C: Dictionary = Game.CFG.packs
    var r: Node = await _road(1)
    var p: RunPacks = r.packs
    # how often: only with a launcher, one at most on a stretch, never in its first or last part
    var share := {}
    for launcher in [0, 1]:
        _kit(launcher)
        var n := 0
        var secs := 0.0
        for k in range(200):
            for s in r.exits.parts:
                p.state = "idle"
                p.roll(float(s.from), float(s.to))
                secs += (float(s.to) - float(s.from)) / r.mi_per_sec
                if p.at_miles < 0.0: continue
                n += 1
                var at: float = (p.at_miles - float(s.from)) / (float(s.to) - float(s.from))
                if at < float(C.at[0]) - 0.001 or at > float(C.at[1]) + 0.001: return "a pack %.0f%% into a stretch" % (at * 100.0)
        share[launcher] = n / secs * 60.0
    if share[0] > 0.0: return "a car without a launcher meets packs"
    if share[1] < 0.2 or share[1] > 0.5: return "%.2f packs a minute" % share[1]
    # how large: by launcher, and smaller on a phone that is short of breath
    var sizes := []
    for launcher in [1, 2, 3, 4]:
        for level in [0, 3, 5]:
            _clear(r)
            _kit(launcher)
            Quality.level = level
            p.state = "idle"
            p.form(150.0)
            for i in range(16): await t._frames(1)
            var want := roundi(float(C.size[launcher]) * float(C.phone[level]))
            if p.who.size() != want or not p.todo.is_empty(): return "launcher %d on picture level %d: a pack of %d, not %d" % [launcher, level, p.who.size(), want]
            if level == 0:
                sizes.append(want)
                if p.who.filter(func(z): return z.big).size() != int(C.big[launcher]): return "launcher %d: %d big ones" % [launcher, p.who.filter(func(z): return z.big).size()]
                # from edge to edge, one lane thinner, nobody inside another
                var in_lane := [0, 0, 0, 0]
                for z in p.who:
                    if absf(z.x) > 7.05: return "one of a pack stands off the road"
                    in_lane[r._nearest_lane(z.x)] += 1
                    if z.big and r._nearest_lane(z.x) == p.thin: return "a big one stands in the way through"
                if in_lane[p.thin] * 1.35 > (want - in_lane[p.thin]) / 3.0: return "launcher %d: the way through holds %s" % [launcher, str(in_lane)]
                if p.thin == r._nearest_lane(r.car_x): return "the way through is the lane the car is in"
    Quality.level = 0
    # never more on the road than there is room for
    _clear(r)
    _kit(4)
    for i in range(60): _stand(r, 12.0, -100.0 - i)
    p.state = "idle"
    p.form(150.0)
    for i in range(16): await t._frames(1)
    if r.zs.size() > int(C.room) + 1: return "%d zombies on the road" % r.zs.size()
    # nobody else comes while it is ahead; without a shot it waits, and comes when there is one
    _clear(r)
    _kit(2)
    _at_wheel(r, 1)
    Game.state.rockets = 0
    p.state = "idle"
    p.who = []
    p.todo = []
    p.at_miles = r.prog
    for i in range(20): await t._frames(1)
    if p.busy() or p.due() >= 0.0: return "a pack comes for somebody who has no rockets left"
    Game.state.rockets = 1
    r.spawn_small = 0.01
    r.spawn_big = 0.01
    for i in range(40):
        await t._frames(1)
        if p.busy(): break
    if not p.busy(): return "the pack does not come once there is a rocket"
    if not r.hud.msg.text.contains("ZOMBIE PACK AHEAD"): return "nothing is said about a pack"
    for i in range(14): await t._frames(1)
    var others := func() -> int: return r.zs.filter(func(z): return not z.has("veh") and not z in p.who).size()
    var had: int = others.call()
    for i in range(60):
        r.spawn_small = 0.001
        r.spawn_big = 0.001
        await t._frames(1)
    if not p.busy() or others.call() > had: return "%d others come while a pack is ahead" % (others.call() - had)
    r.spawn_small = 1e9
    r.spawn_big = 1e9
    for i in range(420):      # driven through, and then it is over
        Game.state.health = Game.max_health()
        await t._frames(1)
        if not p.busy(): break
    if p.busy(): return "a pack never ends"
    if p.at_miles >= 0.0: return "a second pack is due on the same stretch"
    print("TRIP rockets: packs of %s by launcher, down to %d%% on the slowest phones, %.1f a minute, only for who has a shot; one lane is thinner, nobody else comes meanwhile" % [str(sizes), int(100.0 * float(C.phone[-1])), share[1]])
    return ""

# ---------- the other events keep clear of a pack and the pack of them
func _soon(r: Node, what: String) -> void:      # it is due right now
    match what:
        "raider": r.raiders.plan = [{"kind": "bike", "at": r.prog}]
        "race":
            r.race.state = "idle"
            r.race.at_miles = r.prog
            r.race.stake = 60.0
        "roadblock":
            r.roadblock.state = "idle"
            r.roadblock.at_miles = r.prog
        "pack":
            r.packs.state = "idle"
            r.packs.at_miles = r.prog

func _on(r: Node, what: String) -> bool: return {"raider": r.raiders.busy(), "race": r.race.busy(), "roadblock": r.roadblock.active(), "pack": r.packs.busy()}[what]

func _events() -> String:
    var r: Node
    for what in ["raider", "race", "roadblock"]:
        for first in ["pack", what]:
            r = await _road(3)
            var second: String = what if first == "pack" else "pack"
            _soon(r, first)
            for i in range(4): await t._frames(1)
            if not _on(r, first): return "no %s to test with" % first
            _soon(r, second)
            for i in range(20):
                await t._frames(1)
                if _on(r, "pack") and _on(r, what): return "a %s starts during a %s" % [second, first]
    # a wreck in the road, and one that would be put down during a pack
    r = await _road(3)
    var p: RunPacks = r.packs
    r.hazards.put({"d": 0.0, "big": true, "kind": "car", "seed": 5, "look": "red_rock"}, -200.0)
    _soon(r, "pack")
    for i in range(20): await t._frames(1)
    if p.busy(): return "a pack comes while the car has a wreck ahead"
    r.hazards.clear()
    for i in range(20): await t._frames(1)
    if not p.busy(): return "no pack after the wreck was gone"
    if not r.hazards._busy({"d": r.prog * r.hazards.mpm + 400.0, "big": true}, r.prog * r.hazards.mpm): return "a wreck is put into a pack"
    # none right before a depot, none on a boss's road, none on a guided run
    r = await _road(3)
    p = r.packs
    r.prog = float(r.exits.next.from) / r.ramps.mpm - r.mi_per_sec * 6.0
    _soon(r, "pack")
    for i in range(20): await t._frames(1)
    if p.busy(): return "a pack comes right before a depot"
    Game.pending_run = BossBot.stage("heartland")
    _kit(3)
    t.main.go("run")
    await t._frames(3)
    var b: Node = t.main.current
    if b.packs.at_miles >= 0.0 and b.boss.holds(0): return "a pack is due on a boss's road"
    # the director may bring it forward like any other event, and only if it was coming
    r = await _road(3)
    if not r.director.EVENTS.has("pack"): return "the road director does not know packs"
    r.packs.at_miles = r.prog + r.mi_per_sec * 20.0
    if r.director.next_event() != "pack": return "the director's next event is \"%s\"" % r.director.next_event()
    r.packs.at_miles = -1.0
    if r.director.next_event() != "": return "the director makes one up"
    print("TRIP rockets: a pack, a raider, a race, a roadblock and a wreck never meet, none right before a depot or on a boss's road, and the director may bring one forward")
    return ""

# ---------- everything it draws was ready before it was needed, and nothing is made while the run is on
func _ready() -> String:
    var r: Node = await _road(4, 3)
    await t._frames(6)
    var made: int = r.rockets.get_child_count() + r.blast.get_child_count()
    r.packs.form(110.0)
    var missing := {}
    for i in range(240):
        r.car_tx = r.car_x
        Game.state.health = Game.max_health()
        await t._frames(1)
        if i in [50, 200]:
            r.rockets.load_t = 0.0
            r.rockets.fire()
        if i % 6 == 0: for m in RunWarm.missing(r): missing[str(m)] = true
    if not missing.is_empty(): return "not ready before it was seen: %s" % str(missing.keys().slice(0, 3))
    if r.rockets.get_child_count() + r.blast.get_child_count() != made: return "%d things were made during the run" % (r.rockets.get_child_count() + r.blast.get_child_count() - made)
    if r.rockets.log.fired < 2 or r.rockets.log.killed < 40: return "the test pack got off lightly (%s)" % str(r.rockets.log)
    if r.blast.peak > int(Game.CFG.blast.most): return "%d puffs at once" % r.blast.peak
    # fewer puffs for a phone that is short of breath
    var puffs := []
    for level in [0, 5]:
        Quality.level = level
        r.blast.puffs.clear()
        r.blast.go(Vector3(0, 0, -40), 6.0)
        puffs.append(r.blast.puffs.size())
    if puffs[1] >= puffs[0]: return "a slow phone gets %d puffs and a fast one %d" % [puffs[1], puffs[0]]
    # and it can all go off at once, on the way into a depot as well: nothing is left hanging in the air
    Quality.level = 0
    await _until_off(r)
    r.blast.puffs.clear()
    r.rockets.fires.clear()
    for i in range(12): r.blast.boom(Vector3(i - 6.0, 0, -30.0 - i), 6.0)
    if r.blast.puffs.size() > int(Game.CFG.blast.most): return "%d puffs at once" % r.blast.puffs.size()
    for i in range(60): await t._frames(1)
    if r.blast.field.visible: return "smoke is left hanging: %s" % str(r.blast.puffs.slice(0, 3))
    print("TRIP rockets: every surface was ready while loading, nothing is made during a run, at most %d puffs in the air (%d of them for a blast, %d on a slow phone)" % [int(Game.CFG.blast.most), puffs[0], puffs[1]])
    return ""
