class_name MapAlong
extends Control
# The one card between Drive and the road, only when there is something to say. Health or ammo under half (note N34): red gauges, and one button that
# puts them right and drives. A new car with next to nothing on it, into tougher country (note N58): how far along it is, and the way to its first parts. Jobs here that drop off on the road you are about to drive anyway (Game.jobs_along): tap to add them. It never offers
# one that costs extra miles or makes a load you carry later, and it never stops you from driving.

const MOST := 4              # rows at most, the best paid first

var to := ""
var gate := ""
var rows: Array = []         # jobs
var added: Array = []        # the ones tapped
var rough: Array = []        # what is low: rows of Depot.rows()
var bare := {}               # CarShop.risk(): how bare the car is for this road
var leave: Callable          # called with the jobs to take along (none = as it was) and whether to fix and reload first
var card: PanelContainer
var box: VBoxContainer

static func show_on(map: Control, to_: String, gate_: String, jobs: Array, rough_: Array, act: Callable, bare_ := {}) -> MapAlong:
    var a := MapAlong.new()
    a.to = to_
    a.gate = gate_
    a.rows = jobs.slice(0, MOST)
    a.rough = rough_
    a.bare = bare_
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
    card.reset_size()
    card.position = Vector2((size.x - w) / 2.0, maxf(UI.safe_edges(self).x + 8.0, (size.y - card.size.y) * 0.5))

func _fill() -> void:
    for c in box.get_children():
        UI.drop(c)
    var head := UI.hbox(8)
    head.add_child(UI.middle(UI.grow(UI.line("Rough shape" if not rough.is_empty() else ("Rough road" if not bare.is_empty() else "On your way"), 25, UI.INK, "heavy"))))
    var shut := UI.skin_button("spot", "Back to the map")
    shut.custom_minimum_size = Vector2(44, 44)
    shut.draw.connect(func(): UI.icon(shut, "cross", Vector2(14, 14), 16, UI.INK))
    shut.pressed.connect(queue_free)
    head.add_child(shut)
    box.add_child(head)
    for r in rough: box.add_child(_gauge(r))
    if not bare.is_empty(): box.add_child(_bare())
    if (not rough.is_empty() or not bare.is_empty()) and not rows.is_empty(): box.add_child(UI.line("On your way", 19, UI.MUT, "bold"))
    for j in rows: box.add_child(_row(j))
    var pay := 0.0
    for j in added: pay += float(j.pay)
    var more := "%s more%s" % [UI.money(pay), _cost()] if not added.is_empty() else ""
    var go := func(title: String, sub: String, fix: bool, big := true):
        var b := UI.go_button(title, sub) if big else UI.button(title, false, 18)
        b.pressed.connect(func():
            queue_free()
            leave.call(added, fix))
        box.add_child(b)
    var load_ := "Load %s" % ("it" if added.size() == 1 else ("both" if added.size() == 2 else "all %d" % added.size()))
    var cost := 0.0
    for r in rough: cost += float(r.cost)
    var cash := float(Game.state.cash)
    if rough.is_empty() and not bare.is_empty():
        var next := CarShop.first_parts(1)
        var can: bool = not next.is_empty() and cash >= float(next[0].cost)
        if can:
            var b := UI.go_button("Upgrade", "")
            b.accessibility_name = "See its first parts, from %s" % UI.money(next[0].cost)
            UI.sub_line(b, [["spanner", UI.money(next[0].cost), UI.DARK]])
            b.pressed.connect(_first)
            box.add_child(b)
        go.call("Drive anyway" if added.is_empty() else load_ + " and drive", more, false, not can)
    elif rough.is_empty():
        if added.is_empty(): go.call("Drive without them" if rows.size() > 1 else "Drive without it", "", false)
        else: go.call(load_ + " and drive", more, false)
    elif cash < 1.0 and Store.can_reward() and rough.any(func(r): return Depot.free_left(r.id)):      # no cash, but Service has free fills
        var b := UI.go_button("Service", "free fills")
        b.pressed.connect(func(): get_parent().get_parent().go("garage", {"tab": "service"}))
        box.add_child(b)
        go.call("Drive anyway" if added.is_empty() else load_ + " and drive", more, false, false)
    elif cash < 1.0:      # nothing to pay with: the gauges are said, the road is yours
        go.call("Drive anyway" if added.is_empty() else load_ + " and drive", more, false)
    else:
        var does := "Fix, reload and drive" if rough.size() == 2 else ("Fix and drive" if rough[0].id == "health" else "Reload and drive")
        var price := UI.money(cost) if cash >= cost else "%s of %s" % [UI.money(cash), UI.money(cost)]
        go.call("%s, %s" % [does, price] if cash >= cost else does, more if cash >= cost else price + (", " + more if more != "" else ""), true)
        go.call("Drive anyway", "", false, false)
    _place()
    await get_tree().process_frame
    if is_inside_tree(): _place()

# How bare it is, drawn: the car, the skulls on the road ahead of it (as many as on a job's tag), and a socket for each of its first upgrades, nearly all of them empty. A tap leads to them.
func _bare() -> Button:
    var b := UI.skin_button("spot", "The %s has %d of its first %d upgrades. Danger %d ahead" % [CarShop.called(MyCars.driven()), int(bare.have), int(bare.need), int(bare.tier)])
    b.custom_minimum_size = Vector2(0, 116)
    var row := GarageCars.pips(int(bare.have), int(bare.need), 21.0, UI.BAD)
    b.add_child(row)
    b.resized.connect(func(): row.position = Vector2((b.size.x - row.custom_minimum_size.x) / 2.0, 78))
    b.draw.connect(func():
        var n := int(bare.tier) - 1
        var x := (b.size.x - 132.0 - 14.0 - n * 40.0) / 2.0
        GarageCars.paint(b, Rect2(x, 8, 132, 64), MyCars.driven())
        for i in range(n): UI.icon(b, "skull", Vector2(x + 150.0 + i * 40.0, 24), 34, UI.BAD))
    b.pressed.connect(_first)
    return b

func _first() -> void: get_parent().get_parent().go("garage", {"tab": "custom", "part": {"first": true}})

# One thing that is low: its sign, how much is left on a red gauge, and the word for it.
func _gauge(r: Dictionary) -> Control:
    var h := UI.hbox(10)
    h.custom_minimum_size.y = 30
    h.add_child(UI.middle(UI.icon_box(r.icon, 22, UI.INK)))
    h.add_child(UI.middle(UI.bar(clampf(r.share, 0.0, 1.0), UI.gauge_color(r.share), 14)))
    var has := "%d of %d" % [int(r.has), int(r.full)]
    var l := UI.line(has, 19, UI.INK, "bold", HORIZONTAL_ALIGNMENT_RIGHT)
    l.custom_minimum_size.x = UI.text_width(has, 19, "bold") + 4.0
    h.add_child(UI.middle(l))
    h.add_child(UI.middle(UI.chip("Low", UI.RED)))
    return h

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
    var place := Spots.title(Spots.of(j)).to_lower()
    var extra := "fragile" if j.fragile else ("passenger" if j.person == "helpless" else ("shoots too" if j.person == "armed" else ""))
    var b := UI.skin_button("on" if on else "spot", "%s %s to %s, %s" % ["Leave" if on else "Add", j.name, Game.towns[j.dest].name, UI.money(j.pay)])
    b.custom_minimum_size = Vector2(0, 60)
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
        b.draw_string(UI.font("body"), Vector2(50, 49), place + (", " + extra if extra != "" else ""), HORIZONTAL_ALIGNMENT_LEFT, room, 17, soft))
    b.pressed.connect(func():
        if added.has(j): added.erase(j)
        else:
            added = added.filter(func(a): return Spots.of(a) != Spots.of(j))      # one load to a spot
            added.append(j)
            if Game.along(to, gate, added).is_empty(): added = [j]      # together they would change the way: this one alone
            Sfx.play("load", 0.04)
        _fill())
    return b
