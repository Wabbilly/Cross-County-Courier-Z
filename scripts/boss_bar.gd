class_name BossBar
extends Control
# The boss under the gauges: his name, and one box for each thing he can do to you, with what is left of the part that does it. A box is struck
# out when its attack is over. The last box is the driver: shut behind a bar until all the others are gone. It also draws the marks on the parts
# themselves: corners round every part you can shoot out, bright on the one your rounds go into, white when they land.

const SIZE := Vector2(330, 52)
const BOXES := [["zombies", "zombie"], ["bikes", "bike"], ["gunmen", "gun"], ["mines", "mine"], ["swing", "tire"], ["driver", "driver"]]
const STRIPE := Color("f2c230")

var boss: RunBoss
var run: Node
var marks: Control
var shares := {}
var key := ""
var t := 0.0
var drawn: ArrayMesh
var dot: ArrayMesh             # the mark on a part that nobody shoots at now

func setup(b: RunBoss) -> void:
    boss = b
    run = b.run
    custom_minimum_size = SIZE
    size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    marks = Control.new()
    marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
    marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    marks.draw.connect(_draw_marks)
    run.hud.mid.get_parent().add_child(marks)
    run.hud.mid.get_parent().move_child(marks, 0)
    visibility_changed.connect(func(): marks.visible = visible)

func follow(b: RunBoss) -> void:
    t += run.get_process_delta_time()
    if b.hauler == null or not visible: return
    if run.raiders.bar: run.raiders.bar.visible = false      # (one bar at a time)
    for q in BOXES:
        var have := 0.0
        var all := 0.0
        if q[0] == "driver":
            have = b.hauler.driver.get("hp", 1.0)
            all = b.hauler.driver.get("max", 1.0)
        else:
            for k in b.hauler.spots:
                if b.hauler.spots[k].def.shuts != q[0]: continue
                have += maxf(0.0, b.hauler.spots[k].hp)
                all += b.hauler.spots[k].max
        shares[q[0]] = clampf(have / maxf(1.0, all), 0.0, 1.0)
    var now := "%s %s %s" % [b.state, b.act, str(shares.values().map(func(x): return snappedf(x, 0.02)))]
    if now != key:
        key = now
        queue_redraw()
    marks.queue_redraw()

# One mesh for all of it, made anew when something on it changes (scripts/hud_pen.gd), and the words over it.
func _draw() -> void:
    var p := HudPen.new()
    p.box(Rect2(Vector2.ZERO, size), [5, 5, 5, 5], Color(UI.BG, 0.74))
    var f := UI.font("heavy")
    var last: bool = boss.state == "last"
    var w := (size.x - 18.0 - 5.0 * 5.0) / 6.0
    for i in range(BOXES.size()):
        var id: String = BOXES[i][0]
        var r := Rect2(9.0 + i * (w + 5.0), 21.0, w, 26.0)
        var left: float = shares.get(id, 1.0)
        var dead := left <= 0.0
        var shut := id == "driver" and not last
        var busy: bool = boss.act == id or (id == "mines" and boss.mine_t >= 0.0)
        p.rect(r, Color(UI.RED, 0.55) if busy and not dead else Color(1, 1, 1, 0.1))
        var ink := Color(1, 1, 1, 0.3) if dead or shut else UI.INK
        _icon(p, BOXES[i][1], r.position + Vector2(w / 2.0, 10.5), ink)
        p.rect(Rect2(r.position + Vector2(3, 21), Vector2(w - 6, 3)), Color(1, 1, 1, 0.18))
        if not dead: p.rect(Rect2(r.position + Vector2(3, 21), Vector2((w - 6) * left, 3)), Color(1, 1, 1, 0.3) if shut else (UI.RED.lerp(UI.BAD, 0.4) if id == "driver" else STRIPE))
        if dead:
            p.line(r.position + Vector2(6, 22), r.position + Vector2(w - 6, 4), UI.BAD, 2.6)
            p.line(r.position + Vector2(6, 4), r.position + Vector2(w - 6, 22), UI.BAD, 2.6)
        elif shut:
            for k in range(4): p.line(r.position + Vector2(w * (0.2 + 0.2 * k), 2), r.position + Vector2(w * (0.2 + 0.2 * k), 19), Color(1, 1, 1, 0.35), 2.0, false)
    drawn = p.done()
    draw_mesh(drawn, null)
    draw_string(f, Vector2(9, 16), String(boss.who.name).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UI.INK)
    var says := "SHOOT THE DRIVER" if last else ("%s LEFT" % UI.count(boss.hauler.left(), "PART").to_upper() if boss.state == "fight" else "FINISHED")
    draw_string(UI.font("bold"), Vector2(0, 16), says, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 9, 14, UI.BAD if last else STRIPE)

func _icon(p: HudPen, id: String, c: Vector2, ink: Color) -> void:
    match id:
        "zombie":      # a hand
            p.rect(Rect2(c + Vector2(-5, 0), Vector2(10, 7)), ink)
            for i in range(4): p.line(c + Vector2(-4 + i * 2.7, 1), c + Vector2(-4.8 + i * 3.2, -7.0 + absf(i - 1.5) * 1.4), ink, 2.1)
            p.line(c + Vector2(4.5, 5), c + Vector2(8, 0), ink, 2.1)
        "bike":
            for s in [-1.0, 1.0]: p.arc(c + Vector2(7.0 * s, 3.5), 3.8, 0.0, TAU, 16, ink, 2.0)
            p.lines(PackedVector2Array([c + Vector2(-7, 3.5), c + Vector2(-2, -1.5), c + Vector2(4, -1.5), c + Vector2(7, 3.5)]), ink, 2.0)
            p.line(c + Vector2(4, -1.5), c + Vector2(2.5, -6), ink, 2.0)
        "gun":
            p.line(c + Vector2(-9, -1), c + Vector2(10, -1), ink, 2.6)
            p.line(c + Vector2(-9, -1), c + Vector2(-9.5, 4), ink, 3.4)
            p.line(c + Vector2(0, 0), c + Vector2(2, 6.5), ink, 2.8)
        "mine":
            p.fill(PackedVector2Array([c + Vector2(-9, 5), c + Vector2(-6, -1), c + Vector2(6, -1), c + Vector2(9, 5)]), ink)
            for s in [-5.0, 0.0, 5.0]: p.line(c + Vector2(s, -1), c + Vector2(s * 1.3, -6), ink, 2.0)
        "tire":
            p.arc(c, 6.2, 0.0, TAU, 24, ink, 4.0)
            p.disc(c, 1.8, ink, false)
        "driver":
            p.disc(c + Vector2(0, -4), 3.4, ink, false)
            p.rect(Rect2(c + Vector2(-5.5, 0.5), Vector2(11, 6)), ink)

# ---------- on the parts themselves
func _draw_marks() -> void:
    if boss == null or boss.hauler == null or not boss.state in ["fight", "last"] or run.over != "": return
    var h: BossHauler = boss.hauler
    var on := ""      # the one that takes the rounds now
    if run.mode == "gun":
        var u = run.guns.under_sight
        if u != null and u.has("boss"): on = String(u.spot)
    else: on = "driver" if h.driver_open() else h.reached()
    for k in h.spots:
        if not h.alive(k): continue
        var tire: bool = String(k).begins_with("Wheel")
        if tire and h.tail_z() < -6.0 and (run.car_x - h.x) * (1.0 if String(k).ends_with("R") else -1.0) < 0.3: continue      # the far side: out of sight behind the trailer
        var sz: Array = [0.0, 0.0, 0.0]
        for w in h.rig.def.weak_spots:
            if w.node == k: sz = w.size
        _mark(h.rig.part("Hit_" + String(k)).global_position, Vector2(maxf(float(sz[2]), 0.95 if tire else 0.0), float(sz[1])), h.spots[k].hp / h.spots[k].max, k == on, h.hit_t.has(k), h.open.has(k))
    if not h.driver.is_empty() and h.driver.hp > 0.0: _mark(h.chest(), Vector2(1.5, 1.5), h.driver.hp / h.driver.max, on == "driver", h.hit_t.has("driver"), false)

func _mark(at: Vector3, big: Vector2, share: float, on: bool, struck: bool, wide_open: bool) -> void:
    var cam: Camera3D = run.cam
    if cam.is_position_behind(at): return
    var c := cam.unproject_position(at)
    var up := cam.unproject_position(at + Vector3(0, 1, 0)).distance_to(c)      # pixels in a metre, there
    var half := Vector2(clampf(big.x * up * 0.5, 7.0, 90.0), clampf(big.y * up * 0.5, 7.0, 90.0)) + Vector2(3, 3)
    var col := Color.WHITE if struck else (Color("ff5a3c") if on else STRIPE)
    var a := 1.0 if on or struck else (0.55 + 0.45 * absf(sin(t * 7.0)) if wide_open else 0.62)
    if not on and not struck and not wide_open:      # the others: a dot each, so you can count them and still see him
        if dot == null:
            var p := HudPen.new()
            p.disc(Vector2.ZERO, 4.5, Color(0, 0, 0, 0.6))
            p.disc(Vector2.ZERO, 2.8, Color(STRIPE, 0.95))
            dot = p.done()
        marks.draw_mesh(dot, null, Transform2D(0.0, c))
        return
    var arm := Vector2(minf(half.x * 0.5, 13.0), minf(half.y * 0.5, 13.0))
    for shade in [true, false]:
        var ink := Color(0, 0, 0, 0.5 * a) if shade else Color(col, a)
        var w := (3.2 if on else 2.2) + (2.4 if shade else 0.0)
        for d in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
            var p: Vector2 = c + half * d
            marks.draw_line(p, p - Vector2(arm.x * d.x, 0), ink, w, true)
            marks.draw_line(p, p - Vector2(0, arm.y * d.y), ink, w, true)
    if share < 0.995:
        var r := Rect2(c + Vector2(-half.x, half.y + 3.0), Vector2(half.x * 2.0, 3.0))
        marks.draw_rect(r.grow(1.0), Color(0, 0, 0, 0.55))
        marks.draw_rect(Rect2(r.position, Vector2(r.size.x * share, 3.0)), col)
