class_name RaiderBar
extends Control
# The raiders' health under the gauges: a name and a bar on a dark plate, so it reads over any sky, and a little head and shoulders for
# everyone on board. It empties as he is hurt and is struck out when he is dead. The one at the wheel is underlined.

const SIZE := Vector2(262, 24)

var title := ""
var share := 1.0
var crew := []                 # [health 0..1, is he driving]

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
        hp += 0.0 if r.gone or r.paid else maxf(0.0, float(r.tg.hp))
        most += r.hp_max
    var name_now: String = cars[0].title().to_upper() if cars.size() == 1 else "RAIDER BIKES"
    var now := clampf(hp / maxf(1.0, most), 0.0, 1.0)
    var who := []
    if cars.size() > 1:      # a pack: one figure for each bike
        for r in cars: who.append([0.0 if r.gone or r.paid else snappedf(clampf(float(r.tg.hp) / r.hp_max, 0.1, 1.0), 0.05), false])
    else: for r in cars:
        for p in r.people: who.append([snappedf(clampf(p.hp / p.hp_max, 0.0, 1.0), 0.05), p.is_driver()])
    if name_now != title or absf(now - share) > 0.001 or who != crew:
        crew = who
        title = name_now
        share = now
        queue_redraw()

func _draw() -> void:
    draw_style_box(UI.box(Color(UI.BG, 0.72), 5, 0), Rect2(Vector2.ZERO, size))
    var f := UI.font("bold")
    var w := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
    draw_string(f, Vector2(9, 17), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UI.INK)
    var room := crew.size() * 15.0 + 4.0
    var r := Rect2(w + 18.0, 8.0, size.x - w - 24.0 - room, 8.0)
    draw_rect(r, Color(1, 1, 1, 0.16))
    draw_rect(Rect2(r.position, Vector2(r.size.x * share, r.size.y)), UI.RED.lerp(UI.BAD, 0.35))
    for i in range(crew.size()):
        _person(Vector2(size.x - room + 8.0 + i * 15.0, 12.0), float(crew[i][0]), crew[i][1])

func _person(at: Vector2, hp: float, driving: bool) -> void:
    var full := UI.RED.lerp(UI.BAD, 0.35) if hp > 0.0 else Color(1, 1, 1, 0.28)
    var empty := Color(1, 1, 1, 0.28)
    draw_circle(at + Vector2(0, -4.5), 3.0, full)
    draw_rect(Rect2(at + Vector2(-4.5, -0.5), Vector2(9, 8)), empty)
    if hp > 0.0: draw_rect(Rect2(at + Vector2(-4.5, 7.5 - 8.0 * hp), Vector2(9, 8.0 * hp)), full)
    else: draw_line(at + Vector2(-5.5, 7.5), at + Vector2(5.5, -7.5), UI.INK, 1.5)
    if driving: draw_line(at + Vector2(-4.5, 9.5), at + Vector2(4.5, 9.5), UI.INK, 1.5)
