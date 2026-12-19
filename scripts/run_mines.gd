class_name RunMines
extends Node3D
# Mines on the road (note N9). Whoever lays one first shows where it is going to lie (a red ring that closes in on the spot), then lets it go:
# it leaves at his speed, skids to a stop and comes at the car with the road. It blinks, and sits in a red patch, so it shows from far off.
# Driving over one hurts the front and the underside, cuts a tire and throws the car up. Numbers: CFG.boss.mines.
#   run.boss.mines.aim(x, z, secs)          the ring at that place of the road, for the one that comes next
#   run.boss.mines.drop(from, to_x, own)    from = where it leaves the hand, to_x = the line it ends up on, own = the speed it has

const RED := Color("ff3b30")

static var _ring: Mesh

var run: Node
var C: Dictionary = Game.CFG.boss.mines
var items: Array = []          # {node, lamp, x, z, y, vy, vx, own, age, hit}
var rings: Array = []          # {node, x, z, t, all}
var hits := 0                  # how many the car drove over
var laid := 0
var t := 0.0
var glow: StandardMaterial3D
var rng := RandomNumberGenerator.new()

func setup(r: Node) -> void:
    run = r
    glow = StandardMaterial3D.new()
    glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    glow.albedo_color = Color(RED, 0.5)

func _flat(size: float) -> MeshInstance3D:
    if _ring == null:      # a ring on the road with a soft middle
        var st := SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        for i in range(24):
            var a := TAU * i / 24.0
            var b := TAU * (i + 1) / 24.0
            for band in [[0.78, 1.0], [0.0, 0.42]]:
                var p := [Vector3(cos(a), 0, sin(a)), Vector3(cos(b), 0, sin(b))]
                for q in [[p[0], band[0]], [p[0], band[1]], [p[1], band[1]], [p[0], band[0]], [p[1], band[1]], [p[1], band[0]]]: st.add_vertex(q[0] * q[1])
        _ring = st.commit()
    var m := MeshInstance3D.new()
    m.mesh = _ring
    m.material_override = glow
    m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    m.scale = Vector3(size, 1.0, size)
    return m

func aim(x: float, z: float, secs: float) -> void:
    var n := _flat(2.4)
    add_child(n)
    run.bend.hold(n)
    n.position = Vector3(x, 0.05, z)
    rings.append({"node": n, "x": x, "z": z, "t": 0.0, "all": secs})

func drop(from: Vector3, to_x: float, own: float) -> void:
    if items.size() >= int(C.most): return
    var n := Node3D.new()
    add_child(n)
    run.bend.hold(n)
    var m := RaiderDrops.model("Prop_Mine")
    if m:
        m.scale = Vector3.ONE * float(C.size)
        n.add_child(m)
    else: run._box(n, Vector3(1.0, 0.3, 1.0), Vector3(0, 0.15, 0), Color("39383a"))
    var patch := _flat(1.5)
    patch.position.y = 0.02
    n.add_child(patch)
    n.position = from
    var stop := own / float(C.slow)      # seconds until it lies still: by then it is on its line
    items.append({"node": n, "lamp": patch, "x": from.x, "z": from.z, "y": from.y, "vy": 1.5, "vx": (to_x - from.x) / maxf(0.5, stop * 0.6), "to": to_x, "own": own, "age": 0.0, "hit": false})
    laid += 1
    Sfx.play("mine_drop", 0.06, 0.0, 1.0, from)

# Lanes with one coming, for the AI driver (and the rings he has had a moment to see).
func lanes() -> Array:
    var out := []
    for i in items:
        if i.z < -2.0 and not i.hit: out.append(run._nearest_lane(i.to))
    for r in rings:
        if r.t > 0.35: out.append(run._nearest_lane(r.x))
    return out

func tick(dt: float, v: float) -> void:
    t += dt
    glow.albedo_color.a = 0.38 + 0.4 * absf(sin(t * 9.0))
    for r in rings:
        r.t += dt
        var k := clampf(r.t / r.all, 0.0, 1.0)
        r.node.position = Vector3(r.x, 0.05, r.z)
        r.node.scale = Vector3(1, 0, 1) * lerpf(2.4, 1.3, k) + Vector3(0, 1, 0)
        if k >= 1.0: r.node.queue_free()
    rings = rings.filter(func(r): return r.t < r.all)
    for i in items:
        i.age += dt
        if i.y > 0.0 or i.vy > 0.0:
            i.vy -= 18.0 * dt
            i.y = maxf(0.0, i.y + i.vy * dt)
        else: i.own = move_toward(i.own, 0.0, float(C.slow) * dt)
        i.x = move_toward(i.x, i.to, absf(i.vx) * dt)
        i.z += (v - i.own) * dt
        i.node.position = Vector3(i.x, i.y, i.z)
        i.lamp.visible = i.z < 0.0
        if not i.hit and i.age > float(C.arm) and run.over == "" and i.z > -2.9 and i.z < 2.4 and absf(i.x - run.car_x) < float(C.reach): blow(i)
    items = items.filter(func(i):
        if i.hit or i.z > 30.0:
            i.node.queue_free()
            return false
        return true)

func blow(i: Dictionary) -> void:
    i.hit = true
    var at: Vector3 = run.bend.point(Vector3(i.x, 0.3, i.z))
    var run_shots: RunShots = run.shots
    for k in range(3): run_shots.puff(at + Vector3(0, 0.5 * k, 0), Vector3.ZERO, 2.6 - 0.6 * k, 8.0, 0.14 + 0.05 * k, Color(1.0, 0.9, 0.65, 0.95), false, true)
    for k in range(22): run_shots.puff(at + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0, 0.8), rng.randf_range(-0.6, 0.6)), Vector3(rng.randf_range(-6, 6), rng.randf_range(3, 11), rng.randf_range(-6, 4)), rng.randf_range(0.7, 1.4), 2.6, rng.randf_range(0.3, 0.7), Color(1.0, rng.randf_range(0.3, 0.6), 0.1, 0.95), true, true)
    for k in range(10): run_shots.puff(at + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(0.2, 1.0), 0), Vector3(rng.randf_range(-3, 3), rng.randf_range(3, 8), rng.randf_range(-2, 2)), rng.randf_range(0.6, 1.2), 3.0, rng.randf_range(0.7, 1.3), Color(0.2, 0.17, 0.14, 0.75))
    Fx.sparks(run, at, run.road_v(), 40)
    Sfx.play("mine_blast", 0.05, 0.0, 1.0, Vector3(i.x, 0.4, i.z))
    hits += 1
    var hurt: float = float(C.hurt) * run.boss.hurts() * lerpf(1.0, Game.ram_factor(), 0.5)      # a good front end takes some of it
    run._hurt(hurt, "mine", i.x - run.car_x)
    if run.over != "" : return
    run._hurt_cargo(float(C.cargo), float(C.cargo))
    run.speed *= float(C.keep)
    run.feel.shake(float(C.shake))
    run.feel.heave[1] += float(C.hop)
    var drops: RaiderDrops = run.raiders.drops
    drops.flat_side = signf(i.x - run.car_x) if absf(i.x - run.car_x) > 0.2 else 1.0
    drops.flat_t = maxf(drops.flat_t, float(C.flat))
    Sfx.play("tire_pop", 0.05)
    run._say("MINE", 1.4)

func clear() -> void:      # the fight is over: what is left goes off by itself
    for r in rings: r.node.queue_free()
    rings.clear()
    for i in items:
        if i.z < -8.0: continue
        i.hit = true
