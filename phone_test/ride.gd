extends Node
# The test ride: plays the scenes of phone_cfg.gd by itself, one after another, and writes down how each one ran.
# It drives the real game (scripts/run.gd, garage, map) on a car of its own. The player's game is put aside first and is back when it ends:
# nothing is saved in between (Game.hold_saves).
# kind "ride": every scene, then what costs what. "long": ten minutes of driving, a line a minute, for heat and battery. "fast": a few scenes in an app that was
# started with 120 pictures a second allowed (scripts/frame_rate.gd). "ground": a few places as they were drawn before the ground reached the phone, and now (N50).
# "first": the first minutes after opening the app, the way a player goes through them (first.gd).
# After every scene it takes a picture and measures how much of it is ground (pictures.gd).
# What the ride itself has to do for a scene (a car, a trip, the jump to a mile) is kept apart from what the game does and a player waits for (P6, batch B14).

const CFG := preload("res://phone_test/phone_cfg.gd")
const Pictures := preload("res://phone_test/pictures.gd")
const Once := preload("res://phone_test/once.gd")
const First := preload("res://phone_test/first.gd")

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
var touched := 0               # how far through everything once
var spikes: Array = []         # the longest of this scene
var spikes_n := 0              # and how many frames over 25 ms there were
var samples := {"draws": [], "tris": [], "game": [], "draw": []}
var sample_t := 0.0
var card: CanvasLayer          # the results
var finished := false
var started := 0
var when := ""                 # for the names of its files
var bare: ImageTexture         # the old way: a picture of the land with nothing in it
var every := false            # tests: the measurements at 130% size too, however quick this computer is
var stripped := {}             # ... and which materials have been given it
var said := 0                  # complaints before this scene
var times := {}                # this scene's loading in ms: build = the game makes it, wait = until a player sees it, after = the longest frame right after that, own = the ride's own work
var press_to := ""             # the town that the map drives to
var there := false             # the scene is set up: its car is at its mile, and what belongs to it is on the road
var ahead: Array = []          # frames of this scene in which the game got a run ready while nothing on the screen moved (scripts/draw_ahead.gd): nobody can see how long those take
var slow := {}                 # tests: id of a scene -> the ride's own work for it takes so many ms longer
var plan := {}                 # the first launch check: which start of the app this is (first.gd)
var title_ms := 0              # when its title was there
var summed := ""               # ... and all of them side by side, after the last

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
    if gone: broken = true      # (an iPhone also says "in front" when the app has just opened)
    elif is_instance_valid(run) and run.paused_layer: run._resume()

# ---------- one frame
func _frame(ms: float) -> void:
    if away: return
    if DrawAhead.unseen():
        if taking: ahead.append(ms)
        return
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
    elif kind == "first": await _first()
    else: await _scenes()
    _put_back()
    if not free_level: _level(was_level)
    Quality.fixed = free_level
    DisplayServer.screen_set_keep_on(on)
    if not is_inside_tree(): return
    _write()
    if kind == "first" and await _next_start(): return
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
    times = {"build": 0.0, "wait": 0.0, "after": 0.0, "own": 0.0}
    var new: bool = not s.get("same", false)
    var settles: bool = not s.get("at_once", false)      # (the first launch check: there every frame counts from the first picture on)
    if slow.has(s.id): await get_tree().create_timer(0.0).timeout      # (at the end of a frame, where the ride goes on after it has taken a picture)
    # its own work first: its car and its trip. For the boss it tries the way to him from every depot, which the game never does
    var t0 := Time.get_ticks_usec()
    if new: there = false
    if new and not s.get("mine", false):
        _put_down()
        if s.has("screen"): _car("FLG")
        else: _plan(s)
    times.own = _since(t0)
    if s.has("press") and not await _at_the_map(): return
    if not await _past(): return
    # then what the game does: from a finger on the button until the new screen is there to be seen
    t0 = Time.get_ticks_usec()
    if s.has("screen"): main.go(s.screen)
    elif s.has("press"): _press()
    elif new: _road(s)
    times.build = _since(t0)
    if new:
        if not await _up(): return
        times.wait = _since(t0)
        if not await _past(1): return
        if settles:
            if not await _wait(CFG.START * minf(1.0, fast * 2.0)): return
            times.after = settle_worst
    # and its own work again: to the right mile, the right camera, what else belongs to the scene
    t0 = Time.get_ticks_usec()
    if new and (s.has("road") or s.has("boss")): _there(s)
    if s.has("kit"): _kit(s.kit)
    if is_instance_valid(run): _view(int(s.get("view", 0)))
    there = true
    times.own += _since(t0)
    if settles and (not await _past() or not await _wait(CFG.SETTLE * minf(1.0, fast * 2.0))): return
    _begin()
    var whole := await _wait(float(s.secs) * fast * float(s.get("share", 1.0)))
    taking = false
    if not whole: return
    results.append(_sum(s.id, s.name))
    await _picture(s.id)

static func _since(t0: int) -> float: return (Time.get_ticks_usec() - t0) / 1000.0

# What was just done was the ride's own work, or belongs to the wait that is counted already. How long that frame took is only told at the beginning of the next one, after the ride has
# gone on: so this lets it go by. (Until Dec 28 the longest frame of the loading held the ride's own work, 0.4 to 0.6 seconds before a boss.)
func _past(frames := 2) -> bool:
    for i in range(frames):
        phone.loading = true
        await get_tree().process_frame
        if stopped or broken or not is_inside_tree(): return false
    phone.loading = true
    settle_worst = 0.0
    return true

# Until the first picture of the new screen is on the display and nothing covers it any more (scripts/run_warm.gd).
func _up() -> bool:
    for i in range(CFG.COVERED):
        phone.loading = true
        await get_tree().process_frame
        if stopped or broken or not is_inside_tree(): return false
        if not is_instance_valid(run) or not run.get_children().any(func(c): return c is RunWarm): break
    return true

# What is on the screen now, without the readout, and how much of it is ground.
func _picture(id: String) -> void:
    var r: Dictionary = results[-1]
    r.ground = -1.0
    r.said = phone.complaints.count() - said
    if not Pictures.can() or kind in ["fast", "first"]: return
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
    ahead = []
    spikes = []
    spikes_n = 0
    for k in samples: samples[k] = []
    sample_t = 0.0
    if OS.get_cmdline_user_args().has("--ride-say"): printerr("PHONE counting")
    taking = true

# A car with half of everything, at this town.
func _car(town: String, which := "") -> void:
    seed(7)
    Game.new_game(town)
    if which != "":
        MyCars.add(which)
        MyCars.take(which)
    Game.state.cash = 1e7
    for slot in Game.slots():
        for k in range(1, int(round((Game.CFG.slots[slot].parts.size() - 1) * CFG.CAR)) + 1): Game.buy_part(slot, k)
    Game.state.cash = 500.0
    Game.state.stats.miles = 2000.0
    _fill()

func _fill() -> void:      # nothing ends a test run
    Game.state.health = Game.max_health()
    Game.state.gas = Game.tank_gal()
    Game.state.ammo = Game.ammo_max()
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
    if slow.has(s.id): OS.delay_msec(int(slow[s.id]))
    if s.has("boss"):
        _car("FLG")
        Game.pending_run = BossBot.stage(s.boss)
    elif s.has("press"):
        _car("FLG")
        var way := BossBot.stage(s.region)      # (the car stands at the depot nearest to him now, every other gate is open)
        press_to = way.to if s.press == "boss" else _as_far(float(way.miles), s.region)
    else:
        var ends: PackedStringArray = String(s.road).get_slice("@", 0).split(":")
        _car(ends[0], s.get("car", ""))
        Game.state.at = ends[0]
        Game.state.gates = Game.regions.guarded()      # (every road open. Until Dec 26 the bosses shut two of them on this new car, and the ride went to Albuquerque instead of New Orleans and Salina)
        Game.gates_changed()
        Game.pending_run = Game.route(ends[0], ends[1])
        if Game.pending_run.is_empty(): push_error("the test ride has no road for %s" % s.road)
        if s.has("tows"):
            Game.state.cargo = [{"id": 900, "name": String(s.tows).get_slice(":", 1), "slot": "trailer", "trailer": String(s.tows).get_slice(":", 0), "person": "", "special": "", "long": false,
                    "fragile": false, "from": ends[0], "dest": ends[1], "miles": 300.0, "pay": 100.0, "due": 99.0, "cond": 100.0}]

# The depot that is about so many miles away, without a stop on the way there.
func _as_far(miles: float, not_in: String) -> String:
    var best := ""
    for id in Game.towns:
        if not Game.towns[id].depot or id == Game.state.at or Game.regions.of_town(id).id == not_in or Game.held_by(id) != "": continue
        if best != "" and absf(Game.depot_miles(Game.state.at, id) - miles) >= absf(Game.depot_miles(Game.state.at, best) - miles): continue
        var way := Game.plan_drive(id)
        if way.kind != "far" and way.run.fuel.is_empty(): best = id
    return best

# The map is open and the way is picked, as a player leaves it before he presses the button.
func _at_the_map() -> bool:
    main.go("map")
    if not await _wait(CFG.START): return false
    main.current._select(press_to, false)
    return await _wait(CFG.START)

func _press() -> void:      # what its button does (map_screen.gd, _drive), without the card about a car in rough shape
    main.current._leave(false)
    run = main.current
    _quiet()

func _road(s: Dictionary) -> void:
    if s.has("old"): seed(11)      # (the same things beside the road both times)
    stripped = {}
    main.go("run")
    run = main.current
    _quiet()

func _quiet() -> void:      # nothing comes but what the scene brings
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.raiders.test_body = "technical"      # always the same body on the raider truck, the one that costs most, or no two rides could be compared
    run.hazards.clear()
    for k in run.pickups.timers: run.pickups.timers[k] = 1e9
    run.calm = true
    run.speed = Game.top_speed()
    bot = null

# On the road that the scene is about, at its mile, with whatever comes there.
func _there(s: Dictionary) -> void:
    if slow.has(s.id): OS.delay_msec(int(slow[s.id]))
    run.calm = not s.get("play", "empty") in ["full", "boss"]
    if s.has("boss"):
        bot = BossBot.new(run)
        BossBot.skip_to_fight(run, 150.0)
    elif not s.get("at_once", false):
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
    if run.over != "" or not there: return      # (until Dec 29 it did not wait for that, and the pack of five bikes was ten)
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

# Every button, hit and effect once (once.gd), spread over the scene. Each step is done when its share of the scene has passed.
func _touch(dt: float) -> void:
    if not taking: touch_t = 0.0
    else: touch_t += dt
    Once.keep(run, scene)
    var due := int(touch_t / (float(scene.secs) * fast) * (Once.ALL.size() + 1))
    while taking and touched < mini(due, Once.ALL.size()):
        var k: String = Once.ALL[touched]
        touched += 1
        phone.note("# first %s at %.1f s" % [k, Time.get_ticks_usec() / 1e6])
        phone.watch.step("first %s" % k)
        Once.now(run, k, scene)

# ---------- what costs what
func _parts() -> void:
    for again in range(CFG.MAX_REDO + 1):
        broken = false
        var got := results.size()
        _put_down()
        _plan(CFG.PARTS_ROAD)
        _road(CFG.PARTS_ROAD)
        _there(CFG.PARTS_ROAD)
        there = true
        times = {}
        phone.loading = true
        scene = CFG.PARTS_ROAD
        _view(0)
        var whole := await _wait(CFG.SETTLE * minf(1.0, fast * 2.0))
        for p in CFG.PARTS:
            if not whole: break
            if kind == "fast" and not p.id in CFG.FAST_PARTS: continue
            if p.has("but") and not every and _big().get("ms", 0.0) < 1000.0 / goal + CFG.SLACK_MS: continue      # (even the larger picture came in time: nothing would show)
            var undo := _without(p)
            whole = await _wait(CFG.PARTS_SETTLE * minf(1.0, fast * 2.0))
            if whole:
                _begin()
                whole = await _wait(CFG.PARTS_SECS * fast)
                taking = false
            undo.call()
            if whole:
                results.append(_sum("part_" + p.id, p.name))
                results[-1].ground = -1.0
                results[-1].said = 0
        if whole or stopped: return
        results.resize(got)
        while away: await get_tree().process_frame

# Takes one thing away; returns what puts it back.
func _without(p: Dictionary) -> Callable:
    var eyes: Quality = main.get_children().filter(func(c): return c is Quality)[0]
    if p.has("scale"):
        eyes.draw_at(p.scale, p.get("but", "") != "no_msaa")
        if p.get("but", "no_msaa") == "no_msaa": return eyes.use
        var back := _without({"id": p.but})
        return func():
            back.call()
            eyes.use()
    if p.has("finish"):
        run.rig.look.finish = p.finish
        CarPaint.wear(run.rig)
        run.takeover = func(c: Camera3D, _k: float):      # right above the lid
            c.cull_mask = CarRig.SEEN[""]
            c.near = 0.1
            c.keep_aspect = Camera3D.KEEP_WIDTH
            c.fov = 40.0
            c.position = Vector3(run.car_x, 1.95, 2.05)
            c.look_at(Vector3(run.car_x, 0.0, 2.05), Vector3.RIGHT)
        return func():
            if not is_instance_valid(run): return
            run.takeover = Callable()
            run.rig.look.finish = String(Game.state.finish)
            CarPaint.wear(run.rig)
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
        "no_road": return _hide(run.scenery.land.find_children("*", "MeshInstance3D", true, false).filter(func(n): return n.material_override == run.scenery.land.road)[0])
        "no_sky":
            run.scenery.env.background_mode = Environment.BG_COLOR      # (neither the light nor what the paint mirrors comes from there: RunScenery.new_air)
            return func(): if is_instance_valid(run): run.scenery.env.background_mode = Environment.BG_SKY
        "no_car": return _hide(run.rig)
        "no_crowd": return _hide(run.crowd)
        "no_picture":
            RenderingServer.render_loop_enabled = false
            return func(): RenderingServer.render_loop_enabled = true
    return func(): pass

func _big() -> Dictionary:      # the measurement with nothing left out, at the size of those with a "but"
    for r in results: if r.id == "part_scale_130": return r
    return {}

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
        _there(scene)
        there = true
        times = {}
        _view(0)
        if await _wait(CFG.SETTLE * minf(1.0, fast * 2.0)):
            _begin()
            var t0 := Time.get_ticks_msec()
            var whole := await _wait(minf(left, CFG.LONG_SECS * fast))
            taking = false
            if whole:
                results.append(_sum("long_%02d" % i, "Minute %.1f, %s" % [(t0 - started) / 60000.0, "full road" if i % 2 == 1 else "empty road"]))
                await _picture("long_%02d" % i)
            left -= CFG.LONG_SECS * fast
        while away: await get_tree().process_frame
        i += 1

# ---------- the first minutes after opening the app (first.gd). It opens by itself; from the title on the ride presses what a player in a hurry presses.
func _first() -> void:
    what = "%d of %d" % [plan.done.size() + 1, plan.done.size() + plan.todo.size()]
    for part in [["intro", "Intro", func(): return is_instance_valid(main.intro) and not main.intro.is_still], ["logo", "Logo, the title is built", func(): return main.current.ready_ms == 0]]:
        scene = {"id": part[0]}
        times = {}
        _begin()
        while main.screen == "title" and part[2].call():
            phone.loading = true
            await get_tree().process_frame
            if stopped or broken or not is_inside_tree(): return
        taking = false
        if not frames.is_empty(): results.append(_sum(part[0], part[1]))
    title_ms = main.current.ready_ms if main.screen == "title" else 0
    var list := [{"id": "title", "name": "Title", "same": true}, {"id": "garage", "name": "Garage", "screen": "garage"}, {"id": "map", "name": "Map", "screen": "map"}].map(func(s): return s.merged({"mine": true, "at_once": true, "secs": CFG.FIRST_MENU}))
    for s in CFG.SCENES.filter(func(q): return CFG.FIRST.has(q.id)):
        var full: Dictionary = _whole(s) if s.get("same", false) else s.duplicate()
        if s.id == CFG.FIRST[0]: full.at_once = true
        else: full.share = CFG.FIRST_SHARE
        list.append(full)
    for s in list:
        if not only.is_empty() and not only.has(s.id): continue
        await _scene(s)
        if stopped or broken or not is_inside_tree(): return

# This start is written down. Is there another one? Then the app closes itself, and a finger opens it again.
func _next_start() -> bool:
    var whole: bool = not (stopped or broken)
    var note := {}
    if whole:
        note = {"power": phone.power(), "build": phone.build, "scenes": [], "title": title_ms, "stood": phone.stood, "garage": 0.0, "run": 0.0}
        var still := {}      # what nobody sees, of all scenes together: how many pictures, and the longest
        for r in results:
            note.scenes.append({"id": r.id, "name": r.name, "worst": r.ms_worst, "over": r.over})
            if r.ahead > 0: still = {"id": "still", "name": "Getting ready, nothing moves", "worst": maxf(still.get("worst", 0.0), r.ahead_worst), "over": still.get("over", 0) + r.ahead}
            if r.id == "garage": note.garage = r.wait_ms
            if r.id == CFG.FIRST[0]: note.run = r.wait_ms
        if not still.is_empty(): note.scenes.append(still)
    phone.note("# first launch check: %s" % First.next(plan, note))
    if plan.todo.is_empty():
        summed = First.table(plan.done)
        var f := FileAccess.open("%s/first-all-%s.txt" % [CFG.DIR, when], FileAccess.WRITE)
        if f: f.store_string("%s%s" % [_top("first launch check"), summed])
        return false
    phone.farewell("%s\n\n" % ["Good." if whole else "Something came in between. That start is played again."], plan, fast)
    return true

# ---------- numbers
static func _mid(a: Array, share := 0.5) -> float:
    if a.is_empty(): return 0.0
    var b := a.duplicate()
    b.sort()
    return float(b[mini(b.size() - 1, int(b.size() * share))])

static func _mean(a: Array) -> float:
    return 0.0 if a.is_empty() else float(a.reduce(func(x, y): return x + y, 0.0)) / a.size()

func _sum(id: String, title: String) -> Dictionary:
    var f := Array(frames)
    var total: float = f.reduce(func(x, y): return x + y, 0.0)
    var late := f.filter(func(x): return x > 1000.0 / goal + CFG.SLACK_MS).size()
    var low := f.filter(func(x): return x > 1000.0 / CFG.FLOOR_FPS).size()
    var quick := _mid(samples.draw, 0.1)
    return {"id": id, "name": title, "frames": f.size(), "fps": 1000.0 * f.size() / maxf(1.0, total), "ms": total / maxi(1, f.size()), "ms_mid": _mid(f), "ms_95": _mid(f, 0.95), "ms_99": _mid(f, 0.99), "ms_worst": _mid(f, 1.0),
        "late": 100.0 * late / maxi(1, f.size()), "under_45": 100.0 * low / maxi(1, f.size()), "game": _mean(samples.game), "game_95": _mid(samples.game, 0.95), "draw": _mean(samples.draw), "draw_95": _mid(samples.draw, 0.95),
        "quick": quick, "held": 100.0 * samples.draw.filter(func(x): return x > quick + CFG.HELD_MS).size() / maxi(1, samples.draw.size()),
        "draws": int(_mid(samples.draws)), "draws_most": int(_mid(samples.draws, 1.0)), "tris": int(_mid(samples.tris)), "tris_most": int(_mid(samples.tris, 1.0)),
        "video_mb": phone.video_mb(), "memory_mb": phone.memory_mb(), "load_ms": times.get("build", 0.0), "wait_ms": times.get("wait", 0.0), "after_ms": times.get("after", 0.0), "own_ms": times.get("own", 0.0),
        "over": f.filter(func(x): return x > CFG.FIRST_MS).size(), "spikes": spikes.duplicate(), "spikes_n": spikes_n,
        "ahead": ahead.size(), "ahead_ms": ahead.reduce(func(x, y): return x + y, 0.0), "ahead_worst": _mid(ahead, 1.0)}

# How long the graphics chip needs for one picture at the screen's own size, by itself. The phone does not say so, and at 60 a second it does not show either, but two larger ones that it cannot do in time do:
# a picture takes so long for itself and so much for its number of points. "" = the larger ones were not played.
static func chip(all: Array) -> String:
    var had := {}
    for p in CFG.PARTS: if p.get("scale", 0.0) > 1.0 and not p.has("but"): for r in all: if r.id == "part_" + String(p.id): had[float(p.scale)] = float(r.ms)
    if had.size() < 2: return ""
    var a: float = had.keys().min()
    var b: float = had.keys().max()
    if had[a] < 1000.0 / CFG.GOAL_FPS + CFG.SLACK_MS: return "the graphics chip: even %d%% size comes in time\n" % roundi(a * 100.0)
    var each: float = (had[b] - had[a]) / (b * b - a * a)
    var fixed: float = had[a] - each * a * a
    if each <= 0.0: return "the graphics chip: %d%% size came no later than %d%%, so nothing can be said\n" % [roundi(b * 100.0), roundi(a * 100.0)]
    return "the graphics chip: about %.0f ms for a picture at 100%% size, %.0f at 85%%, %.0f at 70%%. There are %.1f (worked out from %d%% and %d%%)\n" % [fixed + each, fixed + each * 0.7225, fixed + each * 0.49, 1000.0 / CFG.GOAL_FPS, roundi(a * 100.0), roundi(b * 100.0)]

# And what of that goes into what: how much sooner the larger picture comes with one thing left out. "+" = then it is in time, so it may be more than that.
static func dear(all: Array) -> String:
    var base := 0.0
    for r in all: if r.id == "part_scale_130": base = r.ms
    var out := []
    for p in CFG.PARTS: if p.has("but"): for r in all: if r.id == "part_" + String(p.id): out.append([base - float(r.ms), String(p.name).get_slice(", ", 1).trim_prefix("no ").replace("rough edges", "smooth edges"), float(r.ms) < 1000.0 / CFG.GOAL_FPS + 0.3])
    if base <= 0.0 or out.is_empty(): return ""
    out.sort_custom(func(a, b): return a[0] > b[0])
    return "what costs it, in ms at 130%% size: %s\n" % ", ".join(out.map(func(q): return "%s %.1f%s" % [q[1], maxf(0.0, q[0]), "+" if q[2] else ""]))

# The table, as text to read or paste.
func _top(what_: String) -> String:
    var out := "Cross Country Courier: Z, %s, build %s\n" % [what_, phone.build]
    for line in phone.phone_lines(): out += line + "\n"
    return out

func table() -> String:
    var out := _top({"long": "ten minute drive", "fast": "120 check", "ground": "ground check", "first": "first launch check"}.get(kind, "test ride"))
    if kind == "first": out += "start %d of %d: %s, %s\n" % [plan.done.size() + 1, plan.done.size() + plan.todo.size(), "emptied before" if plan.todo[0].fresh else "opened again", First.WAYS[plan.todo[0].way]]
    out += "picture level %d (%d%% of the screen's pixels each way)\n" % [Quality.level, roundi(100.0 * float(Game.CFG.quality.levels[Quality.level].scale))]
    out += "took %d s%s\n\n" % [(Time.get_ticks_msec() - started) / 1000, ", stopped early" if stopped else ""]
    out += "fps = average, ms = average frame, ms99 = 99 of 100 frames are faster, late = share that missed %d a second, <45 = share slower than 45, game = the scripts, draw = handing over the picture (with the wait for the screen or the chip, if there is one), quick = the same without that wait (one picture in ten takes less), so compare scenes by this one, held = share of pictures in which there was such a wait, ground = share of the picture that is ground, said = errors and warnings in that scene\n" % int(goal)
    out += "%-28s %5s %6s %6s %6s %6s %6s %6s %6s %6s %6s %5s %5s %7s %5s\n" % ["scene", "fps", "ms", "ms99", "worst", "late%", "<45%", "game", "draw", "quick", "held%", "draws", "ktris", "ground", "said"]
    for r in results:
        out += "%-28s %5.1f %6.1f %6.1f %6.0f %6.1f %6.1f %6.1f %6.1f %6.1f %6.0f %5d %5d %7s %5d\n" % [r.name, r.fps, r.ms, r.ms_99, r.ms_worst, r.late, r.under_45, r.game, r.draw, r.quick, r.held, r.draws, r.tris / 1000, "%.0f%%" % (100.0 * r.ground) if r.get("ground", -1.0) >= 0.0 else "", r.get("said", 0)]
    for r in results:
        if r.get("ground", -1.0) >= 0.0 and r.ground < CFG.NO_GROUND and not r.id.ends_with("_old") and not r.id.ends_with("_driver"): out += "NO GROUND in %s: the land is not drawn\n" % r.name
    out += chip(results) + dear(results)
    out += "\n" + phone.complaints.told()
    out += "\nloading, in ms: build = the game makes the screen, wait = from the button until you see it, after = the longest frame in the half second after that. own = the ride's own work (its car, its trip, the jump to a mile), which no player waits for and which is in none of the others.\n"
    out += "(Until build 2026-12-28.222545 there was no wait, and the longest frame held the ride's own work.)\n%-28s %6s %6s %6s %6s\n" % ["", "build", "wait", "after", "own"]
    for r in results:
        if r.wait_ms > 1.0: out += "%-28s %6.0f %6.0f %6.0f %6.0f\n" % [r.name, r.load_ms, r.wait_ms, r.after_ms, r.own_ms]
    out += "\npictures and meshes %d MB at most\n" % int(_mid(results.map(func(r): return r.video_mb), 1.0))
    out += "got ready while loading: %d kinds of surface in %d ms; not got ready: %d\n" % [RunWarm.told.kinds, RunWarm.told.ms, late.size()]
    var d := DrawAhead.at_work      # (scripts/draw_ahead.gd: only when the app opened with the title)
    if d: out += "drawn ahead: %s\n" % ("%d things in %d pictures, which came %d ms later for it in all; %d still to do" % [DrawAhead.told.things, DrawAhead.told.pictures, int(DrawAhead.told.ms), d.first.size() + d.rest.size() + d.soon.size() + d.more.size() + d.simple.size()] if d.C.on else "switched off")
    for k in late: out += "  %s\n" % late[k]
    for r in results: if r.ahead > 0: out += "got ready for a run while nothing moved in %s: %d pictures, %.0f ms in all, the longest %.0f. Nobody sees those, so they are not in the table\n" % [r.name, r.ahead, r.ahead_ms, r.ahead_worst]
    for r in results:
        for q in r.spikes: out += "long frame in %s: %.0f ms, %s: %s\n" % [r.name, q[0], q[1], q[2]]
        if r.spikes_n > r.spikes.size(): out += "  and %d more over %d ms in %s\n" % [r.spikes_n - r.spikes.size(), int(CFG.SPIKE_MS), r.name]
    return out

func _write() -> void:
    var path := "%s/%s-%s" % [CFG.DIR, {"long": "long", "fast": "fast", "ground": "ground", "first": "first"}.get(kind, "ride"), when]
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
    head.text = ("%s done" if not stopped else "%s stopped") % {"fast": "120 check", "ground": "Ground check", "long": "Ten minutes", "first": "First launch check"}.get(kind, "Test ride")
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
    if summed != "":      # every start of the first launch check side by side
        grid.columns = plan.done.size() + 1
        _cell(grid, "Longest frame, ms", Color(0.6, 0.65, 0.7))
        for d in plan.done: _cell(grid, "%s%s" % ["fresh, " if d.fresh else "", d.way], Color(0.6, 0.65, 0.7))
        for row in First.rows(plan.done):
            _cell(grid, row[0], Color.WHITE)
            for q in row[1]: _cell(grid, "%d" % roundi(q.worst) if q else "", Color(0.7, 1.0, 0.65) if q and q.worst <= CFG.FIRST_MS else Color(1.0, 0.85, 0.4))
        for k in First.WAITS:
            _cell(grid, k[1], Color(0.6, 0.65, 0.7))
            for d in plan.done: _cell(grid, str(roundi(d.get(k[0], 0.0))), Color(0.6, 0.65, 0.7))
    else:
        for t in ["Scene", "fps", "worst ms", "late"]: _cell(grid, t, Color(0.6, 0.65, 0.7))
    for r in results if summed == "" else []:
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
        DisplayServer.clipboard_set(table() if summed == "" else _top("first launch check") + summed)
        copy.text = "Copied")
    var close: Button = phone.button("Close", func():
        phone.ride_over()
        queue_free())
    var here := [copy, close]
    if kind == "first": here.insert(1, phone.button("3 times fresh", func(): phone.first_launch(CFG.FIRST_PROOF)))      # what the finished build has to pass
    for b in here:
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(b)

func _cell(grid: GridContainer, words: String, color: Color) -> void:
    var l := Label.new()
    l.text = words
    l.add_theme_font_size_override("font_size", 13)
    l.add_theme_color_override("font_color", color)
    if grid.get_child_count() % 4 == 0: l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    grid.add_child(l)
