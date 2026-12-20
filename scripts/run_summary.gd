class_name RunSummary
extends Control
# What the player sees when a run is over: arrived, wrecked or out of gas. The car stands in the garage of the depot it ended
# up at, with the tally on a chalkboard and one button for what to do about it. run.gd adds it and calls open(), which also
# settles the run (pay, tow, damage, save) through Game.finish_run.

const CHALK := Color("f2f1e8")
const DUST := Color("c3cbc2")
const GOLD := Color("ffd45e")
const SORE := Color("ff8f78")
const VIEW := [2.62, 0.157, 7.4, Vector3(0.1, 0.85, -0.4)]      # turn, height, distance, what it looks at

var run: Node3D
var sum := {}
var frame: ScreenFrame
var room: GarageRoom
var cam: Camera3D
var list: VBoxContainer
var total: Label
var counted := 0.0
var net := 0.0

func open(r: Node3D) -> void:
    run = r
    var over: String = run.over
    Sfx.stop_engine()
    run.race._hide_banner()
    sum = Game.finish_run(over, {"driven": run.driven(), "stop": run.exits.taken.get("town", run.run.to), "kills": run.kills, "lost": run.lost, "events": run.events, "cash0": run.cash0})
    Store.run_ended(sum)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    for c in get_parent().get_children():      # the HUD is done
        if c != self and c is CanvasItem: c.visible = false
    _scene()
    frame = ScreenFrame.new()
    frame.curtains = true
    frame.says = {"jobs": "Continue in %s" % Game.towns[sum.at].name}
    frame.alert = ScreenFrame.needs_service()
    add_child(frame)
    frame.plate.visible = false
    frame.bottom.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0), 0, 12))
    frame.sheet.add_theme_constant_override("separation", 10)
    frame.tab_picked.connect(func(id: String):
        if id == "map": run.get_parent().go("map")
        else: run.get_parent().go("garage", {"tab": id}))
    _board()
    _next()
    var t := create_tween()      # the total counts up; nothing waits for it
    t.tween_interval(0.25)
    t.tween_method(_count, 0.0, net, 0.9 if absf(net) > 1.0 else 0.01).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
    if over == "arrive" and not sum.delivered.is_empty():
        Sfx.play("cash")

# ---------- the garage behind it, in place of the road
func _scene() -> void:
    room = GarageRoom.new()
    run.add_child(room)
    room.set_town(String(Game.towns[sum.at].name))
    var rig := CarRig.new()
    room.add_child(rig)
    for id in ["Window_FL_Mesh", "Window_RL_Mesh", "Window_R_Long_Mesh"]:      # see scripts/garage.gd
        if rig.part(id): rig.part(id).position = Vector3.ZERO
    for id in ["Crew_Driver", "Crew_Gunner", "Crew_Driver_Arms", "Crew_Gunner_Arms"]:
        if rig.part(id): rig.part(id).visible = false
    room.place("arrive", Game.look())
    cam = Camera3D.new()
    cam.environment = room.env
    cam.keep_aspect = Camera3D.KEEP_WIDTH
    room.add_child(cam)
    cam.make_current()
    _hide_road()

func _hide_road() -> void:
    for c in run.get_children():
        if c is Node3D and c != room and c.visible: c.visible = false

func _process(_dt: float) -> void:
    if room == null: return
    _hide_road()
    room.aim(cam, frame.open_rect(), VIEW[0], VIEW[1], VIEW[2], VIEW[3])

func _draw() -> void:      # the floor fades into the dark behind the board
    if frame == null: return
    var y := frame.open_rect().end.y
    for i in range(24): draw_rect(Rect2(0, y - 70.0 + i * 6.0, size.x, 6.0), Color(0.03, 0.024, 0.018, i / 23.0))
    draw_rect(Rect2(0, y + 74.0, size.x, size.y), Color(0.03, 0.024, 0.018))

# ---------- the chalkboard
func _board() -> void:
    var b := UI.skinned("chalkb")
    list = UI.vbox(1)
    b.add_child(list)
    frame.sheet.add_child(b)
    b.resized.connect(queue_redraw)
    var town: String = Game.towns[sum.at].name
    var title: String = {"wreck": "Wrecked", "gas": "Out of gas", "turn": "Turned back"}.get(sum.kind, "Delivered to %s" % town if not sum.delivered.is_empty() else "Stopped in %s" % town)
    var head := UI.hbox(8)
    head.add_child(UI.grow(UI.line(title, 27, CHALK if sum.kind in ["arrive", "turn"] else SORE, "chalkb")))
    var when := UI.line(UI.day(float(Game.state.day)).get_slice(",", 0), 18, DUST, "chalk", HORIZONTAL_ALIGNMENT_RIGHT)
    when.custom_minimum_size.x = UI.text_width(when.text, 18, "chalk") + 4.0
    head.add_child(UI.middle(when))
    list.add_child(head)
    if sum.kind == "wreck":
        _words("Towed to %s. The load is gone." % town if not sum.lost.is_empty() else "Towed to %s." % town)
    elif sum.kind == "gas":
        _words("Towed back to %s.%s" % [town, " Your load is still on board." if not Game.state.cargo.is_empty() else ""])
    elif sum.kind == "turn":
        _words("Back in %s.%s" % [town, " Your load is still on board." if not Game.state.cargo.is_empty() else ""])
    elif sum.delivered.is_empty() and sum.lost.is_empty():
        _words("Nothing was due here.", DUST)
    for d in sum.delivered:
        var how: String = "%d%% intact" % int(ceil(float(d.cond))) if float(d.late) <= 0.0 else "%d day%s late" % [int(d.late), "" if int(d.late) == 1 else "s"]
        _row(String(d.name), how, UI.money(d.net))
    for l in sum.lost:
        _row(String(l.name), "lost", "$0", SORE)
    var notes := []
    for e in sum.events:      # "Won the street race: +$80" goes in the sum; anything else is a note
        var text := String(e)
        var amount := text.get_slice(": ", text.count(": ")) if text.contains(": ") else ""
        if amount.begins_with("+$") or amount.begins_with("-$"):
            _row(text.trim_suffix(": " + amount), "", amount.trim_prefix("+"), SORE if amount.begins_with("-") else CHALK)
        elif text.begins_with("Paint can: "): notes.append(text.trim_prefix("Paint can: ").replace(" (", " paint, ").trim_suffix(")") + " cans")
        elif not text.begins_with("New livery") and text != "Roadblock ambush": notes.append(text)
    var gas: float = run.run.get("gas_paid", 0.0)
    if gas > 0.5: _row("Gas before leaving", "", UI.money(-gas), SORE)
    if sum.kind in ["wreck", "gas", "quit"]: _row("Tow truck", "", UI.money(-Game.tow_fee()), SORE)
    var rule := UI.space(0, 9)
    rule.draw.connect(func(): rule.draw_polyline(PackedVector2Array([Vector2(0, 5), Vector2(rule.size.x * 0.3, 3), Vector2(rule.size.x * 0.7, 5), Vector2(rule.size.x, 3)]), CHALK, 2.4, true))
    list.add_child(rule)
    net = float(Game.state.cash) - float(sum.cash0)
    var row := UI.hbox(8)
    var left := UI.vbox(-6)
    left.add_child(UI.line("You made" if net >= 0.0 else "It cost you", 22, CHALK, "chalkb"))
    left.add_child(UI.line("cash now %s" % UI.money(Game.state.cash), 18, DUST if float(Game.state.cash) >= 0.0 else SORE, "chalk"))
    row.add_child(UI.middle(UI.grow(left)))
    total = UI.line(UI.money(absf(net)), 46, GOLD if net >= 0.0 else SORE, "chalkb", HORIZONTAL_ALIGNMENT_RIGHT)
    total.custom_minimum_size = Vector2(UI.text_width(UI.money(absf(net)), 46, "chalkb") + 10.0, 54)
    row.add_child(total)
    list.add_child(row)
    for e in sum.earned: notes.push_front("New livery: %s. Put it on in the garage." % e)
    if float(run.taken.gas) > 0.05 or float(run.taken.ammo) > 0.5:
        var got := []
        if float(run.taken.gas) > 0.05: got.append("%.1f gallons" % float(run.taken.gas))
        if float(run.taken.ammo) > 0.5: got.append("%d rounds" % int(run.taken.ammo))
        notes.append("Off the road: " + " and ".join(got))
    if run.kills > 0 and notes.is_empty(): notes.append("%s put down" % UI.count(run.kills, "zombie"))
    if not notes.is_empty():
        _dashes()
        for n in notes.slice(0, 2): _words(n)
    _dashes()
    _car()

func _row(what: String, how: String, amount: String, color := CHALK) -> void:
    var h := UI.hbox(7)
    h.custom_minimum_size.y = 30
    var aw := UI.text_width(amount, 22, "chalkb") + 4.0
    var room_ := minf(get_viewport_rect().size.x, UI.WIDE) - 24.0 - 52.0 - aw - 14.0
    var fs := UI.fit_size(what, room_, 22, 16, "chalkb")
    var a := UI.line(what, fs, CHALK, "chalkb")
    a.custom_minimum_size.x = minf(room_, UI.text_width(what, fs, "chalkb") + 4.0)
    h.add_child(UI.middle(a))
    h.add_child(UI.middle(UI.grow(UI.line(how, 17, DUST, "chalk"))))
    var m := UI.line(amount, 22, color, "chalkb", HORIZONTAL_ALIGNMENT_RIGHT)
    m.custom_minimum_size.x = aw
    h.add_child(UI.middle(m))
    list.add_child(h)

func _words(text: String, color := CHALK) -> void:
    list.add_child(UI.label(text, 18, color, "chalk"))

func _dashes() -> void:
    var d := UI.space(0, 9)
    d.draw.connect(func(): d.draw_dashed_line(Vector2(0, 5), Vector2(d.size.x, 5), Color(CHALK, 0.35), 2.0, 6.0))
    list.add_child(d)

func _count(n: float) -> void:
    if is_instance_valid(total): total.text = UI.money(absf(n))

# The car in chalk, coloured where it is hurt, and how much of it is left.
func _car() -> void:
    var h := UI.hbox(12)
    var pic := UI.space(142, 56)
    var worst := func(zones: Array, panes: Array) -> Color:
        var s := 0
        for z in zones: s = maxi(s, Game.zone_state(z))
        for p in panes: s = maxi(s, Game.glass_state(p))
        return [Color(1, 1, 1, 0.06), Color(GOLD, 0.45), Color(SORE, 0.6)][s]
    pic.draw.connect(func():
        var o := Vector2(0, 6)
        var part := func(pts: Array, c: Color):
            var v := PackedVector2Array()
            for p in pts: v.append(o + Vector2(p[0], p[1]))
            pic.draw_colored_polygon(v, c)
            v.append(v[0])
            pic.draw_polyline(v, CHALK, 1.8, true)
        part.call([[3, 22], [14, 17], [44, 15], [44, 37], [4, 37]], worst.call(["qL", "qR", "lid", "bumpR"], ["rw"]))      # tail
        part.call([[44, 15], [56, 4], [84, 3], [97, 15], [97, 37], [44, 37]], worst.call(["dFL", "dRL", "dFR", "dRR", "roof"], ["ws", "dw", "gw"]))      # cabin
        part.call([[97, 15], [134, 19], [138, 25], [138, 37], [97, 37]], worst.call(["bumpF", "hood", "fenL", "fenR"], []))      # nose
        for x in [27.0, 112.0]:
            pic.draw_circle(o + Vector2(x, 38), 9.5, Color("1d2422"))
            pic.draw_arc(o + Vector2(x, 38), 8.5, 0, TAU, 24, CHALK, 1.8, true))
    h.add_child(UI.middle(pic))
    var v := UI.vbox(-4)
    v.add_child(UI.line("Car health", 18, CHALK, "chalk"))
    var share: float = float(Game.state.health) / Game.max_health()
    v.add_child(UI.line("%d of %d" % [int(ceil(float(Game.state.health))), int(Game.max_health())], 25, CHALK if share >= 0.5 else SORE, "chalkb"))
    h.add_child(UI.middle(UI.grow(v)))
    list.add_child(h)

# ---------- the one thing to do now
func _next() -> void:
    var cost: float = Game.fill_cost().repair
    var cash: float = Game.state.cash
    var go := func(to: String, open_on: Dictionary): return func(): run.get_parent().go(to, open_on)
    if float(Game.state.health) < Game.max_health() * float(Game.CFG.service_low) and cash >= minf(cost, 20.0):
        var b := UI.go_button("Fix the car", "%s, back to full health" % UI.money(cost) if cash >= cost else "%s of %s, all you have" % [UI.money(cash), UI.money(cost)])
        b.pressed.connect(func():
            Game.repair()
            Sfx.play("cash")
            run.get_parent().go("garage", {"tab": "jobs" if Game.state.cargo.is_empty() else "service"}))
        frame.sheet.add_child(b)
    elif String(Game.state.trip) != "" and Game.held_by(Game.state.trip) != "":      # somebody still holds the road there
        var b := UI.go_button("Open the map", "%s still holds the road" % Game.regions.boss(Game.held_by(Game.state.trip)).name)
        b.pressed.connect(go.call("map", {}))
        frame.sheet.add_child(b)
    elif String(Game.state.trip) != "":      # stopped on the way: the rest of the trip is still planned
        var b := UI.go_button("Carry on", "to %s, %s miles on" % [Game.towns[Game.state.trip].name, UI.miles(Game.depot_miles(sum.at, Game.state.trip))])
        b.pressed.connect(go.call("map", {}))
        frame.sheet.add_child(b)
    elif not Game.state.cargo.is_empty():
        var d: Dictionary = Game.drops()[0]
        var b := UI.go_button("Open the map", "%s is %s miles on" % [Game.towns[d.town].name, UI.miles(d.miles)])
        b.pressed.connect(go.call("map", {}))
        frame.sheet.add_child(b)
    else:
        var b := UI.go_button("Pick a load", "%s here" % UI.count(Game.state.board.size(), "job") if not Game.state.board.is_empty() else "see what is here")
        b.pressed.connect(go.call("garage", {"tab": "jobs"}))
        frame.sheet.add_child(b)
