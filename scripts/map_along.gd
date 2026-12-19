class_name MapAlong
extends Control
# The little card the map puts up when you set off and this depot has jobs whose drops lie on the road you are about to drive anyway
# (Game.jobs_along): tap to add them, then drive. It never offers one that costs extra miles or makes a load you carry later.

const MOST := 4              # rows at most, the best paid first

var to := ""
var gate := ""
var rows: Array = []         # jobs
var added: Array = []        # the ones tapped
var leave: Callable          # called with the jobs to take along (none = as it was)
var card: PanelContainer
var box: VBoxContainer
var says: Label

static func show_on(map: Control, to_: String, gate_: String, jobs: Array, act: Callable) -> MapAlong:
    var a := MapAlong.new()
    a.to = to_
    a.gate = gate_
    a.rows = jobs.slice(0, MOST)
    a.leave = act
    map.add_child(a)
    return a

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP      # the map behind it holds still
    var dark := ColorRect.new()
    dark.color = Color(0, 0, 0, 0.62)
    dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(dark)
    card = UI.panel(UI.PAN, 8, 14)
    add_child(card)
    box = UI.vbox(9)
    card.add_child(box)
    resized.connect(_place)
    Sfx.play("click", 0.05)
    _fill()

func _place() -> void:
    var w := minf(size.x, UI.WIDE) - 24.0
    card.custom_minimum_size.x = w
    says.custom_minimum_size.x = w - 30.0      # (a wrapped line knows its height only once it has its width)
    card.reset_size()
    card.position = Vector2((size.x - w) / 2.0, maxf(UI.safe_edges(self).x + 8.0, (size.y - card.size.y) * 0.5))

func _fill() -> void:
    for c in box.get_children():
        box.remove_child(c)
        c.queue_free()
    var head := UI.hbox(8)
    head.add_child(UI.middle(UI.grow(UI.line("On your way", 25, UI.INK, "heavy"))))
    var shut := UI.skin_button("spot", "Back to the map")
    shut.custom_minimum_size = Vector2(44, 44)
    shut.draw.connect(func(): UI.icon(shut, "cross", Vector2(14, 14), 16, UI.INK))
    shut.pressed.connect(queue_free)
    head.add_child(shut)
    box.add_child(head)
    says = UI.label("%s here %s on the road to %s. No extra miles." % [UI.count(rows.size(), "job"), "drops off" if rows.size() == 1 else "drop off", Game.towns[to].name], 18, UI.MUT)
    box.add_child(says)
    for j in rows: box.add_child(_row(j))
    var pay := 0.0
    for j in added: pay += float(j.pay)
    var go: Button
    if added.is_empty(): go = UI.go_button("Drive without them" if rows.size() > 1 else "Drive without it", "tap a job to take it along")
    else: go = UI.go_button("Load %s and drive" % ("it" if added.size() == 1 else "both" if added.size() == 2 else "all %d" % added.size()), "%s more%s" % [UI.money(pay), _cost()])
    go.pressed.connect(func():
        queue_free()
        leave.call(added))
    box.add_child(go)
    _place()
    await get_tree().process_frame
    if is_inside_tree(): _place()

# What the added loads do to the drive itself: a trailer burns more gas.
func _cost() -> String:
    var was: Dictionary = Game.along(to, gate, [])
    var now: Dictionary = Game.along(to, gate, added)
    if was.is_empty() or now.is_empty(): return ""
    var out := ""
    var fuel: int = now.marks.filter(func(m): return m.what == "fuel").size() - was.marks.filter(func(m): return m.what == "fuel").size()
    if fuel > 0: out += ", " + UI.count(fuel, "more fuel stop")
    if float(now.gas) - float(was.gas) >= 1.0: out += ", gas %s more" % UI.money(float(now.gas) - float(was.gas))
    return out

func _row(j: Dictionary) -> Button:
    var on := added.has(j)
    var place := String(Game.SLOT_NAME[j.slot]).to_lower()
    var extra := "fragile" if j.fragile else ("passenger" if j.person == "helpless" else ("shoots too" if j.person == "armed" else ""))
    var b := UI.skin_button("on" if on else "spot", "%s %s to %s, %s" % ["Leave" if on else "Add", j.name, Game.towns[j.dest].name, UI.money(j.pay)])
    b.custom_minimum_size = Vector2(0, 62)
    var ink := UI.DARK if on else UI.INK
    var soft := UI.DARK if on else UI.MUT
    b.draw.connect(func():
        var c := Vector2(27, b.size.y / 2.0)
        b.draw_circle(c, 13.0, UI.DARK_GOOD if on else Color(0, 0, 0, 0.45))
        b.draw_arc(c, 13.0, 0.0, TAU, 32, UI.DARK_GOOD if on else UI.GOOD, 2.0, true)
        if on: UI.icon(b, "check", c - Vector2(8, 8), 16, Color.WHITE)
        else:
            b.draw_line(c - Vector2(6, 0), c + Vector2(6, 0), UI.GOOD, 2.6)
            b.draw_line(c - Vector2(0, 6), c + Vector2(0, 6), UI.GOOD, 2.6)
        var money := UI.money(j.pay)
        var mw := UI.text_width(money, 25, "heavy")
        b.draw_string(UI.font("heavy"), Vector2(b.size.x - mw - 14.0, b.size.y / 2.0 + 9.0), money, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, ink)
        var room := b.size.x - mw - 14.0 - 60.0
        var title := "%s to %s" % [j.name, Game.towns[j.dest].name]
        b.draw_string(UI.font("bold"), Vector2(50, 27), title, HORIZONTAL_ALIGNMENT_LEFT, room, UI.fit_size(title, room, 20, 14, "bold"), ink)
        b.draw_string(UI.font("body"), Vector2(50, 49), "goes in the %s%s" % [place, ", " + extra if extra != "" else ""] if j.slot != "trailer" else "on a trailer", HORIZONTAL_ALIGNMENT_LEFT, room, 17, soft))
    b.pressed.connect(func():
        if added.has(j): added.erase(j)
        else:
            added = added.filter(func(a): return a.slot != j.slot)      # one load to a spot
            added.append(j)
            if Game.along(to, gate, added).is_empty(): added = [j]      # together they would change the way: this one alone
            Sfx.play("load", 0.04)
        _fill())
    return b
