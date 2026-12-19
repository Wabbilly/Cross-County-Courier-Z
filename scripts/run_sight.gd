class_name RunSight
extends Control
# The aiming mark in the gunner's seat. It sits where the rounds go, opens up while you fire, turns red on a target, snaps to a cross
# when you hit and to a bigger red one when you kill. Round it runs the belt: it shortens as the gun heats up, goes grey and fills
# again while it cools. Numbers: CFG.sight.

const INK := Color("f2ead8")

var run: Node
var C: Dictionary = Game.CFG.sight
var open := 0.0                # how far the rounds have pushed it open
var on := false                # something is under it
var hit_t := 0.0
var kill_t := 0.0
var at := Vector2.ZERO

func setup(r: Node) -> void:
    run = r
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func kick() -> void: open = minf(1.0, open + float(C.kick))
func hit(killed: bool) -> void:
    hit_t = float(C.hit_secs)
    if killed: kill_t = float(C.kill_secs)

func tick(dt: float) -> void:
    visible = run.mode == "gun" and run.view > 0.8 and run.over == ""
    open = move_toward(open, 0.0, dt * float(C.settle))
    hit_t -= dt
    kill_t -= dt
    if not visible: return
    var dir: Vector3 = run.guns.aim_dir()
    var from := Vector3(run.car_x + 1.12, 1.18, -run.carriage.position.x if run.carriage else 0.0)
    var far: Vector3 = from + dir * minf(Game.gun_range(), 22.0)
    if not run.cam.is_position_behind(far): at = run.cam.unproject_position(far)
    on = run.guns.under_sight != null
    queue_redraw()

func _draw() -> void:
    var out: bool = float(Game.state.ammo) <= 0.0
    var col := Color("ff4a35") if on else INK
    var gap: float = float(C.gap) + open * float(C.spread)
    for shade in [true, false]:
        var c := Color(0, 0, 0, 0.55) if shade else col
        var w := 5.0 if shade else 2.5
        for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]: draw_line(at + d * gap, at + d * (gap + float(C.tick)), c, w, true)
        draw_circle(at, 3.0 if shade else 1.8, c)
    # the belt
    var r := float(C.ring)
    var share: float = 1.0 - run.heat / Game.belt()
    var ring := INK
    if run.cool > 0.0:
        share = 1.0 - run.cool / float(Game.CFG.gun_cooldown)
        ring = Color("9aa0a8")
    elif share < 0.3: ring = Color("ff8a3c")
    if not out and share < 0.995:
        draw_arc(at, r, deg_to_rad(125), deg_to_rad(235), 24, Color(0, 0, 0, 0.45), 6.0, true)
        draw_arc(at, r, deg_to_rad(125), deg_to_rad(125 + 110 * clampf(share, 0.0, 1.0)), 24, ring, 3.0, true)
        if run.cool > 0.0:
            var f := get_theme_default_font()
            draw_string_outline(f, at + Vector2(-60, r + 18), "COOLING", HORIZONTAL_ALIGNMENT_CENTER, 120, 13, 4, Color(0, 0, 0, 0.7))
            draw_string(f, at + Vector2(-60, r + 18), "COOLING", HORIZONTAL_ALIGNMENT_CENTER, 120, 13, ring)
    if hit_t > 0.0 or kill_t > 0.0:
        var dead := kill_t > 0.0
        var k: float = kill_t / float(C.kill_secs) if dead else hit_t / float(C.hit_secs)
        var c2 := Color("ff4a35") if dead else Color.WHITE
        var a := 7.0 + (1.0 - k) * (6.0 if dead else 2.0)
        var b := a + (13.0 if dead else 7.0)
        for d in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
            var u: Vector2 = d.normalized()
            draw_line(at + u * a, at + u * b, Color(0, 0, 0, 0.5 * k), 6.0, true)
            draw_line(at + u * a, at + u * b, Color(c2, minf(1.0, k * 1.6)), 3.5 if dead else 2.5, true)
