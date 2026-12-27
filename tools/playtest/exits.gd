extends Node
# Pictures of one exit on the way up to it, always from the same distances and cameras, so that before and after can be laid side by side:
#   xvfb-run -s "-screen 0 800x1000x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 --resolution 390x844 res://tools/playtest/exits.tscn -- --out=/tmp/exits
# Writes <out>/<trip>_<exit>_<metres>_<view>.jpg and prints draw calls and triangles of a calm road there.
#   --exits=FLG:ABQ@Winslow,...   trip @ the exit's name, or a depot's town code ("turn" = the last exit before a boss)
#   --at=290,150,60,20            metres before the ramp leaves the road     --views=chase,close,high,bumper,driver,gunner
#   --kinds=all  (or rubble,wrecks)  each blockade of the set in turn at that exit
#   --dump=file.json   the same for the Dev Tool's scenery page (tools/scenery_pipeline/pack_exits.py), with --headless
#   --list   every closed exit and what stands there
#   --x=1.85  --air=rain:1  --flat  --cam=x,y,z,lx,ly,lz  --tag=before

const VIEWS := {"chase": 0, "close": 1, "high": 2, "bumper": 3, "driver": 4, "gunner": -1}
var opt := {"out": "/tmp/exits", "exits": "FLG:ABQ@Winslow", "at": "290,150,60,20", "views": "chase", "x": "1.85", "air": "", "cam": "", "tag": "", "kinds": "", "dump": ""}
var flat := false

func go(_to: String) -> void: pass

func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        for k in opt:
            if a.begins_with("--%s=" % k): opt[k] = a.trim_prefix("--%s=" % k)
        if a == "--flat": flat = true
    if OS.get_cmdline_user_args().has("--list"):      # every closed exit of the country and what stands there (runs with --headless)
        var t0 := Time.get_ticks_usec()
        var all := RunBlocks.picks()
        print("EXITS picked in %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
        for k in all:
            var road: Dictionary = Game.roads[int(k.get_slice(":", 0))]
            print("EXITS %s:%s@%s|%s|%s|%s|%s|%d" % [road.a, road.b, road.exits[int(k.get_slice(":", 1))].name, all[k].kind, all[k].says, all[k].sign, all[k].look, all[k].tier])
        get_tree().quit()
        return
    if opt.dump != "":
        _dump.call_deferred(String(opt.dump))
        return
    DirAccess.make_dir_recursive_absolute(opt.out)
    _go.call_deferred()

# Every ramp nobody can use, road by road from its "a" end: where it is, its real number and name, and what stands there.
func _dump(file: String) -> void:
    Game.new_game("LAS")
    Game.pending_run = Game.route("LAS", "LAX")
    var run = load("res://tools/playtest/probe_run.gd").new()
    add_child(run)
    var out := {"stamp": FileAccess.get_file_as_string("res://build.txt").strip_edges(), "set": {}, "roads": {}}
    var B: Dictionary = Game.CFG.blocks
    for id in B.set: out.set[id] = {"name": B.set[id].name, "only": B.set[id].get("only", false), "in": B.set[id].get("in", {}).keys().map(func(l): return Game.CFG.scenery.looks[l].name)}
    for i in range(Game.roads.size()):
        var r: Dictionary = Game.roads[i]
        var trip := {"stops": [r.a, r.b], "to": r.b, "miles": float(r.miles), "legs": [{"to": r.b, "hwy": r.hwy, "miles": float(r.miles), "road": i}]}
        run.ramps.mpm = Game.trip_mpm(trip)
        var list := []
        for x in run.ramps.plan(trip, Game.trip_track(trip)):
            if x.kind != "off" or RunBlocks.open(x): continue
            var p := RunBlocks.mark(x)
            list.append({"d": snappedf(float(x.at), 0.1), "name": x.name, "num": x.num, "kind": p.kind, "says": p.says, "sign": p.sign, "tint": p.tint.to_html(false), "tier": p.tier})
        out.roads["%s-%s" % [r.a, r.b]] = list
    FileAccess.open(file, FileAccess.WRITE).store_string(JSON.stringify(out))
    print("EXITS wrote %s" % file)
    get_tree().quit()

func _go() -> void:
    for s in String(opt.exits).split(","):
        var road: PackedStringArray = s.get_slice("@", 0).split(":")
        var what: String = s.get_slice("@", 1)
        seed(7)
        Game.new_game(road[0] if what != "turn" else "FLG")
        Game.state.gates = Game.regions.guarded()      # every road open
        Game.gates_changed()
        Game.state.gas = Game.tank_gal()
        if what != "turn": Game.state.at = road[0]
        if what == "turn":
            Game.state.stats.miles = 2000.0
            Game.pending_run = BossBot.stage(road[0])
        else: Game.pending_run = Game.route(road[0], road[1])
        var run = load("res://tools/playtest/probe_run.gd").new()
        add_child(run)
        run.calm = true
        run.race.at_miles = -1.0
        run.roadblock.at_miles = -1.0
        run.packs.at_miles = -1.0
        run.raiders.plan.clear()
        run.hazards.clear()
        for k in run.pickups.timers: run.pickups.timers[k] = 1e9
        if flat: run.bend.flat = true
        var r := {}
        for x in run.ramps.list:
            if x.kind == "off" and (String(x.name) == what or String(x.town) == what or (what == "turn" and String(x.name) == RunBoss.EXIT)): r = x
        if r.is_empty():
            print("EXITS no ramp for %s; there are %s" % [s, str(run.ramps.list.filter(func(q): return q.kind == "off").map(func(q): return q.name))])
            run.queue_free()
            continue
        for kind in (RunBlocks.index().keys() if opt.kinds == "all" else Array(String(opt.kinds).split(","))):
          if kind != "": RunBlocks.mark(r).kind = kind
          if kind != "": RunBlocks.mark(r).tint = RunBlocks._tint(Game.CFG.blocks.set[kind].get("tint", "ffffff"), RunBlocks.mark(r).look, RandomNumberGenerator.new())
          for d in String(opt.at).split(","):
            for v in String(opt.views).split(","):
                run.cam_view = maxi(0, int(VIEWS[v]))
                if (v == "gunner") != (run.mode == "gun"): run._swap_seat()
                if opt.cam != "": run.test_cam = String(opt.cam).split_floats(",")
                var mile: float = (float(r.at) - float(d)) / float(run.ramps.mpm)
                run.prog = mile
                for q in [run.scenery, run.signs, run.ramps, run.depots, run.exits]: q.jump()
                if opt.air != "":
                    for l in run.scenery.weather.has: run.scenery.weather.has[l] = {String(opt.air).get_slice(":", 0): float(String(opt.air).get_slice(":", 1))}
                for i in range(45):
                    run.prog = mile
                    run.speed = Game.top_speed() * 0.9
                    run.car_x = float(opt.x)
                    run.car_tx = float(opt.x)
                    RenderingServer.render_loop_enabled = i > 41
                    await get_tree().process_frame
                await RenderingServer.frame_post_draw
                var file := "%s/%s%s%s_%s_%s_%s.jpg" % [opt.out, opt.tag + "_" if opt.tag != "" else "", kind + "_" if kind != "" else "", "-".join(road), what.replace(" ", ""), d, v]
                get_viewport().get_texture().get_image().save_jpg(file, 0.9)
                print("EXITS %s %s %s m %s x=%.2f draws=%d tris=%d rise=%.1f look=%s" % [s, kind, d, v, run.car_x, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), float(r.rise), run.scenery.look_now()])
        run.queue_free()
        for i in range(3): await get_tree().process_frame
    get_tree().quit()
