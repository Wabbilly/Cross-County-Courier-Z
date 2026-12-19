class_name RunDepot
extends Node3D
# The depots a run passes: a walled safe zone at the top of every depot's ramp, in sight from the road (note N18, audit U5). Scrap walls with a
# gate onto the ramps, a hall, towers with floodlights, a mast with the depot's name turned to the traffic. The way off ends at the gate and
# the way on starts there. Like the ramps it is laid out on the straight road and bends with it in the shader. Two draw calls each: what the
# sun lights, and what shines by itself. Sizes: CFG.depot (metres). Original, no brands.

var run: Node
var C: Dictionary = Game.CFG.depot
var road: Node3D
var queue := []
var standing := []      # [its ramp, node]

func setup(r: Node) -> void:
    run = r
    road = Node3D.new()
    add_child(road)
    queue = run.ramps.list.filter(func(x): return x.kind == "off" and x.depot)

func tick() -> void:
    var car: float = float(run.prog) * run.ramps.mpm
    road.position.z = car
    while not queue.is_empty() and float(queue[0].at) - car < float(C.see_ahead):
        var r: Dictionary = queue.pop_front()
        if float(r.at) + float(C.to) > car - 30.0:
            var n := build(r, run)
            road.add_child(n)
            standing.append([r, n])
    for s in standing:
        if float(s[0].at) + float(C.to) < car - 40.0: s[1].queue_free()
    standing = standing.filter(func(s): return float(s[0].at) + float(C.to) >= car - 40.0)

func jump() -> void:
    for s in standing: s[1].queue_free()
    standing.clear()
    queue = run.ramps.list.filter(func(x): return x.kind == "off" and x.depot)
    tick()

# The ground it stands on: across the road, and along it past the nose of its ramp.
static func plot() -> Rect2:
    var c: Dictionary = Game.CFG.depot
    return Rect2(float(c.x[0]), float(c.from), float(c.x[1]) - float(c.x[0]), float(c.to) - float(c.from))

static func build(r: Dictionary, run_: Node) -> Node3D:
    var c: Dictionary = Game.CFG.depot
    var k := float(r.at)
    var up := float(r.rise)
    var x0 := float(c.x[0])
    var x1 := float(c.x[1])
    var m0 := k + float(c.from)
    var m1 := k + float(c.to)
    var mid := (m0 + m1) / 2.0
    var high := float(c.wall)
    var land: Color = run_.scenery.ground_at(minf(m0, run_.miles * run_.ramps.mpm))
    var rng := RandomNumberGenerator.new()
    rng.seed = hash("depot " + String(r.town))
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var lit := SurfaceTool.new()
    lit.begin(Mesh.PRIMITIVE_TRIANGLES)
    # everything is given as across, up from the yard, metres along
    var box := func(on: SurfaceTool, x: float, y: float, m: float, wide: float, tall: float, long: float, color: Color, turn := 0.0):
        RunShapes._box(on, Transform3D(Basis(Vector3.UP, turn), Vector3(x, up + y, -m)), Vector3(wide, tall, long), color)
    # the plot, level with the end of the ramp, and its banks down to the land
    var tar := Color("3a3a3b")
    var gate := float(c.gate)
    var lot := [Vector3(x0 - 10.0, up - 0.02, -m0 + 4.0), Vector3(x0 - 10.0, up - 0.02, -m1 - 4.0), Vector3(x1 + 4.0, up - 0.02, -m1 - 4.0), Vector3(x1 + 4.0, up - 0.02, -m0 + 4.0)]
    RunShapes._quad(st, Transform3D.IDENTITY, lot[0], lot[3], lot[2], lot[1], tar)
    for i in range(4):
        var a: Vector3 = lot[i]
        var b: Vector3 = lot[(i + 1) % 4]
        var out := (b - a).cross(Vector3.UP).normalized() * -(up + 0.3) * 1.7
        RunShapes._quad(st, Transform3D.IDENTITY, a, b, Vector3(b.x, -0.12, b.z) + out, Vector3(a.x, -0.12, a.z) + out, land * 0.94)
        RunShapes._quad(st, Transform3D.IDENTITY, b, a, Vector3(a.x, -0.12, a.z) + out, Vector3(b.x, -0.12, b.z) + out, land * 0.94)
    # walls: sheets of whatever was around, with posts and a run of wire on top
    var sheets := ["6d5a48", "5b6062", "7a4a30", "4f5a4a", "66615a", "825a36", "56606a"]
    var wall := func(from: Vector2, to: Vector2):      # (across, along)
        var n := int(ceil(from.distance_to(to) / 4.0))
        var turn := atan2(to.x - from.x, -(to.y - from.y))
        for i in range(n):
            var p := from.lerp(to, (i + 0.5) / n)
            var tall := high * rng.randf_range(0.86, 1.1)
            box.call(st, p.x, tall / 2.0, p.y, 0.25, tall, from.distance_to(to) / n - 0.06, Color(sheets[rng.randi() % sheets.size()]).darkened(rng.randf_range(0.0, 0.18)), turn)
            box.call(st, from.lerp(to, float(i) / n).x, high * 0.58, from.lerp(to, float(i) / n).y, 0.34, high * 1.16, 0.34, Color("2f2c29"), turn)
        box.call(st, (from.x + to.x) / 2.0, high * 1.13, (from.y + to.y) / 2.0, 0.07, 0.07, from.distance_to(to), Color("8a8780"), turn)
    wall.call(Vector2(x0, m0), Vector2(x0, mid - gate / 2.0))
    wall.call(Vector2(x0, mid + gate / 2.0), Vector2(x0, m1))
    wall.call(Vector2(x0, m0), Vector2(x1, m0))
    wall.call(Vector2(x0, m1), Vector2(x1, m1))
    wall.call(Vector2(x1, m0), Vector2(x1, m1))
    # the gate: two posts with lamps, a beam, its doors slid open
    for s in [-1.0, 1.0]:
        var m: float = mid + s * gate / 2.0
        box.call(st, x0, high * 0.75, m, 0.9, high * 1.5, 0.9, Color("3b3936"))
        box.call(lit, x0 - 0.2, high * 1.55, m, 0.7, 0.45, 0.7, Color("ffd98a"))
        box.call(st, x0 - 0.4, high * 0.45, m + s * 3.2, 0.2, high * 0.9, 5.6, Color("8a6a2a"))
        for i in range(3): box.call(st, x0 - 0.52, high * 0.45, m + s * (1.4 + 1.7 * i), 0.05, high * 0.9, 0.5, Color("1c1b1a"))
    box.call(st, x0, high * 1.42, mid, 0.6, 0.5, gate, Color("3b3936"))
    # the hall: long, ridged roof, a row of lit windows toward the road
    var hx := x0 + (x1 - x0) * 0.62
    var long := (m1 - m0) * 0.62
    box.call(st, hx, 3.6, mid + 3.0, 15.0, 7.2, long, Color("6a6558"))
    RunShapes._roof(st, Transform3D(Basis.IDENTITY, Vector3(hx, up + 8.7, -(mid + 3.0))), Vector3(16.4, 3.0, long + 1.2), Color("5a3a2c"))
    for i in range(6): box.call(lit, hx - 7.55, 4.6, mid + 3.0 + (i - 2.5) * long / 6.6, 0.12, 1.3, 2.4, Color("ffcf7a"))
    box.call(lit, hx, 5.4, mid + 3.0 - long / 2.0 - 0.06, 5.0, 1.5, 0.12, Color("ffcf7a"))
    box.call(st, hx, 2.2, mid + 3.0 - long / 2.0 - 0.08, 4.4, 4.4, 0.16, Color("34383a"))
    # stacked containers and a water tank, different at every depot
    for i in range(3):
        var cx := x0 + 6.0 + rng.randf_range(0.0, 3.0)
        box.call(st, cx, 1.4, m1 - 7.0 - i * 3.4, 6.1, 2.8, 2.6, Color(["7a3426", "35566a", "6a6a3a"][(i + rng.randi()) % 3]))
        if rng.randf() < 0.6: box.call(st, cx + 0.5, 4.2, m1 - 7.0 - i * 3.4, 6.1, 2.8, 2.6, Color(["8a6a2a", "4a5a3a", "6a3a30"][rng.randi() % 3]))
    for q in [Vector2(-1.6, -1.6), Vector2(1.6, -1.6), Vector2(-1.6, 1.6), Vector2(1.6, 1.6)]: box.call(st, x1 - 7.0 + q.x, 5.5, m1 - 7.0 + q.y, 0.35, 11.0, 0.35, Color("55524c"))
    RunShapes._cyl(st, Transform3D(Basis.IDENTITY, Vector3(x1 - 7.0, up + 13.0, -(m1 - 7.0))), 3.0, 3.0, 4.2, Color("74706a"))
    RunShapes._cyl(st, Transform3D(Basis.IDENTITY, Vector3(x1 - 7.0, up + 15.8, -(m1 - 7.0))), 3.3, 0.3, 1.5, Color("5a4a3c"))
    # towers at the corners toward the road, floodlights turned to it
    for m in [m0 + 1.5, m1 - 1.5]:
        for q in [Vector2(-1.1, -1.1), Vector2(1.1, -1.1), Vector2(-1.1, 1.1), Vector2(1.1, 1.1)]: box.call(st, x0 + 1.6 + q.x, 5.5, m + q.y, 0.28, 11.0, 0.28, Color("4a463f"))
        box.call(st, x0 + 1.6, 11.1, m, 3.4, 0.3, 3.4, Color("4a463f"))
        box.call(st, x0 + 1.6, 12.0, m, 3.2, 1.5, 3.2, Color("6d5a48"))
        box.call(st, x0 + 1.6, 14.3, m, 3.8, 0.25, 3.8, Color("4f3628"))
        for z in [-0.9, 0.9]: box.call(lit, x0 - 0.2, 13.3, m + z, 0.5, 0.8, 1.2, Color("fff3cf"))
        for z in [-0.9, 0.9]: box.call(lit, x0 + 1.6 + z, 13.3, m - 1.75, 1.2, 0.8, 0.4, Color("fff3cf"))
    # the mast: its name, seen from the road long before the exit
    var sx := x0 + 9.0
    var sm := m0 - 2.0
    for s in [-6.2, 6.2]: box.call(st, sx + s, 8.6, sm, 0.5, 17.2, 0.5, Color("55585c"))
    var k2 := SignKit.new(run_.signs.font, run_.signs.heavy, hash(String(r.town)))
    k2.face(sx, up + 14.8, 15.6, 5.4, "service")
    k2.text("DEPOT", 1.7, sx, up + 16.0, 0.22, "text", 13.6, true)
    k2.text(String(r.name), 1.35, sx, up + 13.5, 0.22, "text", 14.0)
    st.append_from(k2.done(), 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, -sm + 0.35)))
    for s in [-6.2, 0.0, 6.2]: box.call(lit, sx + s, 18.0, sm - 0.6, 0.9, 0.35, 0.5, Color("fff3cf"))
    var out := Node3D.new()
    for q in [[st, RunBend.paint(Color.WHITE, false, false, 1.0, 0.0)], [lit, RunBend.paint(Color.WHITE, false, true)]]:
        var mi := MeshInstance3D.new()
        mi.mesh = q[0].commit()
        mi.material_override = q[1]
        mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        mi.extra_cull_margin = 200.0
        out.add_child(mi)
    return out
