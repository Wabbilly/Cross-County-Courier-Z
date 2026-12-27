extends Node
# Rockets, what blows up, and the packs of zombies (note N57). Films one moment, frame by frame, or works out numbers. Never touches a save if XDG_DATA_HOME is an empty folder.
#   XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 1200x1900x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 --resolution 780x1688 \
#       res://tools/playtest/rockets.tscn -- --film=pack --lch=4 --head=3 --out=/tmp/rockets [--view=0..4|gun|seat] [--from=55] [--n=60] [--frames=70] [--still=20,24,40]
# --film=pack       one shot into a pack, --from metres away                      --film=wreck --kind=semi_side   at a wreck in the road (kinds: CFG.hazards.kinds)
#        block      at a roadblock                                                 fuel   the drums in front of a wreck, shot
#        mine       the big hauler's mine, driven over                             hauler his end
#        front      the launcher firing, seen from in front                       pass   a pack with nobody shooting, until it is behind the car
# --still=a,b,c     only these frames of it are drawn and kept (much faster)       --low=3  as a phone on that picture level gets it (scripts/quality.gd)
# Without a screen (--headless --fixed-fps 60):
#   --table         how many of a pack one shot takes, for every launcher and warhead
#   --cost          what the scripts take in a frame with nobody, 26, 40, 60 and 90 on the road, with a shot in the air and in the frame it goes off
#   --draws         (with a screen) draw calls and triangles of the same moments, with and without the pack

var main: Node
var run: Node
var out := "/tmp/rockets"
var stills := []
var n := 0

func _arg(k: String, d := "") -> String:
    for a in OS.get_cmdline_user_args(): if a.begins_with("--%s=" % k): return a.trim_prefix("--%s=" % k)
    return d
func _has(k: String) -> bool: return ("--" + k) in OS.get_cmdline_user_args()
func _frames(count: int) -> void: for i in range(count): await get_tree().process_frame

func _ready() -> void:
    out = _arg("out", out)
    for s in _arg("still").split(",", false): stills.append(int(s))
    main = load("res://scripts/main.gd").new()
    add_child(main)
    if _arg("low") != "":
        Quality.fixed = true
        Quality.level = int(_arg("low"))
    if _has("table"): await _table()
    elif _has("cost"): await _cost()
    elif _has("draws"): await _draws()
    else:
        DirAccess.make_dir_recursive_absolute(out)
        RenderingServer.render_loop_enabled = false      # needs --fixed-fps: only the frames that are kept are drawn
        await call("_" + _arg("film", "pack"))
        print("ROCKETS %d pictures in %s; %s; pack %s" % [n, out, run.rockets.log, run.packs.met])
    get_tree().quit()

# ---------- a run with nothing in it
func kit(l: int, head: int, rack: int) -> void:
    for q in [["rocket", l], ["rack", rack], ["warhead", head]]:
        Game.state.owned[q[0]] = range(int(q[1]) + 1)
        Game.state.fit[q[0]] = int(q[1])
    Game.state.rockets = Game.rack()

func empty_run(to := "ABQ", at := 0.3) -> void:
    seed(7)
    Game.new_game("FLG")
    Game.state.runs = 50
    Game.state.stats.miles = 2000.0
    Game.state.settings.hints = false
    kit(int(_arg("lch", "1")), int(_arg("head", "0")), int(_arg("rack", "1")))
    if _arg("fit") != "": for f in _arg("fit").split(","): Game.state.fit[f.get_slice(":", 0)] = int(f.get_slice(":", 1))
    Game.pending_run = Game.route("FLG", to)
    main.go("run")
    await _frames(3)
    run = main.current
    clear()
    run.speed = Game.top_speed()
    run.prog = run.miles * at if _arg("mile") == "" else float(_arg("mile"))
    for x in [run.scenery, run.signs, run.ramps, run.depots, run.exits]: x.jump()
    var view := _arg("view", "0")
    if view in ["gun", "seat"]:
        run.gun_view = 0
        if view == "seat": run.gunview.next()
        run._swap_seat()
    else: run.cam_view = int(view)
    await _frames(40)

func clear() -> void:
    run.calm = true
    run.zs.clear()
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    for k in run.pickups.timers: run.pickups.timers[k] = 1e9

func keep(frames: int, each := Callable()) -> void:      # so many frames from now, all of them or the ones asked for
    for i in range(frames):
        if each.is_valid(): each.call(i)
        var draw: bool = stills.is_empty() or i in stills
        RenderingServer.render_loop_enabled = draw or not stills.is_empty() and (i + 1) in stills
        await get_tree().process_frame
        if not draw: continue
        await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [out, i], 0.94)
        n += 1

func until(z: float, at: Callable) -> void:
    var guard := 0
    while at.call() < -z and guard < 900:
        await _frames(1)
        guard += 1

# ---------- moments
func _pack() -> void:
    await empty_run()
    run.packs.rng.seed = int(_arg("die", "4"))
    run.packs.form(float(_arg("ahead", "150")), int(_arg("n", "0")))
    run.hud.msg.clear()
    await until(float(_arg("from", "55")) + 4.0, func(): return run.packs.front)
    await keep(int(_arg("frames", "70")), func(i): if i == 2: run.rockets.fire())

func _pass() -> void:
    await empty_run()
    run.packs.rng.seed = int(_arg("die", "4"))
    run.packs.form(0.0, int(_arg("n", "0")))
    await keep(int(_arg("frames", "300")))

func _wreck() -> void:
    await empty_run()
    var kind := _arg("kind", "semi_side")
    var lanes := int(run.hazards.C.kinds[kind].lanes)
    var from := int(_arg("row", "1"))
    var g: Dictionary = run.hazards.put({"d": 0.0, "big": true, "kind": kind, "seed": int(_arg("die", "4001")), "look": run.scenery.look_now()}, -90.0, {"row": range(from, from + lanes), "barrel": _has("barrel"), "crowd": false})
    run.car_tx = run.LANES[from]
    await until(float(_arg("from", "50")), func(): return g.parts[0].z)
    await keep(int(_arg("frames", "60")), func(i): if i == 2: run.rockets.fire())

func _block() -> void:
    await empty_run()
    seed(int(_arg("die", "3")))
    run.roadblock.C = Game.CFG.roadblock.duplicate(true)
    run.roadblock.C.fuel.chance = 1.0 if _has("barrel") else 0.0
    run.roadblock.at_miles = run.prog
    await _frames(3)
    var shut := range(4).filter(func(l): return not run.roadblock.open_lanes.has(l))
    run.car_tx = run.LANES[int(_arg("row", str(shut[0])))]
    await until(float(_arg("from", "52")), func(): return run.roadblock.blockers[0].node.position.z)
    await keep(int(_arg("frames", "60")), func(i): if i == 2: run.rockets.fire())

func _fuel() -> void:
    await empty_run()
    var g: Dictionary = run.hazards.put({"d": 0.0, "big": true, "kind": _arg("kind", "pile"), "seed": int(_arg("die", "4001")), "look": run.scenery.look_now()}, -90.0, {"row": [1, 2, 3], "barrel": true, "crowd": false})
    run.car_tx = run.LANES[0]
    await until(float(_arg("from", "40")), func(): return g.drums.position.z)
    await keep(int(_arg("frames", "50")), func(i): if i == 2: run.hazards.blow(g))

func _boss() -> void:
    seed(7)
    Game.new_game("FLG")
    Game.pending_run = BossBot.stage("heartland")
    Game.state.settings.hints = false
    main.go("run")
    await _frames(3)
    run = main.current
    var guard := 0
    while run.boss.state != "fight" and guard < 4000:
        guard += 1
        Game.state.health = Game.max_health()
        Game.state.gas = Game.tank_gal()
        run.speed = Game.top_speed()
        await _frames(1)

func _mine() -> void:
    await _boss()
    run.boss.mines.drop(Vector3(run.car_x, 0.0, -26.0), run.car_x, 0.0)
    var had: int = run.boss.mines.hits
    for i in range(200):
        run.car_tx = run.car_x
        if run.boss.mines.hits > had: break
        await _frames(1)
    await keep(int(_arg("frames", "40")))

func _hauler() -> void:
    await _boss()
    await _frames(60)
    await keep(int(_arg("frames", "60")), func(i): if i == 2: run.boss._boom())

func _front() -> void:
    await empty_run()
    run.hud_ctl.visible = false
    var c := Camera3D.new()
    main.add_child(c)
    c.fov = 40.0
    var place := func(i: int) -> void:
        if i == 2: run.rockets.fire()
        var base: Vector3 = run.bend.point(Vector3(run.car_x, 0, 0))
        c.global_position = base + Vector3(2.6, 1.0, -8.2)
        c.look_at(base + Vector3(0.1, 0.55, -3.2))
        c.make_current()
    await keep(int(_arg("frames", "16")), place)

# ---------- numbers
func _table() -> void:
    print("ROCKETS how many of a pack one shot takes, 12 packs each, fired from 50 m in the lane the car is in (the pack that comes for that launcher; big ones in brackets)")
    for l in range(1, 5):
        for head in range(4):
            var took := []
            var bigs := 0
            var all := 0
            for k in range(12):
                await empty_run()
                kit(l, head, 1)
                run.packs.rng.seed = 100 + k
                run.car_tx = run.LANES[k % 4]
                await _frames(40)
                run.packs.form(120.0)
                await until(54.0, func(): return run.packs.front)
                run.rockets.fire()
                await _frames(90)
                took.append(run.rockets.log.killed)
                bigs += run.rockets.log.big
                all = run.packs.met.zombies
            took.sort()
            print("ROCKETS launcher %d, warhead %d: %d of %d (%d to %d), %.1f of the %d big ones" % [l, head, took[6], all, took[0], took[-1], bigs / 12.0, int(Game.CFG.packs.big[l])])

func _time(what: Callable, count := 60) -> Array:
    var t := []
    for i in range(count):
        var a := Time.get_ticks_usec()
        what.call()
        t.append(Time.get_ticks_usec() - a)
        await _frames(1)
    t.sort()
    return [t[count / 2] / 1000.0, t[-1] / 1000.0]

func _cost() -> void:
    for many in [0, 26, 40, 60, 90]:
        for far in [100.0, 30.0]:
            await empty_run()
            if many > 0:
                run.packs.form(far + 6.0, many)
                await _frames(14)
            run.set_process(false)
            await _frames(2)
            var all := []
            for i in range(24):      # (few, so that they are still where they were)
                var a := Time.get_ticks_usec()
                run._process(1.0 / 240.0)
                all.append(Time.get_ticks_usec() - a)
                await _frames(1)
            all.sort()
            print("ROCKETS cost: %d zombies %d m off: the run's scripts take %.2f ms a frame, the worst %.2f" % [run.zs.size(), far, all[12] / 1000.0, all[-1] / 1000.0])
            run.set_process(true)
    for l in [1, 4]:      # looking for something to fire at, on a road with a dozen about and wrecks further on, none of it within reach
        await empty_run()
        kit(l, 0, 1)
        run.packs.form(100.0, 12)
        for q in [["pile", 130.0], ["semi_across", 260.0]]: run.hazards.put({"d": 0.0, "big": true, "kind": q[0], "seed": 5, "look": run.scenery.look_now()}, -float(q[1]), {"crowd": false})
        await _frames(14)
        run.set_process(false)
        var took := []
        for i in range(400):
            var a := Time.get_ticks_usec()
            run.rockets.tick(1.0 / 60.0, 0.0)
            took.append(Time.get_ticks_usec() - a)
        var sum := 0
        for x in took: sum += x
        print("ROCKETS cost: launcher %d, nothing to fire at: %.3f ms a frame" % [l, sum / 400000.0])
        run.set_process(true)
    for l in [1, 2, 4]:
        await empty_run()
        kit(l, 0 if l == 1 else (1 if l == 2 else 3), 1)
        run.packs.form(100.0)
        await until(54.0, func(): return run.packs.front)
        run.set_process(false)
        run.rockets.fire()
        var fly := []
        var bang := 0
        var after := []
        for i in range(110):
            var had: int = run.rockets.log.blasts
            var a := Time.get_ticks_usec()
            run._process(1.0 / 60.0)
            var t := Time.get_ticks_usec() - a
            if run.rockets.log.blasts > had: bang = maxi(bang, t)
            elif had == 0: fly.append(t)
            else: after.append(t)
            await _frames(1)
        fly.sort()
        after.sort()
        print("ROCKETS cost: launcher %d into %d zombies: in the air %.2f ms a frame, the frame it goes off %.2f (%d die in it), after that %.2f, the worst %.2f" % [l, run.packs.met.zombies, fly[fly.size() / 2] / 1000.0, bang / 1000.0, run.rockets.log.killed, after[after.size() / 2] / 1000.0, after[-1] / 1000.0])

func _draws() -> void:
    RenderingServer.render_loop_enabled = false      # needs --fixed-fps: only the pictures that are counted are drawn
    var count := func() -> Array:
        RenderingServer.render_loop_enabled = true
        await get_tree().process_frame
        await RenderingServer.frame_post_draw
        var c := [int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)) / 1000]
        RenderingServer.render_loop_enabled = false
        return c
    var bare := []
    for many in [0, 26, 40, 60, 90]:
        var told := []
        for far in [110.0, 60.0, 28.0]:
            await empty_run()
            if many > 0:
                run.packs.form(far + 6.0, many)
                run.hud.msg.clear()
            run.aim_down = false
            await _frames(12)
            var c: Array = await count.call()
            if many == 0: bare.append(c)
            told.append("%d m off %d draw calls and %d thousand triangles (%+d and %+d)" % [far, c[0], c[1], c[0] - bare[told.size()][0], c[1] - bare[told.size()][1]])
        print("ROCKETS draws: %d zombies: %s" % [many, "; ".join(told)])
    for l in [1, 4]:
        await empty_run()
        kit(l, 0 if l == 1 else 3, 1)
        run.packs.form(100.0)
        run.hud.msg.clear()
        await until(54.0, func(): return run.packs.front)
        run.rockets.fire()
        var most := [0, 0]
        for i in range(50):
            await _frames(1)
            if i % 3 != 0: continue
            var c: Array = await count.call()
            most = [maxi(most[0], c[0]), maxi(most[1], c[1])]
        print("ROCKETS draws: launcher %d fired into its pack: %d draw calls and %d thousand triangles at most (%+d and %+d)" % [l, most[0], most[1], most[0] - bare[1][0], most[1] - bare[1][1]])
