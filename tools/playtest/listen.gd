extends Node
# Records what a run sounds like, so the mix can be measured without ears (tools/audio/mixcheck.py reads the result):
#   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 160x346 --fixed-fps 30 --write-movie /tmp/mix.avi res://tools/playtest/listen.tscn -- --tier=1 --notes=/tmp/mix.json
# One minute on a straight road with everything a run can do, always at the same second. --tier=1..4 fits that engine, gun and headlight gun.

var run
var tier := 1
var notes := ""
var t := 0.0
var done := {}
var marks := []
var most := 0

func go(_to: String, _with := {}) -> void: pass

func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--tier="): tier = int(a.trim_prefix("--tier="))
        if a.begins_with("--notes="): notes = a.trim_prefix("--notes=")
    _go.call_deferred()

func _own(slot: String, i: int) -> void:
    Game.state.cash = 999999.0
    for k in range(1, i + 1): Game.buy_part(slot, k)

func _go() -> void:
    seed(7)
    Game.new_game("FLG")
    Game.state.settings.sound = true
    _own("engine", tier - 1)
    _own("gun", tier - 1)
    _own("handgun", 1)
    _own("boost", 2)
    if Game.CFG.slots.has("headgun"): _own("headgun", tier)
    for s in ["front", "plate", "win", "roof"]: _own(s, 4)
    Game.state.health = Game.max_health()
    Game.state.gas = Game.tank_gal()
    Game.pending_run = Game.route("FLG", "ABQ")
    Sfx.heard = []
    run = load("res://scripts/run.gd").new()
    add_child(run)
    run.calm = true
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    for k in run.pickups.timers: run.pickups.timers[k] = 1e9
    run.bend.flat = true
    RenderingServer.render_loop_enabled = false

func _once(at: float, what: String) -> bool:
    if t < at or done.has(what): return false
    done[what] = true
    marks.append([Sfx.clock, what])
    return true

func _z(big: bool, from: String, x: float, z: float) -> void:
    run._spawn(big, from)
    run.zs[-1].x = x
    run.zs[-1].z = z

func _process(dt: float) -> void:
    if run == null or not is_instance_valid(run): return
    t += dt
    most = maxi(most, Sfx.voices_now())
    Game.state.health = Game.max_health()
    run.prog = minf(run.prog, run.miles * 0.8)
    run.brake = 0.0
    run.fire_held = false
    _once(0.0, "setting off")
    _once(6.0, "cruise")
    if t > 10.0 and t < 14.0:
        _once(10.0, "swerves")
        run.car_tx = [1.85, -5.0, 1.85, -5.0, 1.85][clampi(int(t - 10.0), 0, 4)]
    if t > 15.0 and t < 18.0:
        _once(15.0, "shoulder")
        run.car_tx = run.ROAD_HALF + 0.4
    elif t > 18.0 and t < 19.0: run.car_tx = 1.85
    if t > 20.0 and t < 25.0:
        if _once(20.0, "your gun"):
            for i in range(9): _z(i == 5, "F", 1.85, -60.0 - 12.0 * i)
        run.fire_held = fmod(t, 1.7) < 1.2
    if _once(26.0, "nitrous"): run._boost()
    if _once(31.0, "technical"): run.raiders.force("technical")
    if t > 34.0 and t < 41.0: run.fire_held = fmod(t, 1.5) < 0.9
    if _once(42.0, "technical gone"):
        for r in run.raiders.cars.duplicate(): r.leave("")
    if _once(44.0, "rammer"): run.raiders.force("rammer")
    if t > 52.0 and t < 54.0:
        if _once(52.0, "hard braking"):
            for r in run.raiders.cars.duplicate(): r.leave("")
        run.brake = 1.0
    if t > 55.0 and t < 62.0:
        _once(55.0, "five bikes")
        for i in range(5): Sfx.loop("t%d" % i, "bike_engine", 1.0, 0.95 + 0.04 * i, Vector3(run.car_x + [-2.6, 2.8, -3.2, 3.4, 0.0][i], 1.0, [0.0, 2.0, 7.0, -8.0, 12.0][i]))
        run.fire_held = fmod(t, 1.5) < 0.9
        if _once(57.0, "rev"): Sfx.play("bike_rev")
    if t > 63.0:
        if notes != "":
            var f := FileAccess.open(notes, FileAccess.WRITE)
            f.store_string(JSON.stringify({"marks": marks, "heard": Sfx.heard, "voices": most}))
        print("LISTEN tier %d: %d one-shots, at most %d voices" % [tier, Sfx.heard.size(), most])
        get_tree().quit()
