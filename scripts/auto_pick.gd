class_name AutoPick
extends RefCounted
# Auto-pick (note N52): the switch on top of Jobs, on unless the player turns it off. At every depot visit it loads the best set of jobs into the empty
# spots, once, when the garage opens. It never swaps out a load that is on board, and what the player takes off stays off for that visit: state.auto in the
# save remembers that this visit was filled. Not in Game.finish_run, because the board after a run shows what the run did, and Save the load
# (scripts/save_load.gd) can still put cargo back and move the car.
# What "best" is: while the player is new (Early.leads) only loads that are done in one drive, the best paid ones going the same way. After that the
# best paid set that goes the same way, as Depot.best_fill always worked it out.

# done = this visit was filled, picked = ids of what was loaded for the player on this visit, seen = he has been shown them
static func fresh() -> Dictionary: return {"done": false, "picked": [], "seen": false}

static func on() -> bool: return bool(Game.state.settings.get("auto_pick", true))
static func due() -> bool: return on() and not bool(Game.state.auto.done)      # the garage has not been opened on this visit yet

static func visit() -> void: if due() or (Guide.picking() and not bool(Game.state.auto.done)): fill()      # (the guided start picks its load whatever the switch says)

static func flip() -> void:      # the switch. Off clears nothing, on fills the empty spots right away
    Game.state.settings.auto_pick = not on()
    if on(): fill()
    else: Game.save_game()

static func fill() -> void:
    var got := picks()
    Depot.take(got)
    var A: Dictionary = Game.state.auto
    A.done = true
    if not got.is_empty(): A.seen = false
    for j in got: A.picked.append(int(j.id))
    Game.save_game()

# The player has changed cars (CarChange.into): what was picked for the other one is back on the board, and it is picked again for this one. off = ids of what he had taken off himself: that stays off.
static func again(off: Array) -> void:
    var got := picks(func(j): return not off.has(int(j.id)))
    Depot.take(got)
    Game.state.auto.merge({"done": true, "picked": off + got.map(func(j): return int(j.id)), "seen": got.is_empty()}, true)

# What waits here comes first (scripts/waiting.gd), then the best of the board that goes the same way. want = a rule a load has to pass to be looked at.
static func picks(want := func(_j): return true) -> Array:
    if Guide.picking() and not Guide.loads().is_empty(): return Guide.loads()      # a new player's very first trip (scripts/guide.gd)
    var first := Waiting.first(want)
    return first + Depot.with_loads(Waiting.loaded(first), _best.bind(want))

static func _best(want: Callable) -> Array:
    if not Early.leads(): return Depot.best_fill(want)
    var easy := Depot.best_fill(func(j): return want.call(j) and Early.easy(j))
    if not easy.is_empty() or not Game.state.cargo.is_empty(): return easy
    var best := {}      # nothing easy on this board: the one with the fewest fuel stops, then the best paid, and no trailer
    var stops := 0
    for j in Spots.board():
        var r: Dictionary = Game.job_reach(j)
        if j.slot == "trailer" or not r.ok or not want.call(j): continue
        var n: int = r.stops.size()
        if best.is_empty() or n < stops or (n == stops and float(j.pay) > float(best.pay)):
            best = j
            stops = n
    return [] if best.is_empty() else [best]

static func picked(j: Dictionary) -> bool: return Game.state.auto.picked.any(func(id): return int(id) == int(j.id))      # (numbers come back from the save as floats)

# Loaded for him on this visit, still on board, and he has not been shown it yet: the next step leads to Jobs.
static func unseen() -> bool: return not bool(Game.state.auto.seen) and Game.state.cargo.any(picked)
static func saw() -> void:
    if Game.state.auto.picked.is_empty() or bool(Game.state.auto.seen): return
    Game.state.auto.seen = true
    Game.save_game()

# What the button to Jobs is called: "Pick jobs" only where that is still to be done.
static func to_jobs() -> String:
    if due(): return "Load the car"
    return "Pick jobs" if Game.state.cargo.is_empty() else "See your loads"

# ---------- the switch on the title's line, as tall as a finger. Green is on, the same as the switches in Settings (UI.switch)
const SIZE := Vector2(134, 44)
static func button(act: Callable) -> Control:
    var lit := on()
    var b := UI.skin_button("spot", "Auto-pick: %s" % ("on" if lit else "off"))
    b.size = SIZE
    b.draw.connect(func():
        var y := SIZE.y / 2.0
        var ink := UI.INK if lit else UI.MUT
        b.draw_string(UI.font("bold"), Vector2(12, y + 6), "Auto-pick", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink)
        var r := Rect2(SIZE.x - 51.0, y - 11.0, 41, 22)
        b.draw_style_box(UI.box(UI.MARK if lit else Color("0d0e0f"), 11, 0, UI.LINE), r)
        var knob := Vector2(r.end.x - 11.0 if lit else r.position.x + 11.0, y)
        b.draw_circle(knob + Vector2(0, 1), 8.6, Color(0, 0, 0, 0.35), true, -1.0, true)
        b.draw_circle(knob, 8.0, ink, true, -1.0, true))
    b.pressed.connect(act)
    var place := UI.space(SIZE.x, 30)      # (the line is 30 high)
    place.mouse_filter = Control.MOUSE_FILTER_PASS
    b.position = Vector2(0, -8)
    place.add_child(b)
    return place
