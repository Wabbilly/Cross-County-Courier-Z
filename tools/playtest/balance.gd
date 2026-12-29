extends Node
# Plays many runs with a bot and prints one JSON line per run, for measuring balance:
#   godot --headless --fixed-fps 30 --path . res://tools/playtest/balance.tscn -- --car=stock --play=all --runs=20 --to=LAX
# car:  stock | mid | max, or a share of all upgrades (--car=0.62)        play: all | fire (shoots at small ones ahead too) | idle | noshoot | noswerve | nobrake | gunner        seed: --seed=N
# --raider=bike|technical|rammer puts that one in every run. --push=1 holds the wheel all the way forward the whole time (0.5 half way).
# --boss=heartland (any guarded region) plays the fight with its boss instead and prints a BOSS line per run: how it ended, seconds, health left.
# --career=25 plays that many runs in a row from a new game instead: takes the best paid jobs, fixes the car and its loads and fuels at depots,
# buys the cheapest next part when it can, and prints a CAREER line per run. --style=home takes only jobs that stay in the home region,
# --style=out the long haul and whatever is dropped on its way, --style=fill the best paid set that goes the same way (auto-pick once the first hours are over). --boost=1 takes the boosted take after every run, --save=1 saves the load after every wreck.
# --parts=19 gives the car the first 19 parts a career buys instead of an even half. --hp=0.6 --ammo=288 sets out hurt and short of rounds, as a broke player does.
# --own=gun:2,ammo:1,plate:3 adds exactly these parts, up to these tiers, for asking what a fight really takes. --miles=8000 is a player who has driven that far already: a new second car, late in the game.
# --drive=pickup plays another car (the ids are in scripts/cars/cars.gd).
# --second=1 is the same for a car bought late in the game: 8,000 miles behind him, and the crew's gear comes along. --parts=6 then gives it six upgrades of its own on top (note N58; how bare is too
# bare: CFG.shop.bare). --stand-ins lends the cars whose own files are not ready yet (scripts/stand_ins.gd).
# --set=threat.hurt:1,2;big_rate:0.1 tries other numbers without changing the game. --gates=open plays a career with every boss beaten.
# --set=hazards.on:0 is a run without wrecks and small stuff in the road ("lay" in the RUN line: what lay there and what became of it).
# --kit=2:1:3 fits exactly this launcher, warhead and rack (0:0:0 = none). What is owned stays as it is, so the same zombies come with and without. The bot fires at
# what a person would, a moment after he sees it; --rockets=never leaves them in their tubes. "rockets" and "packs" in the RUN line: what they did, and the packs met.
# Every RUN line has "road": the quiet stretches of 3 seconds or more, what the road director brought and when, and its breathers. --set=director.on:0 is a run without it.
# Never touches your save: run it with XDG_DATA_HOME pointed at an empty folder, as tools/trip_test.sh does.

const LEVEL := {"stock": 0.0, "mid": 0.5, "max": 1.0}
const MILES := {"stock": 0.0, "mid": 1500.0, "max": 6000.0}
var arg := {"car": "stock", "play": "all", "runs": "10", "to": "LAX", "seed": "1", "trailer": "0", "push": "0"}
var aim_t := 1.0
var swerve_t := 0.0
var swerve_dir := 1.0
var rocket_t := 0.0

func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        var kv := a.trim_prefix("--").split("=")
        if kv.size() == 2: arg[kv[0]] = kv[1]
    for a in OS.get_cmdline_user_args():      # --set=threat.hurt:1,2;big_rate:0.1  other numbers in CFG for these runs
        if a.begins_with("--set="):
            for one in a.trim_prefix("--set=").split(";", false):
                var at: Variant = Game.CFG
                var path := one.get_slice(":", 0).split(".")
                if path[0] == "car":      # --set=car.share.health:0.8;car.size.wide:0.9  other numbers in the file of the car it drives (scripts/cars)
                    at = Game.car()
                    path = path.slice(1)
                for k in path.slice(0, -1): at = at[k]
                var v := one.get_slice(":", 1).split_floats(",")
                at[path[-1]] = Array(v) if v.size() > 1 else v[0]
    _go.call_deferred()

func go(_to: String) -> void:
    pass

# --same=1  the dice that only decide how things look fall the same way every time too. They are not supposed to change a run, but the gun rides on a car that bobs, so they
# do by a hair, and that is another run half a minute later. With this the same seed gives the same run to the last digit, on two builds as well (note N58).
func _same(run) -> void:
    if not arg.has("same"): return
    for one in [run.feel, run.crowd, run.cams.cabin, run.wreck, run.raiders, run.shots, run.rockets, run.blast, run.boss.mines]:
        if one != null and one.get("rng") is RandomNumberGenerator: one.rng.seed = 5
    run.hazards.dice.seed = 5      # (who waits behind a wreck stands where these say)
    if run.guns.ring: run.guns.ring.dice.seed = 5      # (and a gunner who turns all the way round looks where these say when nobody is near)

func _prepare(sd: int) -> void:
    seed(sd)
    Game.new_game(Game.start_town)
    var lv: float = LEVEL[arg.car] if LEVEL.has(arg.car) else float(arg.car)
    for slot in Game.slots():
        var top: int = Game.CFG.slots[slot].parts.size() - 1
        Game.state.cash = 999999.0
        for i in range(1, int(round(top * lv)) + 1): Game.buy_part(slot, i)
    if arg.has("second"): for slot in MyCars.CREW: Game.buy_part(slot, 1)
    if arg.has("parts"):      # the first so many parts a career buys: always the cheapest next one
        for i in range(int(arg.parts)): _buy_next(0.0)
    if arg.has("own"):      # --own=gun:2,ammo:1,plate:3  exactly these parts up to these tiers, on top of --car
        for one in String(arg.own).split(","):
            for i in range(1, int(one.get_slice(":", 1)) + 1): Game.buy_part(one.get_slice(":", 0), i)
    if arg.has("ready"):      # --ready=1  what the boss's checklist says to buy, until it calls the car ready
        var bought := []
        while BossReady.chance(arg.boss) < 2:
            var b: Dictionary = BossReady.buys(arg.boss)[0]
            Game.buy_part(b.slot, int(b.i))
            bought.append("%s %d" % [b.slot, b.i])
        if sd % 1000 == 0: print("CHECKLIST ", ", ".join(bought))
    if arg.has("kit"):
        for q in [["rocket", 0], ["warhead", 1], ["rack", 2]]: Game.state.fit[q[0]] = int(String(arg.kit).get_slice(":", q[1]))
    Game.state.rockets = Game.rack()
    Game.state.cash = 500.0
    Game.state.health = Game.max_health()
    Game.state.gas = Game.tank_gal()
    Game.state.ammo = Game.ammo_max()
    if arg.has("hp"): Game.state.health = Game.max_health() * float(arg.hp)
    if arg.has("ammo"): Game.state.ammo = float(arg.ammo)
    Game.state.stats.miles = MILES[arg.car] if MILES.has(arg.car) else lv * 4000.0
    if arg.has("miles"):      # --miles=8000  late in the game: a player who has driven that far, whatever is on the car
        Game.state.stats.miles = float(arg.miles)
    if arg.has("second"):
        Game.state.stats.miles = 8000.0
        Game.state.runs = 50 + sd % 1000
    var base := {"from": Game.state.at, "dest": arg.to, "miles": 400.0, "pay": 300.0, "due": 99.0, "cond": 100.0}
    Game.state.cargo = [base.merged({"id": 1, "name": "Crate", "slot": "trunk", "trailer": "", "person": "", "fragile": true}),
        base.merged({"id": 2, "name": "Passenger", "slot": "seat", "trailer": "", "person": "helpless", "fragile": false})]
    Game.state.cargo = Game.state.cargo.filter(func(j): return Game.car().spots.any(func(s): return s.id == j.slot))      # (a car without a trunk sets out without the crate)
    if arg.trailer == "1":
        Game.state.cargo.append(base.merged({"id": 3, "name": "Load", "slot": "trailer", "trailer": "Box", "person": "", "fragile": false}))
    Game.pending_run = Game.route(Game.state.at, arg.to) if not arg.has("boss") else BossBot.stage(arg.boss)

# Buys the cheapest next part if that leaves this much cash. Returns its slot.
func _buy_next(keep: float) -> String:
    var best := ""
    var at := 0
    var cost := INF
    for slot in Game.slots():
        for k in range(Game.CFG.slots[slot].parts.size()):
            if Game.part_state(slot, k) == "buy" and float(Game.CFG.slots[slot].parts[k].cost) < cost:
                best = slot
                at = k
                cost = float(Game.CFG.slots[slot].parts[k].cost)
    if best == "" or cost > float(Game.state.cash) - keep: return ""
    Game.buy_part(best, at)
    return best

func _career(n: int) -> void:
    seed(int(arg.seed) * 77)
    Game.new_game(Game.start_town)
    if arg.get("gates", "") == "open":      # --gates=open  a player who has beaten every boss
        Game.state.gates = Game.regions.guarded()
        Game.gates_changed()
    var bought := []
    for i in range(n):
        var board: Array = Game.state.board.duplicate()
        board.sort_custom(func(a, b): return float(a.pay) > float(b.pay))
        if arg.get("style", "") == "home": board = board.filter(func(j): return Game.regions.tier_of(j.dest) == 1)
        if arg.get("style", "") == "out": board = _outward(board)
        if arg.get("style", "") == "fill": Depot.take(Depot.best_fill())      # (scripts/auto_pick.gd)
        else:
            for j in board: Game.take_job(int(j.id))
        var drops: Array = Game.drops()
        if drops.is_empty(): print("NO JOB at %s: %s" % [Game.state.at, str(board.map(func(j): return [j.dest, j.slot, j.pay]))])
        var to: String = String(Game.state.trip)      # the rest of a trip that was broken off, then the nearest drop, then anywhere
        if to == "" or Game.plan_trip(to).kind == "far":
            var near: Array = Game.towns.keys().filter(func(id): return Game.towns[id].depot and id != Game.state.at and Game.plan_trip(id).kind != "far")
            near.sort_custom(func(a, b): return Game.depot_miles(Game.state.at, a) < Game.depot_miles(Game.state.at, b))
            var can: Array = drops.filter(func(d): return Game.plan_trip(d.town).kind != "far")      # (with a trailer on, some only once it is dropped)
            to = String(near[0]) if can.is_empty() else String(can[0].town)
        var cash0: float = Game.state.cash
        var plan: Dictionary = Game.plan_drive(to)
        Game.set_off(plan.run)
        var ammo0: float = Game.state.ammo
        var hp0: float = float(Game.state.health) / Game.max_health()
        var run = load("res://tools/playtest/probe_run.gd").new()
        add_child(run)
        _same(run)
        var guard := 0
        while run.over == "" and guard < 30 * 600:
            _bot(run)
            await get_tree().process_frame
            guard += 1
        var hp: float = float(Game.state.health) / Game.max_health()
        var sum: Dictionary = Game.finish_run(run.over, {"driven": run.driven(), "stop": run.exits.taken.get("town", run.run.to), "kills": run.kills, "lost": run.lost, "events": run.events, "cash0": cash0})
        if arg.has("save") and SaveLoad.take(sum): print("SAVED ", JSON.stringify({"run": i + 1, "at": sum.at, "pay": Game.state.cargo.reduce(func(a, j): return a + float(j.pay), 0.0)}))      # --save=1  watches the ad after every wreck
        run.over = "done"
        var haul := 0.0      # everything earned, as the board after a run counts it
        for d in sum.delivered: haul += float(d.net)
        for e in run.events: if String(e).contains(": +$"): haul += float(String(e).get_slice(": +$", 1).replace(",", ""))
        if arg.has("boost") and not Depot.boost(haul).is_empty(): Game.state.cash = float(Game.state.cash) + float(Depot.boost(haul).plus)      # --boost=1  watches the ad every time
        var earned: float = float(Game.state.cash) - cash0
        Game.repair()
        Game.buy_ammo()
        Game.buy_rockets()
        for j in Game.state.cargo.duplicate(): Game.fix_cargo(int(j.id))      # a person looks after his loads too (a dollar a point)
        while true:      # the cheapest next part, as long as a little cash is left over: money for gas, bolts and belts comes first
            var slot := _buy_next(250.0)
            if slot == "": break
            bought.append(slot)
        print("CAREER ", JSON.stringify({"run": i + 1, "end": sum.kind, "hp": hp, "earned": earned, "haul": haul, "lost": run.lost.size(), "delivered": sum.delivered.size(), "cash": float(Game.state.cash), "ammo0": ammo0, "hp0": hp0, "parts": bought.size(), "miles": sum.driven, "plan": run.miles, "past": run.exits.depots.filter(func(d): return float(d.at) < run.prog * run.ramps.mpm - 5.0).size(), "tier": Game.regions.tier_of(Game.state.at), "secs": run.secs, "at": Game.state.at, "home": Game.depot_miles("FLG", Game.state.at)}))
        run.queue_free()
        await get_tree().process_frame
        await get_tree().process_frame
    get_tree().quit()

# One fight: the drive there is skipped, the health is what a serviced car has.
func _fight(i: int) -> void:
    _prepare(int(arg.seed) * 1000 + i)
    var odds := BossReady.odds(arg.boss)
    var run = load("res://tools/playtest/probe_run.gd").new()
    add_child(run)
    _same(run)
    await get_tree().process_frame
    BossBot.skip_to_fight(run)
    if arg.play == "gunner": run._swap_seat()
    if arg.play == "noammo": Game.state.ammo = 0.0
    var bot := BossBot.new(run)
    bot.fight = arg.play != "idle"
    var guard := 0
    var dt := 1.0 / 30.0
    var at := {}
    while run.over == "" and run.boss.state != "won" and guard < 30 * 300:
        if not bot.hands(dt): _bot(run)
        await get_tree().process_frame
        if run.boss.state == "last" and not at.has("last"): at.last = snappedf(run.boss.t, 0.1)
        guard += 1
    var b = run.boss
    print("BOSS ", JSON.stringify({"odds": snappedf(odds, 0.01), "share": snappedf(Game.upgrade_share(), 0.01), "region": arg.boss, "car": arg.car, "play": arg.play, "i": i, "end": "won" if b.state == "won" else run.over, "secs": snappedf(b.fight_secs, 0.1), "last_from": at.get("last", -1), "hp": snappedf(float(Game.state.health) / Game.max_health(), 0.01),
        "ammo": int(Game.state.ammo), "broken": b.order.size(), "order": b.order, "used": b.used, "landed": b.landed, "mines": [b.mines.hits, b.mines.laid], "hurt": run.log_hurt, "rockets": run.rockets.log, "frames": guard}))
    run.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame

func _go() -> void:
    if arg.has("boss"):
        for i in range(int(arg.runs)): await _fight(i)
        return get_tree().quit()
    if arg.has("career"):
        await _career(int(arg.career))
        return
    for i in range(int(arg.runs)):
        _prepare(int(arg.seed) * 1000 + i)
        var run = load("res://tools/playtest/probe_run.gd").new()
        add_child(run)
        _same(run)
        if arg.has("raider"):      # --raider=rammer  that raider in every run, a quarter of the way in
            run.raiders.plan = [{"at": run.miles * 0.25, "kind": arg.raider}]
        if arg.play == "gunner": run._swap_seat()
        var road := {"first": [0.0, ""], "quiet": [], "empty": [], "steps": [], "breathers": 0}      # how the road felt (scripts/run_director.gd)
        run.director.quiet_ended.connect(func(secs, came):
            if run.secs - secs < 1.0:      # setting off, before anything can have come
                road.first = [snappedf(secs, 0.1), came]
                return
            if secs >= 3.0: road.quiet.append(snappedf(secs, 0.1))
            if secs >= 3.0 and came == "": road.empty.append(snappedf(secs, 0.1)))
        run.director.stepped_in.connect(func(what, secs): road.steps.append([what, snappedf(secs, 0.1), snappedf(run.secs, 0.1)]))
        run.director.breather_began.connect(func(_lost): road.breathers += 1)
        var guard := 0
        var chase = null
        while run.over == "" and guard < 30 * 600:
            _bot(run)
            await get_tree().process_frame
            if run.raiders.busy(): chase = run.raiders.first()
            guard += 1
        if arg.has("raider") and chase: print("CHASE %s: %.0f s, %s, %s" % [arg.raider, chase.t, str(chase.get("moves_done")) if chase.kind == "rammer" else str(run.raiders.ends if chase is RaiderBike else chase.downs), str(run.events.filter(func(e): return e.to_lower().contains(chase.title().to_lower())))])
        var conds := {}
        for j in Game.state.cargo: conds[j.name] = int(j.cond)
        print("RUN ", JSON.stringify({"car": arg.car, "play": arg.play, "i": i, "end": run.over, "share": run.prog / run.miles, "secs": run.secs, "hurt": run.log_hurt,
            "hp": float(Game.state.health), "max": Game.max_health(), "out": run.log_out, "cargo_lost": run.lost.size(), "conds": conds, "ammo": Game.ammo_max() - float(Game.state.ammo) + float(run.taken.ammo),
            "fired": run.fired, "hits": run.hits, "kills": run.kills, "swerve": run.swerve_secs, "events": run.events, "cash": float(Game.state.cash) - 500.0,
            "road": road, "raiders": run.raiders.seen.size(), "race": int(run.race.state != "idle"), "roadblock": int(run.roadblock.state != "idle"), "zombies": run.come, "lay": run.hazards.met_with, "rockets": run.rockets.log, "packs": run.packs.met}))
        run.queue_free()
        await get_tree().process_frame
        await get_tree().process_frame
    get_tree().quit()

func _outward(board: Array) -> Array:
    var goal := String(Game.state.trip)
    var lead: Array = Game.state.cargo.filter(func(j): return j.long) + board.filter(func(j): return j.long)
    if not lead.is_empty(): goal = String(lead[0].dest)
    if goal == "": return board
    var way: Array = Game.route(Game.state.at, goal).stops
    return board.filter(func(j): return (lead.size() > 0 and j.id == lead[0].id) or way.has(j.dest))

# A decent player: holds a safe lane, shakes grabbers off, shoots what is ahead, brakes for a rammer ahead, fights the bike.
func _bot(run) -> void:
    run.fire_held = false
    run.brake = 0.0
    run.push = float(arg.push)
    if run.race.state == "offer": run.race.decline()
    if run.ramp_drive.doing == "in": run.ramp_drive.skip()
    if arg.play == "idle": return
    if arg.play == "gunner" and run.guns.partner:      # a gun that turns all the way round: at what he would shoot at himself, as fast as a hand turns it
        var him: RunPartner = run.guns.partner
        var at = him.pick(Game.gun_range())
        run.aim_down = false
        if at != null:
            var how: Dictionary = him.him.aim_at(him._place(at), him._tall(at))
            var to := angle_difference(run.aim.x, PI / 2.0 - deg_to_rad(how.head))
            run.aim += Vector2(to - him.owed, float(how.up) - him.up)
            run.aim_down = absf(to) < 0.15      # (nobody fires while he is still swinging round)
        return
    if arg.play == "gunner" and run.guns.ring: return _on_the_ring(run)
    if arg.play == "gunner":      # in the gunner's seat: aims at the closest thing on the gun side and fires
        var tgt = run._nearest(1.0, Game.gun_range(), run.car_x + 1.1, false, true)
        run.aim_down = tgt != null
        if tgt != null:
            var dx: float = maxf(0.02, tgt.x - run.car_x - 1.12)
            run.aim.x = clampf(atan2(-(tgt.z + run.carriage.position.x), dx + run.bend.at(tgt.z).x), -1.3, 1.5)
            run.aim.y = 0.0
        return
    var grabbed: bool = run.zs.any(func(z): return z.st in ["grab", "grabT"]) or run.raiders.boarded() > 0.25
    var prey = run.raiders.prey()      # goes for a bike about once a second and a half, as a person would, not the moment one is in reach
    aim_t = maxf(0.0, aim_t - 1.0 / 30.0) if prey else 1.0
    if prey and aim_t > 0.45: prey = null
    elif prey and aim_t <= 0.0: aim_t = 1.5
    if grabbed and arg.play != "noswerve":
        swerve_t -= 1.0 / 30.0
        if swerve_t <= 0.0:
            swerve_t = 0.28
            swerve_dir = -swerve_dir
        run.car_tx = run.hazards.hold(clampf(run.car_x + swerve_dir * 6.0, -run.ROAD_HALF, run.ROAD_HALF))
    elif prey and arg.play != "noswerve":
        run.car_tx = clampf(prey.x + signf(prey.x - run.car_x) * 2.0, -run.ROAD_HALF - 0.6, run.ROAD_HALF)
    else:
        run._ai_drive()
    _exit(run)
    if arg.play != "noshoot":
        for z in run.zs:
            var beside: float = absf(z.x - run.car_x) + 0.1 if not run.guns.one_side else absf(z.x - run.car_x - 1.1)      # (a gun that turns all the way round shoots down the middle of its own lane)
            if (z.big or arg.play == "fire") and not z.has("veh") and z.z < -4.0 and z.z > -45.0 and beside < 1.6: run.fire_held = true
    if arg.play != "nobrake" and run.zs.any(func(z): return z.big and z.st in ["walk", "wait"] and z.z < -8.0 and z.z > -40.0 and absf(z.x - run.car_x) < 1.6): run.brake = 1.0
    if arg.play != "nobrake" and run.raiders.ai_brakes(): run.brake = 1.0
    _rocket(run)

# On a gun that turns all the way round: the nearest thing it gets down to, turned to as fast as a finger turns it, and fired once the mark is on it.
func _on_the_ring(run) -> void:
    var tgt = run.guns.ring.pick(Game.gun_range())
    run.aim_down = false
    if tgt == null: return
    var way: Array = run.guns.ring.way_to(run.bend.point(run.guns._mid(tgt)))
    var want: Vector2 = run.guns.aim_at(run.bend.point(run.guns._mid(tgt)))
    run.guns.aim_toward(want, float(run.guns.G.turns[1]) / 30.0, 1.0)
    run.aim_down = absf(angle_difference(run.aim.x, want.x)) < 0.03 + atan2(float(tgt.r), float(way[2]))

# Fires a rocket when there is something worth it: a pack, a raider, or what shuts the road at a roadblock. It takes him a moment to see it.
func _rocket(run) -> void:
    var it: Dictionary = run.rockets.aimed if arg.get("rockets", "") != "never" and run.rockets.ready_() else {}
    if it.is_empty() or not (int(it.n) >= 5 or it.what == "raider" or run.roadblock.active()) or float(it.z) < -62.0:
        rocket_t = 0.0
        return
    rocket_t += 1.0 / 30.0
    if rocket_t > 0.4: run.rockets.fire()

# Takes the exit where the plan needs gas, where the gas will not last, and where the car is badly hurt.
func _exit(run) -> void:
    var e: RunExits = run.exits
    if e.next.is_empty() or run.mode != "drive" or e.metre() < float(e.next.at) - 140.0: return
    if e.kind(e.next) == "fuel" or e.tag == "low" or float(Game.state.health) < Game.max_health() * 0.4: run.car_tx = e.lane_middle(e.next)
