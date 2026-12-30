extends Node
# Scripted full trip, for testing without a screen:  godot --headless --fixed-fps 30 --path . -- --trip-test [--seed=N]
# It plays the way a person would: presses the real buttons in the garage, picks the drop on the map,
# drives each leg with a simple bot (dodge what is ahead, swerve when grabbed, boost in a race) and checks the result.
# Then it checks the systems around the trip: paint, parts, damage and repair, raiders, crew, store, the end of a run,
# the dash HUD and its controls, the road (world data, scenery by region, signs), cargo care and the save.
# Prints TRIP TEST PASS or TRIP TEST FAIL and quits. tools/trip_test.sh wraps it and scans the log for errors.
# --drive=<id> plays all of it in another car (scripts/cars); --drive=test in one that is nothing like the first (scripts/trip_test_cars.gd).

const TRIES := 6          # a wreck is a fair ending for the bot; it gets a few jobs to land one delivery

var main: Node
var swerve_t := 0.0
var swerve_dir := 1.0
var seen := {"race": false, "roadblock": false, "pickup": false}
var runs := 0
var error := ""

func _ready() -> void:
    main = get_parent()
    var sd := 20261213
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--seed="):
            sd = int(a.trim_prefix("--seed="))
    if OS.get_cmdline_user_args().has("--drive=test"): load("res://scripts/trip_test_cars.gd").lend(true)
    seed(sd)
    Game.new_game(Game.start_town)
    _go.call_deferred()

func _frames(n: int) -> void:
    for i in range(n):
        await get_tree().process_frame

func _buttons(root: Node, out: Array) -> void:
    if root is Button and root.is_visible_in_tree() and not root.disabled:
        out.append(root)
    for c in root.get_children():
        _buttons(c, out)

func _press(text: String) -> bool:
    var all := []
    _buttons(main.current, all)
    for b in all:
        if (b.text + " " + b.accessibility_name).to_lower().contains(text.to_lower()):      # buttons made of several labels carry their words there
            b.pressed.emit()
            return true
    return false

func _buttons_named(text: String) -> int:
    return _all_buttons(main.current, []).filter(func(b): return (b.text + " " + b.accessibility_name).contains(text)).size()

func _past_along() -> void:      # the card about jobs on the way and a car in rough shape, if there is one: drive on as it is
    await _frames(2)
    if main.screen == "map" and main.current.get_children().any(func(c): return c is MapAlong):
        if not _press("Drive without"): _press("Drive anyway")

func _touch(index: int, at: Vector2, pressed: bool) -> void:      # a finger going down or lifting, as the screen reports it
    var ev := InputEventScreenTouch.new()
    ev.index = index
    ev.position = at
    ev.pressed = pressed
    Input.parse_input_event(ev)

func _fail(why: String) -> void:
    print("TRIP TEST FAIL: ", why)
    get_tree().quit(1)

# Is there such a part of a check, "race" in --only=push_race? One with a typo in it was passed without having looked at anything.
func _is_part(name: String) -> bool:
    var file := "res://scripts/trip_test_%s.gd" % name.get_slice("_", 0)
    if not name.contains("_") or has_method("_check_" + name) or name == "store_live" or not ResourceLoader.exists(file): return true      # (whole checks: _go finds out by itself)
    return load(file).new(self).has_method(name.trim_prefix(name.get_slice("_", 0)))

func _go() -> void:
    await _frames(5)
    if main.screen != "garage":
        return _fail("did not start in the garage")
    for a in OS.get_cmdline_user_args():      # --only=rammer  just that check, for working on it
        if a.begins_with("--only="):
            Game.state.cash = 99999.0
            for slot in ["boost", "handgun", "engine"]: Game.buy_part(slot, 1)      # (the whole test owns everything by the time it gets to most checks: --all-parts does that here too)
            if OS.get_cmdline_user_args().has("--all-parts"):
                for slot in Game.slots():
                    for i in range(1, Game.CFG.slots[slot].parts.size()):
                        Game.state.cash = 99999.0
                        Game.buy_part(slot, i)
            var name: String = a.trim_prefix("--only=")
            _open_gates()
            if not _is_part(name): error = "there is no check called \"%s\"" % name
            elif name.begins_with("car_"): error = await _check_car(name.trim_prefix("car_"))
            elif name.begins_with("cars_"): error = await _check_cars(name.trim_prefix("cars_"))
            elif name.begins_with("pickup_"): error = await _check_pickup(name.trim_prefix("pickup_"))
            elif name.begins_with("convertible_"): error = await _check_convertible(name.trim_prefix("convertible_"))
            elif name.begins_with("hints_"): error = await _check_hints(name.trim_prefix("hints_"))
            elif name.begins_with("director_"): error = await _check_director(name.trim_prefix("director_"))
            elif name.begins_with("hazards_"): error = await _check_hazards(name.trim_prefix("hazards_"))
            elif name.begins_with("garage_"): error = await _check_garage(name.trim_prefix("garage_"))
            elif name == "store_live": error = await load("res://scripts/trip_test_store.gd").new(self).run()
            elif name.begins_with("push_"): error = await _check_push(name.trim_prefix("push_"))
            elif name.begins_with("smooth_"): error = await _check_smooth(name.trim_prefix("smooth_"))
            elif name.begins_with("music_"): error = await _check_music(name.trim_prefix("music_"))
            elif name.begins_with("bodies_"): error = await _check_bodies(name.trim_prefix("bodies_"))
            elif name.begins_with("early_"): error = await _check_early(name.trim_prefix("early_"))
            elif name.begins_with("auto_"): error = await _check_auto(name.trim_prefix("auto_"))
            elif name.begins_with("guide_"): error = await _check_guide(name.trim_prefix("guide_"))
            elif name.begins_with("depot_"): error = await _check_depot(name.trim_prefix("depot_"))
            elif name.begins_with("rockets_"): error = await _check_rockets(name.trim_prefix("rockets_"))
            elif name.begins_with("fight_"): error = await _check_fight(name.trim_prefix("fight_"))
            elif name.begins_with("shop_"): error = await _check_shop(name.trim_prefix("shop_"))
            elif name.begins_with("finish_"): error = await _check_finish(name.trim_prefix("finish_"))
            elif has_method("_check_" + name): error = await call("_check_" + name)
            else: error = "there is no check called \"%s\"" % name
            if error != "": return _fail(error)
            print("TRIP TEST PASS (only %s)" % a.trim_prefix("--only="))
            return get_tree().quit(0)
    var cash0: float = Game.state.cash
    var result := ""
    for attempt in range(TRIES):
        result = await _trip()
        if error != "":
            return _fail(error)
        if result == "delivered":
            break
        print("TRIP note: attempt %d ended with the job %s; trying another job" % [attempt + 1, result])
    if result != "delivered":
        return _fail("no delivery in %d attempts (last: %s)" % [TRIES, result])
    for k in seen:
        if not seen[k] and k != "race":      # (a trip of short stretches has no room for one; _check_fight races five times over)
            return _fail("the %s never happened in the test runs" % k)
    _open_gates()
    error = await _check_paint()
    if error == "": error = await _check_tabs()
    if error == "": error = await _check_range()
    if error == "": error = await _check_parts()
    if error == "": error = await _check_damage()
    if error == "": error = await _check_garage()
    if error == "": error = await _check_overhead()
    if error == "": error = EnemyCheck.run(main.current)
    if error == "": error = await _check_raiders()
    if error == "": error = await _check_bodies()
    if error == "": error = await _check_rammer()
    if error == "": error = await _check_people()
    if error == "": error = await _check_packs()
    if error == "": error = await _check_crashes()
    if error == "": error = await _check_flatbed()
    if error == "": error = await _check_fight()
    if error == "": error = await _check_crew()
    if error == "": error = await _check_store()
    if error == "": error = await _check_crowd()
    if error == "": error = await _check_feel()
    if error == "": error = await _check_shape()
    if error == "": error = await _check_rules()
    if error == "": error = await _check_headguns()
    if error == "": error = await _check_cams()
    if error == "": error = await _check_cabin()
    if error == "": error = await _check_car()
    if error == "": error = await _check_cars()
    if error == "": error = await _check_pickup()
    if error == "": error = await _check_convertible()
    if error == "": error = await _check_shop()
    if error == "": error = await _check_finish()
    if error == "": error = await _check_run_end()
    if error == "": error = await _check_hud()
    if error == "": error = await _check_push()
    if error == "": error = await _check_road()
    if error == "": error = await load("res://scripts/trip_test_roads.gd").new(self).run()
    if error == "": error = await _check_exits()
    if error == "": error = await _check_jersey()
    if error == "": error = await _check_travel()
    if error == "": error = await _check_comfort()
    if error == "": error = await _check_depot()
    if error == "": error = await _check_early()
    if error == "": error = await _check_auto()
    if error == "": error = await _check_guide()
    if error == "": error = await _check_taps()
    if error == "": error = await _check_boss()
    if error == "": error = await _check_scenery()
    if error == "": error = await _check_far()
    if error == "": error = await _check_ground()
    if error == "": error = await _check_smooth()
    if error == "": error = await _check_music()
    if error == "": error = await _check_intro()
    if error == "": error = await _check_terms()
    if error == "": error = await _check_losing()
    if error == "": error = await _check_balance()
    if error == "": error = await _check_hints()
    if error == "": error = await _check_links()
    if error == "": error = await _check_director()
    if error == "": error = await _check_hazards()
    if error == "": error = await _check_rockets()
    if error == "": error = await _check_cargo_care()
    if error == "": error = await _check_screens()
    if error == "": error = await _check_sound()
    if error == "": error = load("res://scripts/trip_test_letters.gd").late()      # (before the test app, whose own words are in Godot's lettering)
    if error == "": error = await _check_phone()
    if error == "": error = _check_save()
    if error != "":
        return _fail(error)
    print("TRIP cash %d -> %d, %d runs, races won %d lost %d" % [int(cash0), int(Game.state.cash), runs, int(Game.state.stats.races_won), int(Game.state.stats.races_lost)])
    print("TRIP TEST PASS")
    get_tree().quit(0)

# One job from the garage to its drop: load it, then map, drive, garage for each leg. Returns how it ended:
# "delivered", "lost" (the cargo was destroyed on the road) or "wrecked". Sets error on a broken flow.
func _trip() -> String:
    main.current._pick("")
    await _frames(2)
    var board: Array = Game.state.board.filter(Boards.fits)      # (there can be a load or two on it that only another car of yours has the room for)
    if board.is_empty():
        error = "the job board is empty"
        return ""
    var job: Dictionary = board[0]
    for j in board:              # the shortest haul keeps the test quick
        if float(j.miles) < float(job.miles):
            job = j
    var slot: String = Spots.of(job)
    main.current._pick(slot)
    await _frames(3)
    if not _press("Load"):
        error = "could not load a job from the garage sheet"
        return ""
    await _frames(3)
    if Game.slot_job(slot) == null:
        error = "the Load button did not put a job on the car"
        return ""
    job = Game.slot_job(slot)                # the sheet's first Load button, whichever job of that slot it was
    print("TRIP loaded %s (%s) for %s, %d mi, pays %d" % [job.name, job.slot, Game.towns[job.dest].name, int(job.miles), int(job.pay)])
    main.current._pick("")
    await _frames(3)
    var legs := 0
    while Game.state.at != job.dest and Game.state.cargo.has(job):
        legs += 1
        if legs > 8:
            error = "still not at the drop after 8 legs"
            return ""
        if not _press("Map"):
            error = "no map button in the garage"
            return ""
        await _frames(5)
        if main.screen != "map" or not _press(Game.towns[job.dest].name):
            error = "the map did not open or does not list the drop"
            return ""
        await _frames(5)
        if not _press("Drive to"):
            error = "no drive button for the drop"
            return ""
        await _past_along()
        await _frames(5)
        if main.screen != "run":
            error = "the run did not start"
            return ""
        var sum: Dictionary = await _drive(not seen.race)      # (forced until it has happened: a first stretch can be too short for a race)
        if error != "":
            return ""
        if not _press("Continue"):
            error = "no continue button on the summary"
            return ""
        await _frames(5)
        if main.screen != "garage":
            error = "did not return to the garage"
            return ""
        main.current.open_tab("service")        # patch the car up like a player would, as far as the cash goes
        await _frames(3)
        _press("Fix, fuel and reload")
        await _frames(3)
        main.current._pick("")
        await _frames(3)
        if sum.kind == "wreck":
            return "wrecked"
        if sum.kind != "arrive":
            error = "the run ended with %s" % sum.kind
            return ""
    if Game.state.cargo.has(job):
        error = "the job is still on board at its destination"
        return ""
    return "delivered" if Game.state.at == job.dest and not _lost(job) else "lost"

func _lost(job: Dictionary) -> bool:
    for l in Game.last_summary.lost:
        if l.name == job.name:
            return true
    return false

# Drive the run on screen until its summary shows. The first run has every road event forced into it.
func _drive(force_events: bool) -> Dictionary:
    var run: Node = main.current
    runs += 1
    if force_events:
        run.race.at_miles = float(run.exits.parts[0].to) * 0.1      # (on the first stretch; it can go on past depots)
        run.race.stake = 50.0
        run.roadblock.at_miles = float(run.exits.parts[0].to) * 0.6
        for kind in run.pickups.timers:
            run.pickups.timers[kind] = 1.0
        Game.state.ammo = float(Game.state.ammo) - 150.0      # room for an ammo pack
    var guard := 0
    while not run.hud.has("done"):
        _bot(run, 1.0 / 30.0)
        if run.race.state == "offer":
            seen.race = true
            if force_events: run.race.accept()      # the bot only bets on the race the test forces; it is not a good racer
            else: run.race.decline()
        if run.roadblock.active():
            seen.roadblock = true
        if force_events and run.ramp_drive.doing == "" and float(run.taken.gas) + float(run.taken.ammo) == 0.0 and not run.pickups.items.any(func(it): return it.node.position.z > -70.0):      # dropped right in the car's path until it has taken one (it comes down a ramp first: until Dec 29 the only one lay up there, and one trip in thirty or so ended without)
            run.pickups._spawn("ammo")
            run.pickups.items[-1].node.position = Vector3(run.car_x, 0.0, -45.0)
        await get_tree().process_frame
        guard += 1
        if guard > 30 * 600:
            error = "the run never ended"
            return {}
    await _frames(5)
    var sum: Dictionary = Game.last_summary
    if float(run.taken.gas) + float(run.taken.ammo) > 0.0:
        seen.pickup = true
    print("TRIP run %d: %s after %d of %d mi to %s, kills %d, health %d, gas %.1f gal, delivered %d, lost %d, events %s, body %s" % [runs, sum.kind, int(sum.driven),
        int(sum.miles), Game.towns[sum.to].name, int(sum.kills), int(Game.state.health), float(Game.state.gas), sum.delivered.size(), sum.lost.size(), str(sum.events), str(Game.damage_report())])
    return sum

# A stand-in for the player's thumb: hold a safe lane, reach for pickups, swerve hard while anything is hanging on.
func _bot(run: Node, dt: float) -> void:
    if run.over != "" or run.mode != "drive":
        return
    var grabbed: bool = run.raiders.boarded() > 0.25
    var prey: Raider = run.raiders.prey()
    for z in run.zs:
        if z.st == "grab":
            grabbed = true
    run.push = 1.0 if run.race.state == "racing" else 0.0
    if run.race.state == "racing" and run.boost_cool <= 0.0:
        run._boost()
    if grabbed:
        swerve_t -= dt
        if swerve_t <= 0.0:
            swerve_t = 0.28
            swerve_dir = -swerve_dir
        run.car_tx = clampf(run.car_x + swerve_dir * 6.0, -run.ROAD_HALF, run.ROAD_HALF)
    elif prey:
        run.car_tx = clampf(prey.x + signf(prey.x - run.car_x) * 2.0, -run.ROAD_HALF - 0.6, run.ROAD_HALF)      # swerve into the bike
    else:
        run._ai_drive()
        run.brake = 1.0 if run.raiders.ai_brakes() else 0.0
        if not run.roadblock.active():
            for it in run.pickups.items:
                if it.node.position.z > -70.0 and it.node.position.z < 0.0:
                    run.car_tx = it.node.position.x
    var e: RunExits = run.exits      # off for gas where the plan says so, or where it will not last
    if not e.next.is_empty() and e.metre() > float(e.next.at) - 140.0 and (e.kind(e.next) == "fuel" or e.tag == "low"): run.car_tx = e.lane_middle(e.next)

# ----- paint: the sheet opens and a starter colour can be fitted
func _check_paint() -> String:
    main.current._pick("paint")
    await _frames(3)
    Game.set_paint(1)
    main.current.refresh()
    await _frames(3)
    main.current._pick("")
    return "" if int(Game.state.paint) == 1 else "could not fit a starter paint"

# ----- garage tabs: each shows only its own tags, and no two tags touch (or leave the free part of the screen) from any side
func _check_tabs() -> String:
    var g = main.current
    var turns := 0
    for t in g.TABS:
        g.open_tab(t[0])
        await _frames(3)
        for pitch in [0.12, 0.4, 0.8]:
            for k in range(36):
                g.goal.yaw = TAU * k / 36.0
                g.goal.pitch = pitch
                g._place_camera(1.0)
                g._place_tags()
                turns += 1
                var shown := []
                for s in g.spots:
                    if not g.pins.has(s[0]) or not g.pins[s[0]].visible:
                        continue
                    if s[4] != t[0]:
                        return "the %s tag shows on the %s tab" % [s[1], t[1]]
                    shown.append(Rect2(g.pins[s[0]].position, g.pins[s[0]].size))
                if shown.size() != g.spots.filter(func(s): return s[4] == t[0] and s[5] != 0).size():
                    return "a tag is missing on the %s tab" % t[1]
                var free: Rect2 = g.frame.open_rect()
                for i in range(shown.size()):
                    if not free.encloses(shown[i]):
                        return "a tag on the %s tab is off the free part of the screen (turn %d, pitch %.2f)" % [t[1], k, pitch]
                    for j in range(i):
                        if shown[i].intersects(shown[j]):
                            return "two tags overlap on the %s tab (turn %d, pitch %.2f)" % [t[1], k, pitch]
    g.open_tab("jobs")
    await _frames(2)
    print("TRIP tabs: three tabs, own tags only, none overlap in %d views" % turns)
    return ""

# ----- range: a job can be loaded only if this car can finish it, fuel stops counted
func _test_job(slot: String, dest: String) -> Dictionary:
    var j := {"id": 990100 + randi() % 1000, "name": "Test " + slot, "slot": slot, "trailer": "flatbed" if slot == "trailer" else "", "person": "", "fragile": false,
        "from": Game.state.at, "dest": dest, "miles": Game.depot_miles(Game.state.at, dest), "pay": 100.0, "due": 99.0, "cond": 100.0}
    j.slot = Spots.of(j)      # (a car without that spot carries it wherever it takes such a load)
    return j

func _spots() -> Array:      # the cargo spots of the car you drive, what is towed last: "trunk", "seat", "trailer" on the first car. A check that needs a load, or two of them, takes these in turn
    return Spots.ids().filter(func(s): return s != "trailer") + ["trailer"]

func _check_range() -> String:
    var before: Dictionary = Game.state.duplicate(true)
    var depots: Array = Game.towns.keys().filter(func(id): return Game.towns[id].depot)
    var full := func(i: int) -> float: return float(Game.CFG.slots.tank.parts[i].gallons) * float(Game.car().share.tank) * Game.mpg()      # miles on each tank
    var tank: float = full.call(0)
    Game.state.fit["tank"] = 0
    Game.state.fit["roof"] = 0
    Game.state.cargo = []
    Game.state.board = []
    var towing: float = tank / Game.CFG.trailer_burn
    # 1. a trailer drop only the biggest tank can tow to: refused on the stock tank, and the big tank cannot come off with it loaded
    var found := false
    for a in depots:
        for b in depots:
            if a == b or found or not Game._fair_chain(a, b, towing).is_empty() or Game._fair_chain(a, b, full.call(2) / Game.CFG.trailer_burn).is_empty():
                continue
            found = true
            Game.state.at = a
            var job := _test_job("trailer", b)
            Game.state.board = [job]
            main.current._pick("trailer")
            await _frames(2)
            if _press("Load") or Game.take_job(int(job.id)) or not Game.state.cargo.is_empty():
                return "a job out of range could be loaded"
            Game.state.owned["tank"] = [0, 1, 2]
            Game.state.fit["tank"] = 2
            main.current.refresh()
            await _frames(2)
            if not _press("Load") or Game.slot_job("trailer") == null:
                return "a bigger tank did not open a job that was out of range"
            if Game.fit_part("tank", 0) or Game.fitted("tank") != 2:
                return "the big tank came off with a load on board that needs it"
            print("TRIP range: a trailer from %s to %s refused on the stock tank, loaded on the big one, which then has to stay on" % [Game.towns[a].name, Game.towns[b].name])
    # 2. a second load that is too far while towing: allowed, with the trailer's drop first
    Game.state.fit["tank"] = 0
    var paired := false
    for a in depots:
        if paired:
            break
        var near: Array = depots.filter(func(id): return id != a and not Game.hops(a, id, towing).is_empty())
        var only_light: Array = depots.filter(func(id): return id != a and Game.hops(a, id, towing).is_empty() and near.any(func(t): return not Game._fair_chain(t, id, tank).is_empty()))
        if near.is_empty() or only_light.is_empty():
            continue
        paired = true
        Game.state.at = a
        near = near.filter(func(t): return not Game._fair_chain(t, only_light[0], tank).is_empty())
        Game.state.cargo = [_test_job("trailer", near[0])]
        var job := _test_job("seat", only_light[0])
        var r: Dictionary = Game.job_reach(job)
        if not r.ok or r.after != near[0] or Game.plan_trip(job.dest).get("after_trailer", "") != near[0]:
            return "a load that is in reach once the trailer is dropped does not say so"
        print("TRIP range: towing out of %s, %s has to wait until the trailer is dropped in %s" % [Game.towns[a].name, Game.towns[job.dest].name, Game.towns[near[0]].name])
    var first: bool = Game.state.car == Cars.FIRST      # (a car that goes further may have no such pair of depots, and other ones that are a tour of the country)
    if first and (not found or not paired):
        return "no pair of depots to test the range rule on"
    # 3. no tours of the country: Seattle to Sacramento is 720 miles, or over 2,000 by way of the stock tank's fuel stops
    Game.state.cargo = []
    var ends: Array = ["SEA", "SAC"] if first else _long_way(depots)
    if not ends.is_empty():
        Game.state.at = ends[0]
        var tour := _test_job("trunk", ends[1])
        Game.state.board = [tour]
        if Game.job_reach(tour).ok or Game.take_job(int(tour.id)):
            return "a job whose fuel stops go the long way round could be loaded"
        print("TRIP range: %s to %s refused, %d mi by way of its fuel stops" % [Game.towns[ends[0]].name, Game.towns[ends[1]].name, int(Game.job_reach(tour).miles)])
    # ... and the same limit when the trailer has to be dropped first: Albuquerque to Cheyenne by way of Dallas is four times the miles
    Game.state.at = "ABQ"
    Game.state.cargo = []
    var north := _test_job("seat", "CHY")
    if not Game.job_reach(north).ok:
        return "Albuquerque to Cheyenne is out of range without a trailer"
    Game.state.cargo = [_test_job("trailer", "DFW")]
    Game.state.board = [north]
    if first or Game.job_reach(north).after != "":      # (or this car tows all the way to Cheyenne)
        if Game.job_reach(north).ok or Game.take_job(int(north.id)):
            return "a job that goes the long way round by the trailer's drop could be loaded"
        print("TRIP range: Albuquerque to Cheyenne refused while towing to Dallas, %d mi by way of the drop" % int(Game.job_reach(north).miles))
    # 4. every job a depot offers can be finished on the car it was offered to
    var offered := 0
    Game.state.cargo = []
    for a in depots:
        Game.state.at = a
        Game.refresh_board()
        for j in Game.state.board:
            offered += 1
            if not Game.job_reach(j).ok:
                return "%s offers a job to %s that is out of range" % [Game.towns[a].name, Game.towns[j.dest].name]
    print("TRIP range: %d jobs offered across %d depots, all can be finished" % [offered, depots.size()])
    Game.state = before
    main.current._pick("")
    main.current.refresh()
    await _frames(2)
    return ""

func _long_way(depots: Array) -> Array:      # two depots that this car's fuel stops join only by a long way round; [] = there are none
    for a in depots:
        Game.state.at = a
        for b in depots:
            if a == b: continue
            var r: Dictionary = Game.job_reach(_test_job("trunk", b))
            if not r.ok and float(r.miles) > 0.0: return [a, b]
    return []

# ----- parts: buy the next one in a slot, the one after stays locked, anything owned refits for free
func _check_parts() -> String:
    var cash_end: float = Game.state.cash
    Game.state.cash = 5000.0
    await _frames(2)
    main.current.sub["armor"] = "plate"
    main.current._pick("armor")
    await _frames(3)
    if Game.buy_part("plate", 2):
        return "bought a tier 2 part without owning tier 1"
    if not _press("Buy"):
        return "no Buy button on the plating sheet"
    await _frames(3)
    if Game.fitted("plate") != 1 or not Game.owns("plate", 1) or Game.state.cash >= 5000.0:
        return "buying the first plating upgrade did not fit it or did not cost anything"
    var rig_: CarRig = main.current.rig
    if Game.look().plate != 1 or not rig_.by_name.keys().any(func(id): return String(id).begins_with("Plate_T1") and rig_.part(id).visible):
        return "the bought plating does not show on the car"
    var paid: float = Game.state.cash
    main.current.choice["plate"] = 0
    main.current.refresh()
    await _frames(2)
    if not _press("Fit it"):
        return "no free Fit button for the stock plating"
    await _frames(3)
    if Game.fitted("plate") != 0 or Game.state.cash != paid or not Game.owns("plate", 1):
        return "refitting an owned part was not free or lost the bought part"
    var owned_before: Dictionary = Game.state.owned.duplicate(true)      # zombies scale with how far the car is upgraded
    Game.state.owned = {}
    if Game.upgrade_share() != 0.0 or Game.zombie_count_mult() != float(Game.CFG.threat.count[0]) or Game.zombie_tough_mult() != float(Game.CFG.threat.tough[0]):
        return "a stock car does not get the easiest zombies"
    Game.state.owned = owned_before
    for slot in Game.slots():              # every slot climbs to the top by itself
        for i in range(1, Game.CFG.slots[slot].parts.size()):
            Game.state.cash = 99999.0
            if not Game.owns(slot, i) and not Game.buy_part(slot, i):
                return "could not climb %s to part %d" % [slot, i]
    main.current._pick("")
    await _frames(2)
    main.current._pick("parts")
    await _frames(3)
    Game.save_game()
    if not Game.load_game() or Game.fitted("engine") != Game.CFG.slots.engine.parts.size() - 1:
        return "owned parts did not survive a save and load"
    if Game.upgrade_share() != 1.0 or not is_equal_approx(Game.zombie_count_mult(), float(Game.CFG.threat.count[1])) or not is_equal_approx(Game.zombie_tough_mult(), float(Game.CFG.threat.tough[1])):
        return "a car with every upgrade does not get the most and toughest zombies"
    print("TRIP parts: every slot climbs on its own; health %d of %d, tank %d gal, top speed %d%%" % [int(Game.state.health), int(Game.max_health()), int(Game.tank_gal()), int(Game.top_speed() * 100.0)])
    Game.state.cash = cash_end
    main.current._pick("")
    await _frames(2)
    return ""

# ----- damage: bolt-on parts dent then tear off, welded panels dent then rip but stay on, glass cracks then shatters, repair restores it all
func _check_damage() -> String:
    var rig: CarRig = main.current.rig
    Game.state.dmg = {}
    Game.state.glass = {}
    Game.state.holed = false
    Game.state.health = Game.max_health()
    rig.apply()
    var front: Node3D = rig._zone_pivots("bumpF")[0]
    var seen_dent := false
    for i in range(40):
        Game.hit(4.0, "ram", "L")
        if Game.zone_state("bumpF") == 1:
            seen_dent = true
        if Game.zone_torn("bumpF"):
            break
    rig.show_damage(main.current)
    await _frames(3)
    if not seen_dent or not Game.zone_torn("bumpF") or front.visible:
        return "the front bumper did not go dented, then torn off and hidden"
    for i in range(60):
        Game.hit(3.0, "side_mid_front", "L")
        Game.hit(3.0, "side_mid_front", "R")
    rig.show_damage(main.current)
    await _frames(3)
    if Game.zone_state("dFL") != 2 or Game.zone_torn("dFL") or not rig.part("Door_FL").visible or not rig.part("Door_FR").visible:
        return "a door did not rip, or a welded door left the car"
    var at_rest := func() -> bool: return rig.is_open("Door_FR") or rig.part("Door_FR").rotation == rig.car.zones.dFR.get("ajar", Vector3.ZERO)      # (open: something is being put on the front seat)
    for i in range(60): if not at_rest.call(): await _frames(1)      # (and it may still be falling shut behind it)
    if not at_rest.call():
        return "a gun-side door moved (they are welded shut), or does not hang ajar on a car where it does"
    if rig.part("Door_FL_Skin").mesh == rig.mesh0.get(rig.part("Door_FL_Skin")):
        return "a ripped door is not drawn dented"
    var side_glass: bool = Game.car().panes.has("dw")      # (an open car has none)
    if side_glass and (Game.glass_state("dw") != 2 or rig.part("Glass_df").visible):
        return "the driver windows did not shatter"
    Game.state.health = maxf(5.0, float(Game.state.health))
    Game.state.cash = 99999.0
    Game.repair()
    rig.show_damage(null)
    await _frames(3)
    if Game.body_damaged() or not front.visible or (side_glass and not rig.part("Glass_df").visible) or rig.part("Door_FL_Skin").mesh != rig.mesh0.get(rig.part("Door_FL_Skin")):
        return "a full repair did not put every panel and pane back"
    print("TRIP damage: bumper dented then torn off, doors ripped but stayed on, glass shattered, repair restored everything")
    return ""

# ----- raiders: the models load and pose, and each kind shows up in a run, does its thing and ends
func _check_raiders() -> String:
    for kind in Game.CFG.raiders.kinds:
        var r := EnemyRig.make(kind)
        if r == null:
            return "the %s model did not load" % kind
        main.current.add_child(r)
        await _frames(1)
        var before := {}
        for l in r.limbs:
            for k in ["up", "lo", "end"]:
                before[l[k]] = l[k].transform.origin
        r.pose_crew()
        for n in before:
            if n.is_visible_in_tree() and n.transform.origin.distance_to(before[n]) > 0.02:      # (seated legs are one merged mesh: their loose parts are hidden)
                return "%s: the crew's limbs do not solve back to their rest pose (%s, %.3f m)" % [kind, n.name, n.transform.origin.distance_to(before[n])]
        if r.limbs.is_empty() or r.wheels.is_empty():
            return "%s: no crew limbs or no wheels were found in the model" % kind
        r.set_state("damaged", main.current)
        r.set_state("wrecked", main.current)
        if r.fires.is_empty() or r.part(String(r.def.crew[0].node)).visible:
            return "%s: the wrecked look did not burn or kept its crew" % kind
        r.queue_free()
    for slot in ["gun", "ammo", "sight", "belt", "headgun"]:      # back to the stock gun, so a raider lasts long enough to do its thing
        Game.fit_part(slot, 0)
    for kind in Game.CFG.raiders.kinds:
        Game.state.cash = 99999.0
        Game.repair()
        var to := ""
        var best := 1e9
        for id in Game.towns:      # the nearest depot far enough away for a run with room for a raider
            if not Game.towns[id].depot or id == Game.state.at:
                continue
            var miles: float = float(Game.route(Game.state.at, id).miles)
            if miles >= 150.0 and miles <= Game.full_range() and miles < best:
                best = miles
                to = id
        if to == "":
            return "no depot within a tank to drive a raider test to"
        var route: Dictionary = Game.route(Game.state.at, to)
        Game.buy_gas(Game.gas_to_buy(route.miles), true)
        route.gas_paid = 0.0
        Game.pending_run = route
        main.go("run")
        await _frames(5)
        var run: Node = main.current
        run.race.at_miles = -1.0
        run.roadblock.at_miles = -1.0
        run.packs.at_miles = -1.0
        run.raiders.plan.clear()
        run.hazards.clear()
        run.raiders.force(kind)
        var health0: float = Game.state.health
        var states := {}
        var guard := 0
        while not run.hud.has("done"):
            _bot(run, 1.0 / 30.0)
            if run.raiders.busy():
                states[run.raiders.first().st] = true
            await get_tree().process_frame
            guard += 1
            if guard > 30 * 600:
                return "the %s run never ended" % kind
        await _frames(5)
        var sum: Dictionary = Game.last_summary
        var line := ""
        for e in sum.events:
            var names: Array = [Game.CFG.raiders.kinds[kind].name] + Game.CFG.raiders.kinds[kind].get("bodies", {}).values().map(func(b): return b.name)      # (the truck comes as a buggy, a van or a boat too)
            if names.any(func(n): return String(e).to_lower().contains(String(n).to_lower().trim_prefix("raider "))):
                line = e
        print("TRIP raider %s: %s to %s, health %d to %d, it went through %s, result: %s" % [kind, sum.kind, Game.towns[sum.to].name, int(health0), int(Game.state.health), str(states.keys()), line if line != "" else "none"])
        if not run.raiders.seen.any(func(k): return Game.CFG.raiders.kinds[k].get("drives", k) == Game.CFG.raiders.kinds[kind].get("drives", kind)):      # (a pack mixes its bikes)
            return "the %s never showed up" % kind
        if sum.kind == "arrive" and line == "":
            return "the %s never finished (not wrecked, not outlasted)" % kind
        if kind == "technical" and (not states.has("pace") or not bool(Game.state.holed)):
            return "the technical never got to pace the car and put rounds into it"
        if kind == "rammer" and not states.has("go"):
            return "the rammer never committed to a move"
        if not _press("Continue"):
            return "no continue button after the %s run" % kind
        await _frames(5)
    Game.state.cash = 99999.0
    Game.repair()
    return ""

# ----- the people on raider vehicles: each can be shot on his own; without his shooter a driver drops back and comes again to ram; without its
# driver the vehicle crashes, full bounty; whoever comes off falls on the road, and all bodies together stay under the cap
func _raider_ready(kind: String) -> Array:
    var run: Node = await _stage()
    Game.repair()
    run.raiders.force(kind)
    var r: Raider = null
    for i in range(400):
        await _frames(1)
        r = run.raiders.first()
        if r and r.st == "pace": break
    return [run, r]

func _point(run: Node, at: Vector3) -> void:      # the main gun straight at a place, also where a gun in a window could not turn to: these ask what a round hits, not how far the gun goes
    var to: Vector3 = (at - run.guns.gun_at()).normalized()
    run.aim = run.guns.aim_at(at) if run.guns.ring else Vector2(atan2(-to.z, to.x), asin(to.y))

# Low in its side, where the line from the gun passes as far from everybody on it as it can (a gun that stands high shoots down past the driver's window).
func _beside_them(run: Node, r: Raider) -> Vector3:
    var from: Vector3 = run.guns.gun_at()
    var best := Vector3.ZERO
    var most := -1.0
    for along in [0.0, -1.8, -0.9, 0.9, 1.8]:
        var at: Vector3 = run.bend.point(Vector3(r.tg.x, 0.3, r.tg.z + along))
        var gap := INF
        for p in r.people:
            var him: Vector3 = run.bend.point(p.spot())
            gap = minf(gap, Geometry3D.get_closest_point_to_segment_uncapped(him, from, at).distance_to(him))
        if gap > most + 0.01:
            most = gap
            best = at
    return best

func _check_people() -> String:
    var told := []
    var todo := ["bike", "technical"]
    var again := 0
    while not todo.is_empty():
        var kind: String = todo[0]
        var set_up: Array = await _raider_ready(kind)
        var run: Node = set_up[0]
        var r: Raider = set_up[1]
        if r == null or r.people.size() != 2 or r.st != "pace": return "the %s did not turn up with two people on it" % kind
        for p in r.people:
            if not run.zs.has(p.tg): return "the %s's %s is not a target of his own" % [kind, p.def.name]
        # from the gunner's seat a round goes where you aim: at a man it hits him, beside him it hits the vehicle
        if kind == "technical":
            Game.state.ammo = Game.ammo_max()      # (with an empty belt the gunner in the pickup's bed holds his handgun up instead, and from up there the low round below goes in at the driver's window)
            run._swap_seat()
            await _frames(45)
            var man: RaiderPerson = r.people[0]
            _point(run, run.bend.point(man.spot()))
            var body: float = r.tg.hp
            run._damage(r.tg, 10.0)
            if man.hp >= man.hp_max: return "a round aimed at the bed gunner missed him"
            _point(run, _beside_them(run, r))
            run._damage(r.tg, 10.0)
            if float(r.tg.hp) != body - 10.0: return "a round into the truck's side did not hurt the truck (%.0f of %.0f)" % [r.tg.hp, body]
            run._swap_seat()
            await _frames(45)
        # the shooter dies: no more attacks, a bounty, a body; the driver drops back, then hits the car
        var cash: float = Game.state.cash
        var shooter: RaiderPerson = r.people[0]
        shooter.hurt(1e4)
        await _frames(2)
        if shooter.alive or float(Game.state.cash) <= cash: return "shooting the %s paid nothing" % shooter.def.name
        if run.raiders.dolls.filter(func(d): return d.on).size() != 1: return "the %s left no body" % shooter.def.name
        if r.rig.part(String(shooter.def.node)).visible or (shooter.def.has("holds") and r.rig.part(String(shooter.def.holds)).visible): return "the dead %s is still on the vehicle" % shooter.def.name
        var back := 0.0
        var health := INF
        var hit := false
        var low := 9.0
        for i in range(900):
            await _frames(1)
            run.car_tx = 1.85
            back = maxf(back, r.z)
            for d in run.raiders.dolls:
                if d.on: low = minf(low, d.middle().y)
            if r.fury and not r.st in ["react", "regroup"] and health == INF: health = Game.state.health
            if health != INF and float(Game.state.health) < health - 1.0: hit = true
            if hit or r.gone: break
        if back < 8.0: return "the %s's driver never dropped back (%.1f m)" % [kind, back]
        if not hit and r.gone and again < 2:      # (he can run into the car by himself on his way back, and is down before he does anything: once more then)
            again += 1
            continue
        if not hit: return "the %s's driver came back and did nothing (%s, %s, %.1f m aside, %.1f m back)" % [kind, r.st, "gone" if r.gone else "still there", r.x - run.car_x, r.z]
        todo.pop_front()
        if low < -0.2 or low > 0.5: return "the body ended up %.1f m off the road" % low
        # then the driver: out of control, a crash, the full bounty once
        cash = Game.state.cash
        var count := int(Game.state.stats.get("raiders", 0))
        r.driver().hurt(1e4)
        var burnt := false
        for i in range(120):
            await _frames(1)
            if r.gone and is_instance_valid(r.rig) and (r.rig.state == "wrecked" or not run.raiders.wrecks.is_empty()): burnt = true
        if not burnt: return "the %s drove on without a driver" % kind
        if absf(float(Game.state.cash) - cash - r.bounty) > 0.5 or int(Game.state.stats.raiders) != count + 1: return "a dead driver paid %.0f, not the bounty of %.0f" % [float(Game.state.cash) - cash, r.bounty]
        told.append("%s drops back %.0f m, then hits" % [kind, back])
    # the rammer's driver sits behind a cage
    var rs: Node = await _stage()
    var ram: Raider = rs.raiders.spawn("rammer", {"z": 0.0, "x": rs.car_x + 4.0})
    ram.z = 0.0
    var caged: RaiderPerson = ram.driver()
    caged.hurt(100.0)
    if not caged.alive or caged.hp < caged.hp_max - 11.0: return "the rammer's cage does not protect its driver"
    # ramming a bike throws both of them
    rs = await _stage()
    var b: Raider = rs.raiders.spawn("bike", {"x": rs.car_x - 2.2, "z": 0.0})
    b.st = "pace"
    await _frames(2)
    rs.car_tx = rs.car_x - 5.0
    b.alert = 0.001      # (this one does not see it coming: 7 in 10 do, and get away)
    b.wary = false
    for i in range(40):
        await _frames(1)
        if b.gone: break
    if not b.gone or rs.raiders.dolls.filter(func(d): return d.on).size() != 2: return "ramming the bike did not throw its two riders"
    # the cap holds with zombies and raiders together
    var most := 0
    for i in range(8):
        var q: Raider = rs.raiders.spawn(["bike", "technical"][i % 2], {"x": rs.car_x + 4.0, "z": -4.0, "quiet": true})
        q.settle(0.0, 30.0)
        q.fall_how = "ram"
        q.wreck()
        rs._kill(_put(rs, false, "R", rs.car_x + 3.0, -2.0))
        await _frames(1)
        most = maxi(most, rs.crowd.bodies())
    rs.raiders.cars.clear()
    if most > int(Game.CFG.zombies.ragdolls) or most < 8: return "%d bodies at once, the cap is %d" % [most, int(Game.CFG.zombies.ragdolls)]
    await _frames(400)
    if rs.crowd.bodies() > 0: return "bodies are still about 13 seconds later"
    main.go("garage")
    await _frames(5)
    Game.repair()
    print("TRIP people: %s; without a driver it crashes for the full bounty; %d bodies at most, all gone again" % ["; ".join(told), most])
    return ""

# ----- bikes in packs: both sides at once, never on top of each other, and every plan does what it says to a car that does nothing
# and can be got out of by a driver who does the right thing.
func _pack(tactic: String, count: int, kinds: Array) -> Array:
    var run: Node = await _stage()
    Game.repair()
    run.car_tx = 1.85
    run.raiders.test_drop = ""
    var p: RaiderPack = run.raiders.spawn_pack(count, {"kinds": kinds})
    for i in range(300):
        await _frames(1)
        if p.ready_bikes().size() == count and p.bikes.all(func(b): return b.in_place()): break
    if tactic != "": p.begin(tactic)
    p.lasts = 99.0
    return [run, p]

func _check_packs() -> String:
    var B: Array[String] = ["bike", "bike", "bike", "bike", "bike"]
    # how many come
    for tier in range(4):
        var span: Array = Game.CFG.raiders.pack.size[tier]
        if int(span[0]) < 1 or int(span[1]) > 5 or (tier > 0 and int(span[1]) < int(Game.CFG.raiders.pack.size[tier - 1][1])): return "pack sizes do not grow with the danger tier"
    # five of them: one event, one bar, both sides, room between them, through every change of plan
    var got: Array = await _pack("", 5, B)
    var run: Node = got[0]
    var p: RaiderPack = got[1]
    if run.raiders.cars.size() != 5 or not run.raiders.busy(): return "a pack of five is %d raiders" % run.raiders.cars.size()
    run.raiders.force("technical")
    Game.repair()
    var tight := 0.0
    var worst := 9.0
    var sides := {}
    for k in ["harass", "pincer", "ahead", "leap", "hit_run"]:
        p.begin(k)
        p.lasts = 99.0
        for i in range(150):
            await _frames(1)
            run.car_tx = 1.85
            if i % 30 == 0: Game.repair()
            for a in range(p.bikes.size()):
                sides[p.bikes[a].side] = true
                for b in range(a + 1, p.bikes.size()):
                    var dx: float = absf(p.bikes[a].x - p.bikes[b].x)
                    var dz: float = absf(p.bikes[a].z - p.bikes[b].z)
                    var gap := maxf(dx / 0.7, dz / 1.9)      # under 1: inside each other
                    if gap < 1.0: tight += 1.0 / 30.0
                    worst = minf(worst, gap)
    if sides.size() != 2: return "the pack stayed on one side"
    if tight > 2.5: return "bikes rode inside each other for %.1f seconds" % tight
    if run.raiders.seen.has("technical"): return "another raider turned up in the middle of a pack"
    var told := ["five ride apart (%.1f s of touching in 25 s)" % tight]
    # pincer: hit from both sides within a second
    got = await _pack("pincer", 2, B)
    run = got[0]
    var times := {}
    for i in range(400):
        await _frames(1)
        run.car_tx = 1.85
        for b in got[1].bikes:
            if b.st == "strike" and not times.has(b.side): times[b.side] = i
        if times.size() == 2: break
    if times.size() != 2 or absi(times[-1.0] - times[1.0]) > 30: return "the pincer did not strike from both sides at once (%s)" % str(times)
    # ahead: what is dropped does its work on a car that stays, and misses one that changes lanes at the warning
    for drop in ["caltrops", "oil", "bottle"]:
        for play in ["stay", "dodge"]:
            got = await _pack("", 1, B)
            run = got[0]
            run.raiders.test_drop = drop
            got[1].begin("ahead")
            got[1].lasts = 99.0
            var b: RaiderBike = got[1].bikes[0]
            var hp: float = Game.state.health
            var slow := 9.0
            var slid := 0.0
            var lane: float = run.car_tx
            var dropped := false
            for i in range(420):
                await _frames(1)
                if play == "dodge" and b.st == "aim" and b.since > 0.7 and run.car_tx == 1.85: run.car_tx = run.LANES[1] if b.x > 0.0 else run.LANES[2]
                if b.st == "aim": dropped = true
                if run.raiders.drops.flat_t > 0.0: slow = minf(slow, run.speed / Game.top_speed())
                if run.raiders.drops.slip_t > 0.0: slid = maxf(slid, absf(run.car_x - lane))
                if dropped and b.st == "pace" and run.raiders.drops.items.is_empty() and run.raiders.bottles.is_empty(): break
            if not dropped: return "the bike never got in front to drop its %s" % drop
            var hit: bool = run.raiders.drops.hits.has(drop) if drop != "bottle" else float(Game.state.health) < hp - 4.0
            if hit != (play == "stay"): return "%s: %s a car that did %s" % [drop, "hit" if hit else "missed", play]
            if play == "stay" and drop == "caltrops" and slow > 0.8: return "a cut tire did not slow the car (%.2f of its top speed)" % slow
            if play == "stay" and drop == "oil" and slid < 0.8: return "oil did not make the car slide (%.1f m)" % slid
    # leap: he lands on a car that drives on, misses one that swerves, is thrown off by swerving and can be shot off
    for play in ["stay", "dodge", "shoot"]:
        got = await _pack("leap", 1, B)
        run = got[0]
        if run.guns.partner: run.cool = 999.0      # (a man on his feet with a rifle would shoot him off before he does anything, and so does the driver where he can reach the trunk)
        run.guns.hand_t = 999.0
        var b: RaiderBike = got[1].bikes[0]
        var hp: float = Game.state.health
        var landed := false
        for i in range(400):
            await _frames(1)
            if play == "dodge" and b.st == "crouch" and b.at < 0.3: run.car_tx = run.car_x - 5.0 if b.x > 0.0 else run.car_x + 5.0
            if not run.raiders.boarders.is_empty(): landed = landed or run.raiders.boarders[0].held > 0.0
            if landed or run.raiders.off > 0: break
        if landed != (play != "dodge"): return "leap: the pillion %s a car that did %s" % ["landed on" if landed else "missed", play]
        if not landed: continue
        await _frames(60)
        if float(Game.state.health) >= hp: return "the man on the trunk does nothing"
        if run.raiders.boarders.is_empty(): return "the man on the trunk was gone before anything was done to him"
        if not run.zs.has(run.raiders.boarders[0].tg): return "the man on the trunk cannot be shot at"
        if play == "shoot": run._damage(run.raiders.boarders[0].tg, 500.0)
        for i in range(150):
            if run.raiders.off > 0: break
            if play == "stay" and i % 8 == 0: run.car_tx = clampf(run.car_x + (6.0 if (i / 8) % 2 == 0 else -6.0), -7.4, 7.4)
            await _frames(1)
        await _frames(2)
        if run.raiders.off != 1 or not run.raiders.boarders.is_empty(): return "he could not be %s off the trunk" % ("shot" if play == "shoot" else "shaken")
        if not run.raiders.dolls.any(func(d): return d.on): return "he left the trunk without falling"
    # hit and run: past the car, and some come back head-on
    seed(5)
    got = await _pack("hit_run", 3, B)
    run = got[0]
    var st := {}
    for i in range(2700):      # (which of them turn round is a matter of dice: the loop stops once one has)
        await _frames(1)
        run.car_tx = 1.85
        if i % 60 == 0: Game.repair()
        got[1].lasts = 99.0
        for b in got[1].bikes: st[b.st] = true
        if st.has("oncoming") and st.has("peel"): break
    if not st.has("run") or not st.has("peel") or not st.has("oncoming"): return "hit and run only did %s" % str(st.keys())
    # the machine pistol: it hurts from either side, and stops when the pillion is dead
    for side in [-1.0, 1.0]:
        run = await _stage()
        Game.repair()
        var b: RaiderBike = run.raiders.spawn("bike_smg", {"side": side})
        var hp: float = Game.state.health
        for i in range(500):
            await _frames(1)
            run.car_tx = 1.85
            if float(Game.state.health) < hp: break
        if float(Game.state.health) >= hp: return "the machine pistol never hit the car from side %d" % side
        b.people[0].hurt(1e4)
        await _frames(30)
        hp = Game.state.health
        for i in range(40): await _frames(1)
        if float(Game.state.health) < hp: return "the machine pistol fires without its pillion"
    # he gets out of the way of a swerve most of the time, but not while he is swinging
    var away := {"pace": 0, "wind": 0}
    var steering := {}      # (better steering catches more of them)
    for s in Game.slots(): if Game.CFG.slots[s].parts[0].has("steer"): steering[s] = Game.fitted(s)
    for s in steering: Game.fit_part(s, 0)
    for when in away:
        for i in range(12):
            run = await _stage()
            Game.repair()
            run.car_tx = [1.85, -1.85][i % 2]
            run.car_x = run.car_tx
            var b: RaiderBike = run.raiders.spawn("bike", {"side": -1.0 if i % 4 < 2 else 1.0, "quiet": true, "x": run.car_x + (-2.6 if i % 4 < 2 else 2.6), "z": 0.4})
            b.own = run.road_v()
            b.pack.next = 99.0
            await _frames(8)
            if when == "wind": b.strike()
            seed(6 + i)      # (the same dice every time: with others he gets away from all twelve about once in a hundred tests. Only now, because a run that starts takes some by the clock)
            run.car_tx = run.car_x + b.side * 4.0
            await _frames(24)
            if not b.gone: away[when] += 1
    for s in steering: Game.fit_part(s, steering[s])
    if away.pace < 3 or away.pace > 11: return "a bike got away from %d of 12 swerves" % away.pace
    if away.wind > 1: return "a bike that is swinging got away from %d of 12 swerves" % away.wind
    told.append("dodges %d of 12 swerves, %d while swinging" % [away.pace, away.wind])
    main.go("garage")
    await _frames(5)
    Game.repair()
    print("TRIP packs: %s; pincer, caltrops, oil, bottle, leap, hit and run and machine pistol all land on a car that does nothing; drops and leap can be dodged" % "; ".join(told))
    return ""

# ----- running a bike down: from the side, from behind, head-on and by braking in front of it
func _check_crashes() -> String:
    var told := []
    for how in ["side", "rear", "head", "tail"]:
        var run: Node = await _stage()
        Game.repair()
        var b: RaiderBike = run.raiders.spawn("bike", {"side": -1.0, "quiet": true, "x": run.car_x + (-2.6 if how == "side" else 0.2), "z": {"side": 0.0, "rear": -7.0, "head": -40.0, "tail": 4.4}[how]})
        b.pack.next = 99.0
        b.go_to("held", 99.0)
        b.own = run.road_v()
        if how == "head":
            b.rig.face(false)
            b.own = -10.0
        var cash: float = Game.state.cash
        var speed: float = run.speed
        if how == "side": run.car_tx = run.car_x - 5.0
        if how == "tail": run.brake = 1.0
        for i in range(90):
            if how == "rear": b.own = run.road_v() - 8.0
            b.z += (run.road_v() - b.own) / 30.0
            await _frames(1)
            if b.gone: break
        run.brake = 0.0
        if not b.gone: return "the car drove through a bike (%s)" % how
        if b.crash_how != how: return "a %s crash was taken for a %s one" % [how, b.crash_how]
        if run.raiders.dolls.filter(func(d): return d.on).size() != 2: return "a %s crash did not throw both riders" % how
        if absf(float(Game.state.cash) - cash - b.bounty) > 0.5: return "a %s crash paid %.0f" % [how, float(Game.state.cash) - cash]
        var lost: float = Game.max_health() - float(Game.state.health)
        if lost <= 0.0 or lost > 6.0 * run.threat_hurt: return "a %s crash cost the car %.1f" % [how, lost]
        if Game.state.dmg.values().max() < 0.08: return "a %s crash left no dent" % how
        if run.raiders.wrecks.size() != 1: return "a %s crash left no wreck" % how
        var w: BikeWreck = run.raiders.wrecks[0]
        var up := 0
        var top := 0.0
        for i in range(75):
            await _frames(1)
            top = maxf(top, w.p.y)
            up = up + 1 if w.down and w.p.y == 0.0 and is_instance_valid(w.rig) and absf(w.rig.basis.y.normalized().y) > 0.8 and w.age > 1.5 else 0
            if up > 12: return "the bike stands up again after a %s crash" % how      # (while it tumbles it is the right way up for a moment)
        if not w.down: return "the bike never came down after a %s crash" % how
        told.append("%s slides %.0f m, flies %.1f" % [how, w.slid, top])
        for i in range(400):
            if run.raiders.wrecks.is_empty(): break
            await _frames(1)
        if not run.raiders.wrecks.is_empty(): return "the wreck of a %s crash never went away" % how
    main.go("garage")
    await _frames(5)
    Game.repair()
    print("TRIP bike crashes: %s" % "; ".join(told))
    return ""

# ----- the flatbed: two riflemen who both hit, each with his own health; with both down the driver comes to ram
func _check_fight(one := "") -> String: return await load("res://scripts/trip_test_fight.gd").new(self).run(one)

func _check_flatbed() -> String:
    for side in [-1.0, 1.0]:
        var run: Node = await _stage()
        Game.repair()
        var f: RaiderFlatbed = run.raiders.spawn("flatbed", {"side": side})
        var fired := {}
        var hp: float = Game.state.health
        for i in range(600):
            await _frames(1)
            run.car_tx = 1.85
            for g in f.guns:
                if g.flash > 0.0: fired[g.which] = true
            if fired.size() == 2 and float(Game.state.health) < hp: break
        if fired.size() != 2 or float(Game.state.health) >= hp: return "the flatbed's riflemen did not both fire (%s) from side %d" % [str(fired.keys()), side]
        var other: float = f.people[1].hp
        f.people[0].hurt(1e4)
        if f.people[1].hp < other or f.fury or f.shooters_left() != 1: return "one dead rifleman took the other with him"
        f.people[1].hurt(1e4)
        await _frames(5)
        if not f.fury or run.raiders.dolls.filter(func(d): return d.on).size() != 2: return "the flatbed's driver does not know his men are dead"
        for i in range(900):
            await _frames(1)
            run.car_tx = 1.85
            if f.rams > 0: break
        if f.rams == 0: return "the flatbed's driver never came back to ram"
    main.go("garage")
    await _frames(5)
    Game.repair()
    print("TRIP flatbed: both riflemen fire from either side, die one at a time, then the driver rams")
    return ""

# ----- the rammer: every move lands on a car that does nothing and can be got out of, it stays after a hit, and it can be outrun.
# And the load takes CFG.cargo.durability times as much as it used to, whatever hits it.
func _rammer_move(move: String, dir: String, play: String) -> Dictionary:
    var run: Node = await _stage()
    Game.repair()
    run.raiders.test_dir = dir
    run.raiders.test_moves = [move]
    run.raiders.force("rammer")
    await _frames(2)
    var e: RaiderRammer = run.raiders.first()
    var health0: float = Game.state.health
    for i in range(1500):
        await _frames(1)
        run.brake = 0.0
        if play == "out":
            match move:
                "swipe": run.brake = 1.0 if e.st in ["ready", "go"] else 0.0
                "block", "push": if e.st == "ready" and e.move == move and e.since < 0.05: run.car_tx = run.LANES[1 if e.x > 0.0 else 2]      # at the first warning
                "charge": if e.st == "go" and e.since < 0.05: run.car_tx = run.LANES[1 if e.x > 0.0 else 2]      # (once it has committed: before that it follows)
        if not e.moves_done.is_empty() or e.gone: break
    run.brake = 0.0
    return {"run": run, "e": e, "how": e.moves_done[0][1] if not e.moves_done.is_empty() else "nothing", "cost": health0 - float(Game.state.health)}

func _check_rammer() -> String:
    var told := []
    for m in [["swipe", "rear"], ["block", "rear"], ["push", "rear"], ["charge", "rear"], ["charge", "front"]]:
        var name: String = m[0] + (" " + m[1] if m[0] == "charge" else "")
        var still: Dictionary = await _rammer_move(m[0], m[1], "still")
        if still.cost < 4.0 or still.how in ["nothing", "missed", "never got there", "dodged"]:
            return "the rammer's %s never landed on a car that did nothing (%s, %.0f health)" % [name, still.how, still.cost]
        await _frames(120)
        if still.e.gone:
            return "the rammer left after its %s" % name
        var out: Dictionary = await _rammer_move(m[0], m[1], "out")
        if out.cost > still.cost * 0.35:
            return "there is no way out of the rammer's %s (%s, %.0f health; doing nothing %.0f)" % [name, out.how, out.cost, still.cost]
        told.append("%s %.0f (%s) or %.0f (%s)" % [name, still.cost, still.how, out.cost, out.how])
    # nitrous leaves it behind
    var run: Node = await _stage()
    run.raiders.test_dir = "rear"
    run.raiders.force("rammer")
    await _frames(2)
    var e: RaiderRammer = run.raiders.first()
    for i in range(900):
        await _frames(1)
        run.car_tx = 1.85      # (back on the road after a shove)
        if e.seen_t > 4.5 and e.st == "station" and absf(run.car_x - 1.85) < 0.5 and run.speed > 0.95: break
    var engine: Array = [Game.fitted("engine"), Game.fitted("boost")]
    Game.fit_part("engine", 0)      # the smallest shot on the slowest car
    Game.fit_part("boost", 1)
    run.boost_cool = 0.0
    run._boost()
    for i in range(300):
        await _frames(1)
        run.car_tx = 1.85
        if e.gone: break
    Game.fit_part("engine", engine[0])
    Game.fit_part("boost", engine[1])
    if not e.gone:
        return "nitrous does not shake the rammer off (it is %.0f m back)" % e.z
    # the load: the same knock costs a load 1 / durability of what it did
    var kept: Array = Game.state.cargo
    Game.state.cargo = []
    _rule_job(990020, "trunk", "", true)
    run._hurt_cargo(10.0, 10.0)
    var cond: float = Game.state.cargo[0].cond
    Game.state.cargo = kept
    if absf(100.0 - cond - 10.0 / float(Game.CFG.cargo.durability)) > 0.01:
        return "a knock of 10 took %.1f off a crate" % (100.0 - cond)
    main.go("garage")
    await _frames(5)
    Game.repair()
    print("TRIP rammer: health lost doing nothing or getting out of the way: %s; stays after a hit, nitrous loses it" % ", ".join(told))
    return ""

# ----- crew: hands on the wheel, the gunner's hands on the grips when the gun is out, and both handguns come out and aim
func _check_crew() -> String:
    main.current.crew_aboard = true
    main.current.refresh()
    await _frames(2)
    var rig: CarRig = main.current.rig
    var crew: CrewRig = rig.crew
    if crew == null or not crew.ok:
        return "the car has no crew rig"
    Game.fit_part("gloves", 0)      # bare hands first; the gloves go on further down
    Game.fit_part("shades", 0)
    rig.apply()
    await _frames(5)
    if rig.part("Crew_Driver_Sunglasses").is_visible_in_tree():
        return "the driver wears sunglasses with none fitted"
    var rim: Vector3 = rig.part("Steering_Wheel").global_position
    for hand in ["Crew_Driver_ArmL_Hand", "Crew_Driver_ArmR_Hand"]:
        var d: float = rig.part(hand).global_position.distance_to(rim)
        if d < 0.08 or d > 0.26:
            return "the driver's hand %s is not on the steering wheel rim (%.2f m from its centre)" % [hand, d]
    var shape := _hand_shapes(rig, "Crew_Driver", "_Hand_Bare")      # closed round the rim, and only that shape showing
    if shape != "":
        return shape
    var yaw: Node3D = rig.part("Gun_Yaw")
    var partner: bool = Game.car().gun.kind == "partner"      # (he has a rifle in his hands: scripts/trip_test_convertible.gd)
    if yaw: yaw.rotation.y = -PI / 2.0      # swing the gun out of the window
    await _frames(20)
    var grips: Vector3 = rig.part("Gun_Pitch").global_transform * Vector3(-0.305, 0.005, 0.0) if yaw else Vector3.ZERO
    for hand in ["Crew_Gunner_ArmL_Hand", "Crew_Gunner_ArmR_Hand"]:
        var d: float = rig.part(hand).global_position.distance_to(grips)
        if yaw and d > 0.14:
            return "the gunner's hand %s is not on the spade grips with the gun out (%.2f m away)" % [hand, d]
    shape = _hand_shapes(rig, "Crew_Gunner", "_Hand_Bare")
    if shape != "":
        return shape
    Game.state.cash = 99999.0
    for slot in ["gloves", "shades"]:      # gloves and sunglasses show when fitted
        if not Game.owns(slot, 1):
            Game.buy_part(slot, 1)
        Game.fit_part(slot, 1)
    rig.apply()
    await _frames(3)
    shape = _hand_shapes(rig, "Crew_Driver", "_Hand_Gloved")
    if shape == "": shape = _hand_shapes(rig, "Crew_Gunner", "_Hand_Gloved")
    if shape != "":
        return shape
    for who in ["Crew_Driver", "Crew_Gunner"]:
        var glasses: Node3D = rig.part(who + "_Sunglasses")
        if glasses == null or not glasses.is_visible_in_tree():
            return "%s is not wearing the sunglasses that are fitted" % who
    if yaw: yaw.rotation.y = 0.0
    if not Game.owns("handgun", 1):
        Game.state.cash = 99999.0
        Game.buy_part("handgun", 1)
    rig.apply()
    var side: Vector3 = rig.global_transform * Vector3(-4.0, 1.0, -1.0)      # something to shoot at on the driver's side
    var aimed := -1
    for i in range(90):
        if crew.driver_gun(side) and aimed < 0:
            aimed = i
        await _frames(1)
    var gun: Node3D = rig.part("Driver_Handgun")
    var out: Vector3 = crew.body.global_transform.affine_inverse() * gun.global_position
    if aimed < 0 or not gun.visible or out.z > -0.85:
        return "the driver's handgun never came out of his window on aim"
    if partner:
        print("TRIP crew: closed hands on the wheel, both hands of his partner closed on the rifle, bare then gloved, sunglasses on when fitted; driver's handgun on aim after %d frames" % aimed)
        return ""
    side = rig.global_transform * Vector3(4.0, 1.0, -1.0)
    var aimed2 := -1
    for i in range(90):
        if crew.gunner_gun(side) and aimed2 < 0:
            aimed2 = i
        await _frames(1)
    var pistol: Node3D = rig.part("Gunner_Handgun")
    out = crew.body.global_transform.affine_inverse() * pistol.global_position
    if aimed2 < 0 or not pistol.visible or (out.y < float(rig.car.gun.high) if rig.car.gun.kind == "ring" else out.z < 0.85):
        return "the gunner's handgun never came up on aim, or out of his window"
    print("TRIP crew: closed hands on the wheel and on the grips, bare then gloved, sunglasses on when fitted; driver's handgun on aim after %d frames, gunner's after %d" % [aimed, aimed2])
    return ""

# Each hand of one of the crew shows exactly one of its four shapes, and it is the one named (a closed hand, bare or gloved).
func _hand_shapes(rig: CarRig, who: String, want: String) -> String:
    for side in ["L", "R"]:
        var hand: Node3D = rig.part("%s_Arm%s_Hand" % [who, side])
        var showing: Array = []
        for c in hand.get_children():
            if c is Node3D and c.visible:
                showing.append(String(c.name))
        if showing.size() != 1 or not String(showing[0]).ends_with(want):
            return "%s's %s hand shows %s, not its one %s shape" % [who, side, showing, want]
    return ""

# ----- ads and the remove-ads purchase, with stand-in ads: the rules hold (off by default, depot only, capped, opt-in rewards)
func _check_store() -> String:
    if Store.mode != "off" or Store.enabled() or Store.shown.interstitial + Store.shown.rewarded > 0:
        return "the store is not off by default, or an ad showed during the trip"
    Store.mode = "mock"
    Game.CFG.store.mock_seconds = 0.2
    Game.state.settings.erase("no_ads")
    Game.state.stats["runs"] = 99
    Store.run_started()
    Store.runs_since_ad = 99      # everything says an ad is due, except that a run is on
    Store.at_depot()
    Store.reward("", func(): Game.state.cash = -1e6)
    if Store.showing or Store._interstitial_due() or Store.can_reward():
        return "an ad could show during a run"
    Store.runs_since_ad = 0
    Store.in_run = false
    for i in range(int(Game.CFG.store.interstitial_every_runs)):
        Store.run_started()
        Store.run_ended()
    Game.state.stats["runs"] = maxi(int(Game.state.stats.get("runs", 0)), int(Game.CFG.store.grace_runs))
    main.go("garage")
    await _frames(3)
    if not Store.showing or Store.shown.interstitial != 1:
        return "no full-screen ad showed at the depot after %d runs" % int(Game.CFG.store.interstitial_every_runs)
    await get_tree().create_timer(0.6).timeout
    Store.card.get_child(0).get_child(0).get_child(0).get_child(2).pressed.emit()      # the stand-in ad's Close button
    await _frames(3)
    if Store.showing:
        return "the stand-in ad did not close"
    Store.run_started()
    Store.run_ended()
    main.go("garage")
    await _frames(3)
    if Store.showing or Store.shown.interstitial != 1:
        return "a second full-screen ad showed straight after the first (the cap did not hold)"
    if _buttons_named("Watch an ad") > 0:      # (the boosted take and the free fills are looked at with the depot: trip_test_depot.gd, "ads")
        return "the old reward button is still in the garage"
    main.current._pick("settings")
    await _frames(3)
    if not _press("Remove ads") or not Store.no_ads():
        return "the Remove ads button did not remove ads"
    await _frames(3)
    if not _press("Restore Purchases"):
        return "no Restore Purchases button in settings"
    await _frames(3)
    Store.last_ad_ms = -1000000000
    for i in range(int(Game.CFG.store.interstitial_every_runs) + 1):
        Store.run_started()
        Store.run_ended()
    main.go("garage")
    await _frames(3)
    if Store.showing or Store.shown.interstitial != 1:
        return "a full-screen ad showed after ads were removed"
    if not Store.can_reward():
        return "reward ads stopped being offered after ads were removed"
    print("TRIP store: off by default; with stand-in ads: none during a run, one at the depot after %d runs, capped, remove-ads stops forced ads only, restore works" % int(Game.CFG.store.interstitial_every_runs))
    Store.mode = "off"
    return await load("res://scripts/trip_test_store.gd").new(self).run()

# ----- the dash HUD: every control does its job, from both seats, and the gauges read the game
func _check_hud() -> String:
    Game.state.cash = 99999.0
    Game.repair()
    Game.buy_ammo()
    var to := ""
    var best := INF
    for id in Game.towns:
        if not Game.towns[id].depot or id == Game.state.at:
            continue
        var miles: float = float(Game.route(Game.state.at, id).miles)
        if miles <= Game.full_range() and miles < best:
            best = miles
            to = id
    if to == "":
        return "no depot within a tank to try the HUD on"
    var route: Dictionary = Game.route(Game.state.at, to)
    Game.buy_gas(Game.gas_to_buy(route.miles), true)
    route.gas_paid = 0.0
    Game.pending_run = route
    main.go("run")
    await _frames(5)
    var run: Node = main.current
    run.calm = true
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    for kind in run.pickups.timers: run.pickups.timers[kind] = 1e9
    var h: RunHud = run.hud_ctl
    if h == null:
        return "the run has no dash HUD"
    var bad: Array = h.car_problems()
    if not bad.is_empty():
        return "the HUD's car picture: " + ", ".join(bad)
    # every control is where a thumb finds it
    for pair in [["fire", h._c_fire()], ["swap", h._c_swap()], ["eye", h._c_eye()], ["pause", h._r_pause().get_center()], ["wheel", h._c_wheel()]]:
        if h.widget_at(pair[1]) != pair[0]:
            return "the HUD's %s is not where it is drawn" % pair[0]
    # real touches, two fingers at once: one thumb holds FIRE while the other drags the wheel
    var xf: Transform2D = get_viewport().get_final_transform()
    var rounds: float = Game.state.ammo
    var tx: float = run.car_tx
    _touch(0, xf * h._c_wheel(), true)
    _touch(1, xf * h._c_fire(), true)
    await _frames(3)
    if not run.fire_held or not h.down.get("fire", false):
        return "a second finger on FIRE did not hold it down"
    var drag_ev := InputEventScreenDrag.new()
    drag_ev.index = 0
    drag_ev.position = xf * (h._c_wheel() + Vector2(30, 0))
    drag_ev.relative = Vector2(30, 0)
    Input.parse_input_event(drag_ev)
    await _frames(12)
    if run.car_tx <= tx or float(Game.state.ammo) >= rounds:
        return "steering and firing with two fingers at once did not work"
    _touch(1, xf * h._c_fire(), false)
    _touch(0, xf * (h._c_wheel() + Vector2(30, 0)), false)
    await _frames(3)
    if run.fire_held or not h.touches.is_empty():
        return "lifting both fingers left something held"
    run.cool = 0.0
    run.heat = 0.0
    # the wheel: sideways steers, pulled back brakes
    var held := {"w": "wheel", "p0": h._c_wheel(), "p": h._c_wheel()}
    tx = run.car_tx
    h.press("wheel", true)
    h.drag(held, Vector2(-40, 0))
    if not is_equal_approx(run.car_tx, tx - 40.0 * float(Game.CFG.run.steer_drag)):
        return "dragging the wheel sideways did not steer"
    await _frames(60)
    var cruise: float = run.speed
    h.drag(held, Vector2(0, float(Game.CFG.hud.brake_pull)))
    if run.brake < 0.99:
        return "pulling the wheel back did not brake"
    await _frames(60)
    if run.speed > cruise * (float(Game.CFG.run.brake_min) + 0.1):
        return "braking did not slow the car (%.2f of %.2f)" % [run.speed, cruise]
    h.press("wheel", false)
    if run.brake != 0.0:
        return "letting go of the wheel kept the brake on"
    # FIRE from the driver's seat, with its belt ring
    var ammo: float = Game.state.ammo
    h.press("fire", true)
    await _frames(20)
    h.press("fire", false)
    if float(Game.state.ammo) >= ammo or run.heat <= 0.0:
        return "holding FIRE did not fire the stowed gun"
    # NOS: an empty socket until a boost is bought, then a button
    if not Game.owns("boost", 1):
        Game.buy_part("boost", 1)
    Game.fit_part("boost", 0)
    h.tap("nos")
    if run.boost_t > 0.0 or not run.hud.msg.text.contains("NITROUS"):
        return "the empty NOS socket boosts, or does not say what is missing"
    Game.fit_part("boost", 1)
    if h.widget_at(h._c_nos()) != "nos":
        return "the NOS button is missing with a boost fitted"
    h.press("nos", true)
    h.press("nos", false)
    if run.boost_t <= 0.0:
        return "the NOS button did not fire the boost"
    # the eye steps through the chase cameras and comes back round
    var views: int = Game.cams().size()
    for i in range(views):
        h.tap("eye")
        if run.cam_view != (i + 1) % views:
            return "the eye button did not step to the next camera"
    # the gauges read the game: a hit shows on the car picture, the trailer lamp runs green to red
    if h.zone_look("front").v != 0.0:
        return "the car picture shows damage on a repaired car"
    run._hurt(30.0, "ram_big", 0.0)
    if h.zone_look("front").v <= 0.0 or h.zone_look("rear").v != 0.0:
        return "a head-on hit did not show on the front of the car picture"
    var full: Color = h.trailer_color(1.0)
    var dying: Color = h.trailer_color(0.05)
    if not (full.g > full.r and dying.r > dying.g * 2.0):
        return "the trailer lamp does not run from green to red"
    # the gunner's seat: swap, aim on the grips without firing, fire on the open view or the button
    h.tap("swap")
    if run.mode != "gun":
        return "the seat button did not swap to the gunner"
    await _frames(40)
    if h.widget_at(h._c_nos()) == "nos":
        return "the NOS button is live from the gunner's seat"
    if h.widget_at(h._c_grips()) != "grips" or h.widget_at(Vector2(h.size.x * 0.5, h.size.y * 0.45)) != "aimfire":
        return "the gunner's grips or view are not where they are drawn"
    var ax: float = run.aim.x
    h.press("grips", true)
    h.drag({"w": "grips", "p0": h._c_grips(), "p": h._c_grips()}, Vector2(30, 0))
    await _frames(1)      # (a ring turns no faster than it can)
    if run.aim.x == ax or run.aim_down:
        return "dragging the grips should aim without firing"
    h.press("grips", false)
    ammo = Game.state.ammo
    h.press("aimfire", true)
    await _frames(15)
    h.press("aimfire", false)
    var after_view: float = Game.state.ammo
    run.cool = 0.0
    run.heat = 0.0
    h.press("fire", true)
    await _frames(15)
    h.press("fire", false)
    if after_view >= ammo or float(Game.state.ammo) >= after_view:
        return "the gunner could not fire from the view and from the FIRE button"
    h.tap("eye")
    if run.gun_view != 1:
        return "the eye button did not change the gunner's view"
    h.tap("eye")
    h.press("fire", true)
    h.tap("swap")
    if run.mode != "drive" or run.fire_held:
        return "swapping seats left FIRE held down"
    run.prog = run.miles - 0.05
    var guard := 0
    while not run.hud.has("done") and guard < 600:
        await get_tree().process_frame
        guard += 1
    if not run.hud.has("done") or not _press("Continue"):
        return "the run did not end after the HUD checks"
    await _frames(3)
    Game.repair()
    print("TRIP hud: two thumbs steer and fire at once, the wheel steers and brakes, FIRE and NOS work with their rings, the eye steps through %d cameras, the car picture and trailer lamp read the game, and the gunner aims on the grips" % views)
    return ""

# ----- the end of a run: nothing more is lost while the summary is on screen, the HUD names the right highway, losing focus pauses
# ----- the rules of the road, each staged on its own: one line per bug found in the Dec 15 audit (claude/gameplay-audit.md)
# Sound: every name that is called is known, a missing file is only silence, loops start, change and stop by their key, a run with everything
# going stays under the voice cap, and none of it touches the dice the run is played with.
func _check_sound() -> String:
    var M: Dictionary = Game.SOUND_MIX
    var call_name := RegEx.create_from_string("Sfx\\.(?:play|soon|loop)\\(([^\\n]*)")
    var quoted := RegEx.create_from_string("\"([a-z][a-z0-9_]*)\"")
    var called := {}
    for f in DirAccess.get_files_at("res://scripts"):
        f = f.trim_suffix(".remap")
        if not f.ends_with(".gd") or f in ["trip_test.gd", "sfx.gd"]: continue
        for hit in call_name.search_all(FileAccess.get_file_as_string("res://scripts/" + f)):
            for q in quoted.search_all(hit.get_string(1)):
                called[q.get_string(1)] = f
    for id in called:      # (what is left over are words that only help to choose a sound, or the key of a loop)
        if not Game.SOUND.has(Sfx.real_name(id)) and not id in ["kind", "bike", "engine_idle", "engine_off", "rival", "place_"]:
            return "sound: %s plays %s, which is not in Game.SOUND" % [called[id], id]
    for id in M.looped + M.menu + M.warnings + M.ducked + M.priority.keys() + M.kinds.values() + M.places.values():
        if not Game.SOUND.has(id): return "sound: SOUND_MIX speaks of %s, which is not in Game.SOUND" % id
    for kind in Game.CFG.raiders.kinds:      # what each raider arrives and wrecks with, and its engine
        var c: Dictionary = Game.CFG.raiders.kinds[kind]
        for id in [String(c.get("arrives", "horn")), String(c.get("wreck", {}).get("sound", "crash")), String(M.kinds.get(kind, ""))]:
            if not Game.SOUND.has(id): return "sound: raider %s wants '%s', which is not in Game.SOUND" % [kind, id]
    for id in Game.SOUND:      # every name has a recording, the ones heard over and over have several, and a loop is a loop
        var n: int = Sfx.takes(id).size()
        if n == 0: return "sound: no file for %s" % id
        if id in ["mg_t1", "mg_t2", "mg_t3", "mg_t4", "headgun_t1", "headgun_t2", "headgun_t3", "headgun_t4", "pistol", "raider_mg", "raider_smg", "raider_rifle", "hit", "big_hit", "crash", "ram_metal", "bullet_metal", "glass_shatter", "body_thud", "groan", "big_groan"] and n < 3:
            return "sound: only %d takes of %s" % [n, id]
        if Sfx.is_loop(id) != (Sfx.takes(id)[0] is AudioStreamOggVorbis and Sfx.takes(id)[0].loop): return "sound: %s is not closed into a loop" % id
    var bytes := 0
    if FileAccess.file_exists("res://assets/audio/CREDITS.md"):      # (not in the phone build)
        var credits := FileAccess.get_file_as_string("res://assets/audio/CREDITS.md")
        for f in DirAccess.get_files_at("res://assets/audio"):
            if not f.get_extension() in ["ogg", "wav"]: continue
            bytes += FileAccess.get_file_as_bytes("res://assets/audio/" + f).size()
            if not credits.contains("| %s |" % f): return "sound: %s is not in assets/audio/CREDITS.md" % f
            if not Game.SOUND.has(RegEx.create_from_string("_[0-9]$").sub(f.get_basename(), "")): return "sound: nothing is called %s" % f
        if credits.contains("-NC") or credits.contains("-SA") or bytes > 12000000: return "sound: a licence we may not use, or more than 12 MB of sound"
    var was: bool = Game.state.settings.get("sound", true)
    Game.state.settings.sound = true
    seed(4242)
    var want := randi()
    seed(4242)
    Sfx.play("no_such_sound")
    Sfx.loop("nothing", "no_such_loop")
    await _frames(2)
    Sfx.stop("nothing")
    Sfx.loop("t", "wind", 1.0, 1.0)
    Sfx.loop("t2", "engine", 0.5, 1.2, Vector3(3, 0, -5))
    await _frames(10)
    if not (Sfx.has_loop("t") and Sfx.has_loop("t2")): return "sound: a loop did not start"
    Sfx.loop("t2", "engine", 1.0, 0.8, Vector3(-3, 0, 5))
    await _frames(20)
    if absf(float(Sfx.loops.t2.pitch_now) - 0.8) > 0.05 or float(Sfx.loops.t2.level) < 0.95: return "sound: a loop did not follow its new level and pitch"
    Sfx.stop_loops()
    await _frames(60)
    if not Sfx.loops.is_empty(): return "sound: a loop would not stop"
    Sfx.play("skid")      # a loop asked for as a one-shot has to end by itself
    await _frames(2)
    if not Sfx.has_loop("once_skid"): return "sound: a loop played as a one-shot was silent"
    var most := int(M.voices) + int(M.loops)
    Sfx.peak_voices = 0
    for i in range(40):      # a pack of bikes, every gun, and the road, far more than there are voices
        for id in Game.SOUND: Sfx.play(id, 0.1, 0.0, 1.0, Vector3(randf_sfx(i), 1, -i) if i % 2 == 0 else null)
        for b in range(8): Sfx.loop("pack%d" % b, "bike_engine", 1.0, 1.0, Vector3(b - 4, 0, -6))
        for id in M.looped: Sfx.loop("all_" + id, id)
        await _frames(1)
        if Sfx.voices_now() > most: return "sound: %d voices at once, the cap is %d" % [Sfx.voices_now(), most]
    if randi() != want: return "sound: playing sounds used up the run's dice"
    var peak: int = Sfx.peak_voices
    Sfx.stop_loops(true)
    Game.state.settings.sound = false
    Sfx.play("crash")
    Sfx.loop("off", "wind")
    await _frames(3)
    if Sfx.voices_now() > 0 and Sfx.has_loop("off"): return "sound: switched off, something still plays"
    Game.state.settings.sound = was
    # a real run: the engine, the wind and the tires are there, and leaving the run ends them
    var run := await _stage()
    Game.state.settings.sound = true
    await _frames(20)
    for key in ["engine", "engine_idle", "wind", "gravel", "skid"]:
        if not Sfx.has_loop(key): return "sound: no %s loop in a run" % key
    run.car_x = run.ROAD_HALF + 0.3
    run.car_tx = run.car_x
    await _frames(12)
    if float(Sfx.loops.gravel.want) <= 0.2: return "sound: no gravel on the shoulder"
    run.raiders.force("technical")
    await _frames(30)
    if Sfx.loops.keys().filter(func(k): return String(k).begins_with("veh")).is_empty(): return "sound: a raider truck has no engine"
    main.go("garage")
    await _frames(60)
    if not Sfx.loops.is_empty(): return "sound: %s still running in the garage" % [Sfx.loops.keys()]
    Game.state.settings.sound = was
    print("TRIP sound: %d names, all recorded, %.1f MB, %d of them called, at most %d of %d voices with everything going, loops follow their key, the run's dice are untouched" % [Game.SOUND.size(), bytes / 1048576.0, called.size(), peak, most])
    return ""

func randf_sfx(i: int) -> float:      # somewhere to the side, without the run's dice
    return sin(float(i) * 7.3) * 6.0

func _stage() -> Node:      # a quiet run at full speed, nothing on the road, the gun held silent
    Game.state.cash = 99999.0
    Game.repair()
    Game.state.gas = Game.tank_gal()
    Game.state.cargo = []
    Game.pending_run = Game.route(Game.state.at, "ABQ" if Game.state.at != "ABQ" else "FLG")
    main.go("run")
    await _frames(3)
    var run: Node = main.current
    run.calm = true
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    for k in run.pickups.timers: run.pickups.timers[k] = 1e9
    run.speed = Game.top_speed()
    run.cool = 1e9
    run.bend.flat = true      # the rules are checked on a straight road; _check_shape turns the bends back on
    return run

func _put(run: Node, big: bool, from: String, x: float, z: float) -> Dictionary:
    run._spawn(big, from)
    run.zs[-1].x = x
    run.zs[-1].z = z
    return run.zs[-1]

func _rule_job(id: int, slot: String, person: String, fragile: bool) -> void:
    Game.state.cargo.append({"id": id, "name": "Test load", "slot": slot, "trailer": "Box" if slot == "trailer" else "", "person": person, "fragile": fragile,
        "from": Game.state.at, "dest": "MIA", "miles": 100.0, "pay": 100.0, "due": 99.0, "cond": 100.0})

# Curves and hills: the trip has some, they never reach the rules, the car runs wide unless it is held, the AI driver holds it, and the
# gunner hits what he sees. Bodies come down fast.
func _check_shape() -> String:
    var run: Node = await _stage()
    var b: RunBend = run.bend
    b.flat = false
    var S: Dictionary = Game.CFG.road_shape
    var mpm: float = run.scenery.metres_per_mile
    if b.bends.size() < 3:
        return "the trip has only %d bends" % b.bends.size()
    var most := 0.0
    var steep := 0.0
    for i in range(b.turn.size()):
        most = maxf(most, absf(b.turn[i]))
        steep = maxf(steep, absf(b.slope[i]))
    if most > float(S.bend.most) + 0.01 or steep > float(S.hill.most) + 0.005 or steep < 0.01:
        return "the road turns %.2f and climbs %.3f at most" % [most, steep]
    var tight := {}
    for q in b.bends:      # (with road left after it, or the run is over before the shooting is)
        if (float(q.from) + float(q.to)) / 2.0 / mpm > float(run.miles) - 40.0: continue
        if tight.is_empty() or absf(q.r) < absf(tight.r): tight = q
    if tight.is_empty():
        return "no bend with road left after it"
    # in the middle of the tightest bend
    run.exits.depots = []      # (no depot near it may steer the car in)
    run.exits.next = {}
    run.prog = (float(tight.from) + float(tight.to)) / 2.0 / mpm - 1.5
    run.scenery.jump()
    run.signs.jump()
    run.car_x = 0.0
    run.car_tx = 0.0
    var n := Node3D.new()
    run.add_child(n)
    n.position = Vector3(1.0, 0.0, -100.0)
    b.hold(n)
    await _frames(2)
    if n.position != Vector3(1.0, 0.0, -100.0):
        return "a thing on a bent road is not where the rules put it: %s" % str(n.position)
    if b.at(0.0).length() > 0.01 or absf(b.at(-100.0).x) < 1.0 or signf(b.at(-100.0).x) != signf(tight.r):
        return "the bend is drawn wrong: %s at the car, %s 100 m on, radius %.0f" % [str(b.at(0.0)), str(b.at(-100.0)), float(tight.r)]
    n.queue_free()
    await _frames(30)
    var wide: float = run.car_x * -signf(tight.r)
    if wide < 0.1 or wide > 2.5:
        return "left alone in a bend the car runs %.2f m wide in a second" % wide
    # the AI driver holds it in, and the gunner's rounds go where he looks
    run._swap_seat()
    run.zs.clear()
    await _frames(40)
    if absf(run.car_x - run.LANES[run.ai_lane]) > 0.5:
        return "the AI driver is %.2f m off his lane in a bend" % (run.car_x - run.LANES[run.ai_lane])
    run.cool = 0.0
    run.heat = 0.0
    Game.state.ammo = 600.0
    var z := _put(run, false, "R", run.car_x + 7.0, -26.0)
    z.hp = 1e9
    run.aim_down = true
    for i in range(40):
        z.z = -26.0
        z.x = run.car_x + 7.0
        var seen := b.point(Vector3(z.x, 1.0, z.z))
        _point(run, seen)
        await _frames(1)
    run.aim_down = false
    if float(z.hp) > 1e9 - Game.gun_damage() * 8.0:
        return "in a bend the gunner misses what he looks at"
    run._kill(z)
    run._swap_seat()
    # bodies: thrown, and down again at once
    await _frames(60)
    var longest := 0
    for how in ["ram", "shake", "shot"]:
        var d := _put(run, false, "F", run.car_x + 0.8, -3.0)
        await _frames(2)
        run._kill(d, true, how, 1.0)
        var t := 0
        for i in range(60):
            await _frames(1)
            for doll in run.crowd.dolls:
                if doll.on and doll.age < i / 30.0 + 0.1 and doll.middle().y > 0.75: t = i
        longest = maxi(longest, t)
    if longest > 30:
        return "a body hangs in the air for %.1f s" % (longest / 30.0)
    print("TRIP shape: %d bends, the tightest %.0f m, the road turns %.0f degrees and climbs %.0f%% at most; left alone the car runs %.1f m wide in a second, the AI driver holds it, the gunner hits what he sees, bodies are down within %.1f s" % [b.bends.size(), absf(tight.r), rad_to_deg(most), steep * 100.0, wide, longest / 30.0])
    main.go("garage")
    await _frames(2)
    return ""

# The car has weight but goes where you point it; the body settles again; the shake obeys its switch; brakes light up.
func _check_feel() -> String:
    var run: Node = await _stage()
    run.car_tx = -1.85
    await _frames(60)
    run.car_tx = 1.85
    var first := 0
    var there := 0
    var far := 0.0
    var lean := 0.0
    for i in range(60):
        await _frames(1)
        if i == 0: first = int(absf(run.car_vx) * 100.0)
        if there == 0 and absf(run.car_x - 1.85) < 0.3: there = i + 1
        far = maxf(far, run.car_x - 1.85)
        lean = maxf(lean, absf(run.rig.body.rotation.x))
    if there == 0 or there > 33:
        return "a lane change takes %d frames" % there
    if first > 400.0 * float(Game.car().share.steer) * Game.own("steer"):
        return "the car snaps sideways at once (%d cm/s in the first frame)" % first
    if far > 0.3:
        return "the car swings %.2f m past the spot it was steered to" % far
    if lean < 0.01 or absf(run.rig.body.rotation.x) > 0.01 or absf(run.rig.rotation.y) > 0.02:
        return "the body leaned %.3f and stands at %.3f, nose %.3f" % [lean, run.rig.body.rotation.x, run.rig.rotation.y]
    # a car that barely rolls cannot jump a lane
    var keep: float = run.speed
    run.speed = 0.02
    run.car_tx = -5.0
    await _frames(1)
    run.speed = 0.02
    await _frames(1)
    if absf(run.car_vx) > 2.5:
        return "a car at walking pace slides sideways at %.1f m/s" % run.car_vx
    run.speed = keep
    run.car_tx = 1.85
    run.brake = 1.0
    await _frames(5)
    if not run.feel.lamps[0].visible:
        return "the brake lights stay dark"
    run.brake = 0.0
    await _frames(40)
    if run.feel.lamps[0].visible:
        return "the brake lights stay on"
    var moved := []
    for on in [true, false]:
        Game.state.settings.shake = on
        var far_out := 0.0
        for i in range(12):
            run.feel.trauma = 1.0
            await _frames(1)
            far_out = maxf(far_out, absf(run.cam.position.y - float(Game.cams()[run.cam_view].y)))
        moved.append(far_out)
    Game.state.settings.shake = true
    if moved[0] < 0.02 or moved[1] > 0.02:
        return "screen shake: the camera moves %.3f with it on and %.3f with it off" % moved
    print("TRIP feel: a lane change takes %.2f s and stops %.2f m past at most, the body leans %.1f degrees and settles, brake lights work, shake on and off" % [there / 30.0, far, rad_to_deg(lean)])
    main.go("garage")
    await _frames(2)
    return ""

# Zombies share their meshes, the dead go limp and land on the road, and a long fight leaves nothing behind.
func _check_crowd() -> String:
    var run: Node = await _stage()
    var C: Dictionary = Game.CFG.zombies
    var crowd: ZombieCrowd = run.crowd
    var looks := {}
    for i in range(24):
        looks[_put(run, i % 4 == 3, "L" if i % 2 == 0 else "R", run.car_x + (-7.0 if i % 2 == 0 else 7.0), -12.0 - 5.0 * i).look] = true
    if looks.size() < 10:
        return "24 zombies share only %d looks" % looks.size()
    await _frames(2)
    var nodes := 0
    var things := func() -> int: return crowd.find_children("*", "", true, false).size() + run.tracer_pool.size() + run.tracers.size()      # (not the whole tree: signs come and go)
    var most := 0
    var low := 99.0
    var high := -99.0
    for wave in range(8):
        for i in range(6):
            var z := _put(run, i == 5, "F", run.car_x + randf_range(-2.0, 2.0), -12.0 - 2.0 * i)
            z.row = float(ZombieCrowd.kit.bodies[z.b].clips.run.start)
            crowd.add(z)
            run._kill(z, true, ["ram", "shot", "shake"][i % 3], [-1.0, 1.0][i % 2])
        for i in range(45):
            run._tracer(Vector3(run.car_x, 1.0, 0.0), Vector3(run.car_x, 1.0, -20.0), Color.YELLOW)
            await _frames(1)
            var on := crowd.dolls.filter(func(d): return d.on)
            most = maxi(most, on.size())
            for d in on:
                for part in d.parts:
                    low = minf(low, part.global_position.y)
                    high = maxf(high, part.global_position.y)
        if wave == 4: nodes = things.call()      # (by now the pool of bodies is full)
    if most > int(C.ragdolls):
        return "%d ragdolls at once, the cap is %d" % [most, int(C.ragdolls)]
    if most < 4 or not is_finite(low) or not is_finite(high) or low < -0.6 or high > 12.0:
        return "ragdolls misbehave: %d at once, between %.1f and %.1f m up" % [most, low, high]
    if things.call() > nodes + 8:
        return "a long fight piles up nodes: %d, then %d" % [nodes, things.call()]
    run.zs = run.zs.filter(func(z): return z.st == "grab")
    for z in run.zs: run._kill(z, false, "drop")
    await _frames(240)
    if crowd.dolls.any(func(d): return d.on):
        return "ragdolls are still about 8 seconds after the last kill"
    print("TRIP crowd: %d looks in a crowd of 24, %d ragdolls at most, thrown up to %.1f m, all gone again, %d nodes before and %d after 48 kills" % [looks.size(), most, high, nodes, get_tree().get_node_count()])
    main.go("garage")
    await _frames(2)
    return ""

func _check_rules() -> String:
    var fitted: Dictionary = Game.state.fit.duplicate()      # stock parts for this check: the numbers below are a new car's
    for slot in Game.slots(): Game.fit_part(slot, 0)
    var run: Node = await _stage()
    # a car that holds its lane is not safe: one running in from the side gets hold of it
    for at in [1.85, -1.85, 5.55]:
        run.car_x = at
        run.car_tx = at
        var z := _put(run, false, "L", at - 4.0, -24.0)
        z.sp = 5.0
        for i in range(150):
            await _frames(1)
            if z.st != "walk": break
        if z.st != "grab":
            return "a small zombie slid past a car holding still at %.2f" % at
        run._kill(z)
    # one standing in the car's path is run over, one well clear is left behind
    run.car_tx = 1.85
    await _frames(30)
    var hp: float = Game.state.health
    var front := _put(run, false, "F", run.car_x + 0.4, -40.0)
    for i in range(90):
        await _frames(1)
        if front.st != "walk": break
    if front.st != "dead" or float(Game.state.health) >= hp:
        return "a small zombie dead ahead was not run over (it ended %s)" % front.st
    front = _put(run, false, "F", run.car_x - 5.0, -40.0)
    await _frames(90)
    if front.st == "grab":
        return "a small zombie five metres off the car's line still got hold of it"
    # a big one fresh lives through the bumper and hangs on; shot up it goes down and hurts less
    var cost := []
    for share in [1.0, 0.2]:
        run.speed = 1.0
        var b := _put(run, true, "F", run.car_x, -20.0)
        b.hp = float(b.hp) * share
        hp = Game.state.health
        for i in range(60):
            await _frames(1)
            if b.st != "walk": break
        cost.append(hp - float(Game.state.health))
        if b.st != ("grab" if share == 1.0 else "dead"):
            return "a big zombie at %d%% health ended %s after the ram" % [int(share * 100), b.st]
        if b.st == "grab": run._kill(b)
    if cost[1] >= cost[0]:
        return "shooting a big zombie first does not soften the ram"
    # FIRE from the driver's seat hits what is right in front of the hood
    run.cool = 0.0
    run.heat = 0.0
    Game.state.ammo = 600.0
    var near := _put(run, false, "F", run.car_x, -9.0)
    near.hp = 1e9
    run.fire_held = true
    for i in range(30 if Game.car().gun.kind != "partner" else 45):      # (he has to get up and turn round first)
        near.z = -9.0
        near.x = run.car_x
        await _frames(1)
    run.fire_held = false
    if float(near.hp) > 1e9 - Game.gun_damage() * 8.0:
        return "FIRE misses what is right in front of the hood"
    run._kill(near)
    # calm lane changes do not hurt the load; being thrown about for long does
    run = await _stage()
    _rule_job(990010, "seat", "helpless", false)
    for k in range(6):
        run.car_tx = run.LANES[1 + k % 2]
        await _frames(45)
    if float(Game.state.cargo[0].cond) < 100.0:
        return "ordinary lane changes hurt the passenger"
    for k in range(90):
        run.car_tx = clampf(run.car_x + (6.0 if (k / 9) % 2 == 0 else -6.0), -7.0, 7.0)
        await _frames(1)
    if float(Game.state.cargo[0].cond) >= 100.0:
        return "three seconds of hard swerving did not touch the passenger"
    # you on the gun: the AI driver throws off what hangs on the driver's side
    run = await _stage()
    run._swap_seat()
    var stuck := _put(run, false, "L", run.car_x - 1.1, 0.0)
    for i in range(240):
        await _frames(1)
        if stuck.st == "dead": break
    if stuck.st != "dead":
        return "the AI driver never shook a zombie off the driver's side"
    # the rammer and the roadster are solid
    run = await _stage()
    run.raiders.test_dir = "rear"
    run.raiders.test_moves = ["block"]
    run.raiders.force("rammer")
    var inside := 0
    for i in range(900):
        await _frames(1)
        var e: Raider = run.raiders.first()
        if e == null: break
        if e.st == "line" and e.move == "block": run.car_tx = e.x      # it is going by: steer into it
        if e.node.visible and absf(e.z) < 4.0 and absf(run.car_x - e.x) < 1.6: inside += 1
        if e.moves_done.size() > 0: break
    if inside > 1:
        return "the car drove through the rammer for %d frames" % inside
    run = await _stage()
    run.race.at_miles = run.prog
    run.race.stake = 10.0
    await _frames(90)
    run.race.accept()
    inside = 0
    for i in range(60):
        run.car_tx = run.race.rx
        await _frames(1)
        if absf(run.race.rz) < 4.0 and absf(run.car_x - run.race.rx) < 1.6: inside += 1
    if inside > 2:
        return "the car drove through the street racer for %d frames" % inside
    # the trailer's nose stays on the tow ball in the hardest swerve
    Game.state.cargo = []
    _rule_job(990011, "trailer", "", false)
    Game.pending_run = Game.route(Game.state.at, "ABQ" if Game.state.at != "ABQ" else "FLG")
    main.go("run")
    await _frames(3)
    run = main.current
    run.calm = true
    run.speed = 1.0
    var off := 0.0
    for k in range(120):
        run.car_tx = 6.5 if (k / 20) % 2 == 0 else -6.5
        await _frames(1)
        off = maxf(off, absf(run.trailer.position.x - (run.car_x + run.size.ball * sin(run.rig.rotation.y))))
    if off > 0.05:
        return "the trailer came %.2f m off the tow ball" % off
    # a roadblock leaves a gap that can be driven without touching a wreck, with no big one in it
    run = await _stage()
    run.speed = Game.top_speed()
    run.roadblock.at_miles = run.prog
    await _frames(2)
    var lane: float = run.LANES[run.roadblock.open_lanes[0]]
    if run.zs.any(func(q): return q.big and absf(q.x - lane) < 1.8):
        return "a big zombie plugs the roadblock's only gap"
    for i in range(400):
        run.car_tx = lane
        await _frames(1)
        if run.roadblock.state == "done": break
    if run.roadblock.blockers.any(func(q): return q.hit) or run.roadblock.state != "done":
        return "the open lane of a roadblock is not clear"
    # two things on the road never share a spot
    for k in range(3): run.pickups._spawn(["gas", "ammo", "gas"][k])
    var spots := {}
    for it in run.pickups.items: spots[it.node.position.x] = true
    if spots.size() < run.pickups.items.size():
        return "two pickups lie on the same spot"
    # broke after a wreck: the depot still sends the car out able to fight, so one bad run is not the end
    var kept: Dictionary = Game.state.duplicate(true)
    Game.state.cash = 0.0
    Game.state.ammo = 0.0
    Game.state.health = 0.0
    Game.finish_run("wreck", {"driven": 10.0, "lost": [], "events": []})
    if float(Game.state.ammo) < 200.0 or float(Game.state.health) < Game.max_health() * 0.5:
        return "a wreck with no cash leaves %d rounds and %d health: no way back" % [int(Game.state.ammo), int(Game.state.health)]
    Game.state = kept
    Game.state.cargo = []
    for slot in fitted: Game.fit_part(slot, int(fitted[slot]))
    main.go("garage")
    await _frames(5)
    print("TRIP rules: holding still gets you grabbed, what is dead ahead is run over, a fresh big one hangs on (ram %.1f, shot up first %.1f), lane changes are free, the AI driver shakes them off, rammer and roadster are solid, the trailer stays hitched, the roadblock's gap is clear" % [cost[0], cost[1]])
    return ""

# ----- headlight guns: fire ahead while the gunner has the side, on the same ammo, past every front end and without a bumper
func _held(run: Node, frames: int, ahead: float, side: bool) -> Dictionary:      # holds FIRE on something that cannot die; what each gun took off it
    run.guns.gun_t = 0.0
    run.cool = 0.0
    run.heat = 0.0
    Game.state.ammo = 600.0
    run.zs.clear()
    var front := _put(run, true, "F", run.car_x, -ahead)
    var beside: Dictionary = _put(run, true, "R", run.car_x + 7.0, -3.0) if side else {}
    for z in run.zs: z.hp = 1e9
    var shots: int = run.guns.nose_shots
    run.fire_held = run.mode == "drive"
    for i in range(frames):
        front.z = -ahead
        front.x = run.car_x
        if side:
            beside.z = -3.0
            beside.x = run.car_x + 7.0
        await _frames(1)
    run.fire_held = false
    var out := {"front": 1e9 - float(front.hp), "side": 1e9 - float(beside.hp) if side else 0.0, "shots": run.guns.nose_shots - shots, "ammo": 600.0 - float(Game.state.ammo)}
    for z in run.zs: run._kill(z, false, "drop")
    run.zs.clear()
    return out

func _check_headguns() -> String:
    var fitted: Dictionary = Game.state.fit.duplicate()
    for slot in Game.slots(): Game.fit_part(slot, 0)
    Game.state.cash = 99999.0
    for i in range(1, 5): Game.buy_part("headgun", i)
    for i in range(1, 4): Game.buy_part("gun", i)      # (what an old save has to keep, at the end)
    for slot in Game.slots(): Game.fit_part(slot, 0)
    # none fitted: FIRE still takes the main gun for the front, and nothing shows in the grille
    var run: Node = await _stage()
    if run.rig.part("HeadlightGun_L") == null or run.rig.part("HeadlightGun_L").visible:
        return "headlight guns show on a car that has none (or the car file lost them)"
    var plain: Dictionary = await _held(run, 60, 14.0, true)
    if plain.front <= 0.0 or plain.side > 0.0 or plain.shots > 0:
        return "with no headlight guns FIRE should put the main gun on the front (front %d, side %d)" % [plain.front, plain.side]
    # every tier: shut until FIRE, then out, hitting ahead while the gunner works the side, and the shared ammo goes faster
    var drain := []
    for tier in range(1, 5):
        Game.fit_part("headgun", tier)
        run = await _stage()
        if run.rig.part("HeadlightGun_L_Slide").visible or not run.rig.part("HeadlightGun_T%d_L" % tier).visible:
            return "headlight guns tier %d: not shut at the start, or the wrong barrels" % tier
        var both: Dictionary = await _held(run, 60, 14.0, true)
        if both.front <= 0.0 or both.side <= 0.0:
            return "headlight guns tier %d: front %d and side %d hit at once" % [tier, both.front, both.side]
        if both.ammo <= plain.ammo:
            return "headlight guns tier %d: firing both took %d rounds, the main gun alone %d" % [tier, both.ammo, plain.ammo]
        drain.append(int(both.ammo))
        if run.rig.nose_k < 1.0:
            return "headlight guns tier %d went back in while firing" % tier
        await _frames(int((float(Game.CFG.headgun.linger) + float(Game.CFG.headgun.deploy)) * 30.0) + 12)
        if run.rig.nose_k > 0.0 or run.rig.part("HeadlightGun_R_Slide").visible:
            return "headlight guns tier %d did not go back in" % tier
    # nothing bolted on the front stands in their way, and they outlive the bumper
    for front in range(5):
        Game.fit_part("front", front)
        run = await _stage()
        for torn in [false, true]:
            if torn:
                Game.state.dmg["bumpF"] = 1.0
                run.rig.show_damage(run, 20.0)
            var r: Dictionary = await _held(run, 40, 14.0, false)
            if r.shots < 4 or r.front <= 0.0:
                return "headlight guns do not work with front end %d%s" % [front, " torn off" if torn else ""]
            if not torn:
                var name_ := "Front_" + CarRig.tier_name(front)
                for id in run.rig.by_name:
                    if not (id == name_ or id.begins_with(name_ + "_")): continue
                    for n in run.rig.by_name[id]:
                        if not (n is MeshInstance3D) or n.mesh == null: continue
                        var tm: TriangleMesh = n.mesh.generate_triangle_mesh()
                        var to_mesh: Transform3D = n.global_transform.affine_inverse()
                        var ahead: Vector3 = run.rig.body.global_transform.basis.x
                        for side in ["L", "R"]:
                            for at in run.rig.nose_muzzles(side):
                                if not tm.intersect_segment(to_mesh * (at - ahead * 0.28), to_mesh * (at + ahead * 2.0)).is_empty():
                                    return "front end %d stands in front of the headlight gun on side %s" % [front, side]
        Game.state.dmg = {}
    # you on the main gun: the AI driver fires bursts at what is in his lane, and keeps a fifth of the ammo
    run = await _stage()
    run._swap_seat()
    run.cool = 1e9
    var ai: Dictionary = await _held(run, 120, 20.0, false)
    if ai.shots < 6 or ai.shots > 32:
        return "the AI driver fired the headlight guns %d times in 4 seconds" % ai.shots
    Game.state.ammo = Game.ammo_max() * float(Game.CFG.headgun.ai.floor) - 1.0
    var low := _put(run, true, "F", run.car_x, -20.0)
    var before: int = run.guns.nose_shots
    for i in range(60):
        low.z = -20.0
        low.x = run.car_x
        await _frames(1)
    if run.guns.nose_shots != before:
        return "the AI driver fired the headlight guns with the ammo low"
    Game.state.ammo = 0.4      # (a round of theirs is less than one of the main gun's)
    run.guns.mg_shot()
    if float(Game.state.ammo) != 0.0: return "the last part of a round leaves %.2f rounds" % float(Game.state.ammo)
    # a save from before they existed loads with the slot empty
    var keep: Dictionary = Game.state.duplicate(true)
    var old: Dictionary = keep.duplicate(true)
    old.owned.erase("headgun")
    old.fit.erase("headgun")
    var w := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
    w.store_string(JSON.stringify(old))
    w.close()
    if not Game.load_game() or Game.fitted("headgun") != 0 or Game.owns("headgun", 1) or Game.owned_count("gun") != 4:
        return "a save from before the headlight guns did not load with the slot at none"
    Game.state = keep
    Game.state.cargo = []
    Game.state.ammo = 600.0
    for slot in fitted: Game.fit_part(slot, int(fitted[slot]))
    main.go("garage")
    await _frames(5)
    print("TRIP headlight guns: fire ahead while the gunner has the side, 2 s of both takes %s rounds by tier (main gun alone %d), clear of all 5 front ends and without the bumper, the AI driver fires bursts (%d shots in 4 s) and stops at %d%% ammo, an old save loads without them" % [str(drain), int(plain.ammo), ai.shots, int(float(Game.CFG.headgun.ai.floor) * 100.0)])
    return ""

# ----- the cameras that ride on the car: in the eye button's cycle, kept in the save, and they say what they cannot show
func _cam_named(what: String) -> int:
    for i in range(Game.cams().size()):
        if String(Game.cams()[i].get("on_car", "")) == what: return i
    return -1

func _check_cams() -> String:
    var names: Array = Game.cams().map(func(c): return String(c.name))
    if names.slice(0, 3) != ["Chase", "Close", "High"]:
        return "the first three cameras moved: saves remember them by number"
    var nose := _cam_named("nose")
    Game.state.settings.cam = nose - 1
    var run: Node = await _stage()
    run.hud_ctl.tap("eye")
    if run.cam_view != nose or int(Game.state.settings.cam) != nose:
        return "the eye button did not step to the bumper camera, or the save did not keep it"
    Game.save_game()
    if not Game.load_game() or int(Game.state.settings.cam) != nose:
        return "the bumper camera is not remembered"
    await _frames(40)
    var c: Dictionary = Game.cams()[nose]
    var tip: Vector3 = run.rig.body.global_transform * Vector3(float(c.at[0]), float(c.at[1]), float(c.at[2]))
    if run.cam.position.distance_to(tip) > 0.15 or run.cam.cull_mask != CarRig.SEEN.nose or -run.cam.global_transform.basis.z.z < 0.0 and run.cam.global_transform.basis.z.z < 0.8:
        return "the bumper camera is not at the front of the car looking ahead"
    for id in ["Roof", "Body_Shell", "Door_FL_Skin"].filter(func(q): return run.rig.part(q) != null):
        if run.rig.part(id).layers & run.cam.cull_mask:
            return "the bumper camera draws the car's %s" % id
    # what is beside and behind is said on the screen instead
    for side in ["L", "R"]:
        var z := _put(run, false, side, run.car_x, 0.0)
        run._grab(z, Game.CFG.small, -1.0 if side == "L" else 1.0)
    run.raiders.test_dir = "rear"
    run.raiders.force("rammer")
    var seen_: Dictionary = {}
    for i in range(240):
        await _frames(1)
        for e in run.hud_ctl.threats(): seen_[e.side + " " + e.kind] = true
        if seen_.size() >= 3: break
    for want in ["L zombie", "R zombie", "B truck"]:
        if not seen_.has(want): return "from the bumper camera nothing says: %s (only %s)" % [want, str(seen_.keys())]
    # the exit camera's hook takes over from any view, with the whole car drawn again, and gives it back
    var asked := [0]
    run.takeover = func(cam: Camera3D, _k: float):
        asked[0] += 1
        cam.position = Vector3(0, 9, 30)
    await _frames(3)
    if asked[0] < 2 or run.cam.position != Vector3(0, 9, 30) or run.cam.cull_mask != CarRig.SEEN[""]:
        return "the exit camera's hook did not take over from the bumper camera"
    run.takeover = Callable()
    await _frames(2)
    if run.cam.cull_mask != CarRig.SEEN.nose:
        return "the bumper camera did not come back after the exit camera"
    run._swap_seat()
    await _frames(40)
    if run.cam.cull_mask != CarRig.SEEN[run.gunview.now().id]:
        return "the gunner's seat still draws the car as the bumper camera does"
    Game.state.settings.cam = 0
    main.go("garage")
    await _frames(3)
    print("TRIP cameras: %s; the new ones are last, remembered in the save, draw only what they can see, mark what is beside and behind, and hand over to the exit camera" % ", ".join(names))
    return ""

# ----- the driver's view: the cockpit is drawn there and nowhere else, its gauges read true, and glass, shutters, gloves, engine and mirror follow the car
func _check_car(one := "") -> String: return await load("res://scripts/trip_test_car.gd").new(self).run(one)      # the driver's mirror, the bolt-on extras

func _check_cars(one := "") -> String: return await load("res://scripts/trip_test_cars.gd").new(self).run(one)      # every car's file, and a car that is nothing like the first one (note N58)

func _check_convertible(one := "") -> String: return await load("res://scripts/trip_test_convertible.gd").new(self).run(one)
func _check_pickup(one := "") -> String: return await load("res://scripts/trip_test_pickup.gd").new(self).run(one)      # the second car

func _check_shop(one := "") -> String: return await load("res://scripts/trip_test_shop.gd").new(self).run(one)      # what upgrades and cars cost, buying a car and changing into it, loads that wait (notes N58, N59)

func _check_finish(one := "") -> String: return await load("res://scripts/trip_test_finish.gd").new(self).run(one)      # how the paint shines (note N54)

func _check_cabin() -> String:
    var cabin := _cam_named("cabin")
    if cabin != Game.cams().size() - 1 or float(Game.cams()[cabin].get("cabin", 0.0)) <= 0.0:
        return "the driver's view is not the last camera, or it does not tell the sound it is inside"
    var keep: Dictionary = Game.state.duplicate(true)
    Game.state.settings.cam = cabin - 1
    var run: Node = await _stage()
    var rig: CarRig = run.rig
    var drawn := func(id: String) -> bool:
        var n := rig.part(id)
        return n != null and n.is_visible_in_tree() and (n.layers & run.cam.cull_mask) != 0
    if drawn.call("Cabin_Detail") or drawn.call("Cabin_WheelTrim"):
        return "the bumper camera draws the cockpit"
    run.hud_ctl.tap("eye")
    if run.cam_view != cabin or int(Game.state.settings.cam) != cabin: return "the eye button did not step to the driver's view"
    Game.save_game()
    if not Game.load_game() or int(Game.state.settings.cam) != cabin: return "the driver's view is not remembered"
    await _frames(60)
    for id in ["Cabin_Detail", "Cabin_Cluster", "Cabin_WheelTrim", "Cabin_Mirror_Glass", "Cabin_Glass_ws", "Steering_Wheel", "Crew_Driver_ArmR_Lo"]:
        if not drawn.call(id): return "from the driver's seat there is no %s" % id
    for id in ["Crew_Driver_Head", "Crew_Driver_Upper", "Glass_ws", "Crack_ws", "Cabin_Crack_ws", "Cabin_Shards_ws", "Cabin_Louvres"]:
        if drawn.call(id): return "the driver's view draws %s" % id
    var eye: Array = Game.cams()[cabin].at
    if (rig.body.global_transform.affine_inverse() * run.cam.position).distance_to(Vector3(float(eye[0]), float(eye[1]), float(eye[2]))) > 0.2:
        return "the driver's view is not at his eyes"
    if run.hud_ctl.widget_at(run.hud_ctl._c_wheel()) != "wheel": return "the thumb has no wheel to drag in the driver's view"
    # the gauges: each needle's angle against what it should read
    Game.state.ammo = 150.0
    Game.state.gas = Game.tank_gal() * 0.5
    await _frames(90)
    for e in [["speed", run.speed * float(Game.CFG.world_speed) * 2.237 / 120.0, -135.0, 270.0], ["fuel", float(Game.state.gas) / Game.tank_gal(), -120.0, 240.0], ["ammo", float(Game.state.ammo) / Game.ammo_max(), -120.0, 240.0]]:
        var shows: float = (-rad_to_deg(rig.part("Cabin_Needle_" + e[0]).rotation.z) - e[2]) / e[3]
        if absf(wrapf(shows - e[1], -0.5, 0.5)) > 0.04: return "the %s needle shows %.2f, it should be %.2f" % [e[0], shows, e[1]]
    # blood on the windscreen, wiped off again
    run.zs.clear()
    run.cams.cabin.rng.seed = 7      # (where it lands is luck, and a third of the glass is out of the wipers' reach: once in a long while all of it landed there)
    run.cams.ran_down(true)
    await _frames(5)
    if run.cams.cabin.drops.is_empty() or not run.cams.cabin.blood.visible: return "no blood on the windscreen after running one down"
    var swept := 0.0
    var wet: int = run.cams.cabin.drops.size()
    for i in range(200):
        await _frames(1)
        swept = maxf(swept, absf(run.cams.cabin.wipe_a))
    if swept < 1.0 or run.cams.cabin.drops.size() >= wet: return "the wipers did not clear the windscreen (swept %.2f, %d drops of %d left)" % [swept, run.cams.cabin.drops.size(), wet]
    # what the car is fitted with and what has happened to it
    Game.state.cash = 99999.0
    var guard := "Win_T%d_0" if rig.part("Win_T3_0") else "Win_T%d_ws"      # what the car calls the guard on its windscreen, and the part of the big engine that stands up through its hood
    var top := "EngineTop_T3" if rig.part("EngineTop_T3") else "Engine_T3"
    for step in [["win", 3, "Cabin_Louvres", guard % 3], ["win", 4, guard % 4, "Cabin_Louvres"], ["engine", 2, top, rig.car.engine.bay], ["gloves", 1, "Crew_Driver_ArmR_Hand_Gloved", "Crew_Driver_ArmR_Hand_Bare"]]:
        for i in range(1, int(step[1]) + 1): Game.buy_part(step[0], i)
        Game.state.fit[step[0]] = int(step[1])
        rig.apply()
        await _frames(4)
        if not drawn.call(step[2]) or drawn.call(step[3]): return "%s tier %d does not show from the driver's seat (%s %s, %s %s, look %s)" % [step[0], step[1], step[2], drawn.call(step[2]), step[3], drawn.call(step[3]), str(rig.look)]
    for st in [[1, "Cabin_Crack_ws", "Cabin_Shards_ws"], [2, "Cabin_Shards_ws", "Cabin_Glass_ws"]]:
        Game.state.glass.ws = 1.0 if st[0] == 2 else (1.0 + float(Game.CFG.damage.crack_at)) * 0.5
        await _frames(4)
        if Game.glass_state("ws") != st[0] or not drawn.call(st[1]) or drawn.call(st[2]): return "broken windscreen (state %d) does not show from the driver's seat" % st[0]
    # out of his head: across to the gun and back, and away
    run._swap_seat()
    await _frames(50)
    if run.cam.cull_mask != CarRig.SEEN[run.gunview.now().id] or rig.crew.from_seat or drawn.call("Cabin_Detail"): return "the gunner's seat still shows the cockpit as the driver sees it"
    run._swap_seat()
    await _frames(50)
    if not drawn.call("Cabin_Detail"): return "the driver's view did not come back after the gunner's seat"
    run.hud_ctl.tap("eye")
    await _frames(3)
    if run.cam_view != 0 or drawn.call("Cabin_Detail") or run.cams.cabin.eye_in.render_target_update_mode != SubViewport.UPDATE_DISABLED: return "the cockpit or its mirror is still drawn from behind the car"
    if not drawn.call(top): return "the shaker does not stand up through the hood"
    Game.state = keep
    Game.state.settings.cam = 0
    main.go("garage")
    await _frames(3)
    print("TRIP cockpit: drawn from the driver's seat only, last camera and remembered, needles read true, blood wiped off the glass, shutters, ballistic glass, big engine, gloves, cracked and smashed windscreen all show, across to the gun and back")
    return ""

func _check_run_end() -> String:
    Game.state.cash = 99999.0
    Game.repair()
    var to := ""
    var best := INF
    for id in Game.towns:
        if not Game.towns[id].depot or id == Game.state.at:
            continue
        var miles: float = float(Game.route(Game.state.at, id).miles)
        if miles <= Game.full_range() and miles < best:
            best = miles
            to = id
    if to == "":
        return "no depot within a tank to end a run at"
    var route: Dictionary = Game.route(Game.state.at, to)
    Game.buy_gas(Game.gas_to_buy(route.miles), true)
    route.gas_paid = 0.0
    Game.pending_run = route
    Game.state.cargo.append({"id": 990001, "name": "Test vase", "slot": "trunk", "trailer": "", "person": "", "fragile": true, "from": Game.state.at,
        "dest": Game.start_town if to != Game.start_town else Game.state.at, "miles": 100.0, "pay": 100.0, "due": 99.0, "cond": 80.0})
    main.go("run")
    await _frames(5)
    var run: Node = main.current
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    var hwys := []
    for leg in route.legs:
        hwys.append(String(leg.hwy))
    if run._highway_now() != hwys[0]:
        return "the HUD does not start on the trip's first highway"
    run.prog = run.miles - 0.01
    if run._highway_now() != hwys[-1]:
        return "the HUD does not end on the trip's last highway"
    run.prog = 0.0
    get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)      # (more on this in trip_test_losing.gd)
    await _frames(2)
    if not get_tree().paused:
        return "the run did not pause when the app lost focus"
    run._resume()
    if get_tree().paused:
        return "the run did not resume"
    for i in range(3):      # three zombies hanging on as the car pulls into the depot
        run._spawn(i == 0, "L")
        var z: Dictionary = run.zs[-1]
        z.st = "grab"
        z.side = -1.0
        z.oz = -1.5 + i
        z.grip = 99.0
    await _frames(10)
    if float(Game.state.health) >= Game.max_health():
        return "zombies hanging on the car did no damage during the run"
    run.prog = run.miles - 0.05
    var guard := 0
    while not run.hud.has("done") and guard < 600:
        await get_tree().process_frame
        guard += 1
    if not run.hud.has("done") or run.over != "arrive":
        return "the run did not end by arriving"
    var health: float = Game.state.health
    var cond: float = Game.state.cargo[-1].cond
    run._hurt(10.0, "ram", 0.0)
    run._hurt_cargo(10.0, 10.0)
    await _frames(90)
    if float(Game.state.health) != health or float(Game.state.cargo[-1].cond) != cond:
        return "the car or its cargo kept taking damage while the arrival summary was up"
    Game.state.cargo.pop_back()
    main.go("garage")
    await _frames(3)
    print("TRIP run end: HUD follows the highway, losing focus pauses, and nothing is lost while the summary is up")
    return ""

# ----- the road: the sign and scenery data in data/world.json, the look of each region and the signs along a trip
func _near(c: Color, hex: String) -> bool:
    var h := Color(hex)
    return absf(c.r - h.r) + absf(c.g - h.g) + absf(c.b - h.b) < 0.03

func _check_intro() -> String: return await load("res://scripts/trip_test_intro.gd").new(self).run()      # the studio's intro
func _check_push(one := "") -> String: return await load("res://scripts/trip_test_push.gd").new(self).run(one)      # the wheel pushed forward
func _check_ground() -> String: return await load("res://scripts/trip_test_ground.gd").new(self).run()
func _check_far() -> String: return await load("res://scripts/trip_test_far.gd").new(self).run()      # what is far off: nothing floats, the painted country stands on the land

func _check_scenery() -> String: return await load("res://scripts/trip_test_scenery.gd").new(self).run()

func _check_road() -> String:      # how the states themselves look is checked with the stretches that overrule them ("biomes") set aside
    var problems: Array = Game.world_problems()
    if not problems.is_empty(): return "data/world.json: %s (%d problems in all)" % [problems[0], problems.size()]
    var aside := []
    for r in Game.roads:
        aside.append(r.get("biomes", []))
        r.erase("biomes")
    var why: String = await _road_by_states()
    for i in range(aside.size()): Game.roads[i]["biomes"] = aside[i]
    return why

func _road_by_states() -> String:
    var problems: Array = Game.world_problems()
    if not problems.is_empty():
        return "data/world.json: %s (%d problems in all)" % [problems[0], problems.size()]
    if Game.route_number("I-40") != 40 or Game.route_number("FL Turnpike") != 0:
        return "route numbers are not read from the highway names"
    # Tallahassee is a depot (Dec 14), so Florida can be reached from the start on the stock tank
    var stock_tank: float = float(Game.CFG.slots.tank.parts[0].gallons) * Game.mpg()
    if not Game.towns.TLH.depot or Game.hops(Game.start_town, "ORL", stock_tank).is_empty() or Game.hops(Game.start_town, "MIA", stock_tank).is_empty():
        return "Orlando and Miami cannot be reached from the start on the stock tank (%d miles a leg)" % int(stock_tank)
    Game.state.cash = 99999.0
    Game.repair()
    # a road between two depots that crosses one state line into a state with a different look, with nothing overruling the states
    var road := {}
    var there := {}
    var t := {}
    for r in Game.roads:
        if not (Game.towns[r.a].depot and Game.towns[r.b].depot) or r.get("lines", []).size() != 1 or r.get("exits", []).is_empty() or r.has("biomes"):
            continue
        if Game.towns[r.a].has("metro") or Game.towns[r.b].has("metro"):
            continue
        there = Game.route(r.a, r.b)
        if there.legs.size() != 1 or float(there.miles) > Game.full_range():
            continue
        t = Game.trip_track(there)
        if t.looks.size() == 2:
            road = r
            break
    if road.is_empty():
        return "no road in data/world.json fits the scenery test (two depots, one state line, two looks)"
    var a: String = road.a
    var b: String = road.b
    var line: Dictionary = t.lines[0]
    # the same road driven the other way is read backwards
    var back: Dictionary = Game.trip_track(Game.route(b, a))
    var bl: Dictionary = back.lines[-1]
    if absf(float(line.at) + float(bl.at) - float(t.miles)) > 0.01 or line.from != bl.to or line.to != bl.from:
        return "a road driven the other way does not read its state line backwards"
    if t.exits.size() != back.exits.size() or t.exits[0].name != back.exits[-1].name or absf(float(t.exits[0].at) + float(back.exits[-1].at) - float(t.miles)) > 0.01:
        return "a road driven the other way does not read its exits backwards"
    if t.states[0].st != Game.towns[a].st or t.states[-1].st != Game.towns[b].st or back.states[0].st != Game.towns[b].st or back.states[-1].st != Game.towns[a].st:
        return "the states along a trip do not start and end with the states of its towns"
    var looks := [Game.look_of_state(Game.towns[a].st), Game.look_of_state(Game.towns[b].st)]
    if t.looks[0].look != looks[0] or t.looks[1].look != looks[1] or absf(float(t.looks[0].to) - float(line.at)) > 0.01:
        return "the scenery along a trip does not follow its states"
    # drive it
    Game.state.at = a
    Game.buy_gas(Game.gas_to_buy(there.miles), true)
    there.gas_paid = 0.0
    Game.pending_run = there
    main.go("run")
    await _frames(5)
    var run: Node = main.current
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    run.calm = true
    var L: Dictionary = Game.CFG.scenery.looks
    if run.scenery.look_now() != looks[0] or not run.scenery.env.fog_light_color.is_equal_approx(run.scenery.fog_of(looks[0])) or not _near(run.scenery.ground_under_car(), L[looks[0]].ground):
        return "the run does not start in the look of its region (%s): look %s, fog %s, ground %s" % [looks[0], run.scenery.look_now(), run.scenery.env.fog_light_color.to_html(), run.scenery.ground_under_car().to_html()]
    if run.signs.font == ThemeDB.fallback_font or run.signs.heavy == ThemeDB.fallback_font:
        return "the road sign font (CFG.signs.font) did not load"
    var kinds := {}
    for s in run.signs.queue + run.signs.built:
        kinds[s.kind] = int(kinds.get(s.kind, 0)) + 1
    for k in ["shield", "speed", "mileage", "marker", "advance", "exit", "gore", "welcome"]:
        if not kinds.has(k):
            return "no %s sign is planned on %s" % [k, road.hwy]
    for s in run.signs.queue:
        if s.kind == "welcome" and (s.st != line.to or absf(float(s.at) - float(line.at)) > 5.0):
            return "the welcome sign is not at the state line or names the wrong state"
    # up to the state line: the welcome sign for the state being entered stands over the road
    run.prog = maxf(0.0, float(line.at) - 5.0)
    await _frames(10)
    var welcome := false
    for s in run.signs.built:
        if s.kind == "welcome" and s.st == line.to:
            welcome = true
    var lettered: bool = run.signs.built.any(func(s): return s.kind == "welcome" and s.said.has(Game.state_name(line.to)))
    if not welcome or not lettered:
        return "no Welcome to %s sign stood at the state line" % Game.state_name(line.to)
    # past the line and the blend: the look of the new state
    run.prog = minf(float(t.miles) - 1.0, float(line.at) + float(t.blend))
    await _frames(10)
    if run.scenery.look_now() != looks[1] or not run.scenery.env.fog_light_color.is_equal_approx(run.scenery.fog_of(looks[1])) or not _near(run.scenery.ground_under_car(), L[looks[1]].ground):
        return "the look did not change to %s after the state line" % looks[1]
    var st: Dictionary = run.scenery.stats()
    if int(st.in_view) > int(Game.CFG.scenery.most_drawn):
        return "%d models are being drawn at once; the scenery is meant to stay under %d" % [int(st.in_view), int(Game.CFG.scenery.most_drawn)]
    run.prog = run.miles - 0.05
    var guard := 0
    while not run.hud.has("done") and guard < 600:
        await get_tree().process_frame
        guard += 1
    if not run.hud.has("done") or not _press("Continue"):
        return "the scenery test run did not end"
    await _frames(5)
    var counts := [0, 0]
    for r in Game.roads:
        counts[0] += r.get("lines", []).size()
        counts[1] += r.get("exits", []).size()
    print("TRIP road: world data checks out (%d roads, %d state lines, %d exits); %s %s to %s reads the same backwards; %s until Welcome to %s at mile %d, then %s; signs planned %s; %d prop shapes drawn" % [
        Game.roads.size(), counts[0], counts[1], road.hwy, Game.towns[a].name, Game.towns[b].name, looks[0], Game.state_name(line.to), int(line.at), looks[1], str(kinds), int(st.in_view)])
    return ""

# ----- cargo care: the garage shows a worn load and patches it up for cash
# ----- small comforts of the menus: the green mark on what can be bought, jobs on the way, and the leads standing like people
func _check_comfort() -> String:
    for who in GarageRoom.POSES:
        for bone in GarageRoom.POSES[who]:
            if String(bone).ends_with("LowerArm") and float(GarageRoom.POSES[who][bone][0]) > 0.0: return "the %s's elbow bends backwards" % who
    var before: Dictionary = Game.state.duplicate(true)
    var error: String = await _marks()
    if error == "": error = await _jobs_on_the_way()
    Game.state = before
    main.go("garage")
    await _frames(3)
    return error

func _marks() -> String:
    var marked := func(b: Control) -> bool: return b.get_children().any(func(c): return String(c.name).begins_with("UpMark"))
    for cash in [0.0, 150.0, 99999.0, -1.0]:
        Game.new_game("FLG")
        if cash < 0.0:
            for slot in Game.slots(): Game.state.owned[slot] = range(Game.CFG.slots[slot].parts.size())
        Game.state.cash = absf(cash) if cash >= 0.0 else 99999.0
        main.go("garage", {"tab": "custom"})
        await _frames(3)
        var g: Node = main.current
        var any: bool = cash > 0.0
        if Game.can_upgrade() != any: return "with $%d the game says an upgrade can%s be bought" % [int(cash), "not" if any else ""]
        if marked.call(g.frame.rail.get_child(1)) != any: return "the green mark on Customize is wrong with $%d" % int(cash)
        for group in Game.groups():
            if marked.call(g.pins[group.id]) != Game.can_upgrade(group.slots): return "the green mark on %s is wrong with $%d" % [group.id, int(cash)]
    return ""

func _jobs_on_the_way() -> String:
    var offered := 0
    var trips := 0
    var shown := false
    for k in range(60):
        Game.new_game(["FLG", "ABQ", "DEN", "DFW", "OKC"][k % 5])
        var best = null
        for j in Game.state.board:
            if Spots.room(j) and Game.job_reach(j).ok and (best == null or float(j.miles) > float(best.miles)): best = j      # (some are only for another car of yours)
        if best == null: continue
        Game.take_job(int(best.id))
        trips += 1
        var plan: Dictionary = Game.plan_drive(best.dest)
        var jobs: Array = Game.jobs_along(best.dest)
        if Game.state.cargo.size() != 1: return "asking about jobs on the way changes what is on board"
        for j in jobs:
            offered += 1
            if Game.slot_job(j.slot) != null: return "a job on the way has no room on the car"
            var with: Dictionary = Game.along(best.dest, "", [j])
            if absf(float(with.marks[-1].total) - float(plan.marks[-1].total)) > 1.0 or not with.marks.any(func(m): return m.town == j.dest): return "a job on the way to %s adds miles" % best.dest
        if jobs.is_empty() or shown: continue
        shown = true
        main.go("map")
        await _frames(4)
        main.current._select(best.dest, false)
        await _frames(4)
        if not _press("Drive to"): return "no drive button"
        await _frames(3)
        if main.screen != "map" or not _press("Add " + String(jobs[0].name)): return "setting off does not offer the job on the way"
        await _frames(3)
        if not _press("Load it and drive"): return "the card has no way on with the job"
        await _frames(4)
        if main.screen != "run" or not Game.state.cargo.has(jobs[0]) or Game.state.cargo.size() != 2: return "the job on the way was not loaded"
        # closed with the cross it stays closed, and the button drives
        Game.state.cargo.erase(jobs[0])
        Game.state.board.append(jobs[0])
        main.go("map")
        await _frames(4)
        main.current._select(best.dest, false)
        await _frames(4)
        _press("Drive to")
        await _frames(3)
        if not _press("Back to the map"): return "the card cannot be closed"
        await _frames(3)
        if main.screen != "map" or not _press("Drive to"): return "closing the card does not lead back to the map"
        await _frames(4)
        if main.screen != "run" or Game.state.cargo.size() != 1: return "the card comes back after it was closed"
    if not shown: return "no board in %d trips had a job on the way" % trips
    print("TRIP comfort: green marks follow the cash; %d jobs on the way over %d trips, all without an extra mile; the card adds one or is closed for good; both leads stand with sound elbows" % [offered, trips])
    return ""

func _open_gates() -> void:      # the checks that are not about the gates may go anywhere; the trip above them has every gate shut
    Game.state.gates = Game.regions.guarded()
    Game.gates_changed()

func _check_boss() -> String:      # the gates and the boss fight
    return await load("res://scripts/trip_test_boss.gd").new(self).run()

func _check_travel() -> String:      # regions, gates, pay, free travel, depots on the way, arrivals and departures
    return await load("res://scripts/trip_test_travel.gd").new(self).run()

func _check_terms() -> String:      # ammo, pay for damaged loads, calling a run off, dropping a load, the broke rule
    return await load("res://scripts/trip_test_terms.gd").new(self).run()

func _check_jersey() -> String: return await load("res://scripts/trip_test_jersey.gd").new(self).run()      # Atlantic City and its two roads
func _check_exits() -> String: return await load("res://scripts/trip_test_exits.gd").new(self).run()      # closed exits and the lamps at open ones
func _check_losing() -> String:      # losing focus, smoke that stays with its source, the crash
    return await load("res://scripts/trip_test_losing.gd").new(self).run()


func _check_balance() -> String:      # hits that grow with the car, big ones shot up first
    return await load("res://scripts/trip_test_balance.gd").new(self).run()

func _check_garage(one := "") -> String:      # the garage and the screens after a run show the car's real damage
    return await load("res://scripts/trip_test_garage.gd").new(self).run(one)

func _check_overhead() -> String:      # no camera goes through what hangs over the road
    return await load("res://scripts/trip_test_overhead.gd").new(self).run()

func _check_auto(one := "") -> String: return await load("res://scripts/trip_test_auto.gd").new(self).run(one)      # auto-pick (note N52)
func _check_guide(one := "") -> String: return await load("res://scripts/trip_test_guide.gd").new(self).run(one)      # the guided start (note N51)
func _check_taps() -> String: return await load("res://scripts/trip_test_taps.gd").new(self).run()      # real fingers on the menus
func _check_bodies(one := "") -> String: return await load("res://scripts/trip_test_bodies.gd").new(self).run(one)      # the raider truck as truck, buggy, van and boat
func _check_smooth(one := "") -> String: return await load("res://scripts/trip_test_smooth.gd").new(self).run(one)      # no raider too early, no black disc, a first run that is ready
func _check_music(one := "") -> String: return await load("res://scripts/trip_test_music.gd").new(self).run(one)      # what plays where, the change on the bar line, the radio and its button
func _check_early(one := "") -> String:      # the first hours: short jobs, the load that is picked, part pay on the way
    return await load("res://scripts/trip_test_early.gd").new(self).run(one)

func _check_depot(one := "") -> String:      # the way through a depot: the board after a run, Service, paint, jobs on the map, filling the car, setting off, the ads
    return await load("res://scripts/trip_test_depot.gd").new(self).run(one)

func _check_hints(one := "") -> String:      # Settings, calling a run off, dropping a load, the words of a run, hints, saving up, the boss checklist, the title screen
    return await load("res://scripts/trip_test_hints.gd").new(self).run(one)

func _check_links() -> String:      # the privacy policy and the help page in Settings, and Settings on the smallest iPhones
    return await load("res://scripts/trip_test_links.gd").new(self).run()

func _check_hazards(one := "") -> String:      # wrecks and small stuff in the road, the fuel in front of some
    return await load("res://scripts/trip_test_hazards.gd").new(self).run(one)

func _check_rockets(one := "") -> String:      # the launchers, what a blast does, the packs of zombies
    return await load("res://scripts/trip_test_rockets.gd").new(self).run(one)

func _check_director(one := "") -> String:      # the road director, its log in the test app, Save the load
    return await load("res://scripts/trip_test_director.gd").new(self).run(one)

func _check_cargo_care() -> String:
    if not Spots.all().any(func(s): return s.takes.has("person")): return ""      # (nobody rides along in this car)
    var job := {"id": 990002, "name": "Test witness", "slot": "seat", "trailer": "", "person": "helpless", "fragile": false, "from": "",
        "dest": Game.state.at, "miles": 100.0, "pay": 100.0, "due": 99.0, "cond": 40.0}
    var keep: Array = Game.state.cargo
    Game.state.cargo = [job]
    Game.state.cash = 1000.0
    var cost: float = Game.cargo_fix_cost(job)
    if cost != 60.0 * float(Game.CFG.cargo_fix_per_point):
        return "the cargo patch-up price is wrong"
    main.current._pick("seat")
    await _frames(2)
    if not _press("Patch them up"):
        return "the garage does not offer to patch up a hurt passenger"
    await _frames(2)
    if float(job.cond) != 100.0 or float(Game.state.cash) != 1000.0 - cost:
        return "patching up a passenger did not restore them or did not charge for it"
    main.current._pick("")
    Game.state.cargo = keep
    print("TRIP cargo care: a passenger at 40%% patched up for $%d" % int(cost))
    return ""

# ----- every menu in every kind of trouble: broke, in debt, rich, nothing on board, everything on board, parts all bought.
# On each one: a single next step, nothing off the side of the screen, everything a finger has to hit at least 44 high,
# no text under 13, and enough of the garage or the map left to see.
func _menu_ok(what: String, sheet: Control, open: Rect2) -> String:
    var big := 0
    for b in _all_buttons(sheet, []):
        var r: Rect2 = b.get_global_rect()
        if b.custom_minimum_size.y == 62.0: big += 1
        if r.size.x < 43.9 and not b.accessibility_name == "Settings" or r.size.y < 43.9 and not b.accessibility_name == "Settings":
            return "%s: the button \"%s\" is only %d by %d" % [what, b.text + b.accessibility_name, int(r.size.x), int(r.size.y)]
    if big != 1 and not what.contains("settings") and not what.ends_with("parts"):
        return "%s: %d next steps instead of one" % [what, big]
    var small := _small_text(sheet)
    if small != "":
        return "%s: \"%s\" is too small to read" % [what, small]
    if sheet.get_combined_minimum_size().x > open.size.x - 30.0:
        return "%s: the drawer is wider than the screen (%d)" % [what, int(sheet.get_combined_minimum_size().x)]
    if open.size.y < 190.0:
        return "%s: only %d of the screen is left for the picture" % [what, int(open.size.y)]
    return ""

func _all_buttons(n: Node, out: Array) -> Array:
    if n is Button and n.is_visible_in_tree(): out.append(n)
    for c in n.get_children(): _all_buttons(c, out)
    return out

func _small_text(n: Node) -> String:
    if n is Label and n.is_visible_in_tree() and n.get_theme_font_size("font_size") < 13: return n.text
    for c in n.get_children():
        var t := _small_text(c)
        if t != "": return t
    return ""

func _check_screens() -> String:
    var before: Dictionary = Game.state.duplicate(true)
    var looked := 0
    for mood in ["new", "broke", "debt", "rich", "loaded", "far", "no board"]:
        Game.new_game("ABQ" if mood != "new" else Game.start_town)
        if mood == "far": _open_gates()
        match mood:
            "broke": Game.state.merge({"cash": 12.0, "health": 20.0, "gas": 0.5, "ammo": 0.0}, true)
            "debt": Game.state.merge({"cash": -320.0, "health": 9.0, "day": 112.5}, true)
            "rich":
                Game.state.cash = 123456.0
                for slot in Game.slots():
                    Game.state.owned[slot] = range(Game.CFG.slots[slot].parts.size())
                    Game.state.fit[slot] = Game.CFG.slots[slot].parts.size() - 1
                Game.state.liveries = Game.CFG.liveries.map(func(l): return l.id)
            "loaded": Game.state.cargo = [_test_job("trailer", "DFW"), _test_job("trunk", "ELP"), _test_job("seat", "OKC")].slice(0, Spots.ids().size())
            "far": Game.state.cargo = [_test_job("trailer", "DFW"), _test_job(Spots.ids()[-1], "SEA")]
            "no board": Game.state.board = []
        if mood == "loaded":
            Game.state.cargo[1].cond = 31.0
            Game.state.cargo[-1].merge({"due": 1.0, "cond": 60.0, "person": "armed" if Spots.all()[-1].takes.has("person") else "", "name": "A passenger with a long name"}, true)
        Game.state.dmg = {"hood": 1.0, "bumpF": 1.0, "fenL": 1.0, "dFL": 1.0, "dFR": 0.6, "qR": 0.5} if mood in ["broke", "debt"] else {}
        Game.state.glass = {"ws": 1.0, "dw": 0.6, "gw": 0.6, "rw": 0.5} if mood in ["broke", "debt"] else {}
        main.go("garage")
        await _frames(4)
        var g: Node = main.current
        for id in [""] + Spots.ids() + ["parts", "settings", "paint", "livery", "extras", "service", "custom"]:
            if id in ["service", "custom"]: g.open_tab(id)
            else:
                g.sel = ""
                g.paint_page = "livery" if id == "livery" else "color"
                if id == "": g.open_tab("jobs")
                else: g._pick("paint" if id == "livery" else id)
            await _frames(2)
            var bad := _menu_ok("%s, %s" % [mood, id if id != "" else "jobs"], g.frame.sheet, g.frame.open_rect())
            if bad != "": return bad
            looked += 1
        for gr in Game.groups():
            for slot in gr.slots + (["stance"] if gr.id == "wheels" else []):
                var n: int = Game.CFG.slots[slot].parts.size() if slot != "stance" else 3
                for i in range(n):
                    g.sub[gr.id] = slot
                    g.sel = ""
                    g._pick(gr.id)
                    g.choice[slot] = i
                    g.refresh()
                    await _frames(1)
                    var bad := _menu_ok("%s, %s %d" % [mood, slot, i], g.frame.sheet, g.frame.open_rect())
                    if bad != "": return bad
                    looked += 1
        main.go("map")
        await _frames(4)
        var m: Node = main.current
        for id in [""] + (Game.towns.keys().filter(func(t): return Game.towns[t].depot) if mood in ["new", "loaded", "far"] else ["PHX"]):
            m._select(id, false)
            await _frames(3)
            var bad := _menu_ok("%s, map to %s" % [mood, id], m.sheet, m.frame.open_rect())
            if bad != "": return bad
            if id != "" and id != Game.state.at and not m.sides.has(id): return "%s: the map does not name %s" % [mood, id]
            for stop in m.chain:
                if not m.frame.open_rect().grow(2.0).has_point(m._to_screen(m._town_pos(stop))): return "%s: the stop in %s is off the map on the way to %s" % [mood, stop, id]
            looked += 1
    Game.state = before
    main.go("garage")
    await _frames(3)
    print("TRIP screens: %d menus looked at, each with one next step, nothing too small to hit or read" % looked)
    return ""

# ----- the save: a backup is kept, a broken or half-written save falls back to it, an incomplete one is repaired, Start over keeps settings
func _check_save() -> String:
    var before: Dictionary = Game.state.duplicate(true)
    Game.save_game()
    Game.state.cash = 4242.0
    Game.save_game()
    for f in ["save.json", "save.bak"]:
        if not FileAccess.file_exists("user://" + f):
            return "no %s after two saves" % f
    var w := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)      # a write cut off half way
    w.store_string('{"v": 3, "at": "FLG", "cash": 12')
    w.close()
    if not Game.load_game() or float(Game.state.cash) != float(before.cash):
        return "a broken save did not fall back to the backup"
    var thin: Dictionary = before.duplicate(true)      # an older or damaged save: fields missing, a job to a town that is gone
    for key in ["stats", "settings", "dmg", "paints", "health"]:
        thin.erase(key)
    thin.cargo = [{"id": 1, "name": "Ghost load", "slot": "trunk", "dest": "NOWHERE", "pay": 10, "due": 5, "cond": 100}]
    w = FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
    w.store_string(JSON.stringify(thin))
    w.close()
    if not Game.load_game():
        return "an incomplete save did not load"
    if not Game.state.has("stats") or not Game.state.settings.has("sound") or not Game.state.cargo.is_empty() or float(Game.state.health) != Game.max_health():
        return "an incomplete save was not repaired"
    Game.state.settings["no_ads"] = true
    Game.state.cash = 9.0
    Game.new_game(Game.start_town, true)
    if not Game.state.settings.get("no_ads", false) or float(Game.state.cash) != float(Game.CFG.start_cash) or Game.state.at != Game.start_town:
        return "Start over did not reset the save or lost the settings"
    Game.state = before
    Game.save_game()
    print("TRIP save: backup kept, a broken save falls back to it, an incomplete save is repaired, Start over keeps settings")
    return load("res://scripts/trip_test_saves.gd").new(self).run()

func _check_phone() -> String: return await load("res://scripts/trip_test_phone.gd").new(self).run()
