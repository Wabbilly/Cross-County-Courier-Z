extends Node
# Plays the game from opening it to the end of a first run, and tells first_draws.c what is going on (see first_run.sh).
#   --menus=2.0      seconds he looks at each of title, garage and map
#   --play=once      a run in which every button, hit and effect happens once (phone_test/once.gd), and more besides (MORE)
#   --play=drive     a run from the on-ramp to the depot, driven by the crew
#   --play=new       a new player's first run, the guided one
#   --play=shop      no run: the garage's page Cars, where he looks at the cars he has not got for the first time, and then buys them
#   --play=garage    no run: he presses whatever there is in the garage, --steps=200 buttons, those first that he has not pressed yet. --wreck: with a car that has everything broken
#   --beaten         with --play=drive: he only drives the first seconds and the last miles, and comes home with everything broken that can break. Then back into the garage
#   --trip=PHX:TUS   which run. --secs=34 how long "once" takes. --names=/tmp/names.json where the names of meshes and pictures go
#   --cfg=warm.ahead.draw.on:false      another number in CFG, as many as you like, to compare

const Once := preload("res://phone_test/once.gd")
# What "everything once" of the test ride leaves out: every kind of raider, and what happens to him; what lies in the road; the packs; the largest rockets.
const MORE := ["bike", "wreck_him", "bike_smg", "wreck_him", "technical", "hurt_him", "wreck_him", "flatbed", "hurt_him", "wreck_him", "rammer", "hurt_him", "wreck_him", "lies", "lies", "lies", "lies", "pack", "big_rocket"]

var main: Node
var menus := 2.0
var play := "once"
var road := "PHX:TUS"
var secs := 34.0
var beaten := false
var steps := 200
var names_to := ""
var mark_to := ""
var said: Array = []
var fresh: Array = []          # nodes that have just come into the tree
var sizes := {}                # what a mesh's corners and triangles take, in bytes -> which mesh that is
var pics := {}                 # "WxH" -> which pictures
var known := {}
var held := {}
var lying := 0

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    process_priority = 2000
    mark_to = OS.get_environment("FIRST_DRAWS_MARK")
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--menus="): menus = float(a.trim_prefix("--menus="))
        if a.begins_with("--play="): play = a.trim_prefix("--play=")
        if a.begins_with("--trip="): road = a.trim_prefix("--trip=")      # (main.gd takes --road for itself)
        if a == "--beaten": beaten = true
        if a.begins_with("--steps="): steps = int(a.trim_prefix("--steps="))
        if a.begins_with("--secs="): secs = float(a.trim_prefix("--secs="))
        if a.begins_with("--names="): names_to = a.trim_prefix("--names=")
        if a.begins_with("--cfg="):
            var path: PackedStringArray = a.trim_prefix("--cfg=").get_slice(":", 0).split(".")
            var at: Dictionary = Game.CFG
            for k in path.slice(0, -1): at = at.get(k, {})
            at[path[-1]] = str_to_var(a.get_slice(":", 1))
    get_tree().node_added.connect(func(n): if n is GeometryInstance3D or n is CanvasItem: fresh.append(n))
    get_tree().root.mesh_lod_threshold *= get_tree().root.size.x / 1320.0      # models get simpler with the distance as on the largest iPhone, not as on this small window
    _go.call_deferred()

func mark(what: String) -> void:
    said.append(what)
    var ahead = load("res://scripts/draw_ahead.gd") if ResourceLoader.exists("res://scripts/draw_ahead.gd") else null      # (so that an older build can be counted as well)
    var d = ahead.at_work if ahead else null
    var mb := func(k): return RenderingServer.get_rendering_info(k) / 1048576.0
    print("PLAYER %6d ms %s, memory %.1f MB, pictures %.1f MB, meshes %.1f MB%s" % [Time.get_ticks_msec(), what, OS.get_static_memory_usage() / 1048576.0, mb.call(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED), mb.call(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED), "   (drawn ahead %s, waiting: %d kinds, %d others, %d to make)" % [str(ahead.told), d.first.size(), d.rest.size(), d.soon.size() + d.more.size()] if d and main.screen != "run" else ""])

func _process(_dt: float) -> void:
    if is_instance_valid(main) and main.screen == "run" and play == "once" and not held.is_empty():
        _fill()
        Once.keep(main.current, held)
    _names()
    if said.is_empty() or mark_to == "": return
    var f := FileAccess.open(mark_to, FileAccess.WRITE)
    f.store_string("\n".join(said) + "\n")
    f.close()
    said.clear()

func _wait(t: float) -> void:
    while t > 0.0:
        await get_tree().process_frame
        t -= get_process_delta_time()

func _go() -> void:
    while get_tree().current_scene == null: await get_tree().process_frame
    main = get_tree().current_scene
    seed(7)
    if play != "new":      # somebody who has played before, on another day: nothing of this session is ready
        Game.hold_saves = true
        Game.new_game(road.get_slice(":", 0))
        Game.state.stats.miles = 2000.0
        Game.state.runs = 12
        Game.state.gates = Game.regions.guarded()
        Game.gates_changed()
        Game.state.cash = 1e7
        for slot in Game.slots():
            for k in range(1, int(round((Game.CFG.slots[slot].parts.size() - 1) * 0.5)) + 1): Game.buy_part(slot, k)
        Game.state.cash = 500.0
        Game.state.health = Game.max_health()
        Game.state.gas = Game.tank_gal()
        Game.state.ammo = Game.ammo_max()
        Game.state.rockets = Game.rack()
    mark("opening")
    while main.screen != "title": await get_tree().process_frame
    if is_instance_valid(main.intro):
        while is_instance_valid(main.intro) and not main.intro.is_still: await get_tree().process_frame
        mark("logo stands still")
        while is_instance_valid(main.intro) and not main.intro.leaving: await get_tree().process_frame
    mark("title")
    await _wait(menus)
    mark("garage")
    main.current.start()
    await _wait(menus)
    if play in ["shop", "garage"]:
        if play == "shop": await _shop()
        else: await _garage()
        return
    mark("map")
    main.go("map")
    await _wait(menus * 0.4)
    var to := road.get_slice(":", 1) if play != "new" else _first_job()
    main.current._select(to)
    await _wait(menus * 0.6)
    mark("run loads")
    if play == "once": Game.set_off(Game.plan_drive(to, true).run)
    else: Game.set_off(main.current.plan.run)
    if play == "once":
        Game.pending_run = Game.route(road.get_slice(":", 0), to)
        Game.state.gas = Game.tank_gal()
    main.go("run")
    var run: Node = main.current
    if play == "once": _calm(run)
    for i in range(int(Game.CFG.warm.frames) + 1): await get_tree().process_frame
    mark("the road")
    if play == "once": await _once(run)
    else: await _drive(run)
    mark("over")
    await _wait(0.2)
    _bye()

func _bye() -> void:
    if names_to != "":
        var f := FileAccess.open(names_to, FileAccess.WRITE)
        f.store_string(JSON.stringify({"sizes": sizes, "pics": pics}, " "))
        f.close()
    get_tree().quit()

const LEAVE := ["Privacy policy", "Help and contact", "Start over", "Restore", "Remove ads", "Privacy choices"]      # (they open a web page or end the game)
func _garage() -> void:
    var times := {}
    var dice := RandomNumberGenerator.new()
    dice.seed = 7
    Game.state.shop.open = true
    Game.state.cash = 1e6
    if OS.get_cmdline_user_args().has("--wreck"):
        for z in Game.car().zones: Game.state.dmg[z] = 1.0
        for pane in Game.car().panes: Game.state.glass[pane] = 1.0
        Game.state.health = 20.0
        main.go("garage")
        await _wait(menus)
    for i in range(steps):
        if main.screen != "garage": main.go("garage")
        var all: Array = main.current.find_children("*", "BaseButton", true, false).filter(func(b): return b.is_visible_in_tree() and not b.disabled and not LEAVE.any(func(w): return _called(b).contains(w)))
        var least: int = all.map(func(b): return int(times.get(_called(b), 0))).min()
        all = all.filter(func(b): return int(times.get(_called(b), 0)) == least)
        var b: BaseButton = all[dice.randi() % all.size()]
        times[_called(b)] = least + 1
        mark("the page %s: %s" % [main.current.tab, _called(b)])
        if b.toggle_mode: b.button_pressed = not b.button_pressed
        b.pressed.emit()
        await _wait(0.3)
    mark("over")
    await _wait(0.2)
    _bye()

func _called(b: BaseButton) -> String:
    var words: String = b.text if b is Button and b.text.strip_edges() != "" else (b.accessibility_name if b.accessibility_name != "" else String(b.name).rstrip("0123456789"))
    return words.replace("\n", " ").left(40)

func _shop() -> void:      # everything is for sale: Customize, the tile with the cars, then one after the other
    var g: Node = main.current
    Game.state.shop.open = true
    mark("Customize")
    g.open_tab("custom")
    await _wait(menus)
    mark("the page Cars")
    GarageCars.start(g)
    await _wait(menus)
    for id in CarShop.all():
        mark("the page Cars, %s" % id)
        GarageCars.look_at(g, id)
        await _wait(menus)
    for id in CarShop.all():
        if MyCars.has(id): continue
        GarageCars.look_at(g, id)      # (the one he buys is the one that stands there)
        Game.state.cash = 1e6
        await _wait(1.0)
        CarShop.buy(id)
        mark("the page Cars, %s rolls in" % id)
        CarArrival.begin(g, id)
        await _wait(4.0)
        mark("the page Cars, %s is his" % id)
        g.choice.erase("new")
        GarageCars.look_at(g, id)
        await _wait(1.0)
    mark("over")
    await _wait(0.2)
    _bye()

func _fill() -> void:      # nothing ends this run
    Game.state.health = Game.max_health()
    Game.state.gas = Game.tank_gal()
    Game.state.ammo = Game.ammo_max()
    if Game.state.rockets < Game.rack(): Game.state.rockets = Game.rack()

func _first_job() -> String:
    for j in Game.state.cargo: return String(j.dest)
    return String(Game.state.board[0].dest)

# A road on which only that happens which is asked for.
func _calm(run: Node) -> void:
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    for k in run.pickups.timers: run.pickups.timers[k] = 1e9
    run.speed = Game.top_speed()

func _once(run: Node) -> void:
    held = {"on": true}
    var list: Array = Once.ALL + MORE
    await _wait(1.0)
    for k in list:
        mark(k)
        if k in Once.ALL: Once.now(run, k, held)
        else: _more(run, k)
        await _wait(secs / list.size())
        if run.over != "":
            mark("the car is lost")
            return

func _more(run: Node, k: String) -> void:
    held.erase("smoking")
    held.erase("dry")
    match k:
        "wreck_him", "hurt_him":
            for r in run.raiders.cars.duplicate():
                if r.gone: continue
                if k == "wreck_him": run.raiders.on_kill(r.tg)
                else: run.raiders.on_hit(r.tg, float(r.tg.hp) * 0.6)
        "lies":
            var kinds: Array = Game.CFG.hazards.kinds.keys()
            for i in range(6):
                run.hazards.put({"d": 0.0, "big": true, "kind": kinds[lying % kinds.size()], "seed": lying, "look": run.scenery.look_now()}, -60.0 - 30.0 * i)
                lying += 1
        "pack": run.packs.form(90.0)
        "big_rocket":
            for q in [["rocket", 4], ["warhead", 3], ["rack", 3]]:
                Game.state.owned[q[0]] = range(int(q[1]) + 1)
                Game.state.fit[q[0]] = int(q[1])
            run.rig.apply()
            Game.state.rockets = Game.rack()
            run.rockets.fire()
        "bike", "bike_smg": run.raiders.spawn_pack(3, {"kinds": [k, k, k]})
        _: run.raiders.force(k)

func _drive(run: Node) -> void:
    var was := ""
    var t := 0.0
    while is_instance_valid(run) and main.current == run and run.over == "" and t < 400.0:
        await get_tree().process_frame
        if not is_instance_valid(run) or main.current != run: break
        t += get_process_delta_time()
        if run.mode == "drive": run._ai_drive()
        var now: String = "%s%s" % [run.ramp_drive.doing, " with raiders" if run.raiders.busy() else ""]
        if now != was: mark("the road %s" % now)
        was = now
        Game.state.health = maxf(Game.state.health, Game.max_health() * 0.3)
        if beaten and t > 8.0 and run.ramp_drive.doing == "" and run.prog < run.miles - 3.0:
            run.prog = run.miles - 2.5
            for part in [run.scenery, run.signs, run.ramps, run.depots, run.exits]: part.jump()
            var i := 0
            for z in Game.car().zones:
                Game.state.dmg[z] = [1.0, 0.7, 0.2][i % 3]
                i += 1
            for pane in Game.car().panes: Game.state.glass[pane] = 0.6
            run.rig.show_damage(run)
    mark("the end")
    await _wait(4.0)
    if beaten:
        mark("garage again")
        main.go("garage")
        await _wait(3.0)

# ---------- names for what the graphics chip gets: a mesh is known by its size, a picture by its shape
func _names() -> void:
    for n in fresh:
        if not is_instance_valid(n): continue
        if n is MultiMeshInstance3D and n.multimesh: _mesh(n.multimesh.mesh, n)
        elif n is CPUParticles3D or n is MeshInstance3D: _mesh(n.mesh, n)
        if n is GeometryInstance3D: _mat(n.material_override, n)
        if n is TextureRect: _pic(n.texture)
    fresh.clear()

func _mesh(m: Mesh, n: Node) -> void:
    if m == null or known.has(m.get_rid()): return
    known[m.get_rid()] = true
    var home := n.get_parent()      # (who has it, for a node without a name of its own)
    while home and (home.get_script() == null or home.get_script().get_global_name() == &""): home = home.get_parent()
    var called := "%s (%s%s)" % [m.resource_path.get_file() if m.resource_path != "" else m.get_class(), String(home.get_script().get_global_name()) + "/" if home else "", n.name]
    for i in range(m.get_surface_count()):
        _mat(m.surface_get_material(i), n)
        if names_to == "": continue
        var d := RenderingServer.mesh_get_surface(m.get_rid(), i)
        for k in ["vertex_data", "attribute_data", "index_data"]:
            if d.has(k) and not d[k].is_empty(): _put(sizes, str(d[k].size()), called)
        for l in d.get("lods", []): _put(sizes, str(l.index_data.size()), called + " simpler")

func _put(to: Dictionary, k: String, what: String) -> void:
    if not to.has(k): to[k] = []
    if to[k].size() < 6 and not to[k].has(what): to[k].append(what)

func _mat(m: Material, _n: Node) -> void:
    if m == null or known.has(m.get_rid()): return
    known[m.get_rid()] = true
    if m is ShaderMaterial and m.shader:
        for u in m.shader.get_shader_uniform_list():
            var v = m.get_shader_parameter(u.name)
            if v is Texture: _pic(v, String(u.name))
    elif m is BaseMaterial3D:
        for i in range(BaseMaterial3D.TEXTURE_MAX): _pic(m.get_texture(i), "a plain material's")

func _pic(t: Texture, as_ := "") -> void:
    if t == null or not t is Texture2D: return
    _put(pics, "%dx%d" % [t.get_width(), t.get_height()], "%s %s" % [as_, t.resource_path.get_file() if t.resource_path != "" else t.get_class()])
