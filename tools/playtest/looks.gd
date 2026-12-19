extends Node
# Pictures of the country, one per look and sub-look, always from the same spots and the same cameras, so that before and after can be laid side by side:
#   xvfb-run -s "-screen 0 800x1000x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 --resolution 390x844 res://tools/playtest/looks.tscn -- --out=/tmp/looks
# Writes <out>/<name>_<view>.jpg and prints a line per spot: draw calls and triangles of a calm, empty road there (the car and HUD included).
#   --only=name,name    just these spots        --views=chase,bumper,gunner    (chase is the default)      --spots=A:B@miles,...  other spots
#   --steps=4 --stride=1.5      a row of pictures further down the road (stride in seconds at full speed)

const SPOTS := {
    "desert": "PHX:TUS@70", "mojave": "BAR:LAS@70", "great_basin": "RNO:EKO@150", "red_rock": "GAL:ABQ@55", "painted": "FLG:GAL@95", "ponderosa": "KNG:FLG@132",
    "rockies": "GJT:DEN@130", "bigsky": "BTE:BIL@100", "plains": "DEN:SLN@300", "badlands": "RAP:FSD@70", "scrub": "MID:ABI@60", "bayou": "HOU:MSY@250", "woods": "BNA:TYS@90",
    "smoky": "TYS:GSO@75", "pines": "ATL:CAE@110", "lowcountry": "JAX:SAV@90", "farm": "DSM:CHI@150", "rust": "TOL:CLE@60", "north": "PWM:BGR@70", "northwest": "PDX:SEA@90", "columbia": "PDX:BOI@130",
    "calcoast": "SAN:LAX@55", "valley": "LAX:SAC@250", "florida": "MIA:JAX@180", "suburbs": "PHL:NYC@45", "city": "PHX:TUS@6"}
const VIEWS := {"chase": 0, "close": 1, "high": 2, "bumper": 3, "driver": 4, "gunner": -1}

var out := "/tmp/looks"
var only := []
var views := ["chase"]
var spots := SPOTS.duplicate()
var steps := 1
var stride := 1.5
var flat := false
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
        if a.begins_with("--cam="): cam = a.trim_prefix("--cam=")
        if a.begins_with("--spots="):
            spots = {}
            for s in a.trim_prefix("--spots=").split(","): spots[s.replace(":", "-").replace("@", "_")] = s
    DirAccess.make_dir_recursive_absolute(out)
    _go.call_deferred()

func _go() -> void:
    for id in spots:
        if not only.is_empty() and not only.has(id): continue
        var road: PackedStringArray = String(spots[id]).get_slice("@", 0).split(":")
        seed(7)
        Game.new_game(road[0])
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
        run.raiders.plan.clear()
        for k in run.pickups.timers: run.pickups.timers[k] = 1e9
        run.speed = Game.top_speed()
        run.prog = float(String(spots[id]).get_slice("@", 1))
        if flat: run.bend.flat = true
        if cam != "": run.test_cam = cam.split_floats(",")
        run.scenery.jump()
        run.signs.jump()
        run.ramps.jump()
        for v in views:
            run.cam_view = maxi(0, int(VIEWS[v]))
            if v == "gunner" and run.mode == "drive": run._swap_seat()
            for i in range(40): await get_tree().process_frame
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
