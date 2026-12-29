extends Node
# Takes pictures of a run with its HUD in the same made-up moments every time: what stands on the glass, where, and whether it covers anything. Run it before
# and after a change to the HUD, the pause menu, the hints or the messages and lay the two folders side by side:
#   XDG_DATA_HOME=$(mktemp -d) xvfb-run -s "-screen 0 800x1000x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 --resolution 390x844 \
#       res://tools/playtest/hud.tscn -- --out=/tmp/hud [--only=busy,race] [--views=0,4,gun,seat] [--notch=55,30] [--list]
# --views: which cameras to look through: 0 to 4 as in Game.cams(), "gun" over the gunner's shoulder, "seat" his own eyes. Only the scenes in MANY take more than the first.

const MANY := ["busy", "quiet", "push", "pull", "bikes", "boss", "hint", "rocket_ready", "rocket_pack", "rocket_busy", "rocket_push", "rocket_pull", "radio"]      # looked at from every camera asked for

var main: Node
var run
var out := "/tmp/hud"
var only := []
var views := ["0"]
var view := "0"

func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
        if a.begins_with("--only="): only = Array(a.trim_prefix("--only=").split(","))
        if a.begins_with("--views="): views = Array(a.trim_prefix("--views=").split(","))
    var all: Array = get_method_list().map(func(m): return String(m.name)).filter(func(n): return n.begins_with("at_")).map(func(n): return n.trim_prefix("at_"))
    if OS.get_cmdline_user_args().has("--list"):
        print(" ".join(all))
        return get_tree().quit()
    if OS.get_cmdline_user_args().has("--time"):
        await _time()
        return
    DirAccess.make_dir_recursive_absolute(out)
    main = load("res://scripts/main.gd").new()
    add_child(main)
    RenderingServer.render_loop_enabled = false
    for id in all:
        if not only.is_empty() and not only.has(id): continue
        for w in (views if id in MANY else [views[0]]):
            view = w
            await call("at_" + id)
            RenderingServer.render_loop_enabled = true
            for i in range(3): await get_tree().process_frame
            await RenderingServer.frame_post_draw
            get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, id, view])
            print("HUD %s %s draw_calls=%d triangles=%d" % [id, view, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
                RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
            get_tree().paused = false
            RenderingServer.render_loop_enabled = false      # only the frames that are kept are drawn
    get_tree().quit()

# --time (with --headless --fixed-fps 60): what the messages cost the processor, by leaving them out and putting them back, a second at a time.
func _time() -> void:
    main = load("res://scripts/main.gd").new()
    add_child(main)
    await _run()
    var spent := {false: [], true: []}
    for k in range(24):
        for on in [false, true]:
            run.hud.msg.clear()
            for i in range(60):
                if on: for w in ["AMMO +103", "HOOD TORN OFF", "BAT · RAM THE BIKE"]: if i == 0: run._say(w, 9.0)
                var t0 := Time.get_ticks_usec()
                await get_tree().process_frame
                if i > 5: spent[on].append(Time.get_ticks_usec() - t0)
    for on in spent: spent[on].sort()
    print("HUD time: a frame takes %.2f ms without a message and %.2f ms with three (the middle of %d frames)" % [spent[false][spent[false].size() / 2] / 1000.0, spent[true][spent[true].size() / 2] / 1000.0, spent[true].size()])
    get_tree().quit()

func _frames(n: int) -> void:
    for i in range(n): await get_tree().process_frame

func _job(slot: String, name_: String, to: String, cond: float, person := "") -> Dictionary:
    return {"id": 900001 + Game.state.cargo.size(), "name": name_, "slot": slot, "trailer": "Flatbed" if slot == "trailer" else "", "person": person, "special": "", "long": false, "fragile": person == "", "from": "FLG", "dest": to, "miles": 325.0, "pay": 385.0, "due": 12.0, "cond": cond}

# A run from Flagstaff, a while in, with nothing on the road, seen through the camera asked for.
func _run(to := "ABQ", at := 0.3, loads := [], hints := false) -> void:
    seed(7)
    if to != "": Game.new_game("FLG")
    Game.state.settings.hints = hints
    Game.state.stats.miles = 2000.0
    Game.state.cargo = loads
    if to != "": Game.pending_run = Game.route("FLG", to)
    main.go("run")
    run = main.current
    run.calm = true
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    for k in run.pickups.timers: run.pickups.timers[k] = 1e9
    run.speed = Game.top_speed()
    if at > 0.0: run.prog = run.miles * at if at < 1.0 else at
    for part in [run.scenery, run.signs, run.ramps, run.depots, run.exits]: part.jump()
    if view in ["gun", "seat"]:
        run.gun_view = 0
        if view == "seat": run.gunview.next()
        run._swap_seat()
    else: run.cam_view = int(view)
    await _frames(50)

func at_quiet() -> void: await _run()

func at_radio() -> void:      # the car's radio is on, just tapped
    await _run()
    Music.station = 1
    run.hud_ctl.tap("radio")
    await _frames(10)

func at_push() -> void:      # the wheel all the way forward, and (at_pull) all the way back
    await _run()
    run.hud_ctl.down["wheel"] = true
    run.push = 1.0
    await _frames(50)

func at_pull() -> void:
    await _run()
    run.hud_ctl.down["wheel"] = true
    run.brake = 1.0
    await _frames(50)

func at_push_hint() -> void:
    await _run()
    Game.state.settings.hints = true
    Game.state.hints = Hints.all().map(func(x): return x.id).filter(func(x): return x != "push")
    run.hud.hints.gap = 0.0
    await _frames(24)

func at_busy() -> void:      # a lot at once: bikes on both sides, something hanging on, three things said within two seconds
    await _run("ABQ", 0.3, [_job("trunk", "Medicine crate", "ABQ", 80.0)])
    run.raiders.spawn_pack(3, {"kinds": ["bike", "bike_smg", "bike"], "quiet": true})
    for i in range(3):
        run._spawn(false, "L")
        run.zs[-1].z = -12.0 - 5.0 * i
        run.zs[-1].x = run.car_x - 3.0
    await _frames(95)
    run._say("AMMO +103", 1.6)
    await _frames(12)
    run._say("HOOD TORN OFF", 1.8)
    await _frames(12)
    Game.state.cargo[0].cond = 50.5
    run._hurt_cargo(1.5, 1.5)
    await _frames(5)

func at_bikes() -> void:
    await _run()
    run.raiders.spawn_pack(4, {"kinds": ["bike", "bike_smg", "bike", "bike"]})
    await _frames(40)

func at_grab() -> void:
    await _run()
    for i in range(3):
        run._spawn(false, "L")
        run.zs[-1].z = -12.0 - 5.0 * i
        run.zs[-1].x = run.car_x - 3.0
    await _frames(70)

func at_roadblock() -> void:
    await _run()
    run.roadblock.C = Game.CFG.roadblock.duplicate(true)
    run.roadblock.C.fuel.chance = 1.0
    run.roadblock.at_miles = run.prog
    await _frames(60)

func at_offer() -> void:
    await _run()
    run.race.at_miles = run.prog
    run.race.stake = 80.0
    await _frames(70)

func at_race() -> void:
    await at_offer()
    run.race.accept()
    await _frames(140)

func at_exit() -> void:
    await _run("AMA", 1.0)
    run.prog = (float(run.exits.next.from) - 200.0) / run.ramps.mpm
    for part in [run.scenery, run.signs, run.ramps, run.depots, run.exits]: part.jump()
    Game.state.gas = 3.0
    await _frames(45)

# The rocket's button (note N57): --launcher=2 --shots=4 are what is on the car. Ready, with a pack ahead, reloading, empty, no launcher yet, in a race.
func _armed(loads := []) -> void:
    await _run("ABQ", 0.3, loads)
    var kit := [2, 1, 1]
    var left := -1
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--launcher="): kit = [int(a.trim_prefix("--launcher=")), 0, 3]
        if a.begins_with("--shots="): left = int(a.trim_prefix("--shots="))
    for i in range(3):
        var slot: String = ["rocket", "warhead", "rack"][i]
        Game.state.owned[slot] = range(kit[i] + 1)
        Game.state.fit[slot] = kit[i]
    Game.state.rockets = Game.rack() if left < 0 else left
    run.rig.apply()
    await _frames(4)

func at_rocket_ready() -> void: await _armed()

func at_rocket_pack() -> void:
    await _armed()
    run.packs.form(90.0)
    await _frames(40)

func at_rocket_reload() -> void:
    await at_rocket_pack()
    run.rockets.fire()
    await _frames(48)

func at_rocket_empty() -> void:
    await _armed()
    Game.state.rockets = 0
    run.rockets.fire()
    await _frames(20)

func at_rocket_race() -> void:
    await _armed()
    run.race.at_miles = run.prog
    run.race.stake = 80.0
    await _frames(70)
    run.race.accept()
    await _frames(140)
    run.rockets.fire()
    await _frames(8)

func at_rocket_push() -> void:
    await at_rocket_pack()
    run.hud_ctl.down["wheel"] = true
    run.push = 1.0
    await _frames(24)

func at_rocket_pull() -> void:
    await at_rocket_pack()
    run.hud_ctl.down["wheel"] = true
    run.brake = 1.0
    await _frames(24)

func at_rocket_busy() -> void:      # as in "busy", with the button lit over it
    await _armed([_job("trunk", "Medicine crate", "ABQ", 80.0)])
    run.packs.form(120.0)
    run.raiders.spawn_pack(2, {"kinds": ["bike", "bike_smg"], "quiet": true})
    for i in range(3):
        run._spawn(false, "L")
        run.zs[-1].z = -12.0 - 5.0 * i
        run.zs[-1].x = run.car_x - 3.0
    await _frames(60)
    run._say("AMMO +103", 1.6)
    await _frames(12)

func at_boss() -> void:
    Game.new_game("FLG")
    Game.state.stats.miles = 2000.0
    Game.pending_run = BossBot.stage("heartland")
    await _run("", 0.0)
    run.calm = false
    run.prog = run.boss.G.fight / run.ramps.mpm - 1.2
    for part in [run.scenery, run.signs, run.ramps, run.depots, run.exits]: part.jump()
    await _frames(300)

func at_pause() -> void:
    await _run("ABQ", 0.4, [_job("trunk", "Medicine crate", "ABQ", 64.0), _job("seat", "Blues singer", "OKC", 38.0, "helpless")])
    run._pause()
    await _frames(6)

# The worst of it: three messages, a hint, raiders and their badges, all at once (note N45).
func at_hint() -> void:
    await _run("ABQ", 0.3, [_job("trunk", "Medicine crate", "ABQ", 80.0)])
    run.raiders.spawn_pack(3, {"kinds": ["bike", "bike_smg", "bike"], "quiet": true})
    await _frames(90)
    if run.hud.msg.has_method("clear"): run.hud.msg.clear()
    run._say("AMMO +103", 6.0)
    run._say("HOOD TORN OFF", 6.0)
    run._say("BAT · RAM THE BIKE", 6.0)
    for s in ["L", "B", "F"]: run.raiders.warn.show_side(s, 3.0)
    Game.state.settings.hints = true
    Game.state.hints = Hints.all().map(func(x): return x.id).filter(func(x): return x != "raider")
    run.hud.hints.gap = 0.0
    await _frames(24)
