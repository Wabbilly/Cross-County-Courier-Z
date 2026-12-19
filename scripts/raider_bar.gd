class_name RaiderBar
extends Control
# The raiders' health under the gauges: a name and a bar on a dark plate, so it reads over any sky.

const SIZE := Vector2(236, 24)

var title := ""
var share := 1.0

func _init() -> void:
    custom_minimum_size = SIZE
    size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    visible = false

func follow(cars: Array) -> void:
    visible = not cars.is_empty()
    if not visible: return
    var hp := 0.0
    var most := 0.0
    for r in cars:
        hp += maxf(0.0, float(r.tg.hp))
        most += r.hp_max
    var name_now: String = cars[0].title().to_upper() if cars.size() == 1 else "%s x%d" % [cars[0].title().to_upper(), cars.size()]
    var now := clampf(hp / maxf(1.0, most), 0.0, 1.0)
    if name_now != title or absf(now - share) > 0.001:
        title = name_now
        share = now
        queue_redraw()

func _draw() -> void:
    draw_style_box(UI.box(Color(UI.BG, 0.72), 5, 0), Rect2(Vector2.ZERO, size))
    var f := UI.font("bold")
    var w := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
    draw_string(f, Vector2(9, 17), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UI.INK)
    var r := Rect2(w + 18.0, 8.0, size.x - w - 27.0, 8.0)
    draw_rect(r, Color(1, 1, 1, 0.16))
    draw_rect(Rect2(r.position, Vector2(r.size.x * share, r.size.y)), UI.RED.lerp(UI.BAD, 0.35))
