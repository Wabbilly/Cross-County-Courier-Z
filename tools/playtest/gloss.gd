extends Node
# The same car from the same spots in every finish (note N54, CFG.finishes).
#   --out=/tmp/gloss --looks=matte,gloss,high --shots=hero,paint,chase,side --paint=0 --state=new
#   --road=FLG:GAL@95 or --place=desert,snow,rain,city,swamp      where the road shots are taken     --air=rain:1      this weather there
#   --cost=5: no pictures, but what a frame costs with each finish, five times round (the same frozen moment, drawn again and again), and how much of the screen is paint
const PARTS := {"front": 2, "plate": 1, "win": 2, "roof": 2, "engine": 3, "gun": 2, "wheels": 1}      # what the car on the website wears
var main: Node
var out := "/tmp/gloss"
var looks := ["matte", "gloss", "high"]
var shots := ["hero"]
var paints := [0]
var states := ["new"]
var road := "FLG:GAL@95"
const PLACES := {"desert": "PHX:TUS@70", "snow": "GJT:DEN@150", "rain": "PDX:SEA@90", "city": "PHX:TUS@6", "swamp": "HOU:MSY@250", "red": "FLG:GAL@95"}
var places := []
var air := ""
var parts := {}
var stance := 0      # as on the website
var wait := 40       # frames driven before the picture
var cost := 0

func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        var v := a.get_slice("=", 1)
        if a.begins_with("--out="): out = v
        if a.begins_with("--looks="): looks = Array(v.split(","))
        if a.begins_with("--shots="): shots = Array(v.split(","))
        if a.begins_with("--paint="): paints = Array(v.split(",")).map(func(q): return int(q))
        if a.begins_with("--state="): states = Array(v.split(","))
        if a.begins_with("--road="): road = v
        if a.begins_with("--place="): places = Array(v.split(","))
        if a.begins_with("--air="): air = v
        if a.begins_with("--stance="): stance = int(v)
        if a.begins_with("--wait="): wait = int(v)
        if a.begins_with("--cost="): cost = int(v)
        if a.begins_with("--fit="):
            for b in v.split("+"): parts[b.get_slice(":", 0)] = int(b.get_slice(":", 1))
    DirAccess.make_dir_recursive_absolute(out)
    main = load("res://scripts/main.gd").new()
    add_child(main)
    _go.call_deferred()

func _car(paint: int, state: String) -> void:
    seed(108)
    Game.new_game("ABQ")
    Game.state.gates = Game.regions.guarded()
    Game.gates_changed()
    Game.state.cash = 2000.0
    for id in PARTS.merged(parts, true):
        var n: int = PARTS.merged(parts, true)[id]
        Game.state.owned[id] = range(n + 1)
        Game.state.fit[id] = n
    Game.state.paint = paint
    Game.state.stance = stance
    Game.state.paints = range(Game.CFG.paints.size())
    Game.state.health = Game.max_health()
    if state == "bad":
        Game.state.health = Game.max_health() * 0.22
        Game.state.dmg = {"bumpF": 0.7, "hood": 0.6, "fenL": 0.8, "fenR": 0.62, "dFL": 1.0, "dRL": 0.7, "dFR": 0.7, "dRR": 0.6, "qL": 0.6, "qR": 1.0, "lid": 1.0, "bumpR": 0.6, "roof": 0.7}
        Game.state.glass = {"ws": 0.7, "dw": 0.7, "gw": 1.0, "rw": 0.6}
        Game.state.holed = true

func _frames(n: int) -> void:
    for i in range(n): await get_tree().process_frame

func _go() -> void:
    for place in (places if not places.is_empty() else [""]):
        if place != "": road = PLACES[place]
        for state in states:
            for paint in paints:
                for s in shots:
                    _car(paint, state)
                    RenderingServer.render_loop_enabled = false
                    if s == "paint" or EYES.has(s): await _garage(s, paint, state)
                    else: await _road(s, paint, state, place)
    get_tree().quit()

const EYES := {      # yaw, pitch, distance, what it looks at: the room as the game draws it, a portrait picture of the car alone
    "site": [2.379, 0.241, 8.8, Vector3(-0.24, 0.58, 0.03), 38.0], "hero": [2.42, 0.3, 7.6, Vector3(0.05, 0.62, -0.15)], "low": [2.05, 0.1, 7.6, Vector3(0.0, 0.7, 0.0)], "top": [2.75, 0.52, 7.4, Vector3(0.0, 0.7, -0.3)], "rear": [0.62, 0.26, 7.8, Vector3(0, 0.7, 0.2)]}

func _garage(s: String, paint: int, state: String) -> void:
    main.go("garage", {"tab": "custom"})
    await _frames(3)
    var home: Node = main.current
    home._pick("paint")
    home._place_camera(1.0)
    if s != "paint":
        home.layer.visible = false
        home.set_process(false)
    await _frames(70 if state == "bad" else 6)
    if s != "paint":
        var c: Camera3D = get_viewport().get_camera_3d()
        var e: Array = EYES[s]
        home.room.aim(c, get_viewport().get_visible_rect(), e[0], e[1], e[2], e[3])
        if e.size() > 4:      # the website's own lens
            c.projection = Camera3D.PROJECTION_PERSPECTIVE
            c.keep_aspect = Camera3D.KEEP_WIDTH
            c.fov = e[4]
    var wear := func(l: String) -> void:
        Game.state.finish = l
        home.rig.apply(home.rig.look.merged({"finish": l}, true))
        for id in ["Crew_Driver", "Crew_Gunner", "Crew_Driver_Arms", "Crew_Gunner_Arms"]: if home.rig.part(id): home.rig.part(id).visible = false      # (as the garage has them)
    if cost > 0:
        await _cost(s, home.rig, wear)
        return
    for l in looks:
        wear.call(l)
        await _take("%s_%s_p%d_%s" % [s, l, paint, state])

func _road(s: String, paint: int, state: String, place := "") -> void:
    var ends: PackedStringArray = road.get_slice("@", 0).split(":")
    Game.state.at = ends[0]
    Game.state.gas = Game.tank_gal()
    Game.state.ammo = Game.ammo_max()
    Game.pending_run = Game.route(ends[0], ends[1])
    main.go("run")
    var run: Node = main.current
    run.calm = s != "fight"
    for x in [run.race, run.roadblock, run.packs]: x.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    for k in run.pickups.timers: run.pickups.timers[k] = 1e9
    run.speed = Game.top_speed()
    run.prog = float(road.get_slice("@", 1))
    var falls := air if air != "" else ("rain:1" if place == "rain" else ("snow:1" if place == "snow" else ""))
    if falls != "": for l in run.scenery.weather.has: run.scenery.weather.has[l] = {falls.get_slice(":", 0): float(falls.get_slice(":", 1))}
    for part in [run.scenery, run.signs, run.ramps, run.depots, run.exits]: part.jump()
    if s == "fight":      # a full road, as phone_view.gd makes it
        run.crowd.rng.seed = 7
        run.raiders.force("technical")
        for i in range(14):
            run._spawn(i % 5 == 4, "L" if i % 2 == 0 else "R")
            run.zs[-1].z = -8.0 - 6.0 * i
            run.zs[-1].k = 0.2 + 0.02 * i
        for i in range(3):
            run._spawn(false, "F", 0.0, 0.0)
            run.zs[-1].x = run.car_x
            run.zs[-1].z = -9.0 - 7.0 * i
    run.cam_view = {"chase": 0, "close": 1, "high": 2, "bumper": 3, "driver": 4}.get(s, 0)
    if s in ["gunner", "gunner2"]: run._swap_seat()
    if s == "gunner2": run.gunview.next()
    await _frames(wait)
    run.prog = float(road.get_slice("@", 1))
    run.hud_ctl.visible = s == "hud" or (cost > 0 and s != "fill")
    if s == "fill":      # nothing but paint: the lid from right above it, the most a finish can cost
        run.takeover = func(c: Camera3D, _k: float):
            c.cull_mask = CarRig.SEEN[""]
            c.near = 0.1
            c.keep_aspect = Camera3D.KEEP_WIDTH
            c.fov = 40.0
            c.position = Vector3(run.car_x, 1.95, 2.05)
            c.look_at(Vector3(run.car_x, 0.0, 2.05), Vector3.RIGHT)
    if s in ["side", "front"]:
        run.takeover = func(c: Camera3D, _k: float):
            run.rig.nose_seen = true
            c.cull_mask = CarRig.SEEN[""]
            c.near = 0.1
            c.keep_aspect = Camera3D.KEEP_WIDTH
            c.fov = 46.0
            c.position = Vector3(run.car_x + (8.3 if s == "side" else 4.4), 1.55, -0.15 if s == "side" else -6.6)
            c.look_at(Vector3(run.car_x, 0.95, -0.15 if s == "side" else 0.0))
    await _frames(3)
    get_tree().paused = true
    var wear := func(l: String) -> void:
        run.rig.look.finish = l
        CarPaint.wear(run.rig)
        CarPaint.follow(run)
    if cost > 0:
        if s == "chase":
            wear.call(looks[-1])
            var t := Time.get_ticks_usec()
            for k in range(1000): CarPaint.follow(run)
            var idle := (Time.get_ticks_usec() - t) / 1000.0
            t = Time.get_ticks_usec()
            for k in range(200):
                run.rig.country = []
                CarPaint.follow(run)
            var new := (Time.get_ticks_usec() - t) / 200.0
            t = Time.get_ticks_usec()
            for k in range(200): CarPaint.wear(run.rig)
            print("GLOSS microseconds: every frame %.1f, when the sky changes %.0f, after a hit %.0f" % [idle, new, (Time.get_ticks_usec() - t) / 200.0])
        await _cost(s, run.rig, wear)
    else:
        for l in looks:
            wear.call(l)
            await _take(("" if place == "" else place + "_") + "%s_%s_p%d_%s" % [s, l, paint, state])
    get_tree().paused = false
    run.takeover = Callable()

func _take(id: String) -> void:
    RenderingServer.render_loop_enabled = true
    await _frames(2)
    await RenderingServer.frame_post_draw
    var img := get_viewport().get_texture().get_image()
    img.convert(Image.FORMAT_RGB8)
    img.save_png("%s/%s.png" % [out, id])
    print("GLOSS %s draws=%d tris=%d" % [id, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
    RenderingServer.render_loop_enabled = false

# One frozen moment drawn over and over in every finish, turn about, so that a slow spell of this computer hits all of them.
func _cost(s: String, rig: CarRig, wear: Callable) -> void:
    RenderingServer.render_loop_enabled = false
    var times := {}
    var nums := {}
    for k in range(cost):
        for l in looks:
            wear.call(l)
            await _frames(2)
            for i in range(3): RenderingServer.force_draw(false)      # (the first frames after a change draw the lamps' shadows anew)
            get_viewport().get_texture().get_image()
            var t := Time.get_ticks_usec()
            for i in range(6): RenderingServer.force_draw(false)
            get_viewport().get_texture().get_image()
            times.get_or_add(l, []).append((Time.get_ticks_usec() - t) / 6000.0)
            nums[l] = [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
    # how much of the screen is paint
    wear.call(looks[-1])
    var flat := StandardMaterial3D.new()
    flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    flat.albedo_color = Color(1, 0, 1)
    flat.cull_mode = BaseMaterial3D.CULL_DISABLED
    flat.disable_fog = true
    for n in rig.model.find_children("*", "MeshInstance3D", true, false):
        for i in range(n.get_surface_override_material_count()):
            if n.get_surface_override_material(i) is ShaderMaterial: n.set_surface_override_material(i, flat)
    await _frames(2)
    for i in range(2): RenderingServer.force_draw(false)
    var img := get_viewport().get_texture().get_image()
    var hit := 0
    for y in range(0, img.get_height(), 4):
        for x in range(0, img.get_width(), 4):
            var c := img.get_pixel(x, y)
            if c.r > 0.75 and c.b > 0.75 and c.g < 0.35: hit += 1
    img.convert(Image.FORMAT_RGB8)
    img.save_png("%s/paint_%s.png" % [out, s])
    print("GLOSS cost %s: paint is %.1f%% of the screen" % [s, 100.0 * hit * 16.0 / (img.get_width() * img.get_height())])
    for l in looks:
        var a: Array = times[l]
        a.sort()
        print("GLOSS cost %s %s: draws %d tris %d, %.1f ms a frame here (%.1f to %.1f)" % [s, l, nums[l][0], nums[l][1], a[a.size() / 2], a[0], a[-1]])
