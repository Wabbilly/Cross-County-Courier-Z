class_name RunExitCard
extends Control
# What the depot ahead has and how the car is doing, at a glance, while its exit comes up (note N17). Signs and numbers only: gas and ammo price
# there, the car's health, the worst-off load, and whether the gas lasts if you drive on. It hangs under the top bar on the driver's side, so the
# depot's own signs over the gun side stay in sight.
# Everything it knows comes from scripts/run_exits.gd.

const W := 154.0
const GREEN := Color("00664f")
const FUEL := {"good": ["GAS OK", Color("2f8a4a")], "tight": ["GAS TIGHT", Color("d9960f")], "low": ["LOW FUEL", Color("d0281f")]}

var ex: RunExits
var run: Node
var shown := 0.0
var r := {}

func setup(exits: RunExits) -> void:
    ex = exits
    run = ex.run
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    visible = false

func _process(dt: float) -> void:
    var on := ex.near()
    if on: r = ex.next
    shown = move_toward(shown, 1.0 if on else 0.0, dt * 5.0)
    visible = shown > 0.0 and not r.is_empty()
    if visible: queue_redraw()

func box() -> Rect2:
    var y: float = run.hud_ctl.top_origin().y + 50.0 + run.hud_ctl.top_height() + 34.0
    return Rect2(8.0 - (W + 8.0) * (1.0 - ease(shown, 0.4)), y, W, 134.0)

# What it says, for the drawing and the tests: the head line, the rows [icon, words, colour] and the gas.
func says() -> Dictionary:
    var t: Dictionary = Game.towns[r.town]
    var kind := ex.kind(r)
    var hp: float = clampf(float(Game.state.health) / Game.max_health(), 0.0, 1.0)
    var rows := [["pump", "$%.2f" % float(t.gas), UI.INK], ["shell", UI.money(t.ammo), UI.INK], ["heart", "%d%%" % int(ceil(hp * 100.0)), _tint(hp)]]
    var worst := 101.0
    for j in Game.state.cargo: worst = minf(worst, float(j.cond))
    if worst <= 100.0: rows.append(["crate", "%d%%" % int(ceil(worst)), _tint(worst / 100.0)])
    var to_lane: float = float(r.from) - ex.metre()
    var dist := "1 MILE" if to_lane > float(Game.CFG.signs.advance_depot[1]) else ("1/2 MILE" if to_lane > 0.0 else "NOW")
    var foot: Array = ["YOUR EXIT", GREEN] if kind == "stop" else FUEL[ex.tag]
    if kind == "fuel" and ex.tag == "good": foot = ["FUEL STOP", GREEN]
    return {"town": String(t.name), "dist": dist, "rows": rows, "foot": foot, "flash": kind != "stop" and ex.tag == "low"}

func _tint(share: float) -> Color: return Color("7bc47f") if share >= 0.66 else (Color("f2c230") if share >= 0.33 else Color("ff6a55"))

func _draw() -> void:
    if r.is_empty(): return
    var b := box()
    var s := says()
    draw_rect(Rect2(b.position + Vector2(2, 4), b.size), Color(0, 0, 0, 0.35))
    draw_rect(b, Color(0.06, 0.06, 0.065, 0.9))
    # the sign: where, how far, and an arrow off to the right
    draw_rect(Rect2(b.position, Vector2(W, 42)), GREEN)
    draw_rect(Rect2(b.position + Vector2(2, 2), Vector2(W - 4, 38)), Color.WHITE, false, 1.5)
    var heavy := UI.font("heavy")
    var fs := UI.fit_size(s.town, W - 40.0, 20, 13, "heavy")
    draw_string(heavy, b.position + Vector2(8, 20), s.town, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
    draw_string(heavy, b.position + Vector2(8, 36), s.dist, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
    var nod := 2.5 * sin(ex.blink * 7.0)
    var a := b.position + Vector2(W - 19, 22) + Vector2(nod, -nod)
    draw_line(a + Vector2(-9, 9), a + Vector2(5, -5), Color.WHITE, 4.0, true)
    draw_colored_polygon(PackedVector2Array([a + Vector2(9, -9), a + Vector2(8, 4), a + Vector2(-4, -8)]), Color.WHITE)
    # two by two
    for i in range(s.rows.size()):
        var at := b.position + Vector2(9 + 73.0 * (i % 2), 49 + 27.0 * (i / 2))
        var row: Array = s.rows[i]
        if row[0] == "crate":
            draw_rect(Rect2(at + Vector2(1, 2), Vector2(15, 14)), row[2], false, 2.0)
            draw_line(at + Vector2(1, 2), at + Vector2(16, 16), row[2], 1.6, true)
            draw_line(at + Vector2(16, 2), at + Vector2(1, 16), row[2], 1.6, true)
        else: UI.icon(self, row[0], at, 18.0, row[2])
        draw_string(heavy, at + Vector2(22, 16), row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, row[2])
    # the gas, or that this is the stop
    var lit: bool = not s.flash or fmod(ex.blink, 0.5) < 0.32
    var foot := Rect2(b.position + Vector2(4, 104), Vector2(W - 8, 26))
    draw_rect(foot, s.foot[1] if lit else Color(s.foot[1], 0.25))
    var fw := UI.text_width(s.foot[0], 19, "heavy")
    draw_string(heavy, foot.position + Vector2((foot.size.x - fw) / 2.0, 19.5), s.foot[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color.WHITE)
