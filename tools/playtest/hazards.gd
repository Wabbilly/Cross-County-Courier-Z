extends Node
# Pictures of everything that can lie in the road (note N56), as the player sees it from behind the car: one of each kind, or several.
#   xvfb-run -a -s "-screen 0 800x1300x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 --resolution 585x1266 res://tools/playtest/hazards.tscn -- --out=/tmp/hz
# --kinds=pile,heli  only these. --dice=3  so many of each. --off=30  metres ahead. --fuel  with fuel in front. --road=FLG:ABQ --at=180. --view=1  the camera. --spread  look at it from the side of the road
var out := "/tmp/hz"
var kinds: Array = []
var dice := 1
var off := 30.0
var fuel := false
var road := "FLG:ABQ"
var at := 180.0
var view := 0
var spread := false
var cam := [-15.0, 7.0, 15.0, 0.0, 0.5, -3.0]      # --cam=x,y,z,x,y,z  from where and at what --spread looks, from the wreck's near edge

func go(_to: String) -> void: pass

func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
        if a.begins_with("--kinds="): kinds = Array(a.trim_prefix("--kinds=").split(","))
        if a.begins_with("--dice="): dice = int(a.trim_prefix("--dice="))
        if a.begins_with("--off="): off = float(a.trim_prefix("--off="))
        if a == "--fuel": fuel = true
        if a == "--spread": spread = true
        if a.begins_with("--cam="): cam = Array(a.trim_prefix("--cam=").split(",")).map(func(q): return float(q))
        if a.begins_with("--road="): road = a.trim_prefix("--road=")
        if a.begins_with("--at="): at = float(a.trim_prefix("--at="))
        if a.begins_with("--view="): view = int(a.trim_prefix("--view="))
    if kinds.is_empty(): kinds = Game.CFG.hazards.kinds.keys() + Game.CFG.hazards.bits.keys()
    DirAccess.make_dir_recursive_absolute(out)
    _go.call_deferred()

func _go() -> void:
    seed(7)
    Game.new_game("FLG")
    Game.state.settings.hints = false
    var ends := road.split(":")
    Game.state.at = ends[0]
    Game.state.gates = Game.regions.guarded()      # (every road open)
    Game.gates_changed()
    Game.pending_run = Game.route(ends[0], ends[1])
    var run = load("res://tools/playtest/probe_run.gd").new()
    add_child(run)
    run.calm = true
    run.cam_view = view
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    for k in run.pickups.timers: run.pickups.timers[k] = 1e9
    run.speed = Game.top_speed()
    run.prog = at
    run.scenery.jump()
    run.signs.jump()
    if spread:      # (--resolution 960x720 for the Dev Tool)
        run.test_cam = PackedFloat64Array([cam[0], cam[1], cam[2] - off, cam[3], cam[4], cam[5] - off])
        run.hud_ctl.visible = false
    RenderingServer.render_loop_enabled = false      # (only the pictures are drawn; needs --fixed-fps)
    for i in range(20): await get_tree().process_frame
    for kind in kinds:
        var big: bool = Game.CFG.hazards.kinds.has(kind)
        for d in range(dice):
            run.hazards.clear()
            var n: int = int(Game.CFG.hazards.kinds[kind].lanes) if big else 1
            var a: int = ([1, 0, 2] if n < 3 else [0, 1, 0])[d % 3]
            var opts := {"row": range(a, a + n) if big else [1], "crowd": false}
            if fuel: opts.barrel = true
            var g: Dictionary = run.hazards.put({"d": 0.0, "big": big, "kind": kind, "seed": 7919 * (d + 1) + 13, "look": run.scenery.look_now()}, -off, opts)
            var free: Array = g.open.filter(func(l): return l != 0) if big else [2]
            run.car_x = run.LANES[free[0] if not free.is_empty() else g.open[0]]
            run.car_tx = run.car_x
            run.car_vx = 0.0
            run.speed = 0.0001      # the road stands still
            for i in range(26):
                run.speed = 0.0001
                await get_tree().process_frame
            RenderingServer.render_loop_enabled = true
            for i in range(3): await get_tree().process_frame
            await RenderingServer.frame_post_draw
            get_viewport().get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [out, kind, d], 0.9)
            RenderingServer.render_loop_enabled = false
    get_tree().quit()
