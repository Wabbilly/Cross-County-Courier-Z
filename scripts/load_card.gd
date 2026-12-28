class_name LoadCard
extends Control
# The card before you change into a car that has no room for something on board (note N58). It shows it: the car you want with a red no beside it, the load that stays behind on its ticket, and under that
# the days as a strip: it waits here (the pin), it is due (the clock), it is gone (the cross) and what that costs. Two buttons with a car on each: the one you are in, with the load on it, or the other one,
# with the load beside it under its pin. It never stops you.
# Few words on purpose (Billy, Dec 28). What is drawn has its words in accessibility_name.

const DAYS := 46.0       # how high the strip with the days is

var to := ""             # the car he wants to change into
var loads: Array = []    # CarChange.left(to)
var go: Callable         # change anyway
var card: PanelContainer
var box: VBoxContainer

static func show_on(layer: Node, to_: String, loads_: Array, go_: Callable) -> LoadCard:
    var c := LoadCard.new()
    c.to = to_
    c.loads = loads_
    c.go = go_
    layer.add_child(c)
    return c

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP      # the garage behind it holds still
    var dark := ColorRect.new()
    dark.color = Color(0, 0, 0, 0.62)
    dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(dark)
    card = UI.panel(UI.PAN, 8, 14)
    add_child(card)
    box = UI.vbox(10)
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
    var head := UI.hbox(8)
    head.add_child(UI.grow(_no_room()))
    var shut := UI.skin_button("spot", "Back to the garage")
    shut.custom_minimum_size = Vector2(44, 44)
    shut.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    shut.draw.connect(func(): UI.icon(shut, "cross", Vector2(14, 14), 16, UI.INK))
    shut.pressed.connect(queue_free)
    head.add_child(shut)
    box.add_child(head)
    for it in loads: box.add_child(_load(it))
    var two := UI.hbox(8)
    var mine := MyCars.driven()
    var whose: Array = loads.map(func(it): return [sign_of(it.job), {"waits": "pin", "board": "swap"}.get(String(it.fate), "cross")])      # (who rides along with the one, and what becomes of him with the other)
    var keep := GarageCars.pick_button("Keep", mine, true, "Keep the %s" % CarShop.called(mine), whose)
    keep.pressed.connect(queue_free)
    var leave := GarageCars.pick_button("Switch", to, false, leave_says(loads), [], whose)
    leave.pressed.connect(func():
        queue_free()
        go.call())
    for b in [keep, leave]: two.add_child(UI.grow(b))
    keep.size_flags_stretch_ratio = 1.35 if loads.size() < 2 else 1.0      # (room for what stays behind beside the other one)
    box.add_child(two)
    _place()
    await get_tree().process_frame
    if is_inside_tree(): _place()

# The car he wants, and what it has no place for: that spot's sign, struck out.
func _no_room() -> Control:
    var c := UI.space(0, 78)
    c.accessibility_name = "%s won't fit" % UI.count(loads.size(), "load")
    var kinds := []
    for it in loads: if not kinds.has(_sign(it)): kinds.append(_sign(it))
    c.draw.connect(func():
        var wide := 140.0 + 8.0 + kinds.size() * 62.0
        var x := clampf((c.size.x + 52.0 - wide) / 2.0, 0.0, maxf(0.0, c.size.x - wide))      # (in the middle of the card, if the cross leaves that much room)
        GarageCars.paint(c, Rect2(x, 6, 140, 66), to)
        for k in range(kinds.size()): no(c, Vector2(x + 180.0 + k * 62.0, 40), 26.0, kinds[k]))
    return c

static func sign_of(j: Dictionary) -> String: return {"trailer": "trailer", "person": "seat", "goods": "trunk"}[Spots.what(j)]      # a trailer, somebody, or a crate
static func _sign(it: Dictionary) -> String: return "pump" if it.out == "too far" else sign_of(it.job)      # the tank is too small for that way, or there is no such spot, or it is taken

static func no(c: CanvasItem, mid: Vector2, r: float, sign_: String) -> void:
    c.draw_circle(mid, r, UI.SLOT.get(sign_, UI.CHIP), true, -1.0, true)
    UI.icon(c, sign_, mid - Vector2(r, r) * 0.56, r * 1.12, UI.INK)
    var a := Vector2(r, r) * 0.7071
    c.draw_line(mid - a, mid + a, Color("d8412c"), 5.0, true)
    c.draw_arc(mid, r, 0, TAU, 48, Color("d8412c"), 5.0, true)

# One load: its ticket, and what becomes of it.
func _load(it: Dictionary) -> Control:
    var j: Dictionary = it.job
    var p := PanelContainer.new()
    p.add_theme_stylebox_override("panel", UI.skin("on"))
    p.accessibility_name = "%s to %s, %s, %s. %s" % [j.name, Game.towns[j.dest].name, UI.money(Early.owed(j)), it.why, ". ".join(lines([it]))]
    var v := UI.vbox(2)
    p.add_child(v)
    var row := UI.hbox(9)
    var spot := UI.space(38, 38)
    var kind := sign_of(j)
    spot.draw.connect(func():
        spot.draw_style_box(UI.box(UI.SLOT.get(kind, UI.CHIP), 4, 0), Rect2(0, 0, 38, 38))
        UI.icon(spot, kind, Vector2(8, 8), 22, UI.INK))
    row.add_child(UI.middle(spot))
    var words := UI.vbox(-3)
    words.alignment = BoxContainer.ALIGNMENT_CENTER
    words.add_child(UI.line(String(j.name), 21, UI.DARK, "heavy"))
    words.add_child(UI.line(String(Game.towns[j.dest].name), 17, UI.DARK_MUT, "bold"))
    row.add_child(UI.middle(UI.grow(words)))
    var pay := UI.line(UI.money(Early.owed(j)), 27, UI.DARK, "heavy", HORIZONTAL_ALIGNMENT_RIGHT)
    pay.custom_minimum_size.x = UI.text_width(pay.text, 27, "heavy") + 3.0
    row.add_child(UI.middle(pay))
    v.add_child(row)
    var strip := UI.space(0, DAYS)
    strip.draw.connect(func(): _days(strip, it))
    v.add_child(strip)
    return p

# From today on: green while it is in time, then red and redder until it is gone, and what that takes off the cash. Or an arrow back to the board, or gone at once.
static func _days(c: Control, it: Dictionary) -> void:
    var j: Dictionary = it.job
    var w := c.size.x
    var fee := "-%s" % UI.money(absf(float(it.later if it.fate == "waits" else it.cost)))
    var text := func(s: String, x: float, y: float, fs: int, color: Color, align := 0) -> void:      # align: 0 from x on, 1 around it, 2 up to it
        var wide := UI.text_width(s, fs, "heavy")
        c.draw_string(UI.font("heavy"), Vector2(x - wide * 0.5 * align, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
    if it.fate != "waits":
        UI.icon(c, "swap" if it.fate == "board" else "cross", Vector2(8, 13), 22, UI.DARK if it.fate == "board" else UI.DARK_BAD)
        if it.fate == "board":
            text.call("Jobs", 40.0, 31.0, 20, UI.DARK)
        if float(it.cost) > 0.0: text.call(fee, w - 4.0, 31.0, 23, UI.DARK_BAD, 2)
        return
    var a := 30.0
    var b := w - 14.0
    var y := 14.0
    var today := float(Game.state.day)
    var due := float(j.due)
    var end := Waiting.gone_day(j)
    var till := lerpf(a, b, clampf((due - today) / maxf(0.5, end - today), 0.14, 0.56)) if due > today else a      # (never so far to a side that two numbers touch)
    c.draw_rect(Rect2(a - 2.0, y - 5.0, b - a + 4.0, 10), Color(0.08, 0.09, 0.09, 0.3))
    if till > a: c.draw_rect(Rect2(a, y - 4.0, till - a, 8), Color("2c9a4b"))
    for k in range(24):      # paler to darker red
        var u := k / 24.0
        c.draw_rect(Rect2(lerpf(till, b, u), y - 4.0, (b - till) / 24.0 + 0.6, 8), Color("e0a21c").lerp(Color("c23522"), minf(1.0, u * 1.5)))
    UI.icon(c, "pin", Vector2(4, y - 11.0), 21, UI.DARK)
    text.call("Waits", 3.0, 43.0, 17, UI.DARK)
    c.draw_circle(Vector2(b, y), 11.0, Color("c23522"), true, -1.0, true)
    UI.icon(c, "cross", Vector2(b - 6.0, y - 6.0), 12, Color.WHITE)
    if till > a:
        c.draw_circle(Vector2(till, y), 10.0, Color("f7f0dc"), true, -1.0, true)
        UI.icon(c, "clock", Vector2(till - 9.0, y - 9.0), 18, UI.DARK)
        text.call(UI.day(due).get_slice(",", 0), till, 43.0, 17, UI.DARK, 1)
    text.call("%s  %s" % [UI.day(end).get_slice(",", 0), fee], w - 2.0, 43.0, 17, UI.DARK_BAD, 2)

# What becomes of them, in words: for who has the screen read out, and for the checks.
static func lines(loads_: Array) -> Array:
    var out := []
    for it in loads_:
        var j: Dictionary = it.job
        match String(it.fate):
            "waits": out.append("Waits for you in %s. Due %s. Gone after %s: %s" % [Game.towns[Game.state.at].name, UI.day(float(j.due)).get_slice(",", 0), UI.day(Waiting.gone_day(j)).get_slice(",", 0), UI.money(-float(it.later))])
            "board": out.append("Goes back on the board here%s" % ("" if float(it.cost) <= 0.0 else ", and so does what it paid on the way: %s" % UI.money(-float(it.cost))))
            _: out.append("Too late to wait: dropped for %s" % UI.money(float(it.cost)))
    return out

static func leave_says(loads_: Array) -> String:
    var who: String = "them" if loads_.size() > 1 else ("him" if String(loads_[0].job.get("person", "")) != "" else "it")
    return "Switch, leave %s here" % who if loads_.all(func(it): return it.fate == "waits") else "Switch without %s" % who
