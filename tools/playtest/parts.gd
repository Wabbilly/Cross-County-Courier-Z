extends Node
# Pictures of the car's parts in a run, one per state and camera, all from one start, so before and after can be laid side by side:
#   xvfb-run -a -s "-screen 0 800x1000x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 --resolution 390x844 res://tools/playtest/parts.tscn -- --out=/tmp/parts --sets=win,roof
# Writes <out>/<state>_<view>.png and prints draw calls and triangles of each.
#   --sets=     which of SETS below (default: all)      --only=win:3,engine:4+roof:2   your own states instead, "+" joins parts
#   --views=    driver (default), chase, close, high, bumper, gunner, or cam=x;y;z;lx;ly;lz for a fixed camera beside the car
#   --behind=   bike:25,rammer:40,...   what is on the road behind, and how far behind the bumper, held there: for the mirror. One picture each
#   --aside=4.7  whatever is "behind" stands that far out to the gun side instead of in line (with technical:-3.5 it is right beside the car, and the gunner swings the gun out)
#   --road=A:B@miles     --late   the sun as low as it gets, for the shadows

const SETS := {
    "stock": ["stock"], "win": ["win:1", "win:2", "win:3", "win:4"], "roof": ["roof:1", "roof:2", "roof:3", "roof:4"], "engine": ["engine:1", "engine:2", "engine:3"],
    "front": ["front:1", "front:2", "front:3", "front:4"], "glass": ["glass.ws:1", "glass.ws:2", "glass.dw:1", "glass.dw:2", "win:3+glass.ws:2", "health:0.6", "health:0.3"],
    "hood": ["dmg.hood:1", "dmg.hood:2", "dmg.hood:1+engine:3"], "extras": ["x.horns", "x.airhorn", "x.skull", "x.spare", "x.flaps", "x.toolbox", "x.locker", "x.sidepipes", "x.straps", "x.ducktail"],
    "nose": ["headgun:1", "headgun:2", "headgun:3", "headgun:4"], "gun": ["gun:0", "gun:1", "gun:2", "gun:3"], "gear": ["gloves:1", "handgun:1+gloves:1"]}
const VIEWS := {"chase": 0, "close": 1, "high": 2, "bumper": 3, "driver": 4, "gunner": -1}

var out := "/tmp/parts"
var sets := []
var states := []
var views := ["driver"]
var behind := []
var road := "FLG:ABQ"
var at := 60.0
var aside := 0.0
var run

func go(_to: String) -> void: pass

func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
        if a.begins_with("--sets="): sets = Array(a.trim_prefix("--sets=").split(","))
        if a.begins_with("--only="): states = Array(a.trim_prefix("--only=").split(","))
        if a.begins_with("--views="): views = Array(a.trim_prefix("--views=").split(","))
        if a.begins_with("--behind="): behind = Array(a.trim_prefix("--behind=").split(","))
        if a.begins_with("--aside="): aside = float(a.trim_prefix("--aside="))
        if a.begins_with("--road="):
            road = a.trim_prefix("--road=").get_slice("@", 0)
            at = float(a.get_slice("@", 1))
    if states.is_empty():
        if not behind.is_empty() and sets.is_empty(): sets = ["stock"]
        for s in (SETS.keys() if sets.is_empty() else sets): states.append_array(SETS[s])
    DirAccess.make_dir_recursive_absolute(out)
    _go.call_deferred()

# Puts the car in one state: "win:3+glass.ws:2" fits the third window guards and smashes the windscreen.
static func dress(state: String) -> void:
    for s in Game.state.fit: Game.state.fit[s] = 0
    Game.state.extras_on = []
    Game.state.dmg = {}
    Game.state.glass = {}
    Game.state.health = Game.max_health()
    for bit in state.split("+", false):
        var what := bit.get_slice(":", 0)
        var n := float(bit.get_slice(":", 1)) if bit.contains(":") else 1.0
        if what == "stock": continue
        if what.begins_with("x."): Game.state.extras_on.append(what.trim_prefix("x."))
        elif what.begins_with("glass."): Game.state.glass[what.trim_prefix("glass.")] = 1.0 if n > 1.0 else (1.0 + float(Game.CFG.damage.crack_at)) * 0.5
        elif what.begins_with("dmg."): Game.state.dmg[what.trim_prefix("dmg.")] = 1.0 if n > 1.0 else 0.6
        elif what == "health": Game.state.health = Game.max_health() * n
        else:
            Game.state.fit[what] = int(n)
            Game.state.health = Game.max_health()

func _go() -> void:
    seed(7)
    var ends := road.split(":")
    Game.new_game(ends[0])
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
    run.prog = at
    run.bend.flat = true
    if OS.get_cmdline_user_args().has("--late"):
        for h in run.scenery.S.hours: if h.name == "late": run.scenery.hour = h
    for s in [run.scenery, run.signs, run.ramps]: s.jump()
    for i in range(20): await get_tree().process_frame
    for state in states:
        dress(state)
        run.rig.apply()
        run.rig.show_damage(null)
        for v in views:
            if v.begins_with("cam="): run.test_cam = v.trim_prefix("cam=").split_floats(";")
            else: run.test_cam = PackedFloat64Array()
            run.cam_view = maxi(0, int(VIEWS.get(v, 0)))
            if (v == "gunner") != (run.mode == "gun"): run._swap_seat()
            if behind.is_empty(): await _take(state, v, 25)
            for b in behind:
                var kind: String = b.get_slice(":", 0)
                var n := int(b.get_slice(":", 2)) if b.count(":") > 1 else 1
                for i in range(0 if kind == "boss" else n): run.raiders._add(kind, {"quiet": true, "x": run.car_x + (i - (n - 1) / 2.0) * 2.4, "z": 2.9}) if not kind.begins_with("bike") else null
                if kind == "boss":      # (in the game he is never behind the car; here he is, to see what he would look like)
                    var rig := EnemyRig.make("boss")
                    run.add_child(rig)
                    rig.face(true)
                    rig.position = Vector3(run.car_x, 0.0, float(b.get_slice(":", 1)) + 11.5)
                    await _take(state, v + "_" + b.replace(":", "_"), 14)
                    rig.free()
                    continue
                if kind.begins_with("bike"): run.raiders.spawn_pack(n, {"quiet": true, "kinds": range(n).map(func(_i): return kind)})
                await _take(state, v + "_" + b.replace(":", "_"), 14 if aside == 0.0 else 60, float(b.get_slice(":", 1)))
                for r in run.raiders.cars: if is_instance_valid(r.rig): r.rig.queue_free()
                run.raiders.cars.clear()
                run.raiders.event.clear()
                run.raiders.packs.clear()
                run.zs.clear()
    get_tree().quit()

# Lets "frames" go by (only the last few are drawn), holding what is behind at its distance, and takes the picture.
func _take(state: String, v: String, frames: int, hold := -1.0) -> void:
    for i in range(frames):
        RenderingServer.render_loop_enabled = i > frames - 5
        if hold >= 0.0 or aside != 0.0:
            var n: int = run.raiders.cars.size()
            for k in range(n):
                var r = run.raiders.cars[k]
                r.z = hold + 2.9 + k * 3.0
                r.x = run.car_x + (k - (n - 1) / 2.0) * 2.2 + aside
                r.rig.face(true)
                r.node.visible = true
        Game.state.health = maxf(float(Game.state.health), 5.0)
        await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var mirror := [0, 0]
    if run.cams.on == "cabin" and run.cams.cabin.get("eye_in"):
        for k in range(2): mirror[k] = RenderingServer.viewport_get_render_info(run.cams.cabin.eye_in.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, [RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME][k])
    if mirror[0] > 0: print("PART the mirror draws %d calls, %d triangles" % mirror)
    var cost := [0, 0]      # of two frames, the dearer one: the driver's mirror is only drawn every second frame
    var shot := get_viewport().get_texture().get_image()
    for i in range(2):
        if RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME) > cost[0]: cost = [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
        await get_tree().process_frame
        await RenderingServer.frame_post_draw
    print("PART %s %s: %d draw calls, %d triangles" % ([state, v] + cost))
    shot.save_png("%s/%s_%s.png" % [out, state.replace(":", "").replace("+", "-"), v if not v.begins_with("cam=") else "cam%d" % views.find(v)])
