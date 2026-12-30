extends "res://tools/playtest/hunt.gd"
# Plays the real game by pressing whatever there is, at random: every button of every page, fingers anywhere, the app sent away and fetched back, with a driver who gets somewhere in
# between. It looks for what no check thought of: an error of the engine, a page without a way out, a number that cannot be, words that are none, a save that comes back different.
#   XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --path . res://tools/playtest/monkey.tscn -- --seed=1 --steps=600 --from=new
# --from=    the save it starts with: new | old | broke | wreck | rich | mid | late (START below)      --who=rough|soso|bot  the driver      --drive=pickup  another car
# --window=  the glass it presses on, 1206x2622 for a big phone. Left out, every seed has its own out of SHAPES: two phones, a small phone, an iPad.
# --say=1    prints every step. The same seed does the same again. Every finding is one line, MONKEY FOUND, with the last steps before it; "MONKEY OK" at the end if there was none.

const START := ["new", "old", "broke", "wreck", "rich", "mid", "late"]
const SHAPES := [Vector2i(1206, 2622), Vector2i(1290, 2796), Vector2i(750, 1334), Vector2i(1668, 2420)]
const BAD_WORDS := ["null", "<", "nan", "inf ", "%s", "%d", "%.", "{", "}", "res://", "—", "$-", "-$0", "@", "\\n", "[]", "()"]

var main: Node
var dice := RandomNumberGenerator.new()
var last: Array = []          # the last steps
var covered := {}             # buttons that were touched and did not answer
var top: Control              # a page that lies over the others. While it is there, only its own buttons can be pressed
var pages := {}               # which pages it has seen
var pressed_names := {}
var runs := {}                # how the runs ended
var stuck := 0
var step := 0

func _go() -> void:
    _faults()
    OS.add_logger(ear)
    dice.seed = int(arg.seed) * 7919
    var glass: PackedStringArray = arg.get("window", "").split("x")
    get_tree().root.size = Vector2i(int(glass[0]), int(glass[1])) if glass.size() == 2 else SHAPES[int(arg.seed) % SHAPES.size()]      # (without a screen the window is a square of 64)
    await _frames(2)
    seed(int(arg.seed) * 77)
    _begin(arg.get("from", "new"))
    main = load("res://scripts/main.gd").new()
    add_child(main)
    main.go("title" if arg.get("from", "new") == "new" else "garage")
    await _frames(10)
    var t0 := Time.get_ticks_msec()
    for i in range(int(arg.get("steps", "600"))):
        step = i
        if is_instance_valid(main.current) and main.screen == "run" and main.current.over == "": await _on_the_road()
        else: await _in_a_menu()
        _heard()
        if Time.get_ticks_msec() - t0 > int(arg.get("minutes", "30")) * 60000:
            print("MONKEY time is up after %d steps" % i)
            break
    print("MONKEY seed %s from %s on %s: %d steps, %d pages %s, %d different buttons, runs %s, cash %d, day %.1f, at %s" % [arg.seed, arg.get("from", "new"), get_tree().root.size, step + 1, pages.size(), pages.keys(), pressed_names.size(), runs, int(Game.state.cash), float(Game.state.day), Game.state.at])
    for k in covered: if covered[k][0] >= 3 and covered[k][0] == covered[k][1]: print("MONKEY never answered: %s (%d times), over it: %s" % [k, covered[k][0], covered[k].slice(2, 4)])
    get_tree().quit(0 if found.is_empty() else 1)

func _frames(n: int) -> void: for i in range(n): await get_tree().process_frame

# A save to begin with.
func _begin(kind: String) -> void:
    if kind == "new":
        Game.new_game(Game.start_town, false, true)
        return
    var homes: Array = Game.towns.keys().filter(func(id): return Game.towns[id].depot and (kind in ["mid", "late"] or Game.regions.tier_of(id) < 3))
    Game.new_game(homes[dice.randi() % homes.size()])
    var share: float = {"mid": 0.5, "late": 1.0}.get(kind, 0.0)
    if kind in ["mid", "late"]:
        Game.state.gates = Game.regions.guarded()
        Game.gates_changed()
    Game.state.cash = 1e7
    for slot in Game.slots(): for k in range(1, int(round((Game.CFG.slots[slot].parts.size() - 1) * share)) + 1): Game.buy_part(slot, k)
    Game.state.stats.miles = {"old": 5000.0, "mid": 3000.0, "late": 12000.0}.get(kind, 800.0)
    Game.state.runs = 20
    Game.state.merge({"cash": {"broke": 3.0, "wreck": 150.0, "rich": 5e6, "late": 80000.0}.get(kind, 900.0), "health": Game.max_health(), "gas": Game.tank_gal(), "ammo": Game.ammo_max(), "rockets": Game.rack()}, true)
    if kind == "broke": Game.state.merge({"health": 4.0, "gas": 0.4, "ammo": 0.0, "rockets": 0}, true)
    if kind == "wreck":
        Game.wreck_damage()
        for z in Game.car().zones: Game.state.dmg[z] = 1.0
        Game.state.health = 1.0
    Game.refresh_board()

func _do(what: String) -> void:
    last.append("%d %s: %s" % [step, _page(), what])
    if last.size() > 14: last.pop_front()
    if arg.has("say"): print("MONKEY ", last[-1])

func _tag() -> String: return "MONKEY"
func _where_now() -> String: return "after %s" % "\n            ".join(last)

func _page() -> String:
    if not is_instance_valid(main.current): return "?"
    if main.screen == "garage": return "garage %s" % str(main.current.get("tab"))
    return main.screen

# ---------- menus
func _shown(n: Node, out: Array) -> Array:
    if n is CanvasItem and not n.visible: return out
    if n is CanvasLayer and not n.visible: return out
    if n is BaseButton and not n.disabled and n.is_visible_in_tree(): out.append(n)
    for c in n.get_children(): _shown(c, out)
    return out

func _spot(b: Control) -> Vector2: return b.get_viewport().get_screen_transform() * b.get_global_transform_with_canvas() * (b.size * 0.5)

func _touch(at: Vector2, down: bool, finger := 0) -> void:
    var ev := InputEventScreenTouch.new()
    ev.index = finger
    ev.position = at
    ev.pressed = down
    Input.parse_input_event(ev)

func _tap(at: Vector2, finger := 0) -> void:
    _touch(at, true, finger)
    await _frames(1 + dice.randi() % 3)
    _touch(at, false, finger)
    await _frames(1 + dice.randi() % 4)

func _drag(from: Vector2, to: Vector2, finger := 0) -> void:
    _touch(from, true, finger)
    await _frames(1)
    var n := 2 + dice.randi() % 8
    for i in range(n):
        var ev := InputEventScreenDrag.new()
        ev.index = finger
        ev.position = from.lerp(to, (i + 1.0) / n)
        ev.relative = (to - from) / n
        Input.parse_input_event(ev)
        await _frames(1)
    _touch(to, false, finger)
    await _frames(1)

func _somewhere() -> Vector2: return Vector2(dice.randf(), dice.randf()) * Vector2(get_tree().root.size)

func _name_of(b: Control) -> String:
    var t: String = String(b.get("text")) if b.get("text") != null else ""
    if t.strip_edges() == "": t = b.accessibility_name
    if t.strip_edges() == "": t = str(b.name)
    return t.replace("\n", " ").left(60)

func _in_a_menu() -> void:
    pages[_page()] = int(pages.get(_page(), 0)) + 1
    var there := _shown(get_tree().root, [])
    if is_instance_valid(top) and top.is_visible_in_tree():
        var on_top := there.filter(func(b): return top.is_ancestor_of(b))
        if not on_top.is_empty(): there = on_top
    var win := Rect2(Vector2.ZERO, Vector2(get_tree().root.size))
    var way := dice.randf()
    if there.is_empty():
        stuck += 1
        await _frames(10)
        if stuck == 40: _find("no button to press on %s" % _page())
        if stuck > 40: main.go("garage")
        return
    stuck = 0
    if way < 0.05: 
        _do("a finger somewhere")
        await _tap(_somewhere())
    elif way < 0.12:
        _do("a drag")
        await _drag(_somewhere(), _somewhere())
    elif way < 0.14: await _away()
    elif way < 0.15:
        _do("the phone's back key")
        get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
        await _frames(2)
    else:
        var b: BaseButton = there[dice.randi() % there.size()]
        if there.size() > 1 and dice.randf() < 0.5:      # what it has not pressed yet, first
            var new := there.filter(func(q): return not pressed_names.has(_page() + "/" + _name_of(q)))
            if not new.is_empty(): b = new[dice.randi() % new.size()]
        var n := _name_of(b)
        var id := _page() + "/" + n
        pressed_names[id] = true
        for up in _scrolls(b): up.ensure_control_visible(b)
        await _frames(2)
        if not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled: return
        if not win.has_point(_spot(b)):
            _do("[%s] is off the screen" % n)
            covered[id] = covered.get(id, [0, 0])
            covered[id][0] += 1
            covered[id][1] += 1
            return
        _do("[%s]" % n)
        var got := [false]
        var cb := func(): got[0] = true
        b.pressed.connect(cb)
        await _tap(_spot(b))
        covered[id] = covered.get(id, [0, 0])
        covered[id][0] += 1
        if not got[0]:
            covered[id][1] += 1
            var over: Control = get_tree().root.gui_get_hovered_control()
            if over and not over.is_ancestor_of(b): top = over
            if over: covered[id].append("%s at %s" % [over.get_class() if over.get_script() == null else over.get_script().resource_path.get_file(), str(over.get_global_rect())])
        if is_instance_valid(b) and b.pressed.is_connected(cb): b.pressed.disconnect(cb)
    await _frames(dice.randi() % 6)
    _numbers()
    if main.screen in ["garage", "map"]: _depot()
    _words(get_tree().root)
    if step % 25 == 0: _again()

func _scrolls(b: Node) -> Array:
    var out := []
    var n := b.get_parent()
    while n:
        if n is ScrollContainer: out.append(n)
        n = n.get_parent()
    return out

func _away() -> void:
    _do("the app goes to the back and comes again")
    for w in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]: get_tree().root.propagate_notification(w)
    await _frames(1 + dice.randi() % 5)
    for w in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN]: get_tree().root.propagate_notification(w)
    await _frames(2)

# The save is written and read again: does the same come back?
func _again() -> void:
    if main.screen == "run" or not Game.has_method("save_game"): return
    var before: Dictionary = JSON.parse_string(JSON.stringify(Game.state))
    Game.save_game()
    if not Game.load_game():
        _find("the save cannot be read again")
        return
    var after: Dictionary = JSON.parse_string(JSON.stringify(Game.state))
    for k in before:
        if not after.has(k): _find("the save loses \"%s\"" % k)
        elif JSON.stringify(before[k]) != JSON.stringify(after[k]): _find("the save changes \"%s\"" % k)
    main.go(main.screen)      # (the page holds on to the loads it showed)

# ---------- on the road
func _on_the_road() -> void:
    var run: Node = main.current
    pages["run"] = int(pages.get("run", 0)) + 1
    was_prog = run.prog
    var way := dice.randf()
    var frames := 10 + dice.randi() % 120
    if get_tree().paused or way < 0.25:
        var there := _shown(get_tree().root, [])
        there = there.filter(func(b): return not String(_name_of(b)).to_lower().contains("quit") or dice.randf() < 0.1)
        if not there.is_empty():
            var b: BaseButton = there[dice.randi() % there.size()]
            _do("[%s]" % _name_of(b))
            pressed_names["run/" + _name_of(b)] = true
            await _tap(_spot(b), dice.randi() % 2)
        if get_tree().paused:
            await _frames(3)
            return
    elif way < 0.33:
        _do("a drag")
        await _drag(_somewhere(), _somewhere(), dice.randi() % 3)
    elif way < 0.36:
        _do("a finger somewhere")
        await _tap(_somewhere(), dice.randi() % 3)
    elif way < 0.37: await _away()
    elif way < 0.42: await _many(run)
    for i in range(frames):
        if not is_instance_valid(run) or main.current != run or run.over != "" or get_tree().paused: break
        _bot(run)
        await get_tree().process_frame
    if is_instance_valid(run) and main.current == run and run.over != "":
        var how := "%s" % run.over
        runs[how] = int(runs.get(how, 0)) + 1
        _do("the run is over: %s" % run.over)
        await _frames(40)
    _words(get_tree().root)

# Two to five fingers at once, lifted in any order. Now and then the phone takes the glass away and never says that one was lifted: then the same number comes down again.
func _many(run: Node) -> void:
    _do("several fingers")
    run.brake = 0.0      # (what the driver of this test held)
    run.push = 0.0
    var at := {}
    for i in range(2 + dice.randi() % 4):
        at[i] = _somewhere()
        _touch(at[i], true, i)
        await _frames(1 + dice.randi() % 3)
    for k in range(4 + dice.randi() % 12):
        var i: int = at.keys()[dice.randi() % at.size()]
        if dice.randf() < 0.1:
            at[i] = _somewhere()
            _touch(at[i], true, i)
        else:
            var ev := InputEventScreenDrag.new()
            ev.index = i
            ev.relative = Vector2(dice.randf_range(-90.0, 90.0), dice.randf_range(-90.0, 90.0))
            at[i] += ev.relative
            ev.position = at[i]
            Input.parse_input_event(ev)
        await _frames(1)
    while not at.is_empty():
        var i: int = at.keys()[dice.randi() % at.size()]
        _touch(at[i], false, i)
        at.erase(i)
        await _frames(1)
    if is_instance_valid(run) and main.current == run and run.over == "" and not get_tree().paused:
        if not run.hud_ctl.touches.is_empty(): _find("the dash still knows a finger on %s with all of them up" % ", ".join(run.hud_ctl.touches.values().map(func(q): return q.w)))
        elif run.brake > 0.0 or run.push > 0.0: _find("the wheel leans with all fingers up")
    if is_instance_valid(run):
        was_prog = run.prog
        was_ramp = run.ramp_drive.doing

# ---------- words
func _words(n: Node) -> void:
    if n is CanvasItem and not n.visible: return
    if n is CanvasLayer and not n.visible: return
    var t := ""
    if n is Label or n is Button: t = n.text
    elif n is RichTextLabel: t = n.get_parsed_text()
    elif n is LineEdit: t = n.placeholder_text
    if t != "":
        for w in BAD_WORDS: if t.to_lower().contains(w): _find("words on %s: \"%s\" has \"%s\" (%s)" % [_page(), t.left(120).replace("\n", "|"), w, n.get_class()])
    for c in n.get_children(): _words(c)
