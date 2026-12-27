extends Node
# The test ride: plays the scenes of phone_cfg.gd by itself, one after another, and writes down how each one ran.
# It drives the real game (scripts/run.gd, garage, map) on a car of its own. The player's game is put aside first and is back when it ends:
# nothing is saved in between (Game.hold_saves).
# kind "ride": every scene, then what costs what. "long": ten minutes of driving, a line a minute, for heat and battery. "fast": a few scenes in an app that was
# started with 120 pictures a second allowed (scripts/frame_rate.gd). "ground": a few places as they were drawn before the ground reached the phone, and now (N50).
# After every scene it takes a picture and measures how much of it is ground (pictures.gd).

const CFG := preload("res://phone_test/phone_cfg.gd")
const Pictures := preload("res://phone_test/pictures.gd")

var phone: Node                # phone_test.gd
var main: Node
var kind := "ride"
var kept := {}                 # the player's own game
var kept_run := {}
var kept_screen := "garage"
var fast := 1.0                # --ride-secs=0.2  every scene this much shorter (for the trip test)
var only: Array = []           # --ride-only=full,boss
var goal := CFG.GOAL_FPS       # what counts as late is measured by this
var what := ""                 # on the readout
var run: Node                  # the run being played, or null
var scene := {}
var bot: BossBot
var results: Array = []
var frames := PackedFloat32Array()
var settle_worst := 0.0
var taking := false
var away := false              # a call or another app is in front
var broken := false            # this scene was cut off
var stopped := false
var hands_t := 0.0
var touch_t := 0.0
var look_t := 0.0
var looking: Array = []        # nodes still to be looked at
var late := {}                 # kinds of surface the game had not got ready -> where
var touched := 0               # how far through TOUCH
var spikes: Array = []         # the longest of this scene
var spikes_n := 0              # and how many frames over 25 ms there were
var samples := {"draws": [], "tris": [], "game": [], "draw": []}
var sample_t := 0.0
var card: CanvasLayer          # the results
var finished := false
var started := 0
var when := ""                 # for the names of its files
var bare: ImageTexture         # the old way: a picture of the land with nothing in it
var stripped := {}             # ... and which materials have been given it
var said := 0                  # complaints before this scene

func _ready() -> void:
    main = phone.main
    process_mode = Node.PROCESS_MODE_ALWAYS
    process_priority = -900
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--ride-secs="): fast = float(a.trim_prefix("--ride-secs="))
        if a.begins_with("--ride-only="): only = Array(a.trim_prefix("--ride-only=").split(","))
    if kind == "fast":
        only = CFG.FAST
        fast *= CFG.FAST_SHARE
        if FrameRate.screen() > CFG.GOAL_FPS: goal = CFG.FAST_FPS
    phone.take = _frame
    _go.call_deferred()

func heading() -> String: return "TEST RIDE %s" % what

func cut_off(gone: bool) -> void:
    away = gone
    broken = true
    if not gone and is_instance_valid(run) and run.paused_layer: run._resume()

# ---------- one frame
func _frame(ms: float) -> void:
    if away: return
    if not taking:
        settle_worst = maxf(settle_worst, ms)
        return
    frames.append(ms)
    samples.game.append(phone.game_ms)
    samples.draw.append(phone.draw_ms)
    if phone.long_frame(ms):
        spikes_n += 1
        spikes.append([ms, phone.where(), phone.why(ms)])
        spikes.sort_custom(func(a, b): return a[0] > b[0])
        spikes.resize(mini(spikes.size(), CFG.SPIKES_KEPT))
    sample_t -= ms
    if sample_t <= 0.0:
        sample_t = 200.0
        samples.draws.append(phone.draws())
        samples.tris.append(phone.tris())

func _process(dt: float) -> void:
    if is_instance_valid(run) and not finished: _hands(dt)
    if is_instance_valid(run) and scene.get("old", false): _strip()
    if taking and is_instance_valid(run):
        look_t -= dt
        if looking.is_empty() and look_t <= 0.0:      # what turns up that was not got ready while loading (scripts/run_warm.gd), a few nodes a frame
            look_t = 0.5
            looking = [run]
        for q in RunWarm.missing_in(run, looking, CFG.LOOK_NODES):
            if not late.has(q[0]): late[q[0]] = "%s: %s  %s" % [scene.id, String(q[1]).right(60), q[0]]

# Waits in the game's own time, so a slow phone still gets the whole scene. False = the scene was cut off.
func _wait(secs: float) -> bool:
    var t := 0.0
    while t < secs:
        await get_tree().process_frame
        if stopped: return false
        if away: continue
        if broken: return false
        t += get_process_delta_time()
    return true

# ---------- the whole thing
func _go() -> void:
    started = Time.get_ticks_msec()
    when = Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
    kept = Game.state.duplicate(true)
    kept_run = Game.pending_run.duplicate(true)
    kept_screen = main.screen
    Game.hold_saves = true
    var free_level := Quality.fixed
    var was_level := Quality.level
    Quality.fixed = true      # the level stays as it is while things are measured, and that is the full picture
    if not free_level: _level(0)
    var on := DisplayServer.screen_is_kept_on()
    DisplayServer.screen_set_keep_on(true)
    if kind == "long": await _long()
    elif kind == "ground": await _ground()
    else: await _scenes()
    _put_back()
    if not free_level: _level(was_level)
    Quality.fixed = free_level
    DisplayServer.screen_set_keep_on(on)
    if not is_inside_tree(): return
    _write()
    if OS.get_cmdline_user_args().has("--ride-quit"): return get_tree().quit()
    _show()

func _level(n: int) -> void:
    var eyes: Array = main.get_children().filter(func(c): return c is Quality)
    Quality.level = n
    if not eyes.is_empty(): eyes[0].use()

# The player's own game, exactly as it was.
func _put_back() -> void:
    finished = true
    taking = false
    if is_instance_valid(main.current): main.current.process_mode = Node.PROCESS_MODE_DISABLED      # the last run lives until the end of this frame: it must not touch the player's game
    run = null
    Game.state = kept
    Game.pending_run = kept_run
    Game.gates_changed()
    Game.hold_saves = false
    main.go("map" if kept_screen == "map" else "garage")

func _exit_tree() -> void:
    if not finished: _put_back.call_deferred()

func _scenes() -> void:
    var list: Array = CFG.SCENES.filter(func(s): return only.is_empty() or only.has(s.id))
    for i in range(list.size()):
        for again in range(CFG.MAX_REDO + 1):
            what = "%d of %d" % [i + 1, list.size() + (1 if only.is_empty() or only.has("parts") else 0)]
            var s: Dictionary = list[i].duplicate()
            if s.get("same", false) and (again > 0 or not is_instance_valid(run)): s = _whole(s)
            await _scene(s)
            if stopped: return
            if not broken: break
            while away: await get_tree().process_frame
    if only.is_empty() or only.has("parts"):
        what = "%d of %d" % [list.size() + 1, list.size() + 1]
        await _parts()

# A scene that goes on from the one before needs that one's road if it has to start by itself.
func _whole(s: Dictionary) -> Dictionary:
    var base := {}
    for q in CFG.SCENES:
        if q.has("road"): base = q
        if q.id == s.id: break
    var out: Dictionary = base.duplicate()
    out.merge(s, true)
    out.erase("same")
    return out

func _scene(s: Dictionary) -> void:
    broken = false
    scene = s
    touched = 0
    phone.note("# scene %s" % s.id)
    said = phone.complaints.count()
    if OS.get_cmdline_user_args().has("--ride-say"): printerr("PHONE scene ", s.id)
    taking = false
    settle_worst = 0.0
    var t0 := Time.get_ticks_usec()
    if not s.get("same", false):
        _put_down()
        if s.has("screen"): _car("FLG")
        else: _plan(s)
    var plan_ms := (Time.get_ticks_usec() - t0) / 1000.0      # the ride's own work: its car and its trip. For the boss it tries the way to him from every depot, which the game never does
    phone.loading = true
    await get_tree().process_frame      # (what comes now is what a player waits for)
    phone.loading = true
    if stopped or not is_inside_tree(): return
    settle_worst = 0.0
    t0 = Time.get_ticks_usec()
    if s.has("screen"): main.go(s.screen)
    elif not s.get("same", false): _road(s)
    if s.has("kit"): _kit(s.kit)
    if is_instance_valid(run): _view(int(s.get("view", 0)))
    var load_ms := (Time.get_ticks_usec() - t0) / 1000.0
    phone.loading = true
    if not await _wait(CFG.SETTLE * minf(1.0, fast * 2.0)): return
    _begin()
    var whole := await _wait(float(s.secs) * fast)
    taking = false
    if not whole: return
    results.append(_sum(s.id, s.name, load_ms, plan_ms))
    await _picture(s.id)

# What is on the screen now, without the readout, and how much of it is ground.
func _picture(id: String) -> void:
    var r: Dictionary = results[-1]
    r.ground = -1.0
    r.said = phone.complaints.count() - said
    if not Pictures.can() or kind == "fast": return
    phone.layer.visible = false
    phone.loading = true
    var paused := get_tree().paused
    get_tree().paused = true      # the picture and the measuring are of the same moment
    var img: Image = await Pictures.now(get_viewport())
    if is_instance_valid(run): r.ground = await Pictures.ground(get_viewport(), run)
    if not is_inside_tree(): return
    get_tree().paused = paused
    phone.layer.visible = true
    phone.loading = true
    if img == null: return
    DirAccess.make_dir_recursive_absolute(CFG.PICTURES)
    img.resize(int(img.get_width() * CFG.PICTURE_SHARE), int(img.get_height() * CFG.PICTURE_SHARE), Image.INTERPOLATE_BILINEAR)
    r.picture = "pic-%s-%02d-%s.jpg" % [when, results.size(), id]
    img.save_jpg(CFG.PICTURES.path_join(r.picture), 0.9)

# ---------- the ground as it was, and as it is
func _ground() -> void:
    for i in range(CFG.GROUND.size() * 2):
        for again in range(CFG.MAX_REDO + 1):
            what = "%d of %d" % [i + 1, CFG.GROUND.size() * 2]
            var s: Dictionary = CFG.GROUND[i / 2].duplicate()
            s.old = i % 2 == 0
            s.id += "_old" if s.old else "_now"
            s.name += ", old way" if s.old else ", now"
            await _scene(s)
            if stopped: return
            if not broken: break
            while away: await get_tree().process_frame

# The old way: the land's shape never reached the phone, so every corner of the land was read out of an empty picture.
func _strip() -> void:
    var land: RunLand = run.scenery.land
    if bare == null or bare.get_size() != Vector2(land.shape.get_size()): bare = ImageTexture.create_from_image(Image.create(land.shape.get_width(), land.shape.get_height(), false, land.shape.get_format()))
    for m in [land.mat] + land.on_it:
        if stripped.has(m): continue
        stripped[m] = true
        m.set_shader_parameter("shape", bare)

func _begin() -> void:
    frames = PackedFloat32Array()
    spikes = []
    spikes_n = 0
    for k in samples: samples[k] = []
    sample_t = 0.0
    if OS.get_cmdline_user_args().has("--ride-say"): printerr("PHONE counting")
    taking = true

# A car with half of everything, at this town.
func _car(town: String) -> void:
    seed(7)
    Game.new_game(town)
    Game.state.cash = 1e7
    for slot in Game.CFG.slots:
        for k in range(1, int(round((Game.CFG.slots[slot].parts.size() - 1) * CFG.CAR)) + 1): Game.buy_part(slot, k)
    Game.state.cash = 500.0
    Game.state.stats.miles = 2000.0
    _fill()

func _fill() -> void:      # nothing ends a test run
    Game.state.health = Game.max_health()
    Game.state.gas = Game.tank_gal()
    Game.state.ammo = float(Game.CFG.ammo_max)
    Game.state.rockets = Game.rack()

func _kit(k: Array) -> void:      # [launcher, warhead, rack]
    for i in range(3):
        var slot: String = ["rocket", "warhead", "rack"][i]
        Game.state.owned[slot] = range(int(k[i]) + 1)
        Game.state.fit[slot] = int(k[i])
    run.rig.apply()

# What was playing stops: it must not go on with the next scene's car.
func _put_down() -> void:
    if is_instance_valid(main.current): main.current.process_mode = Node.PROCESS_MODE_DISABLED
    run = null
    looking = []

# Its car and its trip, in a frame of its own.
func _plan(s: Dictionary) -> void:
    phone.loading = true
    if s.has("boss"):
        _car("FLG")
        Game.pending_run = BossBot.stage(s.boss)
    else:
        var ends: PackedStringArray = String(s.road).get_slice("@", 0).split(":")
        _car(ends[0])
        Game.state.at = ends[0]
        Game.state.gates = Game.regions.guarded()      # (every road open. Until Dec 26 the bosses shut two of them on this new car, and the ride went to Albuquerque instead of New Orleans and Salina)
        Game.gates_changed()
        Game.pending_run = Game.route(ends[0], ends[1])
        if Game.pending_run.is_empty(): push_error("the test ride has no road for %s" % s.road)

func _road(s: Dictionary) -> void:
    if s.has("old"): seed(11)      # (the same things beside the road both times)
    stripped = {}
    main.go("run")
    run = main.current
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    for k in run.pickups.timers: run.pickups.timers[k] = 1e9
    run.calm = not s.get("play", "empty") in ["full", "boss"]
    run.speed = Game.top_speed()
    bot = null
    if s.has("boss"):
        bot = BossBot.new(run)
        BossBot.skip_to_fight(run, 150.0)
    else:
        run.prog = float(String(s.road).get_slice("@", 1))
        for part in [run.scenery, run.signs, run.ramps, run.depots, run.exits]: part.jump()
    if s.has("air"):
        for l in run.scenery.weather.has: run.scenery.weather.has[l] = s.air
    match String(s.get("play", "empty")):
        "full":
            run.raiders.force("technical")
            _crowd(14)
        "pack": _pack()
        "horde": run.packs.form(130.0)

func _view(v: int) -> void:
    if (v < 0) != (run.mode == "gun"): run._swap_seat()
    if v >= 0: run.cam_view = v

func _pack() -> void:
    run.raiders.spawn_pack(5, {"kinds": ["bike", "bike_smg", "bike", "bike", "bike_smg"]})

func _crowd(n: int) -> void:      # zombies all round, near enough to be drawn in full
    for i in range(n):
        run._spawn(i % 5 == 4, "L" if i % 2 == 0 else "R")
        run.zs[-1].z = -8.0 - 6.0 * i
        run.zs[-1].k = randf_range(0.2, 0.5)

func _hands(dt: float) -> void:
    if scene.is_empty() or get_tree().paused: return
    _fill()
    if run.over != "": return
    if scene.get("play", "") == "touch": return _touch(dt)
    if bot:
        if not bot.hands(dt): run.car_tx = 1.85
        return
    if scene.get("play", "") == "full":
        hands_t -= dt
        if hands_t <= 0.0:
            hands_t = 0.5
            if run.zs.filter(func(z): return not z.has("veh")).size() < 16: _crowd(5)
            if run.raiders.cars.is_empty(): run.raiders.force("technical")
    if scene.get("play", "") == "pack" and run.raiders.cars.is_empty(): _pack()
    if scene.get("play", "") == "horde":
        if not run.packs.busy(): run.packs.form(130.0)
        if run.rockets.hot() and float(run.rockets.aimed.z) > -52.0: run.rockets.fire()
    if run.mode == "drive": run._ai_drive()      # (the AI driver's own eyes: he keeps to a clear lane)

# Every button, hit and effect once, spread over the scene. Each step is done when its share of the scene has passed.
const TOUCH := ["fire", "rocket", "boost", "view1", "view2", "view3", "view4", "splat", "view0", "gun", "aim", "drive", "grab", "ram", "gunfire", "tear", "smoke", "noammo", "roadblock", "pickups", "race"]
func _touch(dt: float) -> void:
    if not taking: touch_t = 0.0
    else: touch_t += dt
    if scene.get("smoking", false): Game.state.health = Game.max_health() * 0.2
    if scene.get("dry", false): Game.state.ammo = 0.0
    if run.mode == "drive": run._ai_drive()
    var due := int(touch_t / (float(scene.secs) * fast) * (TOUCH.size() + 1))
    while taking and touched < mini(due, TOUCH.size()):
        var k: String = TOUCH[touched]
        touched += 1
        phone.note("# first %s at %.1f s" % [k, Time.get_ticks_usec() / 1e6])
        phone.watch.step("first %s" % k)
        match k:
            "fire": run.fire_held = true
            "rocket": run.rockets.fire()
            "boost": run._boost()
            "gun", "drive": run._swap_seat()
            "aim": run.aim_down = true
            "grab":
                run.aim_down = false
                for i in range(3):
                    run._spawn(i == 2, "L" if i % 2 == 0 else "R")
                    run.zs[-1].x = run.car_x + (-1.6 if i % 2 == 0 else 1.6)
                    run.zs[-1].z = -3.0
            "ram":
                run._spawn(false, "F", 0.0, 0.0)
                run.zs[-1].x = run.car_x
                run.zs[-1].z = -12.0
            "splat": run.cams.ran_down(true)      # something bursts on the bumper in front of the driver
            "gunfire": for side in [-1.0, 1.0]: run._hurt(25.0, "gunfire", side)
            "tear": for i in range(3): run._hurt(40.0, "ram_big", 0.0)
            "smoke": scene.smoking = true
            "noammo": scene.dry = true
            "roadblock": run.roadblock.at_miles = run.prog
            "pickups": for p in run.pickups.timers: run.pickups.timers[p] = 0.0
            "race":
                run.race.at_miles = run.prog
                run.race.stake = 60.0
            _: run.cam_view = int(k.right(1))

# ---------- what costs what
func _parts() -> void:
    for again in range(CFG.MAX_REDO + 1):
        broken = false
        var got := results.size()
        _put_down()
        _plan(CFG.PARTS_ROAD)
        _road(CFG.PARTS_ROAD)
        phone.loading = true
        scene = CFG.PARTS_ROAD
        _view(0)
        var whole := await _wait(CFG.SETTLE * minf(1.0, fast * 2.0))
        for p in CFG.PARTS:
            if not whole: break
            if kind == "fast" and not p.id in CFG.FAST_PARTS: continue
            var undo := _without(p)
            whole = await _wait(CFG.PARTS_SETTLE * minf(1.0, fast * 2.0))
            if whole:
                _begin()
                whole = await _wait(CFG.PARTS_SECS * fast)
                taking = false
            undo.call()
            if whole:
                results.append(_sum("part_" + p.id, p.name, 0.0))
                results[-1].ground = -1.0
                results[-1].said = 0
        if whole or stopped: return
        results.resize(got)
        while away: await get_tree().process_frame

# Takes one thing away; returns what puts it back.
func _without(p: Dictionary) -> Callable:
    var eyes: Quality = main.get_children().filter(func(c): return c is Quality)[0]
    if p.has("scale"):
        eyes.draw_at(p.scale)
        if not p.get("bare", false): return eyes.use
        var back := _hide(run.scenery.land.ground)
        return func():
            back.call()
            eyes.use()
    match p.id:
        "no_shadow":
            var was: bool = run.scenery.sun.shadow_enabled
            run.scenery.sun.shadow_enabled = false
            return func(): if is_instance_valid(run): run.scenery.sun.shadow_enabled = was
        "no_msaa":
            eyes.draw_at(float(Game.CFG.quality.levels[Quality.level].scale), false)
            return eyes.use
        "no_hud": return _hide(run.hud_ctl)
        "no_scenery": return _hide(run.scenery)
        "no_ground": return _hide(run.scenery.land.ground)
        "no_car": return _hide(run.rig)
        "no_crowd": return _hide(run.crowd)
        "no_picture":
            RenderingServer.render_loop_enabled = false
            return func(): RenderingServer.render_loop_enabled = true
    return func(): pass

func _hide(n: Node) -> Callable:
    n.visible = false
    return func(): if is_instance_valid(n): n.visible = true

# ---------- ten minutes
func _long() -> void:
    var left: float = CFG.LONG_MINUTES * 60.0 * fast
    var i := 0
    while left > 0.0 and not stopped:
        what = "%d min left" % ceili(left / 60.0)
        broken = false
        scene = {"id": "long", "play": "full" if i % 2 == 1 else "empty"}
        scene.road = CFG.LONG_ROADS[i % CFG.LONG_ROADS.size()]
        said = phone.complaints.count()
        _put_down()
        _plan(scene)
        _road(scene)
        _view(0)
        if await _wait(CFG.SETTLE * minf(1.0, fast * 2.0)):
            _begin()
            var t0 := Time.get_ticks_msec()
            var whole := await _wait(minf(left, CFG.LONG_SECS * fast))
            taking = false
            if whole:
                results.append(_sum("long_%02d" % i, "Minute %.1f, %s" % [(t0 - started) / 60000.0, "full road" if i % 2 == 1 else "empty road"], 0.0))
                await _picture("long_%02d" % i)
            left -= CFG.LONG_SECS * fast
        while away: await get_tree().process_frame
        i += 1

# ---------- numbers
static func _mid(a: Array, share := 0.5) -> float:
    if a.is_empty(): return 0.0
    var b := a.duplicate()
    b.sort()
    return float(b[mini(b.size() - 1, int(b.size() * share))])

static func _mean(a: Array) -> float:
    return 0.0 if a.is_empty() else float(a.reduce(func(x, y): return x + y, 0.0)) / a.size()

func _sum(id: String, title: String, load_ms: float, plan_ms := 0.0) -> Dictionary:
    var f := Array(frames)
    var total: float = f.reduce(func(x, y): return x + y, 0.0)
    var late := f.filter(func(x): return x > 1000.0 / goal + CFG.SLACK_MS).size()
    var low := f.filter(func(x): return x > 1000.0 / CFG.FLOOR_FPS).size()
    return {"id": id, "name": title, "frames": f.size(), "fps": 1000.0 * f.size() / maxf(1.0, total), "ms": total / maxi(1, f.size()), "ms_mid": _mid(f), "ms_95": _mid(f, 0.95), "ms_99": _mid(f, 0.99), "ms_worst": _mid(f, 1.0),
        "late": 100.0 * late / maxi(1, f.size()), "under_45": 100.0 * low / maxi(1, f.size()), "game": _mean(samples.game), "game_95": _mid(samples.game, 0.95), "draw": _mean(samples.draw), "draw_95": _mid(samples.draw, 0.95),
        "draws": int(_mid(samples.draws)), "draws_most": int(_mid(samples.draws, 1.0)), "tris": int(_mid(samples.tris)), "tris_most": int(_mid(samples.tris, 1.0)),
        "video_mb": phone.video_mb(), "memory_mb": phone.memory_mb(), "load_ms": load_ms, "plan_ms": plan_ms, "start_worst": settle_worst, "spikes": spikes.duplicate(), "spikes_n": spikes_n}

# The table, as text to read or paste.
func table() -> String:
    var out := "Cross Country Courier: Z, %s, build %s\n" % [{"long": "ten minute drive", "fast": "120 check", "ground": "ground check"}.get(kind, "test ride"), phone.build]
    for line in phone.phone_lines(): out += line + "\n"
    out += "picture level %d (%d%% of the screen's pixels each way)\n" % [Quality.level, roundi(100.0 * float(Game.CFG.quality.levels[Quality.level].scale))]
    out += "took %d s%s\n\n" % [(Time.get_ticks_msec() - started) / 1000, ", stopped early" if stopped else ""]
    out += "fps = average, ms = average frame, ms99 = 99 of 100 frames are faster, late = share that missed %d a second, <45 = share slower than 45, game = the scripts, draw = handing over the picture (with the wait for the screen, if there is one), ground = share of the picture that is ground, said = errors and warnings in that scene\n" % int(goal)
    out += "%-28s %5s %6s %6s %6s %6s %6s %6s %6s %5s %5s %7s %5s\n" % ["scene", "fps", "ms", "ms99", "worst", "late%", "<45%", "game", "draw", "draws", "ktris", "ground", "said"]
    for r in results:
        out += "%-28s %5.1f %6.1f %6.1f %6.0f %6.1f %6.1f %6.1f %6.1f %5d %5d %7s %5d\n" % [r.name, r.fps, r.ms, r.ms_99, r.ms_worst, r.late, r.under_45, r.game, r.draw, r.draws, r.tris / 1000, "%.0f%%" % (100.0 * r.ground) if r.get("ground", -1.0) >= 0.0 else "", r.get("said", 0)]
    for r in results:
        if r.get("ground", -1.0) >= 0.0 and r.ground < CFG.NO_GROUND and not r.id.ends_with("_old") and not r.id.ends_with("_driver"): out += "NO GROUND in %s: the land is not drawn\n" % r.name
    out += "\n" + phone.complaints.told()
    out += "\nloading (ms the game takes to build the scene, the longest frame while it settled, and what the test ride itself needed before that. Until build 2026-12-20.075448 the first number held the last one too)\n"
    for r in results:
        if r.load_ms > 1.0: out += "%-28s %6.0f %6.0f %6.0f\n" % [r.name, r.load_ms, r.start_worst, r.plan_ms]
    out += "\npictures and meshes %d MB at most\n" % int(_mid(results.map(func(r): return r.video_mb), 1.0))
    out += "got ready while loading: %d kinds of surface in %d ms; not got ready: %d\n" % [RunWarm.told.kinds, RunWarm.told.ms, late.size()]
    for k in late: out += "  %s\n" % late[k]
    for r in results:
        for q in r.spikes: out += "long frame in %s: %.0f ms, %s: %s\n" % [r.name, q[0], q[1], q[2]]
        if r.spikes_n > r.spikes.size(): out += "  and %d more over %d ms in %s\n" % [r.spikes_n - r.spikes.size(), int(CFG.SPIKE_MS), r.name]
    return out

func _write() -> void:
    var path := "%s/%s-%s" % [CFG.DIR, {"long": "long", "fast": "fast", "ground": "ground"}.get(kind, "ride"), when]
    var f := FileAccess.open(path + ".txt", FileAccess.WRITE)
    if f: f.store_string(table())
    f = FileAccess.open(path + ".json", FileAccess.WRITE)
    if f: f.store_string(JSON.stringify({"build": phone.build, "kind": kind, "phone": phone.phone_lines(), "stopped": stopped, "results": results}, " "))
    if f: f.close()
    print("PHONE ride written to ", ProjectSettings.globalize_path(path + ".txt"))

# ---------- the last screen
func _show() -> void:
    card = CanvasLayer.new()
    card.layer = 130
    add_child(card)
    var back := ColorRect.new()
    back.color = Color(0.05, 0.06, 0.07, 0.97)
    back.set_anchors_preset(Control.PRESET_FULL_RECT)
    card.add_child(back)
    var col := VBoxContainer.new()
    col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
    card.add_child(col)
    var e := UI.safe_edges(back)
    col.offset_top += e.x
    col.offset_bottom -= e.y
    var head := Label.new()
    head.text = ("%s done" if not stopped else "%s stopped") % {"fast": "120 check", "ground": "Ground check", "long": "Ten minutes"}.get(kind, "Test ride")
    head.add_theme_font_size_override("font_size", 24)
    col.add_child(head)
    var said := Label.new()
    said.text = ("The app is still set to 120: close it for good and open it again for the normal 60. " if kind == "fast" else "") + "It is saved on the phone. Press Copy and paste it to Claude, or press Return in the window on your Mac and it is fetched from there."
    said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    said.add_theme_font_size_override("font_size", 14)
    col.add_child(said)
    var roll := ScrollContainer.new()
    roll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    col.add_child(roll)
    var grid := GridContainer.new()
    grid.columns = 4
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    grid.add_theme_constant_override("h_separation", 12)
    roll.add_child(grid)
    for t in ["Scene", "fps", "worst ms", "late"]: _cell(grid, t, Color(0.6, 0.65, 0.7))
    for r in results:
        var fine: bool = r.under_45 < 1.0 and r.late < 5.0
        var color := Color(0.7, 1.0, 0.65) if fine else (Color(1.0, 0.85, 0.4) if r.fps >= CFG.FLOOR_FPS else Color(1.0, 0.5, 0.4))
        _cell(grid, r.name, Color.WHITE)
        _cell(grid, "%d" % roundi(r.fps), color)
        _cell(grid, "%d" % roundi(r.ms_worst), color)
        _cell(grid, "%d%%" % roundi(r.late), color)
    var row := HBoxContainer.new()
    col.add_child(row)
    var copy: Button = phone.button("Copy", func(): pass)
    copy.pressed.connect(func():
        DisplayServer.clipboard_set(table())
        copy.text = "Copied")
    var close: Button = phone.button("Close", func():
        phone.ride_over()
        queue_free())
    for b in [copy, close]:
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(b)

func _cell(grid: GridContainer, words: String, color: Color) -> void:
    var l := Label.new()
    l.text = words
    l.add_theme_font_size_override("font_size", 13)
    l.add_theme_color_override("font_color", color)
    if grid.get_child_count() % 4 == 0: l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    grid.add_child(l)
