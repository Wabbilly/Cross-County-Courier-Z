extends Node
# Pictures of every trailer with every load in one frozen moment of a run, from the game's own cameras and from close by, with what each costs to draw:
#   XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 1200x1900x24" godot --path . --rendering-driver opengl3 --fixed-fps 60 --resolution 585x1266 res://tools/playtest/trailers.tscn -- --out=/tmp/t
# Writes <out>/<load>_<view>.jpg.
#   --loads=Lumber,Diesel     some of them (all of them without it). "Salvaged cars:2" is the second of the three cars
#   --views=chase,close,high,shoulder,seat     the run's cameras (shoulder and seat look back from the gun), or from close by: back, right, left, nose, top, low
#   --cond=100     how whole the load is      --road=FLG:ABQ --at=0.3     where      --hud     with the dash      --hang     three zombies hold on to it
#   --holes     paints everything you could look into from behind bright pink and says how much of the trailer's picture it is: a face seen from behind is not drawn, so there you see
#               the road through the trailer. It has to be nothing. (The trip test asks the models themselves: --only=fight_trailers)

const FROM := {"back": [2.6, 2.5, 14.6, 0.0, 1.1, 7.0], "right": [6.4, 1.9, 9.6, 0.0, 1.0, 6.6], "left": [-6.4, 1.9, 9.6, 0.0, 1.0, 6.6], "nose": [4.6, 2.2, 1.6, 0.0, 1.0, 6.2], "top": [1.6, 8.2, 11.6, 0.0, 0.9, 6.9], "low": [-4.4, 0.35, 12.4, 0.0, 1.0, 7.2],
    "wheels": [3.6, 0.9, 9.4, 0.8, 0.55, 7.6], "tongue": [2.7, 1.5, 3.2, 0.1, 0.6, 4.4], "doors": [0.5, 1.7, 12.9, 0.0, 1.25, 9.2]}
var run
var out := "/tmp/t"
var loads := []
var views := ["chase", "close", "high", "back", "right"]
var road := "FLG:ABQ"
var at := 0.3
var cond := 100.0
var holes := false
var hud := false
var hang := false

func go(_t: String) -> void: pass

func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        var v := a.get_slice("=", 1)
        if a.begins_with("--out="): out = v
        if a.begins_with("--loads="): loads = Array(v.split(","))
        if a.begins_with("--views="): views = Array(v.split(","))
        if a.begins_with("--road="): road = v
        if a.begins_with("--at="): at = float(v)
        if a.begins_with("--cond="): cond = float(v)
        if a == "--holes": holes = true
        if a == "--hud": hud = true
        if a == "--hang": hang = true
    DirAccess.make_dir_recursive_absolute(out)
    _go.call_deferred()

# Every load a trailer can carry: {"name", "trailer", "id"}. The id picks the car on the hauler.
static func all() -> Array:
    var l := []
    for type in Game.CFG.trailers:
        if type == "worn": continue
        var its: Dictionary = Game.CFG.trailers[type]
        for load_name in its.loads: l.append({"name": load_name, "trailer": type, "id": 0})
        if its.loads.is_empty():
            for v in range(1, int(RoadProp.info(its.model).variants) + 1):
                for id in range(64):
                    if RunTrailer.variant_of({"name": "Salvaged cars", "trailer": type, "id": id}) == v:
                        l.append({"name": "Salvaged cars", "trailer": type, "id": id, "v": v})
                        break
    return l

func _job(l: Dictionary) -> Dictionary:
    return {"id": l.id, "name": l.name, "slot": "trailer", "trailer": l.trailer, "person": "", "fragile": false, "from": Game.state.at, "dest": "ABQ", "miles": 325.0, "pay": 300.0, "due": 99.0, "cond": cond}

func _go() -> void:
    seed(7)
    Game.new_game("FLG")
    Game.state.settings.hints = false
    var ends := road.split(":")
    Game.state.at = ends[0]
    var todo := all().filter(func(l): return loads.is_empty() or loads.has(l.name) or loads.has("%s:%d" % [l.name, int(l.get("v", 1))]))
    Game.state.cargo = [_job(todo[0])]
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
    run.prog = run.miles * at
    run.bend.flat = true
    run.scenery.jump()
    run.signs.jump()
    RenderingServer.render_loop_enabled = false      # (only what is kept is drawn. It needs --fixed-fps)
    for i in range(90): await get_tree().process_frame
    run.hud_ctl.visible = hud
    for l in todo:
        run.trailer.queue_free()
        Game.state.cargo = [_job(l)]
        run.trailer = RunTrailer.new()
        run.add_child(run.trailer)
        run.trailer.setup(run)
        if hang and run.trailer_grabs == 0:
            for q in [[false, -1.0, 1.8], [true, 1.0, 3.0], [false, 1.0, 5.2]]:      # big or not, which side, how far behind the ball: they take hold by themselves
                run._spawn(q[0], "L" if q[1] < 0.0 else "R")
                run.zs[-1].z = run.trailer.position.z + q[2]
                run.zs[-1].x = run.trailer.x_at(run.zs[-1].z) + 1.25 * q[1]
        for v in views: await _take("%s%s" % [String(l.name).to_lower().replace(" ", "_"), "_%d" % l.v if l.has("v") else ""], v)
    get_tree().quit()

func _take(what: String, v: String) -> void:
    var gun: bool = v in ["shoulder", "seat"]
    if gun != (run.mode == "gun"): run._swap_seat()
    run.test_cam = PackedFloat64Array(FROM[v]) if FROM.has(v) else PackedFloat64Array()
    run.cam_view = maxi(0, ["chase", "close", "high"].find(v))
    for i in range(50 if gun else 24):
        if gun:
            run.gun_view = 0 if v == "shoulder" else 1
            run.gunview.mix = run.gun_view
            run.aim = Vector2(-1.3, -0.05)
        run.prog = run.miles * at      # it stands still, so that every picture has the same road behind it
        await get_tree().process_frame
    if holes:
        var skin := ShaderMaterial.new()
        skin.shader = Shader.new()      # (a hair further away than it is, so that the back of a sheet drawn on both sides does not count)
        skin.shader.code = """shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
void vertex() { vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0); v.xyz *= 1.0 + 0.006 / length(v.xyz); POSITION = PROJECTION_MATRIX * v; }
void fragment() { ALBEDO = vec3(1.0, 0.0, 1.0); }"""
        run.trailer.body.material_overlay = skin
    RenderingServer.render_loop_enabled = true
    for i in range(3): await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var pic := get_viewport().get_texture().get_image()
    if holes: pic.save_png("%s/%s_%s.png" % [out, what, v])      # (a jpg would wash single points out)
    else: pic.save_jpg("%s/%s_%s.jpg" % [out, what, v], 0.92)
    var line := "TRAILER %s %s: %d draw calls, %d triangles, itself %d" % [what, v, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
        RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), run.trailer.body.mesh.surface_get_array_index_len(0) / 3]
    if holes:
        var seen := 0
        pic.convert(Image.FORMAT_RGB8)
        var d := pic.get_data()
        for i in range(0, d.size(), 3): if d[i] > 200 and d[i + 1] < 90 and d[i + 2] > 200: seen += 1
        line += ", see-through %d points" % seen
    print(line)
    RenderingServer.render_loop_enabled = false
