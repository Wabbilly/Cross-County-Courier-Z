extends Node
# The far country, measured and filmed (note N44).
#   godot --headless --path . res://tools/playtest/far.tscn -- --measure [--roads=FLG:ABQ,...] [--every=250] [--runs=3]
#       drives every road (or those) in steps of so many metres and prints, per model, how far big pieces float or are sunk, and how often the painted horizon hangs over a gap
#   xvfb-run -s "-screen 0 800x1000x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 --resolution 390x844 res://tools/playtest/far.tscn -- --film=FLG:ABQ@200 --views=chase --frames=40 --step=2 --out=/tmp/far
#       films a calm road, a picture every <step> frames   (--near=0.08 tries another near plane, --fit=front:4+roof:3 puts parts on the car, --bare hides the HUD)

const VIEWS := {"chase": 0, "close": 1, "high": 2, "bumper": 3, "driver": 4}
var args := {}
var layout := 0      # every run of a road has other things beside it

func go(_to: String) -> void: pass

func _ready() -> void:
    for a in OS.get_cmdline_user_args(): args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else "1"
    if args.has("measure"): _measure.call_deferred()
    elif args.has("clock"): _clock.call_deferred()
    else: _film.call_deferred()

func _start(a: String, b: String, mile: float) -> Node:
    seed(7)
    Game.new_game(a)
    Game.state.runs = layout * 7
    Game.state.gates = Game.regions.guarded()
    Game.gates_changed()
    Game.state.gas = Game.tank_gal()
    Game.pending_run = Game.route(a, b)
    var run = load("res://tools/playtest/probe_run.gd").new()
    add_child(run)
    run.calm = true
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    for k in run.pickups.timers: run.pickups.timers[k] = 1e9
    run.speed = Game.top_speed()
    run.prog = mile
    return run

# --clock  what laying out the country costs the processor: three roads driven a metre at a time (one frame at 30 metres a second and 30 pictures)
func _clock() -> void:
    for ends in [["GJT", "DEN"], ["TYS", "GSO"], ["CHI", "TOL"]]:
        var t0 := Time.get_ticks_usec()
        var run := _start(ends[0], ends[1], 0.0)
        var load_ms := (Time.get_ticks_usec() - t0) / 1000.0
        run.set_process(false)
        var sum := 0
        var most := 0
        var times := []
        for k in range(2500):
            run.prog = k / run.scenery.metres_per_mile
            run.bend.tick(float(k))
            var t := Time.get_ticks_usec()
            run.scenery.tick(0.0)
            t = Time.get_ticks_usec() - t
            sum += t
            most = maxi(most, t)
            times.append(t)
        times.sort()
        print("FAR %s-%s: %.3f ms a frame on average, 99 in 100 under %.2f, at most %.2f; the run loads in %d ms" % [ends[0], ends[1], sum / 2.5e6, times[2475] / 1000.0, most / 1000.0, int(load_ms)])
        run.free()
        await get_tree().process_frame
    get_tree().quit()

func _measure() -> void:
    var every := float(args.get("every", "250"))
    var worst := {}      # model -> [how many, how many float over 0.3 m, most, where, most sunk]
    var gaps := 0
    var deep := []      # lost in the ground
    var looked := 0
    var low := INF
    var low_at := ""
    for n in range(int(args.get("runs", "1"))):
        layout = n
        for r in Game.roads:
            if args.has("roads") and not String(args.roads).split(",").has("%s:%s" % [r.a, r.b]): continue
            var run := _start(r.a, r.b, 0.0)
            run.set_process(false)
            var sc: Node = run.scenery
            sc.note = []
            sc.jump()
            var length: float = run.miles * sc.metres_per_mile
            var at := 0.0
            while at < length:
                run.prog = at / sc.metres_per_mile
                run.bend.tick(at)
                sc.tick(0.0)
                for p in FarCheck.pieces(run, sc.note.filter(func(n): return -n[2].origin.z > at + 30.0 and -n[2].origin.z < at + 620.0)):
                    var w: Array = worst.get(p.shape, [0, 0, -INF, "", -INF])
                    w[0] += 1
                    if p.float > 0.3: w[1] += 1
                    if p.float > w[2]:
                        w[2] = p.float
                        w[3] = "%s-%s mile %.1f, seen from %.1f" % [r.a, r.b, p.d / sc.metres_per_mile, run.prog]
                    w[4] = maxf(w[4], p.sunk)
                    if FarCheck.lost(p): deep.append("%s %.1f m of %.1f at %s-%s#%d mile %.1f" % [p.shape, p.sunk, p.tall, r.a, r.b, n, p.d / sc.metres_per_mile])
                    worst[p.shape] = w
                var line := FarCheck.skyline(run)
                looked += 1
                if line < -1.8: gaps += 1
                if line < low:
                    low = line
                    low_at = "%s-%s mile %.1f" % [r.a, r.b, run.prog]
                at += every
            run.free()
            await get_tree().process_frame
    var all := [0, 0]
    for k in worst:
        all[0] += worst[k][0]
        all[1] += worst[k][1]
    var order := worst.keys()
    order.sort_custom(func(a, b): return worst[a][2] > worst[b][2])
    for k in order: print("FAR %-14s %5d looked at, %5d with daylight under them, most %.1f m (%s), deepest sunk %.1f m" % [k, worst[k][0], worst[k][1], worst[k][2], worst[k][3], worst[k][4]])
    for w in deep.slice(0, 40): print("FAR in the ground: ", w)
    print("FAR in the ground: %d" % deep.size())
    print("FAR in all %d big pieces looked at, %d (%d%%) with more than 0.3 m of daylight under a corner" % [all[0], all[1], 100 * all[1] / maxi(1, all[0])])
    print("FAR horizon: %d places looked at, in %d (%d%%) the land ends under -1.8 degrees; lowest %.1f degrees at %s" % [looked, gaps, 100 * gaps / maxi(1, looked), low, low_at])
    get_tree().quit()

func _film() -> void:
    var out := String(args.get("out", "/tmp/far"))
    DirAccess.make_dir_recursive_absolute(out)
    for spot in String(args.film).split(","):
        var road := spot.get_slice("@", 0).split(":")
        if not Game.towns.has(road[0]) or not Game.towns.has(road[1]) or not Game.roads.any(func(r): return [r.a, r.b] == [road[0], road[1]] or [r.b, r.a] == [road[0], road[1]]):
            print("FAR there is no road %s" % spot)
            continue
        for v in String(args.get("views", "chase")).split(","):
            var run := _start(road[0], road[1], float(spot.get_slice("@", 1)))
            run.cam_view = maxi(0, int(VIEWS.get(v, 0)))
            if args.has("near"):
                for c in Game.CFG.run.cams: c.near = float(args.near)
            if args.has("fit"):      # --fit=front:4+plate:3  parts on the car
                Game.state.cash = 1e6
                for f in String(args.fit).split("+"):
                    for i in range(1, int(f.get_slice(":", 1)) + 1): Game.buy_part(f.get_slice(":", 0), i)
                run.rig.apply()
            run.scenery.jump()
            run.signs.jump()
            run.ramps.jump()
            if v in ["gunner", "seat"]:
                run._swap_seat()
                run.gun_view = 1 if v == "seat" else 0
            if args.has("aim"): run.aim.x = float(args.aim)
            RenderingServer.render_loop_enabled = false
            for i in range(30): await get_tree().process_frame
            run.prog = float(spot.get_slice("@", 1))
            RenderingServer.render_loop_enabled = true
            for i in range(3): await get_tree().process_frame
            var id := "%s-%s_%s_%s" % [road[0], road[1], spot.get_slice("@", 1), v]
            if args.has("creep"):      # the car creeps on 5 cm a picture: how much does the far country jump from one to the next? (it should hardly move)
                run.process_mode = Node.PROCESS_MODE_DISABLED
                run.hud_ctl.visible = false
                var last: Image = null
                var most := 0
                var sum := 0
                for k in range(330):
                    run.prog += 0.05 / run.scenery.metres_per_mile
                    run.bend.tick(run.prog * run.scenery.metres_per_mile)
                    run.scenery.tick(0.0)
                    await RenderingServer.frame_post_draw
                    var now := get_viewport().get_texture().get_image()
                    now.crop(now.get_width(), now.get_height() / 2)
                    now.convert(Image.FORMAT_L8)
                    if last:
                        var a := last.get_data()
                        var b := now.get_data()
                        var n := 0
                        for i in range(0, a.size(), 3):
                            if absi(a[i] - b[i]) > 10: n += 3
                        sum += n
                        if n > most:
                            most = n
                            last.save_png("%s/%s_jump_a.png" % [out, id])
                            now.save_png("%s/%s_jump_b.png" % [out, id])
                    last = now
                print("FAR %s creep: on average %d pixels change between pictures, at worst %d" % [id, sum / 329, most])
            for f in range(int(args.get("frames", "1"))):
                if args.has("bare"): run.hud_ctl.visible = false
                await RenderingServer.frame_post_draw
                get_viewport().get_texture().get_image().save_png("%s/%s_%03d.png" % [out, id, f])
                if f == 0: print("FAR %s draws=%d tris=%d" % [id, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
                for i in range(int(args.get("step", "1")) - 1): await get_tree().process_frame
            run.free()
            await get_tree().process_frame
    get_tree().quit()
