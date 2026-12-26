class_name GuideCard
extends Control
# What the guided start draws in the menus (scripts/guide.gd): a cream card right over the button it is about, with its point on it, a ring round that
# button, and Skip, which stands in the same place on every screen and in the run.

const SKIP := Vector2(62, 44)
const LINE := 19

var says := ""
var more := ""

# The card goes into the drawer as a row of its own, so it never covers anything.
static func over(target: Control, says_: String, more_ := "") -> GuideCard:
    var c := GuideCard.new()
    c.says = says_
    c.more = more_
    c.accessibility_name = says_ + (". " + more_ if more_ != "" else "")
    c.mouse_filter = Control.MOUSE_FILTER_IGNORE
    c.custom_minimum_size = Vector2(0, 54.0 if more_ != "" else 34.0)
    var sheet := target.get_parent()
    sheet.add_child(c)
    sheet.move_child(c, target.get_index())
    ring(target)
    return c

func face() -> Rect2:
    var w := minf(size.x, maxf(UI.text_width(says, _fs(says, LINE, "heavy"), "heavy"), UI.text_width(more, _fs(more, 17, "bold"), "bold")) + 36.0)
    return Rect2((size.x - w) / 2.0, 0, w, size.y)

func _fs(text: String, most: int, kind: String) -> int: return UI.fit_size(text, size.x - 36.0, most, 13, kind)

func _draw() -> void:
    var r := face()
    var x := size.x / 2.0
    draw_style_box(UI.box(Color(0, 0, 0, 0.4), 6, 0), Rect2(r.position + Vector2(1, 2), r.size))
    draw_style_box(UI.box(UI.INK, 6, 0), r)
    draw_colored_polygon(PackedVector2Array([Vector2(x - 11, r.end.y - 1), Vector2(x + 11, r.end.y - 1), Vector2(x, r.end.y + 10)]), UI.INK)
    draw_string(UI.font("heavy"), Vector2(r.position.x, 24), says, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, _fs(says, LINE, "heavy"), UI.DARK)
    if more != "": draw_string(UI.font("bold"), Vector2(r.position.x, 45), more, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, _fs(more, 17, "bold"), UI.DARK_MUT)

# A ring round a button that breathes.
class Ring extends Control:
    var t := 0.0
    func _process(dt: float) -> void:
        t += dt
        queue_redraw()
    func _draw() -> void:
        var k := 0.5 - 0.5 * cos(t * 4.2)
        for i in range(2):
            var s := StyleBoxFlat.new()
            s.draw_center = false
            s.set_corner_radius_all(8)
            s.set_border_width_all(3)
            s.border_color = Color(UI.INK, lerpf(0.95, 0.55, k) if i == 0 else lerpf(0.5, 0.0, k))
            draw_style_box(s, Rect2(Vector2.ZERO, size).grow(2.0 if i == 0 else 2.0 + 6.0 * k))

static func ring(on: Control) -> void:
    var r := Ring.new()
    r.name = "GuideRing"
    r.mouse_filter = Control.MOUSE_FILTER_IGNORE
    r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    on.add_child(r)

# ---------- Skip
static func skip_rect(screen: Vector2, notch: float) -> Rect2:      # clear of the menus' top plate and of the run's gauges
    return Rect2(Vector2(minf(screen.x, screen.x / 2.0 + UI.WIDE / 2.0) - SKIP.x - 8.0, notch + 116.0), SKIP)

static func paint_skip(on: CanvasItem, r: Rect2, held := false) -> void:
    var in_ := r.grow_individual(0, -5, 0, -5)
    on.draw_style_box(UI.box(Color(0.05, 0.045, 0.04, 0.9 if held else 0.72), 6, 0, Color(UI.INK, 0.5)), in_)
    on.draw_string(UI.font("bold"), Vector2(in_.position.x, in_.get_center().y + 6.5), "Skip", HORIZONTAL_ALIGNMENT_CENTER, in_.size.x, 18, UI.INK)

# For a menu: act is called when the guide has been ended.
static func skip_button(screen: Control, act: Callable) -> Button:
    var b := Button.new()
    b.name = "GuideSkip"
    b.focus_mode = Control.FOCUS_NONE
    b.accessibility_name = "Skip the guide"
    for st in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
    b.draw.connect(func(): paint_skip(b, Rect2(Vector2.ZERO, SKIP), b.button_pressed))
    b.pressed.connect(func():
        Sfx.play("click", 0.05, 0.03)
        Guide.skip()
        b.queue_free()
        act.call())
    screen.add_child(b)
    var stand := func():
        var r := skip_rect(screen.get_viewport_rect().size, UI.safe_edges(screen).x)
        b.position = r.position
        b.size = r.size
    screen.get_viewport().size_changed.connect(stand)
    b.tree_exiting.connect(func(): if screen.get_viewport() and screen.get_viewport().size_changed.is_connected(stand): screen.get_viewport().size_changed.disconnect(stand))
    stand.call()
    return b
