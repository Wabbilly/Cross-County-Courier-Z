extends Node
# Pictures of the country, one per look and sub-look, always from the same spots and the same cameras, so that before and after can be laid side by side:
#   xvfb-run -s "-screen 0 800x1000x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 --resolution 390x844 res://tools/playtest/looks.tscn -- --out=/tmp/looks
# Writes <out>/<name>_<view>.jpg and prints a line per spot: draw calls and triangles of a calm, empty road there (the car and HUD included).
#   --only=name,name    just these spots        --views=chase,bumper,gunner    (chase is the default)      --spots=A:B@miles,...  other spots
#   --steps=4 --stride=1.5      a row of pictures further down the road (stride in seconds at full speed)        --hour=day|late|early    always at that hour

const SPOTS := {
    "desert": "PHX:TUS@70", "mojave": "BAR:LAS@70", "great_basin": "RNO:EKO@150", "red_rock": "GAL:ABQ@55", "painted": "FLG:GAL@95", "ponderosa": "KNG:FLG@132",
    "rockies": "GJT:DEN@108", "bigsky": "BTE:BIL@100", "plains": "DEN:SLN@300", "badlands": "RAP:FSD@70", "scrub": "MID:ABI@60", "bayou": "HOU:MSY@250", "woods": "BNA:TYS@90",
    "smoky": "TYS:GSO@75", "pines": "ATL:CAE@110", "lowcountry": "JAX:SAV@90", "farm": "DSM:CHI@150", "rust": "TOL:CLE@60", "north": "PWM:BGR@70", "northwest": "PDX:SEA@90", "columbia": "PDX:BOI@130",
    "calcoast": "SAN:LAX@55", "valley": "LAX:SAC@250", "florida": "MIA:JAX@180", "suburbs": "PHL:NYC@45", "city": "PHX:TUS@6",
    "grassland": "FLG:GAL@40", "high_plains": "CHY:CAS@60", "hill_country": "VHN:SAT@300", "dry_lake": "EKO:SLC@140", "high_pass": "GJT:DEN@150", "golden": "LAX:SAC@70", "petro": "HOU:MSY@55", "northwoods": "MSP:DLH@100", "strip": "LAS:CVF@3", "big_city": "CHI:TOL@5", "sunbelt": "LAX:PHX@12"}
const VIEWS := {"chase": 0, "close": 1, "high": 2, "bumper": 3, "driver": 4, "gunner": -1}

var out := "/tmp/looks"
var only := []
var views := ["chase"]
var spots := SPOTS.duplicate()
var steps := 1
var stride := 1.5
var flat := false
var air := ""       # --air=rain:1   this weather everywhere
var plan := false   # --plan  also prints where the rivers, bridges, cuts, ramps and big things of the road are
var cam := ""       # --cam=x,y,z,lx,ly,lz  a fixed camera beside the car

func go(_to: String) -> void: pass

func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
        if a.begins_with("--only="): only = Array(a.trim_prefix("--only=").split(","))
        if a.begins_with("--views="): views = Array(a.trim_prefix("--views=").split(","))
        if a.begins_with("--steps="): steps = int(a.trim_prefix("--steps="))
        if a.begins_with("--stride="): stride = float(a.trim_prefix("--stride="))
        if a == "--flat": flat = true
        if a == "--plan": plan = true
        if a.begins_with("--air="): air = a.trim_prefix("--air=")
        if a.begins_with("--cam="): cam = a.trim_prefix("--cam=")
        if a.begins_with("--hour="): SceneryCfg.DATA.hours = SceneryCfg.DATA.hours.filter(func(h): return h.name == a.trim_prefix("--hour="))
        if a.begins_with("--spots="):
            spots = {}
            for s in a.trim_prefix("--spots=").split(","): spots[s.replace(":", "-").replace("@", "_")] = s
    DirAccess.make_dir_recursive_absolute(out)
    if OS.get_cmdline_user_args().has("--marks"): _marks.call_deferred()
    else: _go.call_deferred()

# --marks  drives to the start of every road in the game, both ways, and lists the landmarks, rivers and bridges that found no room (runs with --headless)
func _marks() -> void:
    var miss := 0
    var all := 0
    for r in Game.roads:
        if r.get("landmarks", []).is_empty(): continue
        for ends in [[r.a, r.b], [r.b, r.a]]:
            Game.new_game(ends[0])
            Game.state.gates = Game.regions.guarded()
            Game.gates_changed()
            Game.pending_run = Game.route(ends[0], ends[1])
            if Game.pending_run.legs.size() != 1: continue
            var run = load("res://tools/playtest/probe_run.gd").new()
            add_child(run)
            var sc: Node = run.scenery
            for m in run.track.landmarks:
                var d: float = float(m.at) * sc.metres_per_mile
                var at := INF
                for q in sc.land.rivers + sc.spots:
                    if q.name == m.name: at = minf(at, absf((float(q.at) if q.has("at") else float(q.d)) - d))
                for q in sc.land.raised:
                    if q.name == m.name: at = absf((float(q.from) + float(q.to)) / 2.0 - d)
                all += 1
                if at <= 360.0: continue
                miss += 1
                print("LOOK %s-%s %s at %d of %d: %s" % [ends[0], ends[1], m.name, int(m.at), int(run.miles), "no room" if at == INF else "%d m off" % int(at)])
            run.free()
            await get_tree().process_frame
    print("LOOK %d landmarks looked up, %d not where they should be" % [all, miss])
    get_tree().quit()

func _go() -> void:
    for id in spots:
        if not only.is_empty() and not only.has(id): continue
        var road: PackedStringArray = String(spots[id]).get_slice("@", 0).split(":")
        seed(7)
        Game.new_game(road[0])
        Game.state.gates = Game.regions.guarded()      # (every boss beaten: the pictures may go anywhere)
        Game.gates_changed()
        Game.state.gas = Game.tank_gal()
        Game.state.at = road[0]
        Game.pending_run = Game.route(road[0], road[1])
        var t0 := Time.get_ticks_msec()
        var run = load("res://tools/playtest/probe_run.gd").new()
        add_child(run)
        var loaded := Time.get_ticks_msec() - t0
        run.calm = true
        run.race.at_miles = -1.0
        run.roadblock.at_miles = -1.0
        run.packs.at_miles = -1.0
        run.raiders.plan.clear()
        run.hazards.clear()
        for k in run.pickups.timers: run.pickups.timers[k] = 1e9
        run.speed = Game.top_speed()
        run.prog = float(String(spots[id]).get_slice("@", 1))
        if flat: run.bend.flat = true
        if cam != "": run.test_cam = cam.split_floats(",")
        run.scenery.jump()
        run.signs.jump()
        run.ramps.jump()
        if air != "":
            for l in run.scenery.weather.has: run.scenery.weather.has[l] = {air.get_slice(":", 0): float(air.get_slice(":", 1))}
        if plan:
            var mpm: float = run.scenery.metres_per_mile
            var mile := func(d): return snappedf(float(d) / mpm, 0.1)
            print("LOOK %s plan, %.1f m to the mile. Rivers %s, on legs %s, overpasses %s, cuts and banks %s, ramps %s, big things %s" % [id, mpm, run.scenery.land.rivers.map(func(r): return [r.name, mile.call(r.at), r.over]), run.scenery.land.raised.map(func(r): return [r.name, mile.call(r.from), mile.call(r.to)]),
                run.scenery.land.over.map(func(r): return mile.call(r.at)), run.scenery.land.walls.map(func(r): return [mile.call(r.from), mile.call(r.to), snappedf(r.high, 0.1), r.side]), run.ramps.list.map(func(r): return [mile.call(r.from), mile.call(r.to)]), run.scenery.spots.map(func(q): return [q.shape, mile.call(q.d)])])
        for v in views:
            run.cam_view = maxi(0, int(VIEWS[v]))
            if v == "gunner" and run.mode == "drive": run._swap_seat()
            RenderingServer.render_loop_enabled = false      # (nobody sees these forty, and they cost most of the time)
            for i in range(36): await get_tree().process_frame
            RenderingServer.render_loop_enabled = true
            for i in range(4): await get_tree().process_frame
            for s in range(steps):
                if s > 0:
                    RenderingServer.render_loop_enabled = false
                    for i in range(int(stride * 30.0)): await get_tree().process_frame
                    RenderingServer.render_loop_enabled = true
                    await get_tree().process_frame
                await RenderingServer.frame_post_draw
                var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
                var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
                get_viewport().get_texture().get_image().save_jpg("%s/%s_%s%s.jpg" % [out, id, v, "" if steps == 1 else "_%02d" % s], 0.88)
                print("LOOK %s %s look=%s mile=%.0f draws=%d tris=%d load=%dms %s" % [id, v, run.scenery.look_now(), run.prog, calls, tris, loaded, str(run.scenery.stats())])
        run.queue_free()
        await get_tree().process_frame
        await get_tree().process_frame
    get_tree().quit()
