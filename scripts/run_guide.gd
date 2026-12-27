class_name RunGuide
extends Control
# The guided run (note N51): what a new player needs on the road, each shown once: steer, FIRE, take the gun and come back, shake one off, and that the car takes
# its exit by itself. The lines stand where the hints stand and are shown by them (scripts/run_hints.gd asks next() while this leads, so there is never a
# hint and a step at once), a danger still sends them away, and nothing pauses. This file decides what is next, points at the control, brings what the step
# needs, and draws Skip. A step the player lets pass goes by itself, and near the depot the last one comes whatever is left.
#
# What it does to the road: no race, roadblock or raiders on this run, and small zombies that were due next come a little earlier (Run.small_ones, Run.side_one).
# None is added: the clock gets their time back, the way the road director does it.

var run: Node
var C: Dictionary = Game.CFG.guide
var on := false                # it leads this run
var had := {}                  # steps that are over
var t := 0.0                   # seconds of road without a step on screen, since the last one
var aimed := 0.0
var tries := 0
var since_try := 0.0
var fire_t := 0.0
var brought := false
var clock := 0.0
var shown := []                # the steps in the order they came (tests, pictures)

func setup(r: Node) -> void:
    run = r
    on = Guide.now() == "first"
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_process(on)

func clear_road() -> void:      # (once the run's events have been rolled)
    if not on: return
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()

func skip() -> void:
    if not on: return
    Guide.skip()
    on = false
    run.hud.hints.let_go()
    set_process(false)
    queue_redraw()

# ---------- which step is next
func grabbed() -> bool: return run.zs.any(func(z): return z.st == "grab")

func stop_secs() -> float:      # until the lane of the depot this run ends at opens
    var e: RunExits = run.exits
    return e.road_left() / run.mi_per_sec / maxf(0.3, run.speed) if not e.next.is_empty() and e.kind(e.next) == "stop" else INF

func next() -> String:
    if run.over != "": return ""
    if not had.has("own_exit") and stop_secs() < float(C.end): return "own_exit"
    if not had.has("grab") and now("grab"): return "grab"      # one took hold by itself: that is the moment
    var id := waiting()
    return id if id != "own_exit" and id != "" and now(id) else ""

func waiting() -> String:      # the first step that is not over
    for id in C.order: if not had.has(id): return id
    return ""

func now(id: String) -> bool:
    var driving: bool = run.mode == "drive"
    match id:
        "steer": return driving
        "fire": return driving and (fire_t > float(C.fire_by) or run.hud.hints.in_sights())
        "gun": return driving and not grabbed()
        "swap": return not driving
        "back": return not driving
        "grab": return driving and grabbed()
        "own_exit": return true
    return false

func done(id: String) -> bool:      # he has got it
    match id:
        "gun": return run.mode == "gun"
        "swap": return aimed >= float(C.aimed)
        "back": return run.mode == "drive"
        "grab": return not grabbed()
    return false

func ended(id: String) -> void:
    had[id] = true
    shown.append(id)
    if id == "gun" and run.mode == "drive":      # he stays at the wheel: nothing about the gun then
        for k in ["swap", "back"]: had[k] = true

# ---------- every frame
func _process(dt: float) -> void:
    clock += dt
    queue_redraw()
    if run.over != "" or run.ramp_drive.doing != "": return
    if run.mode == "gun":      # he found it by himself
        if run.hud.hints.id != "gun": had["gun"] = true
        if run.fire_held or run.aim_down: aimed += dt
    elif had.has("swap") and run.hud.hints.id != "back": had["back"] = true
    var id := waiting()
    if id == "fire":
        fire_t += dt
        if not brought:      # somebody to shoot at
            brought = true
            if _room(1): run.small_ones(1)
    if id == "grab" and run.mode == "drive" and not grabbed():
        since_try += dt
        if tries == 0 or since_try > float(C.grab_wait):
            if tries >= int(C.grab_tries) or not _room(1): had["grab"] = true      # nobody got hold of the car. The hint stays for the first time somebody does
            else:
                tries += 1
                since_try = 0.0
                run.side_one(float(C.grab_from))

func _room(n: int) -> bool: return not run.calm and run.director._room_for_zombies(n)

# ---------- pointing at the control
func skip_rect() -> Rect2: return GuideCard.skip_rect(run.hud_ctl.size, run.hud_ctl.safe_top)

func _draw() -> void:
    if not on or run.over != "": return
    GuideCard.paint_skip(self, skip_rect(), run.hud_ctl.down.get("skip", false))
    var h: RunHints = run.hud.hints
    if h.id == "" or h.modulate.a <= 0.02: return
    var hud: RunHud = run.hud_ctl
    match h.id:
        "fire": _point(hud._c_fire(), 42.0, h.modulate.a, true)
        "gun", "back": _point(hud._c_swap(), 29.0, h.modulate.a, true)
        "swap": _point(hud._c_fire(), 42.0, h.modulate.a, false)
        "steer": _point(hud._c_wheel(), 80.0, h.modulate.a, false)

func _point(c: Vector2, r: float, a: float, arrow: bool) -> void:      # a ring that breathes, and an arrow beside it
    var k := 0.5 - 0.5 * cos(clock * 5.0)
    draw_arc(c, r + 1.5, 0, TAU, 48, Color(0, 0, 0, 0.5 * a), 6.0, true)
    draw_arc(c, r + 1.5, 0, TAU, 48, Color(UI.INK, a), 3.4, true)
    draw_arc(c, r + 4.0 + 9.0 * k, 0, TAU, 48, Color(UI.INK, a * 0.6 * (1.0 - k)), 3.0, true)
    if not arrow: return
    var tip := c + Vector2(r + 9.0 + 5.0 * k, 0)
    var head := PackedVector2Array([tip, tip + Vector2(17, -13), tip + Vector2(17, -5), tip + Vector2(34, -5), tip + Vector2(34, 5), tip + Vector2(17, 5), tip + Vector2(17, 13)])
    draw_colored_polygon(head, Color(UI.INK, a))
    head.append(head[0])
    draw_polyline(head, Color(0, 0, 0, 0.7 * a), 2.0, true)
