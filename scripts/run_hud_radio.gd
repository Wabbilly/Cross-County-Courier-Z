class_name RunHudRadio
extends RefCounted
# The car radio's button on the dash (note N64; Billy, Dec 28: small, right above the camera button, hugging the right edge of the screen). Every tap goes on to
# the next station, after the last one it is off. The dots under the sign are the stations, the lit one is on, and the needle on its dial moves along with it.
# What plays: scripts/music.gd. Drawn like the rocket's button: one mesh for everything, worked out once for each thing it can show.

const SIZE := Vector2(35, 40)
const GAP := 6.0          # between it and the camera button
const TOUCH := Vector2(50, 50)      # what counts as a tap on it
const ROUND := 13.0       # its two corners away from the edge

var hud: RunHud
var kept := {}            # what it shows -> its mesh
var fits := Vector2.INF   # the screen they were made for

func _init(h: RunHud) -> void: hud = h

func rect() -> Rect2:
    var eye := hud._c_eye()
    return Rect2(Vector2(hud.size.x - SIZE.x, eye.y - 27.0 - GAP - SIZE.y), SIZE)

func touch() -> Rect2: return Rect2(Vector2(hud.size.x - TOUCH.x, rect().end.y + 2.0 - TOUCH.y), TOUCH)

func there() -> bool: return Music.may()      # no music at all, no radio. The same while he listens to his own on his phone

func hit(p: Vector2) -> bool: return there() and touch().has_point(p)

func tap() -> void:
    if not there(): return
    var song := Music.next_station()
    hud.run._say("RADIO: %s" % song if song != "" else "RADIO OFF", 1.6)

func draw() -> void:
    if not there(): return
    var now := Vector2(hud.size.x, hud._bot())
    if now != fits:
        fits = now
        kept = {}
    var held: bool = hud.down.get("radio", false)
    var what := [Music.station, held]
    if not kept.has(what):
        var ink := RunHudRocket.Ink.new()
        _face(ink, Music.station, held)
        kept[what] = ink.done()
    hud.draw_mesh(kept[what], null)

# Its outline, this much smaller all round. The side on the screen's edge runs on past it.
func _cut(less: float, down := 0.0) -> PackedVector2Array:
    var r := rect()
    var a := r.position + Vector2(less, less + down)
    var b := Vector2(r.end.x + 6.0, r.end.y - less + down)
    var c := maxf(1.0, ROUND - less)
    var out := PackedVector2Array([Vector2(b.x, a.y)])
    for i in range(9): out.append(a + Vector2(c, c) + Vector2.from_angle(lerpf(-PI / 2.0, -PI, i / 8.0)) * c)
    for i in range(9): out.append(Vector2(a.x + c, b.y - c) + Vector2.from_angle(lerpf(PI, PI / 2.0, i / 8.0)) * c)
    out.append(b)
    return out

func _face(ink: RunHudRocket.Ink, station: int, held: bool) -> void:
    var on := station >= 0
    var sink := 2.0 if held else 0.0
    ink.fill(_cut(-0.5, 1.0 if held else 3.0), Color(0, 0, 0, 0.42))
    ink.fill(_cut(-2.0), Color(0.055, 0.055, 0.063, 0.55))
    ink.fill(_cut(0.0), RunHud.BEZEL)
    ink.fill(_cut(2.6), Color(0, 0, 0, 0.55))
    var cap := RunHud.CAP_BLACK.darkened(0.22) if held else RunHud.CAP_BLACK
    ink.fill(_cut(4.6 if held else 3.8, sink), cap)
    var c := rect().position + Vector2(20.0, 17.5 + sink)      # the middle of the sign
    var pale := RunHud.CREAM if on else Color(0.62, 0.62, 0.63)
    ink.stroke(PackedVector2Array([c + Vector2(-6.4, -4.6), c + Vector2(5.2, -9.9)]), 1.5, pale)      # the aerial
    ink.fill(_box(c + Vector2(-10.5, -4.4), Vector2(21, 14), 2.6), pale)
    var hole := cap.darkened(0.35)
    ink.fill(_disc(c + Vector2(-5.0, 2.6), 3.9), hole)      # the speaker
    ink.fill(_disc(c + Vector2(-5.0, 2.6), 1.7), pale)
    ink.fill(_box(c + Vector2(0.8, -1.8), Vector2(7.6, 4.2), 0.8), Color("7a3410") if on else hole)      # the dial, lit while it plays
    if on: ink.stroke(PackedVector2Array([c + Vector2(2.0 + 1.3 * station, -1.6), c + Vector2(2.0 + 1.3 * station, 2.2)]), 1.2, RunHud.ROUND)
    for x in [2.6, 6.6]: ink.fill(_disc(c + Vector2(x, 5.9), 1.35), hole)      # its two knobs
    var n := Music.stations()
    for i in range(n): ink.fill(_disc(c + Vector2((i - (n - 1) / 2.0) * 4.6, 13.6), 1.7 if i == station else 1.25), RunHud.NEEDLE.lightened(0.12) if i == station else Color(0.42, 0.42, 0.44))

func _box(at: Vector2, s: Vector2, r: float) -> PackedVector2Array:
    var out := PackedVector2Array()
    for k in range(4):
        var mid := at + Vector2(s.x - r if k in [0, 1] else r, r if k in [0, 3] else s.y - r)
        for i in range(5): out.append(mid + Vector2.from_angle(-PI / 2.0 + PI / 2.0 * (k + i / 4.0)) * r)
    return out

func _disc(at: Vector2, r: float) -> PackedVector2Array: return PackedVector2Array(range(18).map(func(i): return at + Vector2.from_angle(TAU * i / 18.0) * r))
