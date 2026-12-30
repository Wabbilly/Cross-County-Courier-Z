extends RefCounted
# The trip test's check that nothing in a first run is new to the graphics chip (P5, batch B14, scripts/draw_ahead.gd). Without a screen nothing is drawn here, so this goes through the
# list: what stands in a run and comes into it, whatever happens, has to have been on it. What the chip itself says is counted by tools/playtest/first_run/first_run.sh.
#   -- --trip-test --only=smooth_ahead

const ROADS := [["PHX", "TUS"], ["HOU", "MSY"], ["GJT", "DEN"]]      # three kinds of country
const PATIENCE := 4000            # frames until everything has to be through

var t: Node
var main: Node
var d: DrawAhead
var known := {}                   # the meshes and pictures out of files that were drawn
var news := {}                    # what turned up in a run and was not
var fresh: Array = []

func _init(test: Node) -> void: t = test

func run() -> String:
    main = t.main
    # as if the game had just been opened: nothing is ready
    var was := [RunWarm.kept, RunWarm.kinds, RunWarm.letters, RunWarm.models, RunWarm.cars, RunWarm.driven, DrawAhead.seen, DrawAhead.told, DrawGarage.kept]
    var how: Dictionary = Game.CFG.warm.draw.duplicate()
    var why: String = await _all()
    Game.CFG.warm.draw.merge(how, true)
    main.go("garage")
    if t.get_tree().node_added.is_connected(_new_one): t.get_tree().node_added.disconnect(_new_one)
    if is_instance_valid(d): d.free()
    DrawAhead.diary = null
    Game.CFG.warm.draw.on = true
    RunWarm.kept = was[0]
    RunWarm.kinds = was[1]
    RunWarm.letters = was[2]
    RunWarm.models = was[3]
    RunWarm.cars = was[4]
    RunWarm.driven = was[5]
    DrawAhead.seen = was[6]
    DrawAhead.told = was[7]
    DrawGarage.kept = was[8]
    await t._frames(2)
    return why

func _open(on: bool) -> void:
    if is_instance_valid(d): d.free()
    RunWarm.kept = {}
    RunWarm.kinds = {}
    RunWarm.letters = {}
    RunWarm.models = []
    RunWarm.cars = {}
    RunWarm.driven = false
    DrawAhead.seen = {}
    DrawAhead.told = {"things": 0, "pictures": 0, "ms": 0}
    DrawAhead.diary = []
    DrawGarage.kept = {}
    Game.CFG.warm.draw.on = on
    d = DrawAhead.new()
    main.add_child(d)
    main.go("title")
    for i in range(300):
        await t._frames(1)
        if main.current is TitleScreen and main.current.ready_ms > 0: return

func _all() -> String:
    Game.state.merge({"dmg": {}, "glass": {}, "health": Game.max_health()}, true)      # (a panel that was hit is another mesh, and the check before this one may have hit some)
    await _open(false)      # switched off: the title's drive gets one of each kind ready itself, as until Dec 28
    if d.told.things > 0 or not d.first.is_empty(): return "switched off (CFG.warm.draw.on), it draws all the same"
    if RunWarm.kept.size() < 60: return "switched off, only %d kinds of surface are ready after the title" % RunWarm.kept.size()
    var longest: float = Game.CFG.warm.draw.longest
    var hold: float = Game.CFG.warm.draw.hold
    Game.CFG.warm.draw.longest = 0.0      # as on a phone where every picture takes long, but with all the time in the world, however busy this computer is
    Game.CFG.warm.draw.hold = 1000.0
    await _open(true)
    var drive: Node = main.current.drive
    if drive == null: return "the title has no drive"
    if d.held > 1.0: return "the title's car is there now, and %.1f seconds of its wait for the garage are gone already" % d.held
    if RunWarm.kept.size() > 0 and d.told.things == 0: return "the title's drive gets surfaces ready in its own light"
    var suns := drive.find_children("*", "DirectionalLight3D", true, false)
    if suns.size() != 1: return "the title's drive has %d lights like the sun: with a second one every shader is another one than a run's" % suns.size()
    if d.first.size() < 40 or d.rest.size() < 200: return "only %d kinds of surface and %d other things of the title's drive are on the list" % [d.first.size(), d.rest.size()]
    # the car you drive is on it, and no other
    var others: Array = Cars.ready().filter(func(id): return id != Game.car().id)
    var mine := _meshes_of(CarRig.model_of(Game.car()))
    var listed := {}
    for e in DrawAhead.diary: listed[e[0]] = true
    for m in mine: if not listed.has(m): return "a part of the %s is not on the list: %s" % [Game.car().name, mine[m]]
    for other in others: for m in _meshes_of(CarRig.model_of(Cars.of(other))): if listed.has(m): return "the %s is got ready as well, and nobody drives it" % Cars.of(other).name
    # never under a finger
    await t._frames(3)
    for i in range(40):
        d._input(InputEventScreenDrag.new())
        await t._frames(1)
        if d.worked: return "it goes on with a finger on the screen"
    # then the garage, which opens next: on a slow phone one part of it in a picture. The title's car stands still meanwhile, so that nobody sees those pictures come late
    var g: DrawGarage = d.garage
    if g == null: return "the garage is not drawn beforehand"
    var stood := 0
    for i in range(PATIENCE):
        if g.done: break
        var before: Array = [drive.clock, drive.prog, drive.cam.global_transform]
        if not g.reading: OS.delay_msec(3)      # (its files are read by other threads, and with the car standing still a picture is over in no time here)
        await t._frames(1)
        if d.worked: stood += 1
        if d.worked and [drive.clock, drive.prog, drive.cam.global_transform] != before: return "the garage gets ready while the title's car drives"
        if g.out.size() > 1 or (not g.out.is_empty() and g.find_children("*", "GeometryInstance3D", true, false).filter(func(q): return q.layers != 0 and q.is_visible_in_tree()) != g.out): return "more than one part of the garage in one picture on a slow phone"
    Game.CFG.warm.draw.longest = longest
    Game.CFG.warm.draw.hold = hold
    if not g.done:
        var stuck: Array = g.files.filter(func(f): return f is String and ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_IN_PROGRESS)
        return "the garage is not through after %d pictures, %d of them for it (%s; to read %s, %d parts to go; a finger %s, %.1f s to wait, it holds %s, %.1f s so far, intro %s)" % [PATIENCE, stood,
            "read" if g.reading else "not read", str(stuck), g.todo.size(), Input.get_mouse_button_mask() != 0, d.quiet, DrawAhead.holds(), d.held, is_instance_valid(main.intro)]
    if stood < 20: return "the garage was through after %d pictures, one part of it in each" % stood
    if not d.flat_done or d.flat != null: return "the map's own surfaces are not drawn beforehand, or their stage stays"
    # then it gets going, and in the title nothing more is drawn: everybody would see a picture that takes long
    await t._frames(2)
    var before: int = d.told.things
    var clock: float = drive.clock
    var to_do := d.first.size()
    for i in range(60):
        await t._frames(1)
        if d.worked or not d.on_stage.is_empty(): return "it draws while the title's car drives"
    if int(d.told.things) > before or d.first.size() != to_do: return "%d kinds of surface were made ready while the title's car drives" % (to_do - d.first.size())
    if drive.clock - clock < 0.6 or drive.pace < 1.0: return "the title's car does not get going again (%.2f seconds in 2, pace %.2f)" % [drive.clock - clock, drive.pace]
    main.go("garage")
    await t._frames(4)
    var strange := _strange(main.current)
    if not strange.is_empty(): return "the garage opens with %d kinds of surface that were never drawn in its light, so a phone stops for each: %s" % [strange.size(), ", ".join(strange.slice(0, 5))]
    var why: String = await _unseen()
    if why != "": return why
    # then a little at a time, and to the end
    var n := 0
    var most := 0
    var kinds := d.first.size()
    while n < PATIENCE and not (d.first.is_empty() and d.rest.is_empty() and d.soon.is_empty() and d.more.is_empty() and d.simple.is_empty() and d.on_stage.is_empty()):
        await t._frames(1)
        n += 1
        if d.first.size() < kinds - 1: return "%d new kinds of surface in one picture, with a menu on the screen" % (kinds - d.first.size())
        if (kinds > d.first.size() or d.way > 0) and d.on_stage.any(func(o): return o is GeometryInstance3D and o.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON): return "a new kind of surface and its shadow in one picture, with a menu on the screen"
        kinds = d.first.size()
        most = maxi(most, d.on_stage.size())
        if n == 60: main.go("map")      # on to the next screen, as a player would
    if n >= PATIENCE: return "it is not through after %d pictures (%d kinds, %d things, %d to read)" % [n, d.first.size(), d.rest.size() + d.simple.size(), d.soon.size() + d.more.size()]
    if is_instance_valid(g) and not g.over: return "what a beaten car shows in the garage is not drawn beforehand"
    if most > int(Game.CFG.warm.draw.most) + int(Game.CFG.warm.draw.simple): return "%d things on the stage in one picture" % most
    await t._frames(3)
    if d.stage != null: return "the stage stays when everything is through"
    if is_instance_valid(g): return "the garage's stage stays when everything is through"
    for e in DrawAhead.diary: _learn(e)
    # and now whatever a run can bring
    why = await _beaten()
    if why != "": return why
    why = await _shop()
    if why != "": return why
    for r in ROADS:
        why = await _drive(r)
        if why != "": return why
    why = await _boss()
    if why != "": return why
    var told := "%d kinds of surface and %d meshes and pictures out of files were drawn before the first run, in %d pictures of at most %d things, none under a finger" % [RunWarm.kept.size(), known.size(), n, most]
    # another car: its parts come too, once it is the one you drive. Then the same road once more with it
    for i in range(others.size()):
        why = await _changed(others[i], ROADS[i % ROADS.size()])
        if why != "": return why
    why = await _hurried()
    if why != "": return why
    why = await _patience()
    if why != "": return why
    print("TRIP smooth: %s; whatever happened on %d roads and in a boss fight was on the list, and in %s too" % [told, ROADS.size(), " and ".join(others.map(func(id): return "the %s" % String(Cars.of(id).name).to_lower()))])
    return ""

# In the garage and on the map only while nothing moves: not while the camera glides, a lid swings or the map is on its way, and not under a finger that just rests on the glass.
func _unseen() -> String:
    for k in ["camera", "lid", "finger", "map"]:
        if k == "map":
            main.go("map")
            await t._frames(40)
            if DrawAhead.map_ == null: return "the map's flat surfaces were not drawn before it was opened"
            for n in main.current.find_children("*", "CanvasItem", true, false):
                if n.material is ShaderMaterial and not n.material.shader in [DrawAhead.map_.RANGE, DrawAhead.map_.PAPER]: return "the map has a surface that DrawAhead._flat() does not know: %s" % n.material.shader.resource_path
        var s: Node = main.current
        for i in range(400):      # (until it is at rest and at work again)
            if DrawAhead.unseen(): break
            await t._frames(1)
        if not DrawAhead.unseen(): return "it does not go on while nothing moves in the %s (before the %s)" % [main.screen, k]
        var moved := func() -> bool: return false
        match k:
            "camera":
                s.goal.yaw += 0.8
                moved = func(): return absf(s.yaw - s.goal.yaw) > 0.03
            "lid":
                s.rig.open_part(s.rig.car.engine.lid, not s.rig.is_open(s.rig.car.engine.lid))
                moved = func(): return s.rig.lids[s.rig.car.engine.lid].going
            "finger": _finger(true)
            "map":
                s.aim = {"zoom": s.zoom * 1.6, "pan": s.pan + Vector2(60, 0)}
                moved = func(): return not s.aim.is_empty()
        await t._frames(1)
        var seen := 0
        var bad := 0
        for i in range(60):
            if k != "finger" and not moved.call(): break
            seen += 1
            await t._frames(1)
            if d.worked and (k == "finger" or moved.call()): bad += 1
        if k == "finger": _finger(false)
        if seen < 5: return "the %s did not move, so nothing was checked" % k
        if bad > 0: return "it goes on while something moves on the screen (%s): %d of %d pictures" % [k, bad, seen]
    main.go("garage")
    await t._frames(4)
    return ""

func _finger(down: bool) -> void:
    var ev := InputEventMouseButton.new()
    ev.button_index = MOUSE_BUTTON_LEFT
    ev.pressed = down
    ev.position = Vector2(2, 2)
    ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
    Input.parse_input_event(ev)

# The page after a hard run, in its very first picture: the car stands in the garage's light with everything broken that can break, a launcher on it and each of the paints. Nothing in there
# may be new, and no lamp of another kind than the garage has may burn for even one picture: every surface would need another shader. (How a mesh is packed costs next to nothing.)
func _beaten() -> String:
    for finish in ["gloss", "matte"]:
        _player("PHX")
        Game.state.finish = finish
        Game.pending_run = Game.route("PHX", "TUS")
        main.go("run")
        var run: Node = main.current
        await t._frames(6)
        var i := 0
        for z in Game.car().zones:
            Game.state.dmg[z] = [1.0, 0.7, 0.2][i % 3]
            i += 1
        for pane in Game.car().panes: Game.state.glass[pane] = 0.6
        Game.state.health = Game.max_health() * 0.1
        run.over = "wreck"
        run._summary()
        var page: Array = run.find_children("*", "RunSummary", true, false)
        if page.is_empty(): return "a run that is over opens no page"
        var why := _new_in(page[0].room, "the page after a hard run (%s paint)" % finish)
        await t._frames(3)
        if why == "": why = _new_in(page[0].room, "the page after a hard run (%s paint)" % finish)
        if why == "":
            main.go("garage", {"tab": "custom"})
            why = _new_in(main.current, "the garage after a hard run (%s paint)" % finish)
        if why != "": return why
    main.current.sel = "rockets"      # its own lamp
    main.current.refresh()
    await t._frames(3)
    return _new_in(main.current, "the page with the rockets")

# The first look at a car he has not got: it has had its turn while he was on Customize, one kind of surface in a picture, and not before he was there.
func _shop() -> String:
    main.go("garage")
    for i in range(PATIENCE):      # (the checks before were on Customize as well)
        if d.shop == null: break
        await t._frames(1)
    d.looked = {}
    await t._frames(60)
    var g: Node = main.current
    var mine: String = g.rig.car.id
    var others: Array = CarShop.all().filter(func(id): return id != mine)
    if not CarShop.up() or others.is_empty(): return "there are no other cars to look at in the garage"
    if d.shop != null or not d.looked.is_empty(): return "the cars in the shop are got ready before he is on Customize"
    g.open_tab("custom")
    var pictures := 0
    for i in range(PATIENCE):
        if others.all(func(id): return d.looked.has(id)): break
        if others.any(func(id): return GarageCars.reading(id)): OS.delay_msec(3)      # (other threads read them)
        await t._frames(1)
        if d.shop == null: continue
        pictures += int(not d.shop.out.is_empty())
        if d.shop.out.size() > 1: return "more than one part of a car in the shop in one picture"
    for id in others: if not d.looked.has(id): return "he is on Customize, and the %s is not got ready for him to look at" % String(Cars.of(id).name).to_lower()
    if pictures < 4: return "the cars in the shop were through after %d pictures" % pictures
    await t._frames(2)
    if d.shop != null: return "the stage of the shop's cars stays when they are through"
    for id in others:
        GarageCars.open(g, id)
        await t._frames(3)
        if g.rig.car.id != id: return "the %s does not stand there when he looks at it" % String(Cars.of(id).name).to_lower()
        var strange := _strange(g)
        if not strange.is_empty(): return "the first look at the %s shows %d kinds of surface that were never drawn in the garage's light, so a phone stops for each: %s" % [String(Cars.of(id).name).to_lower(), strange.size(), ", ".join(strange.slice(0, 6))]
    # and he buys them. A new one comes from outside, where no lamp of the garage reaches, and with other lamps on it every surface needs another shader. So all of it has to count as near them all the way in
    var had: Dictionary = Game.state
    Game.state = had.duplicate(true)
    for id in others:
        var name: String = String(Cars.of(id).name).to_lower()
        GarageCars.open(g, id)
        Game.state.shop.open = true
        Game.state.cash = 1e6
        if not MyCars.has(id) and not CarShop.buy(id): return "the %s cannot be bought, so nobody saw it roll in" % name
        CarArrival.begin(g, id)
        var lamps: Array = g.room.find_children("*", "SpotLight3D", true, false).filter(func(l): return l.is_visible_in_tree())
        var looked_at := 0
        while g.arrival.rolling and looked_at < 200:
            await t._frames(1)
            looked_at += 1
            for n in g.rig.find_children("*", "GeometryInstance3D", true, false) + [g.arrival.under.dark, g.room.shade] + g.arrival.stage.find_children("*", "GeometryInstance3D", true, false):
                if n.is_visible_in_tree(): for l in lamps: if not (n.global_transform * n.get_aabb().grow(n.extra_cull_margin)).intersects(l.global_transform * l.get_aabb()):
                    return "the %s rolls in, and its %s is lit by another lamp or none, %.1f m away: a phone needs other shaders for that (CarArrival._by_the_lamps)" % [name, n.name, g.rig.position.z]
            if looked_at == 1:
                var why := _new_in(g, "the garage as the %s rolls in" % name)
                if why != "": return why
        if lamps.size() < 2 or looked_at < 30: return "the %s rolled in for %d pictures under %d lamps" % [name, looked_at, lamps.size()]
        g.choice.erase("new")
        GarageCars.look_at(g, id)
        await t._frames(2)
        if g.arrival != null or g.rig.find_children("*", "GeometryInstance3D", true, false).any(func(n): return n.extra_cull_margin > 0.0): return "after it has rolled in the %s still counts as near every lamp" % name
    Game.state = had
    main.go("garage")
    await t._frames(4)
    print("TRIP smooth: the first look at %s in the shop shows nothing new, nor does buying them, it took %d pictures on Customize" % [" and ".join(others.map(func(id): return "the %s" % String(Cars.of(id).name).to_lower())), pictures])
    return ""

func _new_in(room: Node, where: String) -> String:
    for l in room.find_children("*", "OmniLight3D", true, false): if l.is_visible_in_tree(): return "%s: a lamp of a kind the garage has not burns (%s), so a phone stops for every surface of the car" % [where, l.get_parent().name]
    var had := {}
    for k in DrawGarage.kept:
        had[_plain(k)] = true
        had[_plain(k).replace(" true", " false")] = true      # (what throws a shadow has been drawn without one too)
    var strange := _strange(room, had)
    return "" if strange.is_empty() else "%s has %d kinds of surface that were never drawn in the garage's light, so a phone stops for each: %s" % [where, strange.size(), ", ".join(strange.slice(0, 6))]

static func _plain(kind: String) -> String:      # a kind of surface without how its corners are packed
    var w := kind.trim_suffix(" bent").rsplit(" ", true, 3)
    return "%s %s %s%s" % [w[0], w[2], w[3], " bent" if kind.ends_with(" bent") else ""]

func _changed(other: String, road: Array) -> String:
    var name: String = String(Cars.of(other).name).to_lower()
    main.go("garage")
    await t._frames(5)
    var things: int = d.told.things
    MyCars.add(other)
    MyCars.take(other)
    main.go("garage")
    for i in range(40):      # (with a finger on the screen all the while)
        d._input(InputEventScreenDrag.new())
        await t._frames(1)
    if d.more.size() != 1 or d.car != other: return "after changing to the %s with a finger on the screen there are %d things to do instead of one" % [name, d.more.size()]
    for i in range(PATIENCE):
        await t._frames(1)
        if d.more.is_empty() and d.first.is_empty() and d.rest.is_empty() and d.simple.is_empty(): break
    var listed := {}
    for e in DrawAhead.diary:
        listed[e[0]] = true
        _learn(e)
    for m in _meshes_of(CarRig.model_of(Cars.of(other))): if not listed.has(m): return "after changing cars the %s is not got ready" % name
    if int(d.told.things) == things: return "after changing to the %s nothing is drawn" % name
    return await _drive(road, other)

# A player who taps through before it is through, right after installing: what is still missing is drawn while his first run loads, as much as he waited for anyway until Dec 28.
func _hurried() -> String:
    await _open(true)
    main.go("garage")
    for i in range(PATIENCE): if d.first.size() > 8: await t._frames(1)
    var before := d.first.size()
    if before == 0 or d.soon.is_empty(): return "there is nothing left to do after the title, so a player in a hurry cannot be checked"
    _player("PHX")
    Game.pending_run = Game.route("PHX", "TUS")
    main.go("run")
    var under := 0
    while under < 200 and main.current.find_children("*", "RunWarm", false, false).size() > 0:
        await t._frames(1)
        under += 1
    if not d.soon.is_empty() or not d.first.is_empty(): return "a player in a hurry sets out with %d kinds of surface that are not ready (CFG.warm.draw.at_run)" % d.first.size()
    if under < 4 or under > 100: return "his first run is covered for %d pictures" % under
    DrawAhead.seen = {}      # (so that they are looked at once more)
    for k in EnemyRig.rig_data(): if EnemyRig.rig_data()[k] is Dictionary and EnemyRig.rig_data()[k].has("file"): d._raider(k)
    if not d.first.is_empty(): return "for a player in a hurry the raiders bring %d kinds of surface that are not ready" % d.first.size()
    return ""

# The title's car waits for the garage only so long.
func _patience() -> String:
    Game.CFG.warm.draw.hold = 0.2
    Game.CFG.warm.draw.longest = 0.0
    await _open(true)
    var drive: Node = main.current.drive
    var g: DrawGarage = d.garage
    for i in range(200):
        await t._frames(1)
        if d.held < 0.2: OS.delay_msec(20)      # (it counts the real time, and here a picture takes none)
    if g == null or g.done: return "the title's car had nothing to wait for, so its patience was not checked"
    if drive.pace < 1.0: return "the title's car waits for the garage for ever"
    return ""

# What stands in the garage as it opens and is of no kind that DrawGarage has drawn. (had: the kinds without how they are packed, for _new_in)
func _strange(n: Node, had := {}) -> Array:
    if n is Node3D and not n.visible: return []
    var out := []
    if n is CPUParticles3D and n.mesh and not had.is_empty():
        if not had.has(_plain(RunWarm.kind_of(n.material_override if n.material_override else n.mesh.surface_get_material(0), n.mesh, 0, 7, n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))): out.append("smoke or sparks (%s)" % n.name)
    if n is MeshInstance3D and n.mesh:
        for i in range(n.mesh.get_surface_count()):
            var own: Material = n.get_surface_override_material(i)
            var kind := RunWarm.kind_of(n.material_override if n.material_override else (own if own else n.mesh.surface_get_material(i)), n.mesh, i, 0, n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
            if n.skin: kind += " bent" if kind != "" else ""
            if kind != "" and not (DrawGarage.kept.has(kind) if had.is_empty() else had.has(_plain(kind))): out.append(String(n.name))
    for c in n.get_children(): out += _strange(c, had)
    return out

func _meshes_of(scene: PackedScene) -> Dictionary:
    var n := scene.instantiate()
    var out := {}
    for m in n.find_children("*", "MeshInstance3D", true, false): if m.mesh and not String(m.name).ends_with("Mirror_Glass"): out[m.mesh] = String(m.name)      # (a run puts panes of its own into the mirrors)
    n.free()
    return out

func _learn(e: Array) -> void:
    known[e[0]] = true
    for i in range(e[0].get_surface_count()): for p in _pictures(e[1] if e[1] else (e[2][i] if i < e[2].size() and e[2][i] else e[0].surface_get_material(i))): known[p] = true

static func _pictures(m: Material) -> Array:
    var out := []
    if m is ShaderMaterial and m.shader:
        for u in m.shader.get_shader_uniform_list():
            var v = m.get_shader_parameter(u.name)
            if v is Texture2D and v.resource_path != "": out.append(v)
    elif m is BaseMaterial3D:
        for i in range(BaseMaterial3D.TEXTURE_MAX): if m.get_texture(i) and m.get_texture(i).resource_path != "": out.append(m.get_texture(i))
    return out

func _new_one(n: Node) -> void: if n is GeometryInstance3D: fresh.append(n)

# Out of a file: was that mesh or picture on the list? Made in the run: was something of its kind, with its corners packed the same way?
func _look(n: Node) -> void:
    var m: Mesh = n.mesh if n is MeshInstance3D or n is CPUParticles3D else (n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh else null)
    if m == null: return
    var who := "%s, %s" % [n.name, n.get_parent().name if n.get_parent() else ""]
    if m.resource_path != "" and not known.has(m): news["%s (%s)" % [m.resource_path.get_file(), who]] = true
    for i in range(m.get_surface_count()):
        var own: Material = n.get_surface_override_material(i) if n is MeshInstance3D else null
        var mat: Material = n.material_override if n.material_override else (own if own else m.surface_get_material(i))
        for p in _pictures(mat): if not known.has(p): news["%s (%s)" % [p.resource_path.get_file(), who]] = true
        var kind := RunWarm.kind_of(mat, m, i, 0 if n is MeshInstance3D else (7 if n is CPUParticles3D else 1 + int(n.multimesh.use_colors) * 2 + int(n.multimesh.use_custom_data) * 4), n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
        if kind != "" and not RunWarm.knows(kind): news["%s (%s)" % [_words(mat, m, i), who]] = true

func _words(mat: Material, m: Mesh, surface: int) -> String:
    var what: String = mat.shader.resource_path.get_file() if mat is ShaderMaterial and mat.shader.resource_path != "" else ("a shader with %s" % ", ".join(mat.shader.get_shader_uniform_list().slice(0, 4).map(func(u): return String(u.name))) if mat is ShaderMaterial else "%s %s" % [mat.get_class(), mat.resource_name])
    return "a new kind of surface: %s on a %s" % [what, m.get_class() if not m is ArrayMesh else "mesh packed as %x" % m.surface_get_format(surface)]

func _all_in(n: Node) -> void:
    if n is GeometryInstance3D: _look(n)
    for c in n.get_children(): _all_in(c)

func _set_out(plan: Dictionary) -> Node:
    if not t.get_tree().node_added.is_connected(_new_one): t.get_tree().node_added.connect(_new_one)
    Game.pending_run = plan
    main.go("run")
    var run: Node = main.current
    await t._frames(6)
    _all_in(run)
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.speed = Game.top_speed()
    return run

# So many frames, looking at everything that comes. False: the run is over.
func _watch(run: Node, frames: int) -> bool:
    for i in range(frames):
        await t._frames(1)
        if run.over != "": return false
        Game.state.health = Game.max_health()
        Game.state.gas = Game.tank_gal()
        for n in fresh: if is_instance_valid(n): _look(n)
        fresh.clear()
    return true

func _bad(run: Node, where: String) -> String:
    var late := RunWarm.missing(run)
    if not late.is_empty(): return "kinds of surface that turned up in the middle of a run, %s: %s" % [where, str(late.slice(0, 4))]
    if not news.is_empty(): return "new to the graphics chip in the middle of a run, %s, so a phone would stop for it (scripts/draw_ahead.gd): %s" % [where, "\n   ".join(news.keys())]
    return ""

func _player(at: String, car := "") -> void:
    Game.new_game(at)
    if car != "":
        MyCars.add(car)
        MyCars.take(car)
    t._open_gates()
    Game.state.stats.miles = 3000.0
    Game.state.cash = 1e6
    for slot in Game.slots(): Game.buy_part(slot, 1)

# One road, with everything that can happen on it: every raider whole and wrecked, a roadblock, what lies in the road, a pack and rockets, a race, pickups, damage, the depot at its end.
func _drive(ends: Array, car := "") -> String:
    var where := "%s to %s" % ends + ("" if car == "" else " in the %s" % String(Cars.of(car).name).to_lower())
    _player(ends[0], car)
    var run: Node = await _set_out(Game.route(ends[0], ends[1]))
    var things: int = d.told.things
    var steps := ["bike", "wreck", "bike_smg", "wreck", "technical", "wreck", "flatbed", "wreck", "rammer", "wreck", "lies", "lies", "lies", "roadblock", "pack", "rocket", "tear", "pickups", "race", "driver", "end"]
    var lying := 0
    for k in steps:
        match k:
            "bike", "bike_smg": run.raiders.spawn_pack(2, {"kinds": [k, k]})
            "technical", "flatbed", "rammer": run.raiders.spawn(k)
            "wreck": for r in run.raiders.cars.duplicate(): if not r.gone: run.raiders.on_kill(r.tg)
            "lies":
                var kinds: Array = Game.CFG.hazards.kinds.keys()
                for i in range(5):
                    run.hazards.put({"d": 0.0, "big": true, "kind": kinds[lying % kinds.size()], "seed": lying, "look": run.scenery.look_now()}, -60.0 - 30.0 * i)
                    lying += 1
            "roadblock": run.roadblock.at_miles = run.prog
            "pack": run.packs.form(90.0)
            "rocket": run.rockets.fire()
            "tear":
                for i in range(3):
                    Game.state.health = Game.max_health()
                    run._hurt(40.0, "ram_big", 0.0)
                for much in [0.5, 1.0]:      # and every panel dented, then torn off or ripped, every pane cracked, then gone
                    for z in Game.car().zones: Game.state.dmg[z] = much
                    for pane in Game.car().panes: Game.state.glass[pane] = much
                    run.rig.show_damage(run)
                    _all_in(run.rig)      # (a dent is another mesh on the same node)
            "pickups": for p in run.pickups.timers: run.pickups.timers[p] = 0.0
            "race": run.race.at_miles = run.prog
            "driver": run.cam_view = 4
            "end":
                run.prog = float(run.ramps.list.filter(func(r): return r.kind == "off" and r.depot)[-1].from) / run.ramps.mpm - 4.0
                for part in [run.scenery, run.signs, run.ramps, run.depots, run.exits]: part.jump()
        if not await _watch(run, 26): return "the run %s was over at \"%s\" (%s), before everything had come" % [where, k, run.over]
    if int(d.told.things) != things: return "it draws while a run is on"
    return _bad(run, where)

# And the fight at a gate: every attack of his, his mines, what is left of him.
func _boss() -> String:
    _player("FLG")
    var run: Node = await _set_out(BossBot.stage("heartland"))
    var b: RunBoss = run.boss
    BossBot.skip_to_fight(run, 40.0)
    for i in range(20):
        if b.state == "fight": break
        if not await _watch(run, 20): return "the run to the boss was over (%s)" % run.over
    if b.state != "fight": return "the boss does not come (%s)" % b.state
    for k in ["zombies", "bikes", "gunmen", "swing", "mines", "last", "crash"]:
        match k:
            "mines": b.mine_next = 0.0
            "last": b._expose()
            "crash": b.driver_dead()
            _: b._start(k)
        if not await _watch(run, 80): return "the boss fight was over at \"%s\" (%s)" % [k, run.over]
    return _bad(run, "in the boss fight")
