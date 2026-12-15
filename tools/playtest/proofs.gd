extends Node
# Small staged situations that prove or clear a suspected rule problem. Prints one PROOF line each:
#   godot --headless --fixed-fps 30 --path . res://tools/playtest/proofs.tscn

var run

func go(_to: String) -> void: pass
func _ready() -> void: _go.call_deferred()

func _fresh(cargo := false) -> void:
    if run:
        run.queue_free()
        await get_tree().process_frame
    seed(5)
    Game.new_game("FLG")
    Game.state.gas = 20.0
    if cargo:
        var b := {"from": "FLG", "dest": "ABQ", "miles": 325.0, "pay": 300.0, "due": 99.0, "cond": 100.0, "trailer": ""}
        Game.state.cargo = [b.merged({"id": 1, "name": "Crate", "slot": "trunk", "person": "", "fragile": true}), b.merged({"id": 2, "name": "Passenger", "slot": "seat", "person": "helpless", "fragile": false})]
    Game.pending_run = Game.route("FLG", "ABQ")
    run = load("res://tools/playtest/probe_run.gd").new()
    add_child(run)
    run.calm = true
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.raiders.plan.clear()
    for k in run.pickups.timers: run.pickups.timers[k] = 1e9
    run.speed = Game.top_speed()
    await get_tree().process_frame

func _z(big: bool, from: String, x: float, z: float) -> Dictionary:
    run._spawn(big, from)
    run.zs[-1].x = x
    run.zs[-1].z = z
    return run.zs[-1]

func _step(n: int, each := Callable()) -> void:
    for i in range(n):
        if each.is_valid(): each.call(i)
        await get_tree().process_frame

func _go() -> void:
    # 1. what happens to a small zombie in front, by how far off the car's centre it stands
    var res := {}
    for off in [0.0, 0.5, 1.0, 1.5, 2.5, 3.7, 5.0, 6.5]:
        await _fresh()
        var z := _z(false, "F", run.car_x + off, -60.0)
        z.sp = 5.0
        run.cool = 1e9      # nobody shoots: only the driving is being looked at
        var end := "passed"
        for i in range(120):
            await get_tree().process_frame
            if z.st == "grab": end = "GRABBED ON"
            elif run.log_hurt.has("ram"): end = "run over"
            if end != "passed": break
        res[off] = end
    print("PROOF small zombie ahead, metres off centre -> ", res)
    # 1b. the same from the side: one zombie running in from the driver's side while the car holds its lane, for a few resting places of the car
    var side := {}
    for at in [1.85, -1.85, 5.55, 1.9, 2.2, 0.3]:
        await _fresh()
        run.cool = 1e9
        run.car_x = at
        run.car_tx = at
        var z := _z(false, "L", at - 5.0, -30.0)
        for i in range(260):
            await get_tree().process_frame
            if z.st != "walk": break
        side[at] = "grabbed on" if z.st == "grab" else "slid past at %.4f m" % absf(z.x - at)
    print("PROOF small zombie from the side, car holding still at x -> ", side)
    # 2. FIRE from the driver's seat at something dead ahead of the bonnet
    for big in [false, true]:
        for off in [0.0, 1.1]:
            await _fresh()
            var n0: int = run.hits
            var z := _z(big, "F", run.car_x + off, -40.0)
            z.hp = 1e9
            run.fire_held = true
            await _step(90, func(_i): z.z = -9.0; z.x = run.car_x + off)
            print("PROOF FIRE at a %s zombie 9 m ahead, %.1f m right of the car's centre: %d rounds, %d hits" % ["big" if big else "small", off, run.fired, run.hits - n0])
    # 3. the gunner's seat: does the AI driver ever shake off what hangs on the driver's side?
    await _fresh()
    run._swap_seat()
    for i in range(3): _z(false, "L", run.car_x - 1.2, -2.0 + 1.4 * i)
    await _step(30 * 40)
    print("PROOF gunner's seat, 3 grabbers on the driver's side, 40 s later: %d still on, %.0f health lost" % [run.zs.filter(func(z): return z.st == "grab").size(), 100.0 - float(Game.state.health)])
    # 4. what an ordinary lane change costs fragile cargo and a passenger
    await _fresh(true)
    for k in range(10):
        run.car_tx = run.LANES[2 if k % 2 == 0 else 1]
        await _step(45)
    print("PROOF 10 calm single-lane changes: crate %d%%, passenger %d%%, counted as swerving for %.1f s" % [int(Game.state.cargo[0].cond), int(Game.state.cargo[1].cond), run.swerve_secs])
    # 5. shaking off one small zombie: how much cargo that costs
    await _fresh(true)
    var g := _z(false, "L", run.car_x - 1.2, -1.8)
    await _step(10)
    var n := 0
    while g.st == "grab" and n < 600:
        run.car_tx = clampf(run.car_x + (6.0 if (n / 9) % 2 == 0 else -6.0), -7.4, 7.4)
        n += 1
        await get_tree().process_frame
    print("PROOF shaking one small zombie off: %.1f s, crate %d%%, passenger %d%%" % [n / 30.0, int(Game.state.cargo[0].cond), int(Game.state.cargo[1].cond)])
    # 6. the rammer alongside: steer into it after it has gone by
    await _fresh()
    run.raiders.test_dir = "rear"
    run.raiders.force("rammer")
    var overlap := 0
    var hp0 := 0.0
    for i in range(600):
        var e: Dictionary = run.raiders.cur
        if not e.is_empty() and e.st == "charge":
            if e.committed and e.z > 8.0: run.car_tx = e.x + (3.7 if e.x < 0 else -3.7)
            elif e.committed and e.z < 0.0 and not e.hit:
                if hp0 == 0.0: hp0 = float(Game.state.health)
                run.car_tx = e.x
                if absf(run.car_x - e.x) < 1.5 and absf(e.z) < 6.0: overlap += 1
        await get_tree().process_frame
        if hp0 > 0.0 and e.get("z", 0.0) < -60.0: break
    print("PROOF steering into the rammer as it goes by: car inside the truck for %d frames, %.0f health lost" % [overlap, hp0 - float(Game.state.health)])
    # 7. driving through the street racer
    await _fresh()
    run.race.at_miles = run.prog
    run.race.stake = 60.0
    await _step(120)
    run.race.accept()
    await _step(20)
    var sp0: float = run.speed
    run.car_tx = run.race.rx
    var inside := 0
    for i in range(60):
        await get_tree().process_frame
        if run.race.rival and absf(run.car_x - run.race.rx) < 1.0 and absf(run.race.rz) < 3.0: inside += 1
    print("PROOF steering into the street racer: cars inside each other for %d frames, speed %.2f to %.2f" % [inside, sp0, run.speed])
    # 8. zombies from behind: their speed over the ground
    await _fresh()
    var b := _z(false, "B", run.car_x, 22.0)
    var z1: float = b.z
    await _step(30)
    print("PROOF zombie from behind runs at %.0f mph over the ground at a steady %.0f mph" % [(30.0 * run.speed + (z1 - b.z)) * 2.237, 30.0 * run.speed * 2.237])
    print("PROOF done")
    get_tree().quit()
