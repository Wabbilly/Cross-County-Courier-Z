class_name RaiderWarn
extends Control
# Which side the raiders are coming from: a bike badge with an arrow at that edge of the screen, for a moment. "L", "R", "B" (behind) or
# "F" (in front). It blinks while it shows.

var left := {"L": 0.0, "R": 0.0, "B": 0.0, "F": 0.0}
var t := 0.0

func _init() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func show_side(s: String, secs: float) -> void:
    left[s] = maxf(left[s], secs)

func tick(dt: float) -> void:
    t += dt
    var any := false
    for k in left:
        if left[k] > 0.0: any = true
        left[k] = maxf(0.0, left[k] - dt)
    if any or visible: queue_redraw()
    visible = any

func _draw() -> void:
    for k in left:
        if left[k] <= 0.0: continue
        var at: Vector2 = {"L": Vector2(34, size.y * 0.43), "R": Vector2(size.x - 34, size.y * 0.43), "B": Vector2(size.x - 34, size.y * 0.56), "F": Vector2(size.x - 34, size.y * 0.33)}[k]      # (the middle belongs to the road, the messages and the hints)
        var dir: Vector2 = {"L": Vector2.LEFT, "R": Vector2.RIGHT, "B": Vector2.DOWN, "F": Vector2.UP}[k]
        _badge(at, dir, (0.55 + 0.45 * absf(sin(t * 8.0))) * minf(1.0, float(left[k]) * 4.0))

func _badge(at: Vector2, dir: Vector2, a: float) -> void:
    var ink := Color(UI.INK, a)
    draw_circle(at, 22.0, Color(UI.RED, 0.85 * a))
    draw_arc(at, 22.0, 0.0, TAU, 32, ink, 2.0, true)
    # a bike from the side: two wheels, a frame, bars and a rider's back
    for s in [-1.0, 1.0]: draw_arc(at + Vector2(8.5 * s, 5.0), 4.6, 0.0, TAU, 18, ink, 2.2, true)
    draw_polyline(PackedVector2Array([at + Vector2(-8.5, 5), at + Vector2(-2, -1), at + Vector2(5, -1), at + Vector2(8.5, 5)]), ink, 2.4, true)
    draw_line(at + Vector2(5, -1), at + Vector2(3.5, -6.5), ink, 2.2, true)
    draw_line(at + Vector2(-3, -1), at + Vector2(0.5, -9), ink, 3.6, true)
    draw_circle(at + Vector2(2.2, -12), 2.8, ink)
    var tip := at + dir * 33.0
    var across := dir.orthogonal() * 7.0
    draw_colored_polygon(PackedVector2Array([tip, at + dir * 25.0 + across, at + dir * 25.0 - across]), Color(UI.RED, a))
