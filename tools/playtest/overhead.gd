extends Node
# Drives under every kind of sign that hangs over the road, with each outside camera and each trailer, and measures how much of the picture one flat thing fills
# as the camera passes (a sign the camera goes through fills all of it):
#   XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 800x1000x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 --resolution 390x844 \
#       res://tools/playtest/overhead.tscn -- --out=/tmp/over [--cams=0,1,2] [--tow=,Flatbed,Box,Tanker] [--signs=advance,welcome,guide,exit,mileage] [--step=3]
# Writes <out>/<cam>_<trailer>_<sign>_<metres to the sign>.png

var out := "/tmp/over"
var cams := [0, 1, 2]
var tows := ["", "Flatbed", "Box", "Tanker"]
var kinds := ["advance", "welcome", "guide", "exit", "mileage"]
var step := 3.0
var road := "SFO:SAC"
var run

func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        var v := a.get_slice("=", 1)
        if a.begins_with("--out="): out = v
        if a.begins_with("--cams="): cams = Array(v.split(",")).map(func(x): return int(x))
        if a.begins_with("--tow="): tows = Array(v.split(","))
        if a.begins_with("--signs="): kinds = Array(v.split(","))
        if a.begins_with("--step="): step = float(v)
        if a.begins_with("--road="): road = v
    DirAccess.make_dir_recursive_absolute(out)
    _go.call_deferred()

func _go() -> void:
    for tow in tows:
        seed(4)
        Game.new_game(road.get_slice(":", 0))
        if tow != "":
            for i in range(300):
                Game.refresh_board()
                var fit: Array = Game.board_for("trailer").filter(func(j): return j.trailer == tow)
                if not fit.is_empty() and Game.take_job(int(fit[0].id)): break
            if Game.slot_job("trailer") == null: print("OVER no %s to tow here" % tow)
        var ends := road.split(":")
        Game.state.gas = Game.tank_gal()
        Game.pending_run = Game.route(ends[0], ends[1])
        run = load("res://tools/playtest/probe_run.gd").new()
        add_child(run)
        run.calm = true
        run.race.at_miles = -1.0
        run.roadblock.at_miles = -1.0
        run.packs.at_miles = -1.0
        run.raiders.plan.clear()
        run.hazards.clear()
        for k in run.pickups.timers: run.pickups.timers[k] = 1e9
        run.speed = Game.top_speed()
        for c in cams:
            for kind in kinds: await _pass(c, tow, kind)
        run.queue_free()
        await _frames(3)
    get_tree().quit()

func _pass(c: int, tow: String, kind: String) -> void:
    var mpm: float = run.signs.metres_per_mile
    var at := -1.0
    for s in run.signs.plan(run.run, run.track):
        if s.kind == kind and at < 0.0 and float(s.at) * mpm > 260.0: at = float(s.at)
    if at < 0.0: return print("OVER no %s sign on this road" % kind)
    run.cam_view = c
    run.prog = at - 150.0 / mpm
    for s in [run.scenery, run.signs, run.ramps]: s.jump()
    var most := 0.0
    var where := 0.0
    var next := 40.0
    RenderingServer.render_loop_enabled = false
    for i in range(900):
        await _frames(1)
        var gap: float = (at - run.prog) * mpm + run.cam.global_position.z      # metres from the camera to the sign
        if gap < -3.0: break
        if gap > next: continue
        next = gap - step
        RenderingServer.render_loop_enabled = true
        await RenderingServer.frame_post_draw
        await RenderingServer.frame_post_draw
        gap = (at - run.prog) * mpm + run.cam.global_position.z
        var img := get_viewport().get_texture().get_image()
        RenderingServer.render_loop_enabled = false
        img.save_png("%s/%d_%s_%s_%02d.png" % [out, c, tow if tow != "" else "none", kind, 50 - int(gap)])
        var share := _flat(img)
        if share > most:
            most = share
            where = gap
    print("OVER camera %d at %.1f m, %s, %s: at most %.0f%% of the picture is one flat colour, %.0f m before it" % [c, run.cam.global_position.y, tow if tow != "" else "no trailer", kind, most * 100.0, where])

# The share of the picture (above the wheel) in the commonest colour.
func _flat(img: Image) -> float:
    var n := {}
    var all := 0
    for y in range(110, 560, 6):
        for x in range(4, img.get_width(), 6):
            var p := img.get_pixel(x, y)
            var key := Vector3i(int(p.r * 12), int(p.g * 12), int(p.b * 12))
            n[key] = int(n.get(key, 0)) + 1
            all += 1
    return float(n.values().max()) / all

func _frames(n: int) -> void:
    for i in range(n): await get_tree().process_frame
