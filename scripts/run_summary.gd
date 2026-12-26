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
var cash_now: Label
var made: Label
var rule: Control
var counted := 0.0
var net := 0.0
var haul := 0.0                # everything earned on this run: loads, bounties, races, the boss, and what was picked up at this depot's prices
var taking: Button             # the boosted take, for an ad (note N41)
var taken := false
var saving: Button             # after a wreck: the load back, for an ad (note N43, scripts/save_load.gd)
var saved := []                # what it brought back
var extras: HBoxContainer      # over the main button: the upgrade you can afford
var below: HBoxContainer       # under it: going on without Service

func open(r: Node3D) -> void:
    run = r
    var over: String = run.over
    Sfx.stop_engine()
    run.race._hide_banner()
    sum = Game.finish_run(over, {"driven": run.driven(), "stop": run.exits.taken.get("town", run.run.to), "kills": run.kills, "lost": run.lost, "events": run.events, "cash0": run.cash0})
    Store.run_ended()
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
    if Guide.up(): GuideCard.skip_button(self, _next)
    _count(0.0)
    var t := create_tween()      # the total counts up; nothing waits for it
    t.tween_interval(0.25)
    t.tween_method(_count, 0.0, net, 0.9 if absf(net) > 1.0 else 0.01).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
    t.tween_callback(_offer_boost)
    if over == "arrive" and not sum.delivered.is_empty():
        Sfx.play("cash")

# ---------- the garage behind it, in place of the road
func _scene() -> void:
    room = GarageRoom.new()
    run.add_child(room)
    room.set_town(String(Game.towns[sum.at].name))
    var rig := CarRig.new()
    rig.close_up = true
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
    var title: String = {"wreck": "Wrecked", "gas": "Out of gas", "turn": "Turned back", "quit": "Called off"}.get(sum.kind, town)
    var head := UI.hbox(8)
    var when := UI.line(UI.day(float(Game.state.day)).get_slice(",", 0), 18, DUST, "chalk", HORIZONTAL_ALIGNMENT_RIGHT)
    when.custom_minimum_size.x = UI.text_width(when.text, 18, "chalk") + 4.0
    var room_ := minf(get_viewport_rect().size.x, UI.WIDE) - 24.0 - 52.0 - when.custom_minimum_size.x - 10.0
    head.add_child(UI.middle(UI.grow(UI.line(title, UI.fit_size(title, room_, 27, 18, "chalkb"), CHALK if sum.kind in ["arrive", "turn"] else SORE, "chalkb"))))
    head.add_child(UI.middle(when))
    list.add_child(head)
    if sum.kind != "arrive":      # where the car is now, and that the load is still there
        _words("%s %s%s" % ["Back in" if sum.kind == "turn" else "Towed to", town, "" if Game.state.cargo.is_empty() else ". Load safe"])
    for d in sum.delivered:
        var cuts := _cuts(d)      # beside the name where there is room, under it where there is not: what money was lost is never cut short
        var beside := minf(get_viewport_rect().size.x, UI.WIDE) - 24.0 - 52.0 - UI.text_width(UI.money(d.net), 22, "chalkb") - UI.text_width(String(d.name), 22, "chalkb") - 26.0
        var fits: bool = cuts.size() == 1 and UI.text_width(cuts[0], 17, "chalk") <= beside
        _row(String(d.name), cuts[0] if fits else "", UI.money(d.net))
        if not fits and not cuts.is_empty(): _words(", ".join(cuts), DUST)
        haul += float(d.net)
    if not sum.parts.is_empty():      # what longer loads paid on the way
        var amount := 0.0
        for p in sum.parts: amount += float(p.amount)
        _row(String(sum.parts[0].name) if sum.parts.size() == 1 else "%d loads" % sum.parts.size(), "part way", UI.money(amount))
        haul += amount
    var gone: Array = SaveLoad.loads(sum) if Store.enabled() else []      # what went down with the car, with its pay while an ad can still bring it back
    for l in sum.lost:
        var how := "lost"
        for j in gone:
            if l.why == SaveLoad.WHY and j.name == l.name:
                how = "was %s" % UI.money(Early.owed(j))
                gone.erase(j)
                break
        _row(String(l.name), how, "$0", SORE)
    for j in saved:
        _row(String(j.name), "saved", "%d%%" % int(round(float(j.cond))), GOLD)
    var notes := []
    for e in sum.events:      # "Won the street race: +$80" goes in the sum; anything else is a note
        var text := String(e)
        var amount := text.get_slice(": ", text.count(": ")) if text.contains(": ") else ""
        if amount.begins_with("+$") or amount.begins_with("-$"):
            if amount.begins_with("+$"): haul += float(amount.trim_prefix("+$").replace(",", ""))
            _row(text.trim_suffix(": " + amount), "", amount.trim_prefix("+"), SORE if amount.begins_with("-") else CHALK)
        elif text.begins_with("Paint can: "): notes.append(text.trim_prefix("Paint can: ").replace(" (", " paint, ").trim_suffix(")") + " cans")
        elif not text.begins_with("New livery") and text != "Roadblock ambush": notes.append(text)
    haul += float(run.taken.gas) * Game.gas_price() + float(run.taken.ammo) / 100.0 * float(Game.towns[sum.at].ammo)
    var gas: float = run.run.get("gas_paid", 0.0)
    if gas > 0.5: _row("Gas", "", UI.money(-gas), SORE)
    if sum.kind in ["wreck", "gas", "quit"]: _row("Tow", "", UI.money(-Game.tow_fee()), SORE)
    rule = UI.space(0, 9)
    rule.draw.connect(func(): rule.draw_polyline(PackedVector2Array([Vector2(0, 5), Vector2(rule.size.x * 0.3, 3), Vector2(rule.size.x * 0.7, 5), Vector2(rule.size.x, 3)]), CHALK, 2.4, true))
    list.add_child(rule)
    net = float(Game.state.cash) - float(sum.cash0)
    var row := UI.hbox(8)
    var left := UI.vbox(-6)
    made = UI.line("", 22, CHALK, "chalkb")
    left.add_child(made)
    cash_now = UI.line("", 18, DUST, "chalk")
    left.add_child(cash_now)
    row.add_child(UI.middle(UI.grow(left)))
    total = UI.line(UI.money(absf(net)), 46, GOLD, "chalkb", HORIZONTAL_ALIGNMENT_RIGHT)
    row.add_child(total)
    _tally()
    list.add_child(row)
    for e in sum.earned: notes.push_front("New livery: %s" % e)
    if not notes.is_empty():
        _dashes()
        for n in notes.slice(0, 2): _words(n)
    _dashes()
    _car()

# What was taken off a load's pay, and for what: ["2 days late -30%"]. Empty when it paid in full.
func _cuts(d: Dictionary) -> Array:
    var out := []
    if float(d.late) > 0.0: out.append("%s late -%d%%" % [UI.count(int(d.late), "day"), int(round((1.0 - maxf(float(Game.CFG.late_floor), 1.0 - float(d.late) * float(Game.CFG.late_fee_per_day))) * 100.0))])
    var share := float(d.get("cond_share", 1.0))      # (Game.cond_share: 1 = full pay)
    if share < 0.995: out.append("damaged -%d%%" % int(round((1.0 - share) * 100.0)))
    return out

# Small signs with a number each, in chalk.
func _signs(what: Array, fs: int, color: Color) -> Control:
    var c := UI.space(0, fs + 6)
    c.draw.connect(func():
        var x := 0.0
        for w in what:
            UI.icon(c, w[0], Vector2(x, 3), fs, color)
            x += fs + 5.0
            c.draw_string(UI.font("chalkb"), Vector2(x, fs), w[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
            x += UI.text_width(w[1], fs, "chalkb") + 15.0)
    return c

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

func _tally() -> void:      # what the run came to, and what is in the pocket
    made.text = "You made" if net >= 0.0 else "It cost you"
    total.add_theme_color_override("font_color", GOLD if net >= 0.0 else SORE)
    total.custom_minimum_size = Vector2(UI.text_width(UI.money(absf(net)), 46, "chalkb") + 10.0, 54)
    var due := 0.0      # and what is still on the car
    for j in Game.state.cargo: due += Early.owed(j)
    cash_now.text = "cash %s%s" % [UI.money(Game.state.cash), ", %s on board" % UI.money(due) if due > 0.0 else ""]
    var room_ := minf(get_viewport_rect().size.x, UI.WIDE) - 24.0 - 52.0 - 8.0 - total.custom_minimum_size.x      # beside the total, smaller when both are long
    cash_now.add_theme_font_size_override("font_size", UI.fit_size(cash_now.text, room_, 18, 13, "chalk"))
    cash_now.add_theme_color_override("font_color", DUST if float(Game.state.cash) >= 0.0 else SORE)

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
    var share: float = float(Game.state.health) / Game.max_health()
    v.add_child(_signs([["heart", "%d of %d" % [int(ceil(float(Game.state.health))), int(Game.max_health())]]], 24, SORE if Depot.low(share) else CHALK))
    var got := []      # off the road, and what it took
    if float(run.taken.gas) > 0.05: got.append(["pump", "+%.1f" % float(run.taken.gas)])
    if float(run.taken.ammo) > 0.5: got.append(["shell", "+%d" % int(run.taken.ammo)])
    if run.kills > 0: got.append(["skull", str(int(run.kills))])
    if not got.is_empty(): v.add_child(_signs(got, 18, DUST))
    h.add_child(UI.middle(UI.grow(v)))
    list.add_child(h)

# ---------- what to do now: Service first, every time (note N30). What the rest of the cash buys hangs above it, going on without it stands below.
func _next() -> void:
    for c in frame.sheet.get_children().slice(1):      # (again after a boost: there is more to spend)
        frame.sheet.remove_child(c)
        c.queue_free()
    var go := func(to: String, open_on: Dictionary): return func(): run.get_parent().go(to, open_on)
    var it := Depot.afford()
    if not it.is_empty() or not Savings.pin().is_empty():
        extras = UI.hbox(8)
        if not it.is_empty(): extras.add_child(_tag(it, go.call("garage", {"tab": "custom", "part": it})))
        if not Savings.pin().is_empty():      # how far along the thing he is saving for is (note N36)
            var opens := Savings.opens()
            extras.add_child(UI.grow(Savings.meter(go.call("garage", {"tab": "custom", "part": opens} if not opens.is_empty() else {"tab": "custom"}))))
        else: extras.add_child(UI.grow(UI.space()))
        frame.sheet.add_child(extras)
    _save_button()
    var bill := Depot.bill()
    var b := UI.go_button("Service, %s" % UI.money(bill) if bill > 0.0 else "Service", "" if bill > 0.0 else "all good")
    if bill > 0.0: UI.sub_line(b, Depot.rows().filter(func(r): return float(r.cost) >= 0.5).map(func(r): return [r.icon, UI.money(r.cost), UI.DARK_BAD if Depot.low(r.share) else UI.DARK]))
    b.pressed.connect(go.call("garage", {"tab": "service"}))
    frame.sheet.add_child(b)
    if Guide.up(): GuideCard.over(b, "Paid! Now get the car back in shape" if sum.kind == "arrive" and not sum.delivered.is_empty() else "Now get the car back in shape")
    below = UI.hbox(8)
    var on: bool = String(Game.state.trip) != "" or not Game.state.cargo.is_empty()
    var to: String = String(Game.state.trip) if String(Game.state.trip) != "" else (String(Game.drops()[0].town) if on else "")
    var skip := UI.button("Drive on" if on else "Next run", false, 19)
    skip.accessibility_name = "Drive on to %s" % Game.towns[to].name if on else "Next run: %s" % UI.count(Game.state.board.size(), "job")
    skip.pressed.connect(go.call("map", {}) if on else go.call("garage", {"tab": "jobs"}))
    below.add_child(UI.grow(skip))
    _boost_button()
    frame.sheet.add_child(below)
    if is_instance_valid(saving) and not saving.is_queued_for_deletion(): get_tree().process_frame.connect(_fit, CONNECT_ONE_SHOT)      # (once the board has its size)

# A full car and an eventful run fill the board. Then the tag makes room for the button that saves the load, and if that is not enough the button
# goes beside the one that goes on, so the tabs stay on the screen.
func _fit() -> void:
    if not is_instance_valid(saving) or saving.get_parent() != frame.sheet: return
    var tall := func(): return frame.col.get_combined_minimum_size().y > get_viewport_rect().size.y - UI.safe_edges(self).x
    if tall.call() and is_instance_valid(extras): extras.visible = false
    if tall.call():
        saving.reparent(below)
        saving.size_flags_horizontal = Control.SIZE_EXPAND_FILL

# After a wreck with a load on board, a row of its own over Service: all of it back for one ad. The screen has one ad button, so the boosted take stays
# away. Like that one it only comes alive when the total has counted up. Not pressing it, or closing the game, leaves the load lost.
func _save_button() -> void:
    if not SaveLoad.offered(sum): return
    var pay := UI.money(SaveLoad.worth(sum))      # (no plus: it is paid when they are delivered)
    var how := "Back to %s, %d%% condition" % [Game.towns[SaveLoad.town(sum)].name, int(SaveLoad.best(sum))]
    saving = UI.button("", false, 19)
    saving.accessibility_name = "Save the load, %s when delivered. %s: watch an ad" % [pay, how]
    saving.custom_minimum_size = Vector2(0, 56)
    saving.draw.connect(func():
        UI.icon(saving, "play", Vector2(13, 17), 22, UI.GOOD)
        var wide := saving.size.x > 260.0      # a row of its own; else it stands beside the button that goes on (_fit)
        var pw := UI.text_width(pay, 24, "heavy")
        var room_ := saving.size.x - 48.0 - (pw + 26.0 if wide else 6.0)
        saving.draw_string(UI.font("bold"), Vector2(46, 24), "Save the load", HORIZONTAL_ALIGNMENT_LEFT, room_, 20 if wide else 18, UI.INK)
        if wide: saving.draw_string(UI.font("body"), Vector2(46, 45), how, HORIZONTAL_ALIGNMENT_LEFT, room_, UI.fit_size(how, room_, 16, 13, "body"), UI.MUT)
        saving.draw_string(UI.font("heavy"), Vector2(saving.size.x - pw - 14.0, 37) if wide else Vector2(46, 46), pay, HORIZONTAL_ALIGNMENT_LEFT, -1, 24 if wide else 20, UI.GOOD))
    saving.disabled = true
    saving.modulate.a = 0.0
    saving.pressed.connect(func(): Store.reward("Watch it to the end to keep what was on board.", _load_saved))
    frame.sheet.add_child(saving)

func _load_saved() -> void:      # the ad was watched: the car stands at the last depot it passed, with the load, and the board is written again
    var back := SaveLoad.loads(sum)
    if not SaveLoad.take(sum): return
    saved = back
    var town: String = Game.towns[sum.at].name
    room.set_town(town)
    frame.says = {"jobs": "Continue in %s" % town}
    frame.alert = ScreenFrame.needs_service()
    for c in frame.sheet.get_children():
        frame.sheet.remove_child(c)
        c.queue_free()
    haul = 0.0
    _board()
    _next()
    _count(net)

# The second button under Service: everything this run earned once more, or half of it, for watching an ad. It stands there from the start but
# only comes alive when the total has counted up.
func _boost_button() -> void:
    var it := Depot.boost(haul)
    if it.is_empty() or not Store.enabled() or not sum.get("aboard", []).is_empty(): return      # (a load to save, or saved: that was this screen's ad)
    taking = UI.button("", false, 18)
    taking.accessibility_name = "%s, +%s: watch an ad" % [it.name, UI.money(it.plus)]
    taking.custom_minimum_size = Vector2(0, 52)
    taking.draw.connect(func():
        var ink := Color(UI.GOOD, 0.45) if taken else UI.GOOD
        UI.icon(taking, "check" if taken else "play", Vector2(13, 15), 22, ink)
        var room := taking.size.x - 52.0
        taking.draw_string(UI.font("bold"), Vector2(45, 22), it.name, HORIZONTAL_ALIGNMENT_LEFT, room, UI.fit_size(it.name, room, 18, 13, "bold"), Color(UI.INK, 0.5 if taken else 1.0))
        taking.draw_string(UI.font("heavy"), Vector2(45, 43), "+" + UI.money(it.plus), HORIZONTAL_ALIGNMENT_LEFT, room, 20, ink))
    taking.disabled = true
    taking.modulate.a = 1.0 if taken else 0.0
    taking.pressed.connect(func(): Store.reward("Watch it to the end for +%s." % UI.money(it.plus), _boosted.bind(it)))
    below.add_child(UI.grow(taking))

func _offer_boost() -> void:      # the total has counted up
    for b in [saving, taking]:
        if not is_instance_valid(b) or b == taking and taken or not Store.can_reward(): continue
        b.disabled = false
        create_tween().tween_property(b, "modulate:a", 1.0, 0.2)

func _boosted(it: Dictionary) -> void:      # the ad was watched: paid at once, written on the board, and the total counts on
    if taken: return
    taken = true
    Game.state.cash = float(Game.state.cash) + float(it.plus)
    Game.save_game()
    _row(it.name, "", UI.money(it.plus), GOLD)
    list.move_child(list.get_child(-1), rule.get_index())
    create_tween().tween_method(_count, maxf(net, 0.0) if net + float(it.plus) >= 0.0 else net, net + float(it.plus), 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
    net += float(it.plus)
    _tally()
    _next()

# One upgrade you can buy now: its picture, name and price. A tap opens it in Customize.
func _tag(it: Dictionary, act: Callable) -> Button:
    var b := UI.skin_button("spot", "You can buy the %s, %s" % [it.name, UI.money(it.cost)])
    var name_ := String(it.name)
    var price := UI.money(it.cost)
    b.custom_minimum_size = Vector2(clampf(maxf(UI.text_width(name_, 18, "bold"), UI.text_width(price, 18, "heavy")) + 74.0, 150.0, 210.0), 52)
    var pic := Depot.picture(it)
    b.draw.connect(func():
        if it.get("what", "part") != "part": GaragePaint.thing(b, Rect2(6, 4, 52, 44), it.what, it.extra)
        elif pic:
            var k := minf(46.0 / pic.get_width(), 40.0 / pic.get_height())
            var s := pic.get_size() * k
            b.draw_texture_rect(pic, Rect2(Vector2(33, 26) - s / 2.0, s), false)
        else:      # nothing to see on the car: the number it changes
            var num := GarageParts.number(it.slot, int(it.get("show", it.i)))
            b.draw_string(UI.font("heavy"), Vector2(6, 27), num[0], HORIZONTAL_ALIGNMENT_CENTER, 54, 22, UI.INK)
            b.draw_string(UI.font("body"), Vector2(6, 42), num[1], HORIZONTAL_ALIGNMENT_CENTER, 54, 14, UI.MUT)
        b.draw_string(UI.font("bold"), Vector2(62, 23), name_, HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 70.0, 18, UI.INK)
        b.draw_string(UI.font("heavy"), Vector2(62, 43), price, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UI.WARN))
    UI.up_mark(b)
    b.pressed.connect(act)
    return b
