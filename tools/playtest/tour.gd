extends "res://tools/playtest/hunt.gd"
# A drive through every region of the country with something going on, and a picture from every camera on each stop, to be looked at by eye:
#   xvfb-run -a -s "-screen 0 800x1000x24" godot --path . --audio-driver Dummy --rendering-driver opengl3 --fixed-fps 30 --resolution 390x844 res://tools/playtest/tour.tscn -- --out=/tmp/tour
# Writes <out>/<region>_<stop>_<camera>.jpg. --seed=1 other roads, places and trouble. --only=texas,florida. --stops=2 per region. --cams=driver,seat. --drive=pickup. Nothing is drawn in between, so it is quick.
# With an iPhone's limits: tools/playtest/phone_view.sh says how its pictures are taken, the same settings do for this. The watch of hunt.gd looks on.

const TROUBLE := ["bike", "bike_smg", "technical", "flatbed", "rammer", "pack", "wreck", "race", "zombies", "rockets", "tow", "hurt"]
const CAMS := ["chase", "close", "high", "bumper", "driver", "shoulder", "seat"]
var roll := RandomNumberGenerator.new()
var out := "/tmp/tour"

func _go() -> void:
    OS.add_logger(ear)
    _faults()
    out = arg.get("out", out)
    DirAccess.make_dir_recursive_absolute(out)
    roll.seed = int(arg.seed) * 4001
    RenderingServer.render_loop_enabled = false
    var n := 0
    for r in Game.regions.list:
        if arg.has("only") and not Array(String(arg.only).split(",")).has(String(r.id)): continue
        for stop in range(int(arg.get("stops", "2"))):
            await _stop(String(r.id), stop, TROUBLE[(n + int(arg.seed) * 5) % TROUBLE.size()])
            n += 1
    get_tree().quit()

func _roads(region: String) -> Array:      # [from, to] of every drive between two depots that has this region under way
    var out_ := []
    for road in Game.roads:
        var ends := [road.a, road.b]
        if not ends.any(func(t): return String(Game.regions.of_town(t).id) == region): continue
        out_.append(ends)
    return out_

func _stop(region: String, stop: int, what: String) -> void:
    var ends: Array = _roads(region)[roll.randi() % _roads(region).size()]
    if String(Game.regions.of_town(ends[0]).id) != region: ends = [ends[1], ends[0]]
    seed(roll.randi())
    Game.new_game(ends[0])
    Game.state.gates = Game.regions.guarded()
    Game.gates_changed()
    var share := roll.randf()      # any car from new to finished
    Game.state.cash = 1e7
    for slot in Game.slots(): for k in range(1, int(round((Game.CFG.slots[slot].parts.size() - 1) * share)) + 1): Game.buy_part(slot, k)
    if what in ["rockets", "zombies"]: for q in ["rocket", "warhead", "rack"]: for k in [1, 2, 3]: Game.buy_part(q, k)
    Game.state.merge({"cash": 500.0, "health": Game.max_health(), "gas": Game.tank_gal(), "ammo": Game.ammo_max(), "rockets": Game.rack()}, true)
    Game.state.stats.miles = 5000.0
    var kinds: Array = Game.CFG.trailers.keys().filter(func(k): return Game.CFG.trailers[k] is Dictionary)
    if what == "tow": Game.state.cargo = [{"id": 3, "name": "Load", "slot": "trailer", "trailer": kinds[roll.randi() % kinds.size()], "person": "", "fragile": false, "from": ends[0], "dest": ends[1], "miles": 400.0, "pay": 300.0, "due": 99.0, "cond": 60.0 + 40.0 * roll.randf()}]
    if what == "hurt":
        for z in Game.car().zones: Game.state.dmg[z] = roll.randf()
        for k in Game.car().panes: Game.state.glass[k] = roll.randf()
        Game.state.health = Game.max_health() * 0.25
    Game.pending_run = Game.route(ends[0], ends[1])
    var run = load("res://tools/playtest/probe_run.gd").new()
    add_child(run)
    for i in range(10): await get_tree().process_frame
    var t := 0
    while run.ramp_drive.doing != "" and t < 300:
        await get_tree().process_frame
        t += 1
    var to: float = run.miles * roll.randf_range(0.12, 0.8)
    run.prog = to
    was_prog = to
    for part in [run.scenery, run.signs, run.ramps, run.depots, run.exits]: part.jump()
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.speed = Game.top_speed()
    match what:
        "bike", "bike_smg": run.raiders.spawn_pack(3, {"kinds": [what, "bike", what]})
        "technical", "flatbed", "rammer": run.raiders.spawn(what)
        "pack": run.packs.form(120.0)
        "race": run.race.at_miles = run.prog
        "wreck":
            var all: Array = Game.CFG.hazards.kinds.keys()
            for i in range(3): run.hazards.put({"d": 0.0, "big": true, "kind": all[roll.randi() % all.size()], "seed": roll.randi() % 90, "look": run.scenery.look_now()}, -70.0 - 45.0 * i)
        "zombies": for i in range(14): run._spawn(i % 4 == 0, "F")
        _: pass
    var secs := roll.randf_range(1.5, 5.0)
    for i in range(int(secs * 30.0)):
        if run.over != "": break
        _bot(run)
        await get_tree().process_frame
    print("TOUR %s %d: %s to %s, mile %d of %d, %s, look %s, %s, %.0f%% of all parts" % [region, stop, ends[0], ends[1], int(run.prog), int(run.miles), what, run.scenery.look_now(), run.over if run.over != "" else "driving", share * 100.0])
    for c in CAMS:
        if run.over != "": break
        if arg.has("cams") and not Array(String(arg.cams).split(",")).has(c): continue
        var i := CAMS.find(c)
        if i < 5: run.cam_view = i
        else:
            if run.mode == "drive": run._swap_seat()
            while run.gun_view != i - 5: run.gunview.next()      # as the eye button does it
        for k in range(22 if i < 5 else 40):      # the camera gets there
            if run.over != "": break
            _bot(run)
            await get_tree().process_frame
        RenderingServer.render_loop_enabled = true
        for k in range(3): await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_jpg("%s/%s_%d_%d%s.jpg" % [out, region, stop, i, c], 0.88)
        RenderingServer.render_loop_enabled = false
    was_run = null
    run.queue_free()
    for i in range(3): await get_tree().process_frame

func _tag() -> String: return "TOUR"
