class_name RunHud
extends Control
# The run's dash HUD, drawn by hand so it can look like car parts instead of app buttons.
#   Top:    a speedometer with the gas gauge in its lower gap, a green highway sign (where to, miles left),
#           a trip line, and a black bar with the car's side view (damage by zone), an ammo can and a trailer lamp.
#           The thin red line under the bar is the car's health.
#   Bottom: seat swap, NOS, the rocket and FIRE in the left corner, the camera button bottom right with the radio's above it, and a see-through
#           steering wheel (driver) or spade grips (gunner) to drag. The wheel steers sideways, goes faster pushed forward and brakes pulled back.
# It is laid out for a 390 wide screen and reads everything live from the run (scripts/run.gd) and Game.
# Touches are tracked one finger at a time, so one thumb can hold FIRE while the other steers.
# The picture of the car is traced from its model by tools/hud/make_hud_car.py; which one, and which zones each stretch of it stands for, is in the car's file ("hud").

const CREAM := Color("f4eedd")
const CHROME := Color("c9ccd1")
const MUTED := Color("b9bcc2")
const FACE := Color("0b0b0c")
const BAR := Color(0.078, 0.078, 0.086, 0.88)
const SIGN := Color("00664f")
const NEEDLE := Color("ff6a3d")
const RED := Color("e0352b")
const YELLOW := Color("f2c230")
const ORANGE := Color("f08a24")
const GREEN := Color("7bc47f")
const UNLIT := Color("3d3d40")
const CAP_BLACK := Color("2b2b2e")
const CAP_BLUE := Color("2360bd")
const CAP_RED := Color("c42b21")
const BEZEL := Color("9a9da3")
const CAP_OLIVE := Color("55622c")
const ROUND := Color("f5d547")      # the ammo can's own yellow
# trailer lamp: health share -> colour, read top to bottom (it flashes below CFG.hud.trailer_flash)
const TRAILER_SCALE := [[1.0, "7bc47f"], [0.85, "a6cf6a"], [0.7, "d4d455"], [0.55, "f2c230"], [0.4, "f29a2c"], [0.25, "e8612c"], [0.1, "b3261e"]]

var run                              # the run screen (scripts/run.gd)
var font: Font
var bold: Font
var car := {}                        # its picture: zone name -> Array of PackedVector2Array, plus "wheels", "w", "h", and "zones"
var touches := {}                    # finger index -> {"w": widget, "p0": where it went down, "p": where it is}
var down := {}                       # widget -> true while it is held (drawn pressed in)
var safe_top := 0.0
var safe_bottom := 0.0
var wheel_turn := 0.0
var wheel_lean := 0.0                # 1 = pulled all the way back, -1 = pushed all the way forward
var t := 0.0
var boxes := {}
var splats := []                     # blood on the lens of the bumper camera: {at, r, pts, t}
var hits := {}                       # "left" / "right" / "front" / "rear" -> seconds its red edge glow has left
var rocket := RunHudRocket.new(self) # the rocket's button
var radio := RunHudRadio.new(self)   # the car radio's

func setup(r) -> void:
    run = r
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    font = UI.font("bold")      # the menus' lettering
    bold = UI.font("heavy")
    _load_car()
    var edges := UI.safe_edges(self)      # keep clear of the notch and the home bar (try it on a computer:  -- --notch=55,30)
    safe_top = edges.x
    safe_bottom = edges.y

func _load_car() -> void:
    car.zones = Game.car().hud.zones
    var f := FileAccess.open(String(Game.car().hud.file), FileAccess.READ)
    if f == null:
        return
    var d = JSON.parse_string(f.get_as_text())
    if not (d is Dictionary):
        return
    for k in ["rear", "cabin", "front", "gun", "glass"]:
        var polys := []
        for poly in d.get(k, []):
            var pts := PackedVector2Array()
            for p in poly:
                pts.append(Vector2(float(p[0]), float(p[1])))
            polys.append(pts)
        car[k] = polys
    car.wheels = d.get("wheels", [])
    car.w = float(d.get("w", 122.0))
    car.h = float(d.get("h", 31.0))

# Every shape of the car picture must be drawable as a filled polygon. The trip test calls this.
func car_problems() -> Array:
    var bad := []
    for k in ["rear", "cabin", "front", "gun", "glass"].filter(func(q): return not Game.car().hud.get("without", []).has(q)):      # (without = this car's picture has no such thing)
        if not car.has(k) or car[k].is_empty():
            bad.append("no %s shape" % k)
            continue
        for pts in car[k]:
            if Geometry2D.triangulate_polygon(pts).is_empty():
                bad.append("%s does not triangulate" % k)
    return bad

# ---------- layout (design units: the screen is 390 wide; taller screens get more road in the middle)
func top_origin() -> Vector2: return Vector2(maxf(0.0, (size.x - 390.0) * 0.5), safe_top + 8.0 - 50.0)
func top_height() -> float: return 8.0 + 96.0 + 6.0
func _bot() -> float: return size.y - safe_bottom - 844.0
func _right() -> float: return size.x - 390.0
# The corner under the left thumb (Billy, Dec 27: "short cap 7"). FIRE is where the thumb rests; the rocket is a cap on its shoulder, in the gap between the
# screen's edge, NOS and FIRE (scripts/run_hud_rocket.gd); NOS stands beside it, one hop away; the seat swap is on top, the furthest from an accident. The places hold with
# and without a launcher.
func _c_swap() -> Vector2: return Vector2(42, 668 + _bot())
func _c_nos() -> Vector2: return Vector2(97.3, 725 + _bot())
func _c_fire() -> Vector2: return Vector2(48, 788 + _bot())
func _c_eye() -> Vector2: return Vector2(355 + _right(), 791 + _bot())
func _c_wheel() -> Vector2: return Vector2(243 + _right(), 716 + _bot())
func _c_grips() -> Vector2: return Vector2(size.x * 0.5, 729 + _bot())      # under the gun, which sits mid-screen from the gunner's seat
func _r_pause() -> Rect2: return Rect2(top_origin() + Vector2(334, 52), Vector2(44, 44))
func _gun() -> bool: return run.mode == "gun"
func _has_nos() -> bool: return float(Game.part("boost").power) > 0.0

# What is under a point: a button, the wheel (driver), the grips or the open view (gunner), or nothing.
func widget_at(p: Vector2) -> String:
    if _r_pause().grow(6).has_point(p): return "pause"
    if run.guide.on and run.guide.skip_rect().has_point(p): return "skip"
    if rocket.hit(p): return "rocket"
    if p.distance_to(_c_fire()) < 38 + 10: return "fire"
    if p.distance_to(_c_swap()) < 26 + 8: return "swap"
    if p.distance_to(_c_eye()) < 25 + 8: return "eye"
    if radio.hit(p): return "radio"
    if not _gun() and p.distance_to(_c_nos()) < 27 + 8: return "nos"
    var slot: Control = run.hud.get("event_slot")
    if slot and slot.get_child_count() > 0 and slot.get_global_rect().has_point(p):      # a road event's own buttons
        return ""
    if _gun():
        if p.y < top_origin().y + 50.0 + top_height(): return ""
        return "grips" if Rect2(_c_grips() + Vector2(-95, -75), Vector2(190, 150)).has_point(p) else "aimfire"
    if p.x > 104.0 and p.y > 560.0 + _bot(): return "wheel"
    return ""

func _input(ev: InputEvent) -> void:
    if run == null or run.over != "":
        return
    if ev is InputEventScreenTouch:
        var p: Vector2 = make_input_local(ev).position
        if ev.pressed:
            var w := widget_at(p)
            if w != "":
                touches[ev.index] = {"w": w, "p0": p, "p": p}
                press(w, true)
            elif not touches.is_empty():      # with a thumb on the wheel only that one works the engine's own buttons, so a second finger on a road event's is passed on here
                for b in run.hud.event_slot.find_children("*", "BaseButton", true, false):
                    if b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(ev.position):
                        b.pressed.emit()
                        return
        elif touches.has(ev.index):
            var held: Dictionary = touches[ev.index]
            touches.erase(ev.index)
            press(held.w, false, widget_at(p) == held.w)
    elif ev is InputEventScreenDrag and touches.has(ev.index):
        var held: Dictionary = touches[ev.index]
        var p: Vector2 = make_input_local(ev).position
        drag(held, p - held.p)
        held.p = p

# A widget goes down or comes up. inside = the finger was still on it when it lifted.
func press(w: String, on: bool, inside := true) -> void:
    down[w] = on
    match w:
        "fire": run.fire_held = on
        "aimfire": run.aim_down = on
        "nos":
            if on: run._boost()
        "rocket":
            if on: run.rockets.fire()
        "swap":
            if not on and inside: run._swap_seat()
        "eye":
            if not on and inside: run.next_view()
        "radio":
            if not on and inside: radio.tap()
        "pause":
            if not on and inside: run._pause()
        "skip":
            if not on and inside: run.guide.skip()
        "wheel":
            if not on: _lean(0.0)      # it springs back to the middle
    if on and w in ["swap", "eye", "nos", "pause", "skip"]:
        Sfx.play("click", 0.05, 0.03)

func tap(w: String) -> void:      # press and let go (keys and the trip test)
    press(w, true)
    press(w, false)

func drag(held: Dictionary, rel: Vector2) -> void:
    match held.w:
        "wheel":
            run.steer_by(rel.x)
            _lean(held.p.y + rel.y - held.p0.y)
        "grips", "aimfire":
            run.aim_by(rel)

# The wheel this many pixels nearer to you than where the thumb went down (less than 0: pushed away). A little either way is still the middle, so a thumb
# that only steers neither brakes nor speeds up.
func _lean(px: float) -> void:
    var H: Dictionary = Game.CFG.hud
    var rest := float(H.wheel_rest)
    run.brake = clampf((px - rest) / (float(H.brake_pull) - rest), 0.0, 1.0)
    run.push = clampf((-px - rest) / (float(H.push_reach) - rest), 0.0, 1.0)

# The car was just hit from this side: that edge of the screen glows red for a moment (driver's seat only),
# so you can tell which side something is hanging on or shooting from without reading the car picture.
func hit_from(side: String) -> void:
    hits[side] = float(Game.CFG.hud.hit_glow)

# Something was run down right in front of the bumper camera: drops of it on the lens, gone again in a moment.
func splat(big: bool) -> void:
    for i in range(7 if big else 4):
        var r := randf_range(5.0, 16.0) * (1.6 if big else 1.0) * (1.8 if i == 0 else 1.0)
        var pts := PackedVector2Array()
        var bumps := randf_range(0.0, TAU)
        for k in range(22): pts.append(Vector2.from_angle(TAU * k / 22.0) * r * (1.0 + 0.16 * sin(k * 1.1 + bumps) + 0.1 * sin(k * 2.3 + bumps * 2.0)))
        splats.append({"at": Vector2(randf_range(0.08, 0.92) * size.x, randf_range(0.22, 0.66) * size.y), "r": r, "pts": pts, "t": 0.0, "drip": randf_range(4.0, 26.0)})
    while splats.size() > 24: splats.pop_front()

# What is round the car that a camera looking ahead cannot see, for the bumper and driver's views. Each entry: {side "L", "R" or "B",
# along = metres behind the middle of the car (negative = ahead), across = metres to the side, kind "zombie", "bike" or "truck", n, hot}.
func threats() -> Array:
    var out := []
    var on := {}
    for z in run.zs:
        var across: float = z.x - run.car_x
        if z.has("who"): continue      # (someone on a raider: the vehicle is marked)
        if z.has("veh"):
            if z.z < -5.0 or z.z > 120.0: continue
            var e = z.get("car")      # (the raider it belongs to, scripts/raider.gd)
            var kind := "bike" if not z.big else "truck"
            out.append({"side": "B" if z.z > 6.0 else ("L" if across < 0.0 else "R"), "along": z.z, "across": across, "kind": kind, "n": 1, "lane": e != null and e.kind == "rammer", "hot": e != null and e.about_to_hit()})
        elif z.st in ["grab", "grabT"]:
            var key := "B" if z.st == "grabT" else ("L" if z.side < 0.0 else "R")
            if not on.has(key):
                on[key] = {"side": key, "along": 0.0, "across": 0.0, "kind": "zombie", "n": 0, "hot": true}
                out.append(on[key])
            on[key].n += 1
            on[key].along += (float(z.z) - on[key].along) / on[key].n
            on[key].across += (across - on[key].across) / on[key].n
        elif z.st == "walk" and z.from == "B" and z.z > 1.0 and z.z < 30.0:
            out.append({"side": "B", "along": z.z, "across": across, "kind": "zombie", "n": 1, "hot": false})
    return out

func release_all() -> void:      # the seats swapped or the run ended: nothing stays held
    for i in touches:
        down[touches[i].w] = false
    touches.clear()
    run.fire_held = false
    run.aim_down = false
    _lean(0.0)

func _process(dt: float) -> void:
    t += dt
    for k in hits:
        hits[k] = maxf(0.0, float(hits[k]) - dt)
    for s in splats: s.t += dt
    splats = splats.filter(func(s): return s.t < float(Game.CFG.hud.splat))
    if run and is_instance_valid(run.rig):
        var want: float = clampf((run.car_tx - run.car_x) / 3.7, -1.0, 1.0) * 1.25
        wheel_turn = lerpf(wheel_turn, want, minf(1.0, dt * 10.0))
        var keys: Vector2 = run._keys() if run.mode == "drive" and run.over == "" else Vector2.ZERO
        wheel_lean = lerpf(wheel_lean, clampf(run.brake - run.push + keys.y, -1.0, 1.0), minf(1.0, dt * 22.0))
    queue_redraw()

# ---------- drawing helpers
func _box(key: String, bg: Color, radii: Array, border := Color(0, 0, 0, 0), bw := 0, fill := true) -> StyleBoxFlat:
    if not boxes.has(key):
        var s := StyleBoxFlat.new()
        s.bg_color = bg
        s.draw_center = fill
        s.corner_radius_top_left = radii[0]
        s.corner_radius_top_right = radii[1]
        s.corner_radius_bottom_right = radii[2]
        s.corner_radius_bottom_left = radii[3]
        s.anti_aliasing = true
        if bw > 0:
            s.border_color = border
            s.set_border_width_all(bw)
        boxes[key] = s
    return boxes[key]

func _text(pos: Vector2, s: String, px: int, col: Color, align := 0, f: Font = null) -> void:      # pos is on the baseline; align 0 left, 1 centre, 2 right
    var ft: Font = f if f else bold
    var w: float = ft.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
    draw_string(ft, Vector2(pos.x - (w * 0.5 if align == 1 else (w if align == 2 else 0.0)), pos.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)

func _dir(deg: float) -> Vector2: return Vector2(cos(deg_to_rad(deg)), sin(deg_to_rad(deg)))
func _dim(c: Color, m: float) -> Color: return Color(c.r * m, c.g * m, c.b * m, c.a)
func _flash() -> float: return 0.3 if fmod(t, 0.7) > 0.35 else 1.0

func _draw() -> void:
    if run == null:
        return
    _draw_splats()
    _draw_hits()
    _draw_threats()
    _draw_top()
    _draw_bottom()

func _draw_hits() -> void:
    if run.view > 0.5:
        return
    var y0: float = top_origin().y + 50.0 + top_height()
    var y1: float = 790.0 + _bot()
    for k in hits:
        var a: float = clampf(float(hits[k]) / float(Game.CFG.hud.hit_glow), 0.0, 1.0) * 0.2
        if a <= 0.0:
            continue
        for i in range(3):      # three bands, strongest at the edge
            var w := 9.0 * (i + 1)
            match k:
                "left": draw_rect(Rect2(0, y0, w, y1 - y0), Color(RED, a))
                "right": draw_rect(Rect2(size.x - w, y0, w, y1 - y0), Color(RED, a))
                "front": draw_rect(Rect2(0, y0, size.x, w), Color(RED, a))
                "rear": draw_rect(Rect2(0, y1 - w, size.x, w), Color(RED, a))

func _draw_splats() -> void:
    if splats.is_empty() or run.cams.on != "nose": return
    for s in splats:
        var k: float = s.t / float(Game.CFG.hud.splat)
        var col := Color(0.28, 0.02, 0.015, 0.72 * (1.0 - k * k))
        var at: Vector2 = s.at + Vector2(0, s.drip * k)
        draw_set_transform(at)
        draw_colored_polygon(s.pts, col)
        for i in range(3):      # what flew off it
            draw_circle(Vector2.from_angle(float(s.r) + i * 2.1) * float(s.r) * (1.45 + 0.35 * i), float(s.r) * (0.22 - 0.05 * i), col, true, -1.0, true)
        draw_set_transform(Vector2.ZERO)

# Markers for what the view ahead hides: on the screen's edge for a side, along the bottom of the road for behind.
func _draw_threats() -> void:
    if run.over != "" or run.cams.on == "": return
    var y0: float = top_origin().y + 50.0 + top_height() + 84.0
    var y1: float = 540.0 + _bot()
    var taken := {}
    var inside: bool = run.cams.on == "cabin"
    var behind := []
    for e in threats():
        var blink: float = 0.55 + 0.45 * absf(sin(t * 10.0)) if e.hot else 1.0
        if e.side == "B" and inside: behind.append(e)      # marked on the mirror, below
        elif e.side == "B":
            var x: float = clampf(size.x * 0.5 + e.across * 30.0, 40.0, size.x - 40.0)
            var c := Vector2(x, y1 + 12.0)
            if e.get("lane", false):      # a rammer's lane, as the strip on the road shows it from behind the car
                for i in range(4): draw_rect(Rect2(x - 34.0 + i * 2.0, y1 + 34.0 - i * 13.0, 68.0 - i * 4.0, 12.0), Color(RED, (0.42 - 0.08 * i) * blink))
            draw_colored_polygon(PackedVector2Array([c + Vector2(-9, 27), c + Vector2(9, 27), c + Vector2(0, 18)]), Color(RED, blink))
            _threat_badge(c, e, blink)
            _text(c + Vector2(22, 6), "%d m" % int(maxf(0.0, e.along - run.size.solid)), 16, Color(CREAM, blink))
        else:
            var y: float = lerpf(y0, y1 - 40.0, clampf((e.along + 4.0) / 9.0, 0.0, 1.0))
            while taken.has("%s%d" % [e.side, int(y / 40.0)]): y += 40.0
            taken["%s%d" % [e.side, int(y / 40.0)]] = true
            var c := Vector2(24.0 if e.side == "L" else size.x - 24.0, y)
            var out := -1.0 if e.side == "L" else 1.0
            draw_colored_polygon(PackedVector2Array([c + Vector2(out * 24, 0), c + Vector2(out * 12, -10), c + Vector2(out * 12, 10)]), Color(RED, blink))
            _threat_badge(c, e, blink)
    run.cams.cabin.marks(self, behind)      # (scripts/run_cabin.gd)

func _threat_badge(c: Vector2, e: Dictionary, a: float) -> void:
    draw_circle(c, 17.0, Color(0.05, 0.04, 0.04, 0.8), true, -1.0, true)
    draw_arc(c, 17.0, 0, TAU, 32, Color(RED, a), 2.6, true)
    var ink := Color(CREAM, a)
    match e.kind:
        "zombie":      # a hand coming over the sill
            draw_rect(Rect2(c + Vector2(-5.5, 0), Vector2(11, 8)), ink)
            for i in range(4): draw_line(c + Vector2(-4.5 + i * 3.0, 1), c + Vector2(-5.4 + i * 3.6, -8.0 + absf(i - 1.5) * 1.6), ink, 2.3, true)
            draw_line(c + Vector2(5, 5), c + Vector2(9, 0), ink, 2.3, true)
            if int(e.n) > 1:
                draw_circle(c + Vector2(12, -12), 8.0, RED, true, -1.0, true)
                _text(c + Vector2(12, -7.0), str(int(e.n)), 14, Color.WHITE, 1)
        "bike":      # head on: bars, lamp, one wheel
            draw_line(c + Vector2(-8, -4), c + Vector2(8, -4), ink, 2.2, true)
            draw_circle(c + Vector2(0, -8), 3.4, ink, true, -1.0, true)
            draw_circle(c + Vector2(0, -1), 2.6, ink, true, -1.0, true)
            draw_rect(Rect2(c + Vector2(-1.8, 1), Vector2(3.6, 9)), ink)
        _:      # head on: cab, grille, wheels
            draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -9), c + Vector2(6, -9), c + Vector2(8, -2), c + Vector2(-8, -2)]), ink)
            draw_rect(Rect2(c + Vector2(-10, -1), Vector2(20, 7)), ink)
            draw_rect(Rect2(c + Vector2(-9, 6), Vector2(4, 4)), ink)
            draw_rect(Rect2(c + Vector2(5, 6), Vector2(4, 4)), ink)
            draw_colored_polygon(PackedVector2Array([c + Vector2(-4.6, -7.4), c + Vector2(4.6, -7.4), c + Vector2(5.8, -3.4), c + Vector2(-5.8, -3.4)]), Color(0.05, 0.04, 0.04))

# ---------- top: dial, sign, trip line, car / ammo / trailer bar, health line, pause
func _draw_top() -> void:
    var o := top_origin()
    draw_set_transform(o)
    var left: float = run.miles_left(run.miles)
    # sign: where to and how far. The name shrinks if a long one would not fit.
    draw_style_box(_box("sign", SIGN, [7, 7, 7, 7]), Rect2(62, 60, 264, 31))
    draw_style_box(_box("sign_in", SIGN, [5, 5, 5, 5], Color.WHITE, 2, false), Rect2(64, 62, 260, 27))
    var name: String = Game.towns[run.run.to].name
    var mi := "%d mi" % int(ceil(left))
    var px := 19
    while px > 13 and bold.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + bold.get_string_size(mi, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 10.0 > 209.0:
        px -= 1
    _text(Vector2(110, 82), name, px, Color.WHITE)
    _text(Vector2(316, 82), mi, px, Color.WHITE, 2)
    # trip line: start dot, the part driven, the car's marker, dashes for what is left, flag at the end
    var x0 := 118.0
    var x1 := 316.0
    var xp: float = lerpf(x0, x1, clampf(run.driven() / maxf(1.0, run.driven() + left), 0.0, 1.0))
    draw_line(Vector2(x0, 98), Vector2(x1, 98), Color(CREAM, 0.55), 5.0, true)
    draw_dashed_line(Vector2(xp, 98), Vector2(x1, 98), Color("19191b"), 2.4, 5.0, true, true)
    draw_line(Vector2(x0, 98), Vector2(xp, 98), Color("19191b"), 3.0, true)
    draw_circle(Vector2(x0, 98), 4.2, CREAM, true, -1.0, true)
    draw_circle(Vector2(x0, 98), 3.2, Color("19191b"), true, -1.0, true)
    draw_line(Vector2(x1, 103), Vector2(x1, 92.5), Color("19191b"), 1.8, true)
    draw_colored_polygon(PackedVector2Array([Vector2(x1, 92.5), Vector2(x1 + 7, 92.5), Vector2(x1 + 5, 95.1), Vector2(x1 + 7, 97.7), Vector2(x1, 97.7)]), SIGN)
    var arrow := PackedVector2Array([Vector2(xp - 5, 93.2), Vector2(xp + 5.5, 98), Vector2(xp - 5, 102.8)])
    draw_colored_polygon(arrow, NEEDLE)
    draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[0]]), Color("19191b"), 1.2, true)
    # the bar and what sits on it
    draw_style_box(_box("bar", BAR, [0, 12, 0, 0]), Rect2(62, 104, 316, 38))
    _draw_car(o + Vector2(112, 108), 120.0)
    _draw_can(o + Vector2(242, 106))
    _draw_trailer(o + Vector2(294, 107.5))
    draw_set_transform(o)
    # health line
    var hf: float = clampf(float(Game.state.health) / Game.max_health(), 0.0, 1.0)
    draw_rect(Rect2(62, 142, 316, 2), Color(RED, 0.3))
    draw_rect(Rect2(62, 142, 316.0 * hf, 2), Color(RED, _flash() if hf < 0.2 else 1.0))
    _draw_dial(Vector2(60, 98))
    # pause
    var pr := Rect2(334, 52, 44, 44)
    draw_style_box(_box("pause", BAR, [8, 8, 8, 8], CHROME, 2), pr)
    var pc := pr.get_center() + (Vector2(0, 1) if down.get("pause", false) else Vector2.ZERO)
    draw_line(pc + Vector2(-4.5, -7), pc + Vector2(-4.5, 7), CREAM, 3.6, true)
    draw_line(pc + Vector2(4.5, -7), pc + Vector2(4.5, 7), CREAM, 3.6, true)
    draw_set_transform(Vector2.ZERO)

func _draw_dial(c: Vector2) -> void:
    var R := 46.0
    draw_circle(c, R, FACE, true, -1.0, true)
    draw_arc(c, R, 0, TAU, 64, CHROME, 2.5, true)
    for mph in range(0, 121, 10):
        var d := _dir(135.0 + 270.0 * mph / 120.0)
        var major := mph % 20 == 0
        draw_line(c + d * (R - 3.0), c + d * (R - (8.0 if major else 5.5)), CREAM, 1.6 if major else 1.0, true)
        if major:
            var lp := c + d * (R - (19.0 if mph >= 100 else 16.0))
            _text(lp + Vector2(0, 4.6), str(mph), 13, CREAM, 1)
    # gas, in the gap at the bottom of the dial: empty on the left, full on the right
    var gf: float = clampf(float(Game.state.gas) / Game.tank_gal(), 0.0, 1.0)
    var short: bool = run.exits.short()
    var a0 := deg_to_rad(122.0)
    var a1 := deg_to_rad(58.0)
    draw_arc(c, R - 7.0, a0, a1, 20, Color("4a4a4d"), 5.5, true)
    if gf > 0.0:
        draw_arc(c, R - 7.0, a0, lerpf(a0, a1, gf), 20, Color(RED if gf < 0.22 else CREAM, _flash() if short else 1.0), 5.5, true)
    draw_arc(c, R - 7.0, a0, deg_to_rad(108.0), 8, RED, 5.5, true)
    _gas_mark(c, R, a0, a1)
    _pump(c + Vector2(0, 12.5), CREAM)
    _text(c + Vector2(0, 32), str(int(Game.range_miles())), 15, RED if short else CREAM, 1)
    # speed
    var mph_now: float = run.speed * float(Game.CFG.world_speed) * 2.237
    var nd := _dir(135.0 + 270.0 * clampf(mph_now / 120.0, 0.0, 1.0))
    draw_line(c, c + nd * (R - 12.0), NEEDLE, 3.0, true)
    draw_circle(c, 4.2, CHROME, true, -1.0, true)

# Where the next depot sits on the gas gauge (note N17): gas past the mark gets you there. Green lasts to the end of this run, amber to the
# depot after that one, red means fill up there.
func _gas_mark(c: Vector2, R: float, a0: float, a1: float) -> void:
    if run.over != "" or run.exits.next.is_empty(): return
    var col: Color = {"good": GREEN, "tight": YELLOW, "low": RED}[run.exits.tag]
    if run.exits.short(): col = RED
    var d := _dir(rad_to_deg(lerpf(a0, a1, run.exits.gauge_mark())))
    var side := d.orthogonal()
    var tip := c + d * (R - 10.5)
    draw_line(c + d * (R - 11.0), c + d * (R - 2.5), Color("0b0b0c"), 4.4)
    draw_line(c + d * (R - 11.0), c + d * (R - 2.5), Color(col, _flash() if col == RED else 1.0), 2.4)
    draw_colored_polygon(PackedVector2Array([tip, tip - d * 6.0 + side * 4.0, tip - d * 6.0 - side * 4.0]), Color(col, _flash() if col == RED else 1.0))

func _pump(c: Vector2, col: Color) -> void:      # a small gas pump, about 10 wide
    draw_rect(Rect2(c.x - 4.6, c.y - 5.0, 6.2, 9.6), col, false, 1.2)
    draw_rect(Rect2(c.x - 3.3, c.y - 3.6, 3.6, 2.6), col)
    draw_line(Vector2(c.x - 5.6, c.y + 4.8), Vector2(c.x + 2.8, c.y + 4.8), col, 1.3)
    draw_polyline(PackedVector2Array([Vector2(c.x + 1.6, c.y - 1.6), Vector2(c.x + 3.4, c.y - 1.6), Vector2(c.x + 3.4, c.y + 2.6), Vector2(c.x + 5.0, c.y + 2.6), Vector2(c.x + 5.0, c.y - 2.4), Vector2(c.x + 3.6, c.y - 4.0)]), col, 1.1, true)

# How one stretch of the body is doing: 0 fine .. 1 ripped, and whether a bolt-on part there has come off.
func zone_look(zone: String) -> Dictionary:
    var worst := 0.0
    var gone := false
    for z in car.zones[zone]:
        worst = maxf(worst, float(Game.state.dmg.get(z, 0.0)))
        if Game.zone_torn(z):
            gone = true
    return {"v": worst, "gone": gone}

func zone_color(v: float) -> Color:
    var D: Dictionary = Game.CFG.damage
    if v >= float(D.tear_at): return RED
    if v >= float(D.hud_worn): return ORANGE
    if v >= float(D.dent_at): return YELLOW
    return CREAM

const CAR_HIGH := 31.0
func _draw_car(at: Vector2, width: float) -> void:
    if not car.has("w"):
        return
    var k := minf(width / float(car.w), CAR_HIGH / float(car.h))      # (a tall car is drawn smaller, in the middle of its place)
    draw_set_transform(at + Vector2((width - float(car.w) * k) * 0.5, 0.0), 0.0, Vector2(k, k))
    for zone in ["rear", "cabin", "front"]:
        var look := zone_look(zone)
        var col := zone_color(look.v)
        var fine: bool = look.v < float(Game.CFG.damage.dent_at)
        for pts in car[zone]:
            if look.gone:      # a part has come off here: red outline, nearly empty inside
                draw_colored_polygon(pts, Color(RED, 0.16))
            else:
                draw_colored_polygon(pts, Color(col, 0.24) if fine else col)
            var ring := PackedVector2Array(pts)
            ring.append(pts[0])
            draw_polyline(ring, RED if look.gone else col, 0.9, true)
    for pts in car.glass:
        draw_colored_polygon(pts, Color(FACE, 0.75))
    for pts in car.gun:
        draw_colored_polygon(pts, CREAM)
    for w in car.wheels:
        var wc := Vector2(float(w[0]), float(w[1]))
        draw_circle(wc, float(w[2]), CREAM, true, -1.0, true)
        draw_circle(wc, float(w[2]) - 1.0, FACE, true, -1.0, true)
        draw_circle(wc, float(w[2]) * 0.3, CREAM, true, -1.0, true)

func _draw_can(at: Vector2) -> void:      # the ammo can: what is left of the reserve, as a share
    draw_set_transform(at, 0.0, Vector2(0.75, 0.75))      # drawn 56 x 46, shown 42 x 34.5
    var edge := Color("8d9a55")
    draw_polyline(PackedVector2Array([Vector2(19, 8), Vector2(19, 4), Vector2(20.5, 3), Vector2(35.5, 3), Vector2(37, 4), Vector2(37, 8)]), edge, 2.0, true)
    draw_rect(Rect2(1, 8, 54, 8), Color("5d6b2f"))
    draw_rect(Rect2(1, 8, 54, 8), edge, false, 1.0)
    draw_rect(Rect2(3, 16, 50, 28), Color("3f4a22"))
    draw_rect(Rect2(3, 16, 50, 28), edge, false, 1.0)
    draw_rect(Rect2(25, 12, 6, 7), Color("2c3418"))
    var share: float = float(Game.state.ammo) / Game.ammo_max()
    var low: bool = share < float(Game.CFG.hud.ammo_low)
    _text(Vector2(28, 39), "%d%%" % int(ceil(share * 100.0)), 23, Color(RED.lightened(0.25), _flash()) if low else Color("f5d547"), 1)

func trailer_color(share: float) -> Color:      # green at full, through yellow and orange, to dark red
    var prev: Array = TRAILER_SCALE[0]
    for stop in TRAILER_SCALE:
        if share >= float(stop[0]):
            if stop == prev: return Color(String(stop[1]))
            return Color(String(stop[1])).lerp(Color(String(prev[1])), (share - float(stop[0])) / (float(prev[0]) - float(stop[0])))
        prev = stop
    return Color(String(TRAILER_SCALE[-1][1]))

func _draw_trailer(at: Vector2) -> void:      # lit by the trailer load's condition; dark like a dead dash lamp with nothing hitched
    var job = Game.slot_job("trailer")
    var col := UNLIT
    if job != null:
        var share: float = clampf(float(job.cond) / 100.0, 0.0, 1.0)
        col = trailer_color(share)
        if share * 100.0 < float(Game.CFG.hud.trailer_flash):
            col.a = _flash()
    var k := 74.0 / 72.0
    draw_set_transform(at, 0.0, Vector2(k, k))
    draw_colored_polygon(PackedVector2Array([Vector2(2, 3.5), Vector2(3.5, 2), Vector2(46, 2), Vector2(50.2, 3.8), Vector2(52, 8), Vector2(52, 19), Vector2(66, 20), Vector2(70.5, 20), Vector2(70.5, 22.2), Vector2(52, 22.5), Vector2(2, 22.5)]), col)
    draw_circle(Vector2(70, 21), 1.9, col, true, -1.0, true)
    draw_line(Vector2(60, 21.5), Vector2(60, 27.7), col, 1.7, true)
    draw_line(Vector2(57.6, 28), Vector2(62.4, 28), col, 1.7, true)
    for x in [13.0, 24.0, 35.0, 46.0]:
        draw_line(Vector2(x, 4.5), Vector2(x, 16.5), Color(0.08, 0.08, 0.09, 0.3 * col.a), 1.1)
    draw_colored_polygon(PackedVector2Array([Vector2(9.5, 22.5), Vector2(9.5, 20.2), Vector2(10.8, 17.1), Vector2(13.9, 15.8), Vector2(34.1, 15.8), Vector2(37.2, 17.1), Vector2(38.5, 20.2), Vector2(38.5, 22.5)]), Color("141416"))
    for x in [17.5, 30.5]:
        draw_circle(Vector2(x, 23.6), 5.2, col, true, -1.0, true)
        draw_circle(Vector2(x, 23.6), 3.8, FACE, true, -1.0, true)
        draw_circle(Vector2(x, 23.6), 1.4, col, true, -1.0, true)

# ---------- bottom: dash sill, buttons, wheel or grips
func _draw_bottom() -> void:
    var b := _bot()
    var driving: float = 1.0 - clampf(run.view, 0.0, 1.0)
    var inside: bool = run.cams.on == "cabin"      # looking through his eyes: the car's own dash and wheel are in the picture
    if driving > 0.02 and not inside:      # the dash sill, only from the driver's seat
        draw_rect(Rect2(0, 790 + b, size.x, 54 + safe_bottom), Color(Color("19191b"), driving))
        draw_rect(Rect2(0, 790 + b, size.x, 3), Color(CHROME, driving))
        draw_rect(Rect2(0, 801 + b, size.x, 12), Color(Color("6b4426"), driving))
    # seat swap: the solid figure is the seat you are in
    var sc := _button(_c_swap(), 26.0, CAP_BLACK, "swap")
    _seat_icon(sc, _gun())
    # NOS: only from the driver's seat. An empty socket until a boost is bought.
    if not _gun():
        if _has_nos():
            var bp: Dictionary = Game.part("boost")
            var burning: bool = run.boost_t > 0.0
            var ready: bool = run.boost_cool <= 0.0
            var share := 1.0
            if burning: share = run.boost_t / maxf(0.01, float(bp.seconds))
            elif not ready: share = 1.0 - run.boost_cool / maxf(0.01, float(bp.cooldown))
            _ring(_c_nos(), 31.0, NEEDLE if burning else Color("6fb1ff"), share)
            var nc := _button(_c_nos(), 27.0, CAP_BLUE, "nos", not ready and not burning)
            _text(nc + Vector2(0, 6.5), "NOS", 19, Color(1, 1, 1, 0.6 if (not ready and not burning) else 1.0), 1)
        else:
            draw_circle(_c_nos(), 27.0, Color(0.07, 0.07, 0.075, 0.55), true, -1.0, true)
            for i in range(18):
                draw_arc(_c_nos(), 27.0, TAU * i / 18.0, TAU * (i + 0.55) / 18.0, 4, Color("55585d"), 2.0, true)
    rocket.draw()      # (scripts/run_hud_rocket.gd)
    # FIRE: the ring is the belt. It goes grey and refills while the gun cools, and stays empty with no ammo.
    var out: bool = float(Game.state.ammo) <= 0.0
    var cooling: bool = run.cool > 0.0
    if out:
        _ring(_c_fire(), 42.0, RED, 0.0)
    elif cooling:
        _ring(_c_fire(), 42.0, Color("9aa0a8"), 1.0 - run.cool / float(Game.CFG.gun_cooldown))
    else:
        _ring(_c_fire(), 42.0, NEEDLE, 1.0 - run.heat / Game.belt())
    var dead: bool = (out or (cooling and not (run.mode == "drive" and run.guns.has_nose()))) and not _gun_handgun()      # the headlight guns fire on while the main gun cools
    var fc := _button(_c_fire(), 38.0, CAP_RED, "fire", dead)
    _text(fc + Vector2(0, 10), "FIRE", 28, Color(1, 1, 1, 0.6 if dead else 1.0), 1)
    if run.guns.partner and not out:      # a rifle with magazines: what is left in this one
        var left: int = 0 if cooling else mini(ceili(Game.belt() - run.heat), ceili(float(Game.state.ammo)))
        _text(fc + Vector2(0, 27), str(left), 16, Color(1, 1, 1, 0.45) if cooling else (Color("ffd0c4") if left <= Game.belt() * 0.25 else Color(1, 1, 1, 0.85)), 1)
    # camera
    var ec := _button(_c_eye(), 25.0, CAP_BLACK, "eye")
    _eye_icon(ec)
    radio.draw()      # (scripts/run_hud_radio.gd)
    # wheel or grips
    if inside and driving > 0.5:
        _draw_drag_mark(_c_wheel() + Vector2(clampf(wheel_turn, -1.0, 1.0) * 26.0, 26.0 + 12.0 * wheel_lean))
    elif driving > 0.5:
        _draw_wheel(_c_wheel() + Vector2(0, 12.0 * wheel_lean), wheel_turn)
    else:      # his real hands are on the real grips, so here too only the faint mark of where the thumb goes
        _draw_drag_mark(_c_grips() + Vector2(-(run.aim.x if run.guns.one_side else sin(run.aim.x)) * 10.0, 26.0 - run.aim.y * 30.0), false)
    draw_set_transform(Vector2.ZERO)

func _gun_handgun() -> bool:      # out of belt ammo on the gun: FIRE works the handgun, so it stays lit
    return _gun() and float(Game.state.ammo) <= 0.0

func _ring(c: Vector2, r: float, col: Color, share: float) -> void:
    draw_arc(c, r, 0, TAU, 56, Color(0.055, 0.055, 0.063, 0.62), 5.0, true)
    if share > 0.005:
        draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * clampf(share, 0.0, 1.0), 56, col, 3.0, true)

# A matte dash button: satin bezel, flat cap. Held, the cap sinks, shrinks and darkens. Returns the cap's centre.
func _button(c: Vector2, r: float, cap: Color, id: String, dim := false) -> Vector2:
    var held: bool = down.get(id, false)
    var m := 0.55 if dim else 1.0
    draw_circle(c + Vector2(0, 1.0 if held else 3.0), r + 0.5, Color(0, 0, 0, 0.42), true, -1.0, true)
    draw_circle(c, r + 2.0, Color(0.055, 0.055, 0.063, 0.55), true, -1.0, true)
    draw_circle(c, r, _dim(BEZEL, m), true, -1.0, true)
    draw_arc(c, r - 1.2, deg_to_rad(205), deg_to_rad(335), 16, Color(1, 1, 1, 0.22 * m), 1.4, true)
    var pad := 5.0 if r > 30.0 else 4.0
    var cr: float = (r - pad) * (0.955 if held else 1.0)
    var cc := c + Vector2(0, 2.0 if held else 0.0)
    draw_circle(cc, cr + 1.5, Color(0, 0, 0, 0.5), true, -1.0, true)
    var col := _dim(cap.darkened(0.22) if held else cap, m)
    draw_circle(cc, cr, col, true, -1.0, true)
    if held:
        draw_arc(cc, cr - 2.0, deg_to_rad(200), deg_to_rad(340), 18, Color(0, 0, 0, 0.45), 4.0, true)
    else:
        draw_circle(cc + Vector2(-cr * 0.08, -cr * 0.12), cr * 0.8, Color(col.lightened(0.07), 0.5), true, -1.0, true)
        draw_arc(cc, cr - 1.5, deg_to_rad(25), deg_to_rad(155), 18, Color(0, 0, 0, 0.2), 3.0, true)
    return cc

func _person(c: Vector2, solid: bool) -> void:
    var body := PackedVector2Array()
    for i in range(9):
        var a := PI + PI * i / 8.0
        body.append(c + Vector2(cos(a) * 4.7, 7.6 + sin(a) * 6.6))
    if solid:
        draw_circle(c + Vector2(0, -4.2), 2.9, CREAM, true, -1.0, true)
        draw_colored_polygon(body, CREAM)
    else:
        draw_arc(c + Vector2(0, -4.2), 2.3, 0, TAU, 14, MUTED, 1.2, true)
        body.append(body[0])
        draw_polyline(body, MUTED, 1.2, true)

func _seat_icon(c: Vector2, gunner: bool) -> void:
    _person(c + Vector2(-12, 0), not gunner)
    _person(c + Vector2(12, 0), gunner)
    for s in [[-1.0, -2.6], [1.0, 3.0]]:      # one arrow each way
        var y: float = c.y + s[1]
        var d: float = s[0]
        draw_line(Vector2(c.x - 4 * d, y), Vector2(c.x + 4 * d, y), CREAM, 1.4, true)
        draw_polyline(PackedVector2Array([Vector2(c.x + 1.6 * d, y - 2.4), Vector2(c.x + 4 * d, y), Vector2(c.x + 1.6 * d, y + 2.4)]), CREAM, 1.4, true)

func _eye_icon(c: Vector2) -> void:
    var top := PackedVector2Array()
    var low := PackedVector2Array()
    for i in range(13):
        var x := -10.0 + 20.0 * i / 12.0
        var y := 6.6 * (1.0 - pow(absf(x) / 10.0, 2.0))
        top.append(c + Vector2(x, -y))
        low.append(c + Vector2(x, y))
    draw_polyline(top, CREAM, 1.9, true)
    draw_polyline(low, CREAM, 1.9, true)
    draw_circle(c, 3.3, CREAM, true, -1.0, true)

func _draw_wheel(c: Vector2, ang: float) -> void:      # see-through: the road shows through it
    var a := 0.52
    draw_set_transform(c, ang)
    draw_arc(Vector2.ZERO, 75.0, 0, TAU, 72, Color(0.03, 0.03, 0.03, a), 13.0, true)
    draw_arc(Vector2.ZERO, 76.5, 0, TAU, 72, Color(0.47, 0.47, 0.5, a * 0.8), 3.6, true)
    for i in range(60):
        var d := Vector2(cos(TAU * i / 60.0), sin(TAU * i / 60.0))
        draw_line(d * 67.4, d * 70.0, Color(0.03, 0.03, 0.03, a), 2.4)
    draw_arc(Vector2.ZERO, 77.0, deg_to_rad(212), deg_to_rad(280), 16, Color(1, 1, 1, 0.3), 2.2, true)
    for s in [PI, 0.0, PI / 2.0]:      # three spokes: left, right, down
        draw_set_transform(c, ang + s)
        draw_colored_polygon(PackedVector2Array([Vector2(20, -11), Vector2(68.5, -5.5), Vector2(68.5, 5.5), Vector2(20, 11)]), Color(0.76, 0.78, 0.8, a))
        for slot in [[27.0, 12.0, 7.2], [42.5, 10.0, 6.0], [55.5, 8.0, 4.8]]:
            draw_rect(Rect2(slot[0], -slot[2] / 2.0, slot[1], slot[2]), Color(0.09, 0.09, 0.1, a * 1.2))
    draw_set_transform(c, ang)
    draw_circle(Vector2.ZERO, 25.0, Color(0.7, 0.72, 0.74, a + 0.06), true, -1.0, true)
    draw_circle(Vector2.ZERO, 17.5, Color(0.08, 0.08, 0.09, a + 0.12), true, -1.0, true)
    draw_circle(Vector2.ZERO, 8.0, Color(0.78, 0.15, 0.12, a + 0.2), true, -1.0, true)

# From the driver's eye the real wheel turns in front of you, so there is only a faint mark where your thumb steers: left, right, forward to go faster (it
# lights green) and back to brake (red).
func _draw_drag_mark(c: Vector2, wheel := true) -> void:      # (on the gun up and down only aim)
    var held: bool = down.get("wheel", false) or down.get("grips", false)
    var col := Color(CREAM, 0.75 if held else 0.38)
    draw_set_transform(c)
    draw_circle(Vector2.ZERO, 21.0, Color(0.05, 0.05, 0.06, 0.4), true, -1.0, true)
    draw_arc(Vector2.ZERO, 21.0, 0, TAU, 40, col, 2.0, true)
    for s in [-1.0, 1.0]: draw_polyline(PackedVector2Array([Vector2(s * 34, -8), Vector2(s * 42, 0), Vector2(s * 34, 8)]), col, 2.6, true)
    for s in [-1.0, 1.0]:
        var lit := Color(col, col.a * 0.8) if wheel else col
        if wheel and s * wheel_lean > 0.05: lit = Color(RED.lightened(0.2) if s > 0.0 else GREEN, 0.9)
        draw_polyline(PackedVector2Array([Vector2(-7, s * 30), Vector2(0, s * 37), Vector2(7, s * 30)]), lit, 2.4, true)
