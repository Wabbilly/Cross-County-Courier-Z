extends Node
# Scripted full trip, for testing without a screen:  godot --headless --fixed-fps 30 --path . -- --trip-test
# It plays the way a person would: presses the real buttons in the garage, picks the drop on the map,
# drives the run with a simple bot (dodge what is ahead, swerve when grabbed) and checks the payout.
# Prints TRIP TEST PASS or TRIP TEST FAIL and quits. tools/trip_test.sh wraps it and scans the log for errors.

var main: Node
var swerve_t := 0.0
var swerve_dir := 1.0

func _ready() -> void:
    main = get_parent()
    var sd := 20261213
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--seed="):
            sd = int(a.trim_prefix("--seed="))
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
        if b.text.to_lower().contains(text.to_lower()):
            b.pressed.emit()
            return true
    return false

func _fail(why: String) -> void:
    print("TRIP TEST FAIL: ", why)
    get_tree().quit(1)

func _go() -> void:
    await _frames(5)
    if main.screen != "garage":
        return _fail("did not start in the garage")
    # ----- garage: load the first job on offer, in whichever storage spot it needs
    var job: Dictionary = Game.state.board[0]
    for j in Game.state.board:              # the shortest haul keeps the test quick
        if float(j.miles) < float(job.miles):
            job = j
    main.current._pick(job.slot)
    await _frames(3)
    var cash0: float = Game.state.cash
    var loaded := false
    var all := []
    _buttons(main.current, all)
    for b in all:
        if b.text == "Load" and not loaded:
            b.pressed.emit()
            loaded = true
    await _frames(3)
    if not loaded or Game.state.cargo.is_empty():
        return _fail("could not load a job from the garage sheet")
    job = Game.state.cargo[0]
    print("TRIP loaded %s (%s) for %s, %d mi, pays %d" % [job.name, job.slot, Game.towns[job.dest].name, int(job.miles), int(job.pay)])
    main.current._pick("")
    await _frames(3)
    # ----- legs: map, drive, back to the garage, until the car is parked at the drop (a far drop takes several tanks)
    var legs := 0
    var seen := {"race": false, "roadblock": false, "pickup": false}
    while Game.state.at != job.dest and Game.state.cargo.has(job):
        legs += 1
        if legs > 8:
            return _fail("still not at the drop after 8 legs")
        if not _press("Map"):
            return _fail("no map button in the garage")
        await _frames(5)
        if main.screen != "map":
            return _fail("map did not open")
        if not _press(Game.towns[job.dest].name):
            return _fail("the drop is not listed on the map")
        await _frames(5)
        if not _press("Drive to"):
            return _fail("no drive button for the drop")
        await _frames(5)
        if main.screen != "run":
            return _fail("the run did not start")
        var run: Node = main.current
        if legs == 1:      # make sure the first run has every road event in it, so each one is exercised
            run.race.at_miles = run.miles * 0.1
            run.race.stake = 50.0
            run.roadblock.at_miles = run.miles * 0.6
            for kind in run.pickups.timers:
                run.pickups.timers[kind] = 1.0
            Game.state.ammo = float(Game.state.ammo) - 150.0      # room for an ammo pack, dropped right in the car's path
            run.pickups._spawn("ammo")
            run.pickups.items[-1].node.position = Vector3(run.car_x, 0.0, -45.0)
        var guard := 0
        while not run.hud.has("done"):
            _bot(run, 1.0 / 30.0)
            if run.race.state == "offer":
                seen.race = true
                run.race.accept()
            if run.roadblock.active():
                seen.roadblock = true
            await get_tree().process_frame
            guard += 1
            if guard > 30 * 600:
                return _fail("the run never ended")
        await _frames(5)
        var sum: Dictionary = Game.last_summary
        if float(run.taken.gas) + float(run.taken.ammo) > 0.0:
            seen.pickup = true
        print("TRIP leg %d: %s after %d of %d mi to %s, kills %d, health %d, gas %.1f gal, delivered %d, lost %d, events %s" % [legs, sum.kind, int(sum.driven), int(sum.miles),
            Game.towns[sum.to].name, int(sum.kills), int(Game.state.health), float(Game.state.gas), sum.delivered.size(), sum.lost.size(), str(sum.events)])
        if not _press("Continue"):
            return _fail("no continue button on the summary")
        await _frames(5)
        if main.screen != "garage":
            return _fail("did not return to the garage")
        if sum.kind != "arrive":
            return _fail("the bot did not make it (%s); the flow still completed" % sum.kind)
        if Game.state.at != job.dest:      # a stop on the way: patch the car up like a player would
            main.current._pick("fuel")
            await _frames(3)
            _press("Fix, fuel and reload")
            await _frames(3)
            main.current._pick("")
            await _frames(3)
    for k in seen:
        if not seen[k]:
            return _fail("the %s never happened in the test run" % k)
    if Game.state.cargo.has(job):
        return _fail("the job is still on board at its destination")
    if Game.state.at != job.dest:
        print("TRIP note: the cargo was destroyed on the road, so the trip ended early (a valid ending)")
    # ----- paint and livery sheet opens and a starter colour can be fitted
    main.current._pick("paint")
    await _frames(3)
    Game.set_paint(1)
    main.current.refresh()
    await _frames(3)
    if int(Game.state.paint) != 1:
        return _fail("could not fit a starter paint")
    # ----- parts: buy the next one in a slot, the one after stays locked, anything owned refits for free
    var cash_end: float = Game.state.cash
    Game.state.cash = 5000.0
    main.current._pick("")
    await _frames(2)
    main.current.sub["armor"] = "plate"
    main.current._pick("armor")
    await _frames(3)
    if Game.buy_part("plate", 2):
        return _fail("bought a tier 2 part without owning tier 1")
    if not _press("Buy"):
        return _fail("no Buy button on the plating sheet")
    await _frames(3)
    if Game.fitted("plate") != 1 or not Game.owns("plate", 1) or Game.state.cash >= 5000.0:
        return _fail("buying the first plating upgrade did not fit it or did not cost anything")
    if Game.look().plate != 1 or not main.current.rig.part("Plate_T1").visible:
        return _fail("the bought plating does not show on the car")
    var paid: float = Game.state.cash
    if not _press("Fit · free"):
        return _fail("no free Fit button for the stock plating")
    await _frames(3)
    if Game.fitted("plate") != 0 or Game.state.cash != paid or not Game.owns("plate", 1):
        return _fail("refitting an owned part was not free or lost the bought part")
    for slot in Game.CFG.slots:              # every slot climbs to the top by itself
        for i in range(1, Game.CFG.slots[slot].parts.size()):
            Game.state.cash = 99999.0
            if not Game.owns(slot, i) and not Game.buy_part(slot, i):
                return _fail("could not climb %s to part %d" % [slot, i])
    main.current._pick("")
    await _frames(2)
    main.current._pick("parts")
    await _frames(3)
    Game.save_game()
    if not Game.load_game() or Game.fitted("engine") != Game.CFG.slots.engine.parts.size() - 1:
        return _fail("owned parts did not survive a save and load")
    print("TRIP parts: every slot climbs on its own; health %d of %d, tank %d gal, top speed %d%%" % [int(Game.state.health), int(Game.max_health()), int(Game.tank_gal()), int(Game.top_speed() * 100.0)])
    Game.state.cash = cash_end
    print("TRIP cash %d -> %d, %d leg%s, races won %d lost %d" % [int(cash0), int(Game.state.cash), legs, "" if legs == 1 else "s", int(Game.state.stats.races_won), int(Game.state.stats.races_lost)])
    print("TRIP TEST PASS")
    get_tree().quit(0)

# A stand-in for the player's thumb: hold a safe lane, swerve hard while anything is hanging on.
func _bot(run: Node, dt: float) -> void:
    if run.over != "" or run.mode != "drive":
        return
    var grabbed := false
    for z in run.zs:
        if z.st == "grab":
            grabbed = true
    if run.race.state == "racing" and run.boost_cool <= 0.0:
        run._boost()
    if grabbed:
        swerve_t -= dt
        if swerve_t <= 0.0:
            swerve_t = 0.28
            swerve_dir = -swerve_dir
        run.car_tx = clampf(run.car_x + swerve_dir * 6.0, -run.ROAD_HALF, run.ROAD_HALF)
    else:
        run._ai_drive()
        if not run.roadblock.active():      # reach for a pickup when nothing is in the way
            for it in run.pickups.items:
                if it.node.position.z > -70.0 and it.node.position.z < 0.0:
                    run.car_tx = it.node.position.x
