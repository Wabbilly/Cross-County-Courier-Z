class_name UiIcons
extends RefCounted
# More small drawn signs on the same 16 by 16 grid as UI.icon(), which hands every name it does not know itself to this file:
# what the messages and hints of a run show, the switches in Settings, and the pin of a part you are saving for.

static func has(id: String) -> bool:
    return id in ["swerve", "lanes", "brake", "warn", "flag", "eye", "note", "bolt", "wheel", "wheelback", "wheelup", "hand", "swap", "pin", "aim", "mine", "exit", "noexit", "bike", "truck", "sound", "phone", "bulb", "tow", "coin", "gate", "barrier", "spanner", "clock", "rocket", "car", "speed", "ram"]

static func draw(c: CanvasItem, id: String, at: Vector2, s: float, color: Color) -> void:
    var k := s / 16.0
    var p := func(x: float, y: float) -> Vector2: return at + Vector2(x, y) * k
    var line := func(pts: Array, w: float) -> void:
        var v := PackedVector2Array()
        for q in pts: v.append(at + Vector2(q[0], q[1]) * k)
        c.draw_polyline(v, color, w * k, true)
    var fill := func(pts: Array, col: Color) -> void:
        var v := PackedVector2Array()
        for q in pts: v.append(at + Vector2(q[0], q[1]) * k)
        c.draw_colored_polygon(v, col)
    var hole := Color("1b1512") if color.get_luminance() > 0.3 else Color("d8d2c2")
    match id:
        "rocket":
            fill.call([[8.0, 0.2], [10.5, 3.4], [10.9, 5.8], [10.9, 11.8], [5.1, 11.8], [5.1, 5.8], [5.5, 3.4]], color)
            fill.call([[5.1, 8.4], [5.1, 12.8], [2.0, 14.2], [2.0, 11.6]], color)
            fill.call([[10.9, 8.4], [14.0, 11.6], [14.0, 14.2], [10.9, 12.8]], color)
            fill.call([[6.3, 12.6], [9.7, 12.6], [8.0, 16.0]], Color(color, color.a * 0.7))
            c.draw_rect(Rect2(p.call(5.1, 5.9), Vector2(5.8, 1.3) * k), hole)
        "swerve":      # hard left, hard right
            line.call([[11.6, 14.6], [11.6, 11.2], [4.4, 7.6], [4.4, 4.0]], 2.2)
            fill.call([[4.4, 0.4], [8.0, 5.2], [0.8, 5.2]], color)
            line.call([[13.6, 3.4], [13.6, 7.0]], 1.4)
            line.call([[2.4, 11.0], [2.4, 14.6]], 1.4)
        "lanes":      # an arrow over a dashed line
            for y in [0.8, 6.4, 12.0]: c.draw_rect(Rect2(p.call(7.2, y), Vector2(1.6, 3.2) * k), Color(color, color.a * 0.6))
            line.call([[1.2, 8.0], [11.0, 8.0]], 2.4)
            fill.call([[15.6, 8.0], [10.2, 3.8], [10.2, 12.2]], color)
        "brake":      # the round lamp on a dash: a drum and its shoes
            c.draw_arc(p.call(8, 8), 4.4 * k, 0, TAU, 28, color, 1.6 * k, true)
            c.draw_arc(p.call(8, 8), 7.0 * k, -0.9, 0.9, 12, color, 1.6 * k, true)
            c.draw_arc(p.call(8, 8), 7.0 * k, PI - 0.9, PI + 0.9, 12, color, 1.6 * k, true)
            c.draw_rect(Rect2(p.call(7.2, 5.2), Vector2(1.6, 3.6) * k), color)
            c.draw_circle(p.call(8, 10.6), 1.0 * k, color, true, -1.0, true)
        "warn":
            fill.call([[8, 0.8], [15.6, 14.6], [0.4, 14.6]], color)
            c.draw_rect(Rect2(p.call(7.1, 5.4), Vector2(1.8, 5.0) * k), hole)
            c.draw_circle(p.call(8, 12.4), 1.15 * k, hole, true, -1.0, true)
        "flag":
            c.draw_rect(Rect2(p.call(2.0, 1.0), Vector2(1.6, 14.2) * k), color)
            for i in range(12):
                if (i + i / 4) % 2 == 0: c.draw_rect(Rect2(p.call(3.6 + 2.8 * (i % 4), 1.6 + 2.8 * (i / 4)), Vector2(2.8, 2.8) * k), color)
            c.draw_rect(Rect2(p.call(3.6, 1.6), Vector2(11.2, 8.4) * k), color, false, 0.9 * k)
        "eye":
            c.draw_polyline(_lens(at, k, -1.0), color, 1.7 * k, true)
            c.draw_polyline(_lens(at, k, 1.0), color, 1.7 * k, true)
            c.draw_circle(p.call(8, 8), 2.5 * k, color, true, -1.0, true)
        "bolt": fill.call([[9.6, 0.4], [2.8, 9.2], [7.2, 9.2], [5.8, 15.6], [13.2, 6.2], [8.6, 6.2]], color)
        "wheel", "wheelback", "wheelup":      # the wheel; with an arrow below it pulled back, above it pushed forward
            var y: float = {"wheel": 0.0, "wheelback": -2.4, "wheelup": 2.4}[id]
            var r := 6.6 if id == "wheel" else 5.0
            c.draw_arc(p.call(8, 8 + y), r * k, 0, TAU, 32, color, 1.9 * k, true)
            c.draw_circle(p.call(8, 8 + y), 1.9 * k, color, true, -1.0, true)
            for a in [PI, 0.0, PI / 2.0]: c.draw_line(p.call(8, 8 + y), p.call(8 + cos(a) * r, 8 + y + sin(a) * r), color, 1.5 * k, true)
            if id == "wheelback": fill.call([[8, 16.0], [3.8, 11.6], [12.2, 11.6]], color)
            if id == "wheelup": fill.call([[8, 0.0], [12.2, 4.4], [3.8, 4.4]], color)
        "hand":      # a hand that has hold of something
            c.draw_rect(Rect2(p.call(3.6, 7.2), Vector2(8.6, 7.2) * k), color)
            for i in range(4): c.draw_line(p.call(4.6 + i * 2.2, 8), p.call(3.8 + i * 2.7, 1.8 + absf(i - 1.4) * 1.3), color, 1.9 * k, true)
            c.draw_line(p.call(11.4, 12), p.call(14.8, 7.4), color, 2.0 * k, true)
        "swap":
            line.call([[2.4, 5.2], [11.4, 5.2]], 2.0)
            fill.call([[15.2, 5.2], [10.6, 1.6], [10.6, 8.8]], color)
            line.call([[13.6, 11.4], [4.6, 11.4]], 2.0)
            fill.call([[0.8, 11.4], [5.4, 7.8], [5.4, 15.0]], color)
        "pin":      # a push pin
            fill.call([[4.4, 0.8], [11.6, 0.8], [10.8, 2.6], [10.8, 6.4], [13.2, 9.2], [2.8, 9.2], [5.2, 6.4], [5.2, 2.6]], color)
            fill.call([[7.2, 9.2], [8.8, 9.2], [8.0, 15.6]], color)
        "aim":
            c.draw_arc(p.call(8, 8), 4.8 * k, 0, TAU, 28, color, 1.7 * k, true)
            for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]: c.draw_line(p.call(8, 8) + d * 2.6 * k, p.call(8, 8) + d * 7.6 * k, color, 1.7 * k)
        "mine":
            for i in range(8): c.draw_line(p.call(8, 8), p.call(8, 8) + Vector2.from_angle(TAU * i / 8.0) * 7.4 * k, color, 1.9 * k, true)
            c.draw_circle(p.call(8, 8), 5.0 * k, color, true, -1.0, true)
            c.draw_circle(p.call(8, 8), 1.7 * k, hole, true, -1.0, true)
        "exit", "noexit":      # the way off to the right, open or crossed out
            line.call([[4.0, 15.2], [4.0, 0.8]], 2.2)
            line.call([[4.0, 11.6], [11.0, 4.6]], 2.2)
            fill.call([[14.4, 1.2], [13.4, 7.4], [8.2, 2.2]], color)
            if id == "noexit":
                c.draw_line(p.call(7.6, 14.6), p.call(14.6, 7.6), color, 2.2 * k, true)
                c.draw_line(p.call(7.6, 7.6), p.call(14.6, 14.6), color, 2.2 * k, true)
        "bike":      # head on: bars, lamp, one wheel
            line.call([[1.0, 5.4], [15.0, 5.4]], 2.0)
            c.draw_circle(p.call(8, 3.4), 2.8 * k, color, true, -1.0, true)
            c.draw_rect(Rect2(p.call(6.6, 7.0), Vector2(2.8, 8.4) * k), color)
        "truck":
            fill.call([[3.6, 1.4], [12.4, 1.4], [13.8, 7.4], [2.2, 7.4]], color)
            c.draw_rect(Rect2(p.call(0.8, 7.4), Vector2(14.4, 5.0) * k), color)
            for x in [1.6, 11.0]: c.draw_rect(Rect2(p.call(x, 12.4), Vector2(3.4, 2.8) * k), color)
            fill.call([[4.7, 2.8], [11.3, 2.8], [12.2, 6.2], [3.8, 6.2]], hole)
        "sound":
            fill.call([[0.8, 5.4], [3.8, 5.4], [8.2, 1.6], [8.2, 14.4], [3.8, 10.6], [0.8, 10.6]], color)
            c.draw_arc(p.call(8.6, 8), 3.0 * k, -0.9, 0.9, 10, color, 1.5 * k, true)
            c.draw_arc(p.call(8.6, 8), 6.2 * k, -0.9, 0.9, 14, color, 1.5 * k, true)
        "note":      # music
            c.draw_circle(p.call(4.4, 12.6), 2.5 * k, color, true, -1.0, true)
            c.draw_circle(p.call(11.8, 11.2), 2.5 * k, color, true, -1.0, true)
            line.call([[6.2, 12.4], [6.2, 3.0]], 1.5)
            line.call([[13.6, 11.0], [13.6, 1.6]], 1.5)
            fill.call([[5.5, 2.4], [14.3, 0.8], [14.3, 4.2], [5.5, 5.8]], color)
        "phone":      # it buzzes
            c.draw_rect(Rect2(p.call(4.8, 1.0), Vector2(6.4, 14.0) * k), color, false, 1.6 * k)
            c.draw_rect(Rect2(p.call(7.0, 11.8), Vector2(2.0, 1.2) * k), color)
            for x in [1.9, 14.1]: line.call([[x, 4.6], [x, 11.4]], 1.4)
        "bulb":
            c.draw_circle(p.call(8, 6.2), 5.0 * k, color, true, -1.0, true)
            c.draw_rect(Rect2(p.call(5.8, 9.8), Vector2(4.4, 2.0) * k), color)
            for y in [12.4, 14.4]: c.draw_rect(Rect2(p.call(5.8, y), Vector2(4.4, 1.2) * k), color)
        "tow":      # a hook on its cable
            line.call([[8.0, 0.6], [8.0, 6.0]], 1.6)
            c.draw_arc(p.call(8, 9.8), 3.9 * k, -PI / 2.0, PI, 22, color, 2.2 * k, true)
        "coin":
            c.draw_circle(p.call(8, 8), 6.8 * k, color, true, -1.0, true)
            c.draw_string(UI.font("heavy"), p.call(0, 12.0), "$", HORIZONTAL_ALIGNMENT_CENTER, s, maxi(6, int(11.0 * k)), hole)
        "gate":
            c.draw_rect(Rect2(p.call(0.6, 5.0), Vector2(14.8, 4.4) * k), color)
            for x in [2.4, 7.0, 11.6]: fill.call([[x, 9.4], [x + 1.6, 9.4], [x + 3.2, 5.0], [x + 1.6, 5.0]], hole)
            for x in [2.6, 12.0]: c.draw_rect(Rect2(p.call(x, 2.4), Vector2(1.6, 12.4) * k), color)
        "barrier":      # one way open between two blocks
            for x in [0.4, 10.8]: c.draw_rect(Rect2(p.call(x, 5.4), Vector2(4.8, 7.6) * k), color)
            line.call([[8.0, 14.8], [8.0, 5.4]], 1.8)
            fill.call([[8.0, 1.4], [10.6, 6.0], [5.4, 6.0]], color)
        "spanner":
            line.call([[4.6, 12.6], [10.8, 6.0]], 2.8)
            c.draw_arc(p.call(12.0, 4.6), 2.8 * k, -0.2, 4.9, 18, color, 2.2 * k, true)
            c.draw_circle(p.call(4.2, 13.0), 2.0 * k, color, true, -1.0, true)
        "speed":      # the dial of a speedometer, its needle well round
            c.draw_arc(p.call(8.0, 9.4), 6.4 * k, PI * 0.86, PI * 2.14, 28, color, 1.9 * k, true)
            for a in [0.86, 1.18, 1.5, 1.82, 2.14]: c.draw_line(p.call(8.0 + cos(PI * a) * 5.4, 9.4 + sin(PI * a) * 5.4), p.call(8.0 + cos(PI * a) * 3.9, 9.4 + sin(PI * a) * 3.9), color, 1.1 * k, true)
            c.draw_line(p.call(8.0, 9.4), p.call(11.9, 5.6), color, 1.7 * k, true)
            c.draw_circle(p.call(8.0, 9.4), 1.7 * k, color, true, -1.0, true)
        "ram":      # a car that runs into something
            fill.call([[0.0, 12.0], [0.0, 8.6], [1.6, 7.8], [3.2, 4.9], [7.4, 4.9], [8.8, 8.0], [10.4, 8.8], [10.4, 12.0]], color)
            fill.call([[3.0, 7.8], [4.0, 6.0], [6.8, 6.0], [7.6, 7.8]], hole)
            for x in [2.7, 7.9]:
                c.draw_circle(p.call(x, 12.2), 2.2 * k, hole, true, -1.0, true)
                c.draw_circle(p.call(x, 12.2), 1.6 * k, color, true, -1.0, true)
            for q in [[11.6, 8.6, 15.8, 6.4], [12.0, 10.4, 16.0, 10.4], [11.6, 12.2, 15.8, 14.2], [10.9, 7.0, 12.9, 3.4]]: c.draw_line(p.call(q[0], q[1]), p.call(q[2], q[3]), color, 1.5 * k, true)
        "car":      # from the side: the body, a roof with its windows, two wheels
            fill.call([[0.6, 11.4], [0.6, 8.0], [3.0, 7.0], [5.2, 3.6], [11.0, 3.6], [13.0, 7.2], [15.4, 8.2], [15.4, 11.4]], color)
            fill.call([[4.9, 7.0], [6.2, 4.9], [7.5, 4.9], [7.5, 7.0]], hole)
            fill.call([[8.5, 7.0], [8.5, 4.9], [10.3, 4.9], [11.4, 7.0]], hole)
            for x in [4.2, 11.9]:
                c.draw_circle(p.call(x, 11.6), 2.5 * k, hole, true, -1.0, true)
                c.draw_circle(p.call(x, 11.6), 1.9 * k, color, true, -1.0, true)
        "clock":
            c.draw_arc(p.call(8, 8), 6.4 * k, 0, TAU, 30, color, 1.7 * k, true)
            line.call([[8.0, 4.0], [8.0, 8.4], [11.0, 10.0]], 1.7)

static func _lens(at: Vector2, k: float, way: float) -> PackedVector2Array:
    var v := PackedVector2Array()
    for i in range(13):
        var x := -7.4 + 14.8 * i / 12.0
        v.append(at + Vector2(8.0 + x, 8.0 + way * 5.0 * (1.0 - pow(absf(x) / 7.4, 2.0))) * k)
    return v
