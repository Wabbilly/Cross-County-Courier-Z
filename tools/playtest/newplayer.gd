extends "res://tools/playtest/balance.gd"
# The first runs of a new save, played by people of different skill and habit, with every dollar written down:
#   XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --path . res://tools/playtest/newplayer.tscn -- --who=soso --pick=yellow --careers=14 --career=20 --seed=1
# who:   bot = the test driver of balance.tscn | soso = a new player: sees a grabber late, misses some, does not always dodge or shoot a big one, seldom brakes
# pick:  best (best paid for every spot) | auto (auto-pick, what a new player gets) | fill (the best paid set going the same way, whatever it takes: auto-pick once the first hours are over) | yellow (the yellow button every time: the load that is already picked) | near (the nearest drop, and what lies on the way)
# spend: keep (the cheapest next part, always $250 left over, as balance.tscn) | tag (the upgrade the game names after a run, down to the last dollar)
# rough = a worse driver still. One FIRSTRUNS line per run; "loads" counts what was paid on the way too. --ads=all watches every ad there is (the load after a wreck, the bigger take, the three free fills). --boost=1 watches the ad after every run.
# --same=1 (balance.gd): the same seed gives the same career to the last digit, until something that matters is different. For two price lists side by side.
# --until=58 ends a career with the run that paid for that many upgrades, for asking how long a price list takes (--career is then the most runs it gets).

var who := {"late": 0.0, "miss": 0.0, "weak": 6.0, "sees": 1.0, "fires": 1.0, "brakes": 1.0, "bikes": 1.0, "bets": 0.0, "wrecks": 0.0, "junk": 0.0}      # wrecks, junk: the share of what lies in the road that he does not see in time
const SOSO := {"late": 0.6, "miss": 0.15, "weak": 5.2, "sees": 0.85, "fires": 0.7, "brakes": 0.5, "bikes": 0.5, "bets": 0.3, "wrecks": 0.12, "junk": 0.5}      # loses about 42% of a new car on 330 miles, the usual bot 20 to 28%
const ROUGH := {"late": 0.7, "miss": 0.2, "weak": 5.2, "sees": 0.8, "fires": 0.6, "brakes": 0.5, "bikes": 0.4, "bets": 0.3, "wrecks": 0.2, "junk": 0.7}      # and this one about 58%
var rolls := {}      # what this player makes of each thing on the road, rolled once per thing
var rng := RandomNumberGenerator.new()

func _roll(key, odds: float) -> bool:
    if not rolls.has(key): rolls[key] = rng.randf()
    return rolls[key] < odds

func _prepare(sd: int) -> void:
    super(sd)
    _faults()
    rng.seed = sd * 991
    rolls = {}

func _faults() -> void:
    if arg.get("who", "bot") == "soso": who = SOSO.duplicate()
    if arg.get("who", "bot") == "rough": who = ROUGH.duplicate()
    for k in who: if arg.has(k): who[k] = float(arg[k])

func _career(n: int) -> void:
    _faults()
    for c in range(int(arg.get("careers", "1"))):
        await _one(n, int(arg.seed) + c)
    get_tree().quit()

func _choose() -> Array:      # loads the car the way this player does; returns what the board had
    var board: Array = Game.state.board.duplicate()
    match arg.get("pick", "best"):
        "fill": Depot.take(Depot.best_fill())
        "auto": AutoPick.fill()
        "yellow":
            var lead: Dictionary = Early.pick()      # (none = an older rule, or enough upgrades: the best paid load of the first spot)
            if not lead.is_empty(): Game.take_job(int(lead.id))
            elif Game.state.cargo.is_empty():
                for slot in Spots.ids():      # (garage.gd, _filling and _board_in_order)
                    var ok: Array = Game.board_for(slot).filter(func(j): return Game.job_reach(j).ok)
                    if ok.is_empty(): continue
                    ok.sort_custom(func(a, b): return float(a.pay) > float(b.pay))
                    Game.take_job(int(ok[0].id))
                    break
        "near":
            if Game.state.cargo.is_empty():
                board.sort_custom(func(a, b): return float(a.miles) < float(b.miles))
                for j in board:
                    if Game.take_job(int(j.id)): break
        _:
            board.sort_custom(func(a, b): return float(a.pay) > float(b.pay))
            for j in board: Game.take_job(int(j.id))
    return board

func _where() -> String:      # the same as in balance.gd
    var drops: Array = Game.drops()
    var to: String = String(Game.state.trip)
    if to == "" or Game.plan_trip(to).kind == "far":
        var near: Array = Game.towns.keys().filter(func(id): return Game.towns[id].depot and id != Game.state.at and Game.plan_trip(id).kind != "far")
        near.sort_custom(func(a, b): return Game.depot_miles(Game.state.at, a) < Game.depot_miles(Game.state.at, b))
        var can: Array = drops.filter(func(d): return Game.plan_trip(d.town).kind != "far")
        to = String(near[0]) if can.is_empty() else String(can[0].town)
    return to

func _one(n: int, sd: int) -> void:
    seed(sd * 77)
    rng.seed = sd * 991
    Game.new_game(String(arg.get("from", Game.start_town)))      # --from=LAS  a career that begins somewhere else
    if arg.has("parts"):      # --parts=24 --gates=open  a player who is that far already
        Game.state.cash = 999999.0
        for i in range(int(arg.parts)): _buy_next(0.0)
        Game.state.merge({"cash": 1000.0, "health": Game.max_health(), "gas": Game.tank_gal(), "ammo": Game.ammo_max()}, true)
        Game.state.stats.miles = 4000.0
        if arg.get("gates", "") == "open": Game.state.gates = Game.regions.guarded()
        Game.gates_changed()
        Game.refresh_board()
    var parts := 0
    for i in range(n):
        var watched := 0
        var L := {"gas": 0.0, "ammo": 0.0, "repair": 0.0, "tow": 0.0, "race": 0.0, "cargo_fix": 0.0, "parts": 0.0, "loads": 0.0, "road": 0.0, "cut_late": 0.0, "cut_cond": 0.0, "lost_pay": 0.0, "ad": 0.0, "free_fill": 0.0}
        var start_cash: float = Game.state.cash
        var start_day: float = Game.state.day
        var from: String = Game.state.at
        _choose()
        var to := _where()
        if arg.get("pick", "") == "near":
            for j in Game.jobs_along(to).slice(0, 4):
                if Game.slot_job(j.slot) == null and not Game.along(to, "", [j]).is_empty(): Game.take_job(int(j.id))
        if arg.get("pick", "") == "yellow":      # the map's yellow button is Accept while this depot has another load for the same town
            for j in MapJobs.open_jobs(to).duplicate(): if Depot.can_take(j): Game.take_job(int(j.id))
        var plan: Dictionary = Game.plan_drive(to)
        var cash0: float = Game.state.cash
        Game.set_off(plan.run)
        L.gas += float(plan.run.gas_paid)
        var aboard: Array = Game.state.cargo.map(func(j): return {"name": j.name, "slot": j.slot, "pay": float(j.pay), "miles": float(j.miles), "dest": j.dest, "seen": false})
        var hp0: float = float(Game.state.health) / Game.max_health()
        var ammo0: float = Game.state.ammo
        var run = load("res://tools/playtest/lean_run.gd").new()
        add_child(run)
        _same(run)
        rolls = {}
        var guard := 0
        while run.over == "" and guard < 30 * 900:
            _bot(run)
            await get_tree().process_frame
            guard += 1
        var hp: float = float(Game.state.health) / Game.max_health()
        var ammo: float = Game.state.ammo
        var fee: float = Game.tow_fee()
        var stop: String = run.exits.taken.get("town", run.run.to)
        var sum: Dictionary = Game.finish_run(run.over, {"driven": run.driven(), "stop": stop, "kills": run.kills, "lost": run.lost, "events": run.events, "cash0": cash0})
        var over: String = sum.kind
        run.over = "done"
        if over in ["wreck", "gas", "quit"]: L.tow = fee
        for d in sum.delivered:
            L.loads += float(d.net)
            L.cut_late += float(d.pay) * (1.0 - Game.late_share({"due": Game.state.day - float(d.late)}, Game.state.day))
            L.cut_cond += float(d.pay) * (1.0 - float(d.cond_share))
        for p in sum.parts: L.loads += float(p.amount)      # part pay on the way
        for l in sum.lost:
            for a in aboard:
                if a.name == l.name and not a.seen:
                    a.seen = true
                    L.lost_pay += a.pay
                    break
        for e in run.events:
            var t := String(e)
            if t.contains(": +$"): L.road += float(t.get_slice(": +$", 1).replace(",", ""))
            if t.contains(": -$"): L.race += float(t.get_slice(": -$", 1).replace(",", ""))
        var haul: float = L.loads + L.road
        var saved := false
        if arg.get("ads", "") == "all" and not SaveLoad.loads(sum).is_empty():      # --ads=all: every ad there is: the load after a wreck, else the bigger take, then the free fills
            saved = SaveLoad.take(sum)
            L.lost_pay = 0.0
            watched += 1
        if (arg.has("boost") or arg.get("ads", "") == "all") and not saved and not Depot.boost(haul).is_empty():
            L.ad = float(Depot.boost(haul).plus)
            Game.state.cash = float(Game.state.cash) + float(L.ad)
            watched += 1
        var after: float = Game.state.cash      # what the board after the run says is in the pocket
        var free: bool = sum.events.any(func(e): return String(e).begins_with("Short on cash"))
        var bill: float = Depot.bill()
        var at_low: float = float(Game.state.cash)
        if arg.get("ads", "") == "all":
            for r in Depot.rows():
                if float(r.cost) < 5.0: continue
                Depot.fill_free(r.id)
                L.free_fill = float(L.get("free_fill", 0.0)) + float(r.cost)
                watched += 1
        # Service
        var c: float = Game.state.cash
        Game.repair()
        L.repair = c - float(Game.state.cash)
        if arg.get("who", "bot") != "bot":      # the yellow button: fix, fuel and reload
            c = Game.state.cash
            Game.buy_gas(Game.tank_gal())
            L.gas += c - float(Game.state.cash)
        c = Game.state.cash
        Game.buy_ammo()
        L.ammo = c - float(Game.state.cash)
        if arg.get("who", "bot") == "bot":
            c = Game.state.cash
            for j in Game.state.cargo.duplicate(): Game.fix_cargo(int(j.id))
            L.cargo_fix = c - float(Game.state.cash)
        c = Game.state.cash
        var got := []
        if arg.get("spend", "keep") == "tag":
            var it := Depot.afford()
            if not it.is_empty() and it.has("slot") and Game.buy_part(it.slot, int(it.i)): got.append(it.slot)
        else:
            while true:
                var slot := _buy_next(250.0)
                if slot == "": break
                got.append(slot)
        parts += got.size()
        L.parts = c - float(Game.state.cash)
        for k in L: L[k] = snappedf(L[k], 0.1)
        print("FIRSTRUNS ", JSON.stringify({"seed": sd, "run": i + 1, "from": from, "at": Game.state.at, "end": over, "plan": run.miles, "miles": sum.driven, "secs": snappedf(run.secs, 0.1), "days": Game.state.day - start_day,
            "hp0": snappedf(hp0, 0.01), "hp": snappedf(hp, 0.01), "ammo0": int(ammo0), "ammo": int(ammo), "aboard": aboard.map(func(a): return [a.slot, a.dest, int(a.miles), int(a.pay)]), "delivered": sum.delivered.size(), "lost": sum.lost.size(),
            "start": snappedf(start_cash, 0.1), "after": snappedf(after, 0.1), "cash": snappedf(float(Game.state.cash), 0.1), "bill": snappedf(bill, 0.1), "L": L, "free": free, "ads": watched, "got": got, "parts": parts, "tier": Game.regions.tier_of(Game.state.at), "hurt": run.log_hurt, "health_left": snappedf(float(Game.state.health) / Game.max_health(), 0.01)}))
        run.queue_free()
        await get_tree().process_frame
        await get_tree().process_frame
        if arg.has("until") and parts >= int(arg.until): break

# The driver of balance.gd with a person's faults. With none of them (who = bot) it is the same driver.
func _bot(run) -> void:
    if arg.get("who", "bot") == "bot":
        super(run)
        return
    run.fire_held = false
    run.brake = 0.0
    run.push = 1.0 if run.race.state == "racing" else 0.0      # (the run says so)
    if run.race.state == "offer":
        if _roll("bet", who.bets): run.race.accept()
        else: run.race.decline()
    if run.ramp_drive.doing == "in": run.ramp_drive.skip()
    var dt := 1.0 / 30.0
    for g in run.hazards.groups: if not g.has("unseen"): g.unseen = rng.randf() < float(who.wrecks if g.big else who.junk)
    var shake: bool = run.raiders.boarded() > 0.25 + float(who.late)
    for z in run.zs:
        if not z.st in ["grab", "grabT"]: continue
        z.felt = float(z.get("felt", 0.0)) + dt
        if not z.has("missed"): z.missed = rng.randf() < float(who.miss)
        if z.felt > float(who.late) + (5.0 if z.missed else 0.0): shake = true      # one he misses hangs on five seconds longer
    var prey = run.raiders.prey()
    aim_t = maxf(0.0, aim_t - dt) if prey else 1.0
    if prey and aim_t > 0.45: prey = null
    elif prey and aim_t <= 0.0: aim_t = 1.5
    if prey and not _roll("p%d" % prey.get_instance_id() if prey is Object else "p", who.bikes): prey = null
    if shake:
        swerve_t -= dt
        if swerve_t <= 0.0:
            swerve_t = 0.34
            swerve_dir = -swerve_dir
        run.car_tx = run.hazards.hold(clampf(run.car_x + swerve_dir * float(who.weak), -run.ROAD_HALF, run.ROAD_HALF))
    elif prey:
        run.car_tx = clampf(prey.x + signf(prey.x - run.car_x) * 2.0, -run.ROAD_HALF - 0.6, run.ROAD_HALF)
    else:      # dodges what he has seen
        var all: Array = run.zs
        run.zs = all.filter(func(z):
            if not z.has("spotted"): z.spotted = rng.randf() < float(who.sees)
            return z.spotted or not z.st in ["walk", "wait"])
        run._ai_drive()
        run.zs = all
    _exit(run)
    for z in run.zs:
        if z.has("veh") or not z.big: continue
        if not z.has("shoots"): z.shoots = rng.randf() < float(who.fires)
        if not z.has("brakes"): z.brakes = rng.randf() < float(who.brakes)
        if z.shoots and z.z < -4.0 and z.z > -45.0 and absf(z.x - run.car_x - 1.1) < 1.6: run.fire_held = true
        if z.brakes and z.st in ["walk", "wait"] and z.z < -8.0 and z.z > -40.0 and absf(z.x - run.car_x) < 1.6: run.brake = 1.0
    if run.raiders.ai_brakes() and _roll("rb", who.brakes): run.brake = 1.0
