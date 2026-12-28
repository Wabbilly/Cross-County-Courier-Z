extends "res://tools/playtest/newplayer.gd"
# Plays brand new saves through the guided start (note N51), from the title to the first upgrade, doing what each step says after a moment, with the drivers of
# newplayer.tscn (--who=soso):
#   XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --path . res://tools/playtest/guided.tscn -- --who=soso --careers=14 --seed=1
# With pictures of every step (one save; the command of newcomer.tscn, with this scene):  --out=/tmp/guided   [--notch=55,30]
# --look=3 is how many seconds the player looks at a menu before he presses. --part=gun buys the gun, --part=engine the engine, else by turns.
# One GUIDED line per save: seconds from Start to the end of the guide, the run's own seconds, the steps in the order they came, the cash after the run and after
# Service, what was on offer, what was bought and what is left.

var main: Node
var out := ""
var shots := 0
var busy := false
var clock := 0.0
var held := 0.0
var last := ""
var seen_ := []

func _process(dt: float) -> void: clock += dt

func _go() -> void:
    SettingsSheet.pretend_phone = true      # (the words for a phone)
    out = String(arg.get("out", ""))
    if out != "": DirAccess.make_dir_recursive_absolute(out)
    if DisplayServer.get_name() != "headless": RenderingServer.render_loop_enabled = false      # (drawn only for the pictures; needs --fixed-fps)
    main = load("res://scripts/main.gd").new()
    add_child(main)
    for c in range(int(arg.get("careers", "1"))):
        await _save(int(arg.seed) + c)
    get_tree().quit()

func _wait(secs: float) -> void:
    for i in range(int(secs * 30.0)): await get_tree().process_frame

func _snap(what: String) -> void:
    if out == "" or DisplayServer.get_name() == "headless" or seen_.has(what): return
    seen_.append(what)
    busy = true
    RenderingServer.render_loop_enabled = true
    for i in range(4): await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [out, shots, what])
    shots += 1
    RenderingServer.render_loop_enabled = false
    busy = false

func _find(root: Node, got: Array) -> Array:
    if root is Button and root.is_visible_in_tree() and not root.disabled: got.append(root)
    for c in root.get_children(): _find(c, got)
    return got

func _yellow() -> Button:
    var all := _find(main.current, []).filter(func(b): return b.custom_minimum_size.y == 62.0 and b.get_child_count() > 0)
    return all[-1] if not all.is_empty() else null

func _save(sd: int) -> void:
    _faults()
    rng.seed = sd * 991
    rolls = {}
    seed(sd * 77)
    Game.new_game(Game.start_town, false, true)
    var res := {"seed": sd, "steps": [], "ends": []}
    main.go("title")
    await _wait(1.0)
    var from := clock
    _yellow().pressed.emit()
    var road := 0.0
    var runs_ := 0
    for step in range(60):
        await _wait(float(arg.get("look", "3")) if main.screen != "run" else 0.1)
        if Guide.now() == "" and main.screen != "run":
            await _snap("done")
            break
        if main.screen == "run":
            runs_ += 1
            var at := clock
            var run: Node = main.current
            if runs_ == 1: res.loads = Game.state.cargo.map(func(j): return "%s to %s $%d" % [j.name, j.dest, int(j.pay)])
            last = ""
            while not run.hud.has("done"):
                await _hands(run)
                await get_tree().process_frame
            res.ends.append(String(Game.last_summary.kind))
            if runs_ == 1:
                res.steps = run.guide.shown
                res.health = int(100.0 * float(Game.state.health) / Game.max_health())
                res.cash_after_run = int(Game.state.cash)
                res.bill = int(Depot.bill())
                res.tag = Depot.afford().get("name", "")
            road += clock - at
            await _wait(2.0)
            await _snap("after_the_run")
            _yellow().pressed.emit()
            continue
        var g: Node = main.current
        if main.screen == "garage" and Guide.now() == "buy" and g._guide_home():
            await _snap("engine")
            var all := Guide.offer(float(Game.state.cash))
            if not res.has("offer"): res.offer = all.map(func(p): return "%s $%d" % [p.name, int(p.cost)])
            if not res.has("cash_after_service"): res.cash_after_service = int(Game.state.cash)
            var want: String = arg.get("part", ["engine", "gun"][sd % 2])
            if all.any(func(p): return p.slot == want): g._guide_choose(want)
            await _wait(1.5)
            await _snap(want)
            res.bought = g._guide_pick().name
        elif main.screen == "garage": await _snap("%s%s" % [g.tab, "_paid" if g.tab == "service" and Depot.bill() <= 0.0 else ""])
        else: await _snap(main.screen)
        var y := _yellow()
        if y == null: break
        y.pressed.emit()
        if Guide.now() == "later" and not res.has("later"):
            res.later = true
            res.cash_after_service = int(Game.state.cash)
    res.secs = int(clock - from)
    res.road_secs = int(road)
    res.runs = runs_
    res.left = int(Game.state.cash)
    res.over = Guide.now() == ""
    print("GUIDED ", JSON.stringify(res))

# The driver, with a hand free for what the line under the gauges says.
func _hands(run) -> void:
    if run.ramp_drive.doing == "in":      # (he watches the car come down the ramp)
        return
    var id: String = run.hud.hints.id
    held = held + 1.0 / 30.0 if id == last else 0.0
    if id != last and last != "": run.hud_ctl.down["wheel"] = false
    last = id
    if id != "" and run.hud.hints.modulate.a > 0.95 and not busy: await _snap("road_" + id)
    if run.mode == "gun":
        run.aim_down = id == "swap" and held > 1.2 and fmod(held, 1.6) > 0.3
        var tgt = run._nearest(1.0, Game.gun_range(), run.car_x + 1.1, false, true)
        if run.guns.ring:
            tgt = run.guns.ring.pick(Game.gun_range())
            if tgt != null and id == "swap": run.guns.aim_toward(run.guns.aim_at(run.bend.point(run.guns._mid(tgt))), 0.1, 0.05)
        elif tgt != null and id == "swap": run.aim.x = clampf(atan2(-(tgt.z + run.carriage.position.x), maxf(0.02, tgt.x - run.car_x - 1.12)), -1.3, 1.5)
        if id == "back" and held > 1.3:
            run.aim_down = false
            run.hud_ctl.tap("swap")
        return
    _bot(run)
    match id:
        "steer":
            if held > 0.8:      # a lane over and back
                run.hud_ctl.down["wheel"] = true
                run.car_tx = clampf(run.car_x + (2.6 if fmod(held, 2.0) < 1.0 else -2.6), -5.5, 5.5)
        "fire": run.fire_held = held > 1.0
        "gun": if held > 1.4: run.hud_ctl.tap("swap")
