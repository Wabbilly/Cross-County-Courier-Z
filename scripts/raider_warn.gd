class_name RaiderWarn
extends Control
# Which side the raiders are coming from: a bike badge with an arrow at that edge of the screen, for a moment. "L", "R", "B" (behind) or
# "F" (in front). It blinks while it shows.

var left := {"L": 0.0, "R": 0.0, "B": 0.0, "F": 0.0}
var t := 0.0
var badges := {}               # which way -> its mesh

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

# One mesh for each way he can come from, made the first time (scripts/hud_pen.gd), and shown as bright as it has to be now.
func _badge(at: Vector2, dir: Vector2, a: float) -> void:
    if not badges.has(dir):
        var p := HudPen.new()
        _make(p, dir)
        badges[dir] = p.done()
    draw_mesh(badges[dir], null, Transform2D(0.0, at), Color(1, 1, 1, a))

func _make(p: HudPen, dir: Vector2) -> void:
    p.disc(Vector2.ZERO, 22.0, Color(UI.RED, 0.85), false)
    p.arc(Vector2.ZERO, 22.0, 0.0, TAU, 32, UI.INK, 2.0)
    # a bike from the side: two wheels, a frame, bars and a rider's back
    for s in [-1.0, 1.0]: p.arc(Vector2(8.5 * s, 5.0), 4.6, 0.0, TAU, 18, UI.INK, 2.2)
    p.lines(PackedVector2Array([Vector2(-8.5, 5), Vector2(-2, -1), Vector2(5, -1), Vector2(8.5, 5)]), UI.INK, 2.4)
    p.line(Vector2(5, -1), Vector2(3.5, -6.5), UI.INK, 2.2)
    p.line(Vector2(-3, -1), Vector2(0.5, -9), UI.INK, 3.6)
    p.disc(Vector2(2.2, -12), 2.8, UI.INK, false)
    var across := dir.orthogonal() * 7.0
    p.fill(PackedVector2Array([dir * 33.0, dir * 25.0 + across, dir * 25.0 - across]), UI.RED)
