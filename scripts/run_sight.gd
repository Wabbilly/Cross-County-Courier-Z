class_name RunSight
extends Control
# The aiming mark in the gunner's seat, and the cross on a hit. It sits where the rounds go, opens up while you fire, turns red on a target, snaps to a cross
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
var reach := 22.0              # how far out the mark sits on the line of fire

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
    var from: Vector3 = run.guns.aim_from()
    # the eye is not on the gun's own line, so the mark has to sit as far out as the rounds go: on the target, on the road, or 22 m away
    var want := minf(Game.gun_range(), 22.0)
    if dir.y < -0.01: want = minf(want, from.y / -dir.y)
    if run.guns.near_sight != null: want = clampf((run.bend.point(run.guns._mid(run.guns.near_sight)) - from).dot(dir), 2.0, want)
    reach = lerpf(reach, want, 1.0 - exp(-14.0 * dt))
    var far: Vector3 = from + dir * reach
    if not run.cam.is_position_behind(far): at = run.cam.unproject_position(far)
    on = run.guns.under_sight != null
    queue_redraw()

func _draw() -> void:
    var out: bool = float(Game.state.ammo) <= 0.0
    var col := Color("ff4a35") if on else INK
    aim_mark(self, at, open, col, Game.hit_size())
    # the belt
    var r := float(C.ring)
    var share: float = 1.0 - run.heat / Game.belt()
    var ring := INK
    if run.cool > 0.0:
        share = 1.0 - run.cool / float(Game.CFG.gun_cooldown)
        ring = Color("9aa0a8")
    elif share < 0.3: ring = Color("ff8a3c")
    if not out and share < 0.995:
        draw_mesh(_belt(0), null, Transform2D(0.0, at))
        draw_mesh(_belt(int(ceil(clampf(share, 0.0, 1.0) * STEPS))), null, Transform2D(0.0, at), ring)
        if run.cool > 0.0:
            var f := UI.font("bold")
            var word := "RELOADING" if run.guns.partner else "COOLING"
            draw_string_outline(f, at + Vector2(-60, r + 18), word, HORIZONTAL_ALIGNMENT_CENTER, 120, 16, 4, Color(0, 0, 0, 0.7))
            draw_string(f, at + Vector2(-60, r + 18), word, HORIZONTAL_ALIGNMENT_CENTER, 120, 16, ring)
    if hit_t > 0.0 or kill_t > 0.0:
        var dead := kill_t > 0.0
        var k: float = kill_t / float(C.kill_secs) if dead else hit_t / float(C.hit_secs)
        cross(self, at, k, dead, Game.hit_size())

# The belt round the mark as far as it goes, in so many steps, each made once (scripts/hud_pen.gd). 0 = what it lies on.
const STEPS := 110
var belts := {}
func _belt(step: int) -> ArrayMesh:
    if not belts.has(step):
        var p := HudPen.new()
        if step == 0: p.arc(Vector2.ZERO, float(C.ring), deg_to_rad(125), deg_to_rad(235), 24, Color(0, 0, 0, 0.45), 6.0)
        else: p.arc(Vector2.ZERO, float(C.ring), deg_to_rad(125), deg_to_rad(125 + 110.0 * step / STEPS), 24, Color.WHITE, 3.0)
        belts[step] = p.done()
    return belts[step]

# The four ticks and the dot, opened up by k (0 to 1). A hit is drawn right over them and the eye takes the two as one, so they share their size.
static var dot: ArrayMesh
static func aim_mark(c: CanvasItem, mid: Vector2, k: float, col: Color, size: float) -> void:
    var S: Dictionary = Game.CFG.sight
    var s: float = size * float(S.hit_size)
    var from: float = (float(S.gap) + k * float(S.spread)) * s
    var to: float = from + float(S.tick) * s
    var w := 2.5 * sqrt(s)
    for shade in [true, false]:
        var ink := Color(0, 0, 0, 0.55) if shade else col
        for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]: c.draw_line(mid + d * from, mid + d * to, ink, w + 2.5 if shade else w, true)
        if dot == null:
            var p := HudPen.new()
            p.disc(Vector2.ZERO, 1.0, Color.WHITE, false)
            dot = p.done()
        c.draw_mesh(dot, null, Transform2D(0.0, Vector2.ONE * sqrt(s) * (3.0 if shade else 1.8), 0.0, mid), ink)

# The cross on a hit (white) or a kill (bigger, red), k from 1 as it lands down to 0. size is the slider in Settings, which draws it too.
# The lines thin out slower than the cross shrinks, and keep a dark edge, so a small one still shows on bright sand and on dark asphalt.
static func cross(c: CanvasItem, mid: Vector2, k: float, dead: bool, size: float) -> void:
    var s: float = size * float(Game.CFG.sight.hit_size)
    var col := Color("ff4a35") if dead else Color.WHITE
    var a := (7.0 + (1.0 - k) * (6.0 if dead else 2.0)) * s
    var b := a + (13.0 if dead else 7.0) * s
    var wide := (3.5 if dead else 2.5) * sqrt(s)
    for d in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
        var u: Vector2 = d.normalized()
        c.draw_line(mid + u * maxf(0.0, a - 1.0), mid + u * (b + 1.0), Color(0, 0, 0, 0.6 * k), wide + 2.6, true)
        c.draw_line(mid + u * a, mid + u * b, Color(col, minf(1.0, k * 1.6)), wide, true)
