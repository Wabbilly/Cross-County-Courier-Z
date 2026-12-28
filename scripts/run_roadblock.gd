class_name RunRoadblock
extends Node3D
# Road event: an ambush. Wrecks block every lane but one, the shoulders are blocked too, and zombies wait at the gap. A green strip on the
# road leads into the gap, and burning barrels mark it from far off. Often fuel drums stand among the wrecks: shoot them, from either seat,
# and the blast opens a second way through. Hitting a wreck hurts the car and whatever it carries; braking first softens it.
# The wrecks are roadside models (RoadProp). Numbers are in Game.CFG.roadblock.

const LANE_NAMES := ["FAR LEFT", "LEFT", "RIGHT", "FAR RIGHT"]
const PAINTS := ["8a4a30", "5f6a6e", "9a8a5a", "6b3a2a", "4a5a66", "b0a890"]

var run: Node
var C: Dictionary = Game.CFG.roadblock
var mark: MeshInstance3D     # green strip on the road leading into the gap
var state := "idle"         # idle -> warned -> live -> done
var at_miles := -1.0
var blockers := []           # {node, lanes, hit, half, depth, weight, vel, spin}. lanes = which lanes it shuts ([] = the shoulder)
var dressing: Array = []     # barrels and what else stands about: nothing you can hit
var open_lanes := []
var warn_t := 0.0
var strips := {}             # lane -> the green strip on one that was blown open
var drums: Node3D            # the fuel
var tg := {}                 # its entry in run.zs, so every gun on the car can hit it
var blown := false

func setup(r: Node) -> void:
    run = r
    var first: Dictionary = Game.stretches(run.run)[0]
    roll(float(first.from), float(first.to))

# Is there one on the stretch between two depots? Rolled again for every stretch (scripts/run_exits.gd).
func roll(from: float, to: float) -> void:
    if active(): return
    state = "idle"
    at_miles = -1.0
    if randf() < float(C.chance):
        at_miles = from + (to - from) * randf_range(float(C.at[0]), float(C.at[1]))

# For the road director (scripts/run_director.gd): the mile it is due (-1 = none), the seconds of road it needs, and moving it.
func due() -> float: return at_miles if state == "idle" else -1.0
func needs() -> float: return float(C.warn_seconds) + 10.0
func bring() -> void: at_miles = run.prog
func put_off(mile: float) -> void: at_miles = mile

func active() -> bool:
    return state == "warned" or state == "live"

# Lanes the AI driver must stay out of right now (used by run._ai_drive).
func blocked_lanes() -> Array:
    var out := []
    if not active():
        return out
    for b in blockers:
        if not b.hit and b.node.position.z < 3.0 and b.node.position.z > -140.0:
            for l in b.lanes: out.append(l)
    return out

func tick(dt: float, v: float) -> void:
    if state == "idle":
        var room: bool = run.exits.road_left() > run.mi_per_sec * needs()      # never right on top of the depot
        if at_miles >= 0.0 and run.over == "" and run.prog >= at_miles and not run.race.busy() and not run.raiders.busy() and not run.packs.busy() and not run.hazards.in_way() and room:
            state = "warned"
            warn_t = float(C.warn_seconds)
            _build()
            run.events.append("Roadblock ambush")
            Sfx.play("horn", 0.0, 0.0, 0.8)
        return
    if state == "done":
        return
    if state == "warned":
        warn_t -= dt
        run._say("ROADBLOCK · %s LANE%s" % [LANE_NAMES[open_lanes[0]], "\nOR SHOOT THE DRUMS" if drums and not blown else ""], 0.3)
        if warn_t <= 0.0:
            state = "live"
    mark.position.z += v * dt
    for d in dressing: d.position.z += v * dt
    if drums:
        drums.position.z += v * dt
        tg.z = drums.position.z
        tg.x = drums.position.x
        if run.over == "" and absf(drums.position.z) < run.size.solid + 0.6 and absf(drums.position.x - run.car_x) < run.size.wide + 0.9: blow()      # driven into
        elif drums.position.z > 6.0: _forget()
    var gone := true
    for b in blockers:
        var n: Node3D = b.node
        n.position.z += v * dt
        if b.hit: _fly(b, dt)
        elif run.over == "" and absf(n.position.z) < run.size.solid + b.depth and absf(n.position.x - run.car_x) < run.size.wide + b.half: _crash(b, v)
        if n.position.z < 40.0:
            gone = false
    if gone:
        for b in blockers: b.node.queue_free()
        for d in dressing: d.queue_free()
        blockers = []
        dressing = []
        _forget()
        if drums: drums.queue_free()
        drums = null
        mark.queue_free()
        state = "done"

# The car goes into a wreck: it is thrown ahead and aside, the heavier the less.
func _crash(b: Dictionary, v: float) -> void:
    var n: Node3D = b.node
    var fast: float = clampf(run.speed / Game.top_speed(), 0.0, 1.0)
    var away := 1.0 if n.position.x > run.car_x else -1.0
    _throw(b, Vector3(away * (5.0 + 5.0 * fast), 3.0 + 2.5 * fast, -v * 0.7), Vector3(randf_range(-1.5, -0.5), away * -3.2, away * randf_range(0.6, 1.8)))
    run._hurt(float(C.hit_damage) * lerpf(1.0, Game.ram_factor(), 0.5) * lerpf(float(C.hit_slowest), 1.0, fast), "roadblock", n.position.x - run.car_x)
    run.speed *= lerpf(1.0, float(C.hit_slow), fast)
    run._hurt_cargo(float(C.cargo_jolt) * fast, float(C.cargo_jolt) * fast)
    run._say("HIT THE ROADBLOCK", 1.6)
    Sfx.play("crash")
    Sfx.play("glass_shatter", 0.08, 0.2)
    var at: Vector3 = run.bend.point(run.size.nose(run.car_x, n.position.x, 0.7))
    Fx.sparks(run, at, v, 46)
    for i in range(16):      # dust, rust and bits of glass
        var bit := i % 2 == 0
        run.shots.puff(at + Vector3(randf_range(-0.9, 0.9), randf_range(-0.3, 0.5), randf_range(-0.4, 0.4)), Vector3(randf_range(-4, 4), randf_range(1, 5), randf_range(-6, 3)), 0.12 if bit else 0.5, 0.0 if bit else 2.4, randf_range(0.4, 0.9), Color(0.75, 0.82, 0.85, 0.9) if bit else Color(0.42, 0.3, 0.22, 0.6))

func _throw(b: Dictionary, vel: Vector3, spin: Vector3) -> void:
    b.hit = true
    b.vel = vel / float(b.weight)
    b.spin = spin / float(b.weight) if b.weight < 1.5 else spin * Vector3(0.15, 0.6, 0.15)      # long things swing round, they do not tumble

func _fly(b: Dictionary, dt: float) -> void:
    var n: Node3D = b.node
    b.vel.y -= float(C.gravity) * dt
    n.position += b.vel * dt
    var low: float = (Transform3D(n.basis, Vector3.ZERO) * b.box).position.y      # its lowest corner, however it lies
    if n.position.y + low <= 0.0:
        n.position.y = -low
        if b.vel.y < -2.0: Sfx.play("ram_metal", 0.1, 0.0, 0.8, n.position)
        b.vel.y = -b.vel.y * 0.22 if b.vel.y < -1.5 else 0.0
        var slow: float = float(C.drag) * dt
        b.vel.x = move_toward(b.vel.x, 0.0, slow)
        b.vel.z = move_toward(b.vel.z, 0.0, slow * 1.6)
        b.spin = Vector3(0, move_toward(b.spin.y, 0.0, dt * 4.0), 0)
        n.basis = n.basis.slerp(Basis(Vector3.UP, n.basis.get_euler().y), minf(1.0, dt * 9.0)).orthonormalized()      # it settles on its wheels
    else:
        n.rotate_y(b.spin.y * dt)
        n.rotate_object_local(Vector3.RIGHT, b.spin.x * dt)
        n.rotate_object_local(Vector3.BACK, b.spin.z * dt)

# ---------- the fuel
func shot(amount: float) -> void:
    if blown or tg.is_empty(): return
    tg.hp = float(tg.hp) - amount
    if float(tg.hp) <= 0.0: blow()

func blow(says := true) -> void:
    var F: Dictionary = C.fuel
    blown = true
    var at := drums.position
    _forget()
    drums.queue_free()
    drums = null
    var opened := {}
    for b in blockers:
        var off: float = b.node.position.x - at.x
        var reach: float = Vector2(maxf(0.0, absf(off) - b.half), maxf(0.0, absf(b.node.position.z - at.z) - b.depth)).length()
        if b.hit or reach > float(F.blast) and not b.lanes.has(run._nearest_lane(at.x)): continue      # (the one behind the drums always goes: standing across, far back, it was just out of reach)
        var clear := signf(at.x - float(run.LANES[open_lanes[0]]))      # away from the lane that was open
        if absf(off) > 1.5 and signf(off) != clear and b.lanes.size() < 2: continue      # it would land in that lane: it stays where it is
        _throw(b, Vector3(clear * 15.0, 9.0, -12.0) * pow(float(b.weight), 0.7), Vector3(-2.2, clear * -3.0, clear * -2.5))
        for l in b.lanes:
            opened[l] = true
            _green(l)
    run.blast.kill(at, float(F.kills))
    if at.z > -float(F.near) and absf(at.x - run.car_x) < float(F.near): run._hurt(float(F.hurts), "fire", at.x - run.car_x)
    run.blast.boom(at, 6.6, 1.0, {"sparks": 60})      # (scripts/run_blast.gd)
    Sfx.play("mine_blast", 0.05, 0.0, 0.85, at)
    run.feel.shake(float(Game.CFG.feel.knock.boost) * 1.4)
    if not says: return
    run.events.append("Blew a hole in a roadblock")
    run._say("ROADBLOCK BLOWN OPEN" if not opened.is_empty() else "DRUMS GONE", 1.8)

# Something else blew up within "reach" metres of a point (run.hazards.blast: rockets). The fuel goes up with it, or the wrecks there are thrown clear. What shuts "lane"
# goes whole, however far it reaches. fuel = how near the drums have to be. The lanes that are open now turn green as well. Returns how many went.
func blast(at: Vector3, reach: float, lane := -1, fuel := -1.0) -> int:
    if not active(): return 0
    var n := 0
    for b in blockers:
        var off: float = b.node.position.x - at.x
        var far: bool = Vector2(maxf(0.0, absf(off) - b.half), maxf(0.0, absf(b.node.position.z - at.z) - b.depth)).length() > reach
        if b.hit or far and not (b.lanes.has(lane) and absf(b.node.position.z - at.z) < b.depth + 9.0): continue
        var clear := signf(at.x - float(run.LANES[open_lanes[0]])) if absf(at.x - float(run.LANES[open_lanes[0]])) > 0.5 else signf(off + 0.01)
        _throw(b, Vector3(clear * 15.0, 9.0, -12.0) * pow(float(b.weight), 0.7), Vector3(-2.2, clear * -3.0, clear * -2.5))
        n += 1
        for l in b.lanes: _green(l)
    if drums and (drums.position - at).length() < maxf(reach + 1.0, fuel):
        blow(false)
        n += 1
    return n

# A lane that nothing shuts any more: a green strip like the one that was open from the start.
func _green(l: int) -> void:
    if open_lanes.has(l) or strips.has(l) or blockers.any(func(b): return not b.hit and b.lanes.has(l)): return
    var strip: MeshInstance3D = mark.duplicate()
    add_child(strip)
    strip.position = Vector3(float(run.LANES[l]), mark.position.y, mark.position.z)
    strips[l] = strip
    dressing.append(strip)

# What stands in the way, for whatever flies along the road (run.hazards.met): [its box, where it is, null].
func solid() -> Array:
    var out := []
    if not active(): return out
    for b in blockers: if not b.hit: out.append([AABB(Vector3(-b.half, 0.0, -b.depth), Vector3(b.half * 2.0, b.box.end.y, b.depth * 2.0)), Transform3D(Basis.IDENTITY, b.node.position), null])
    if drums: out.append([AABB(Vector3(-0.7, 0.0, -0.7), Vector3(1.4, 1.2, 1.4)), Transform3D(Basis.IDENTITY, drums.position), null])
    return out

func _forget() -> void:
    if tg.is_empty(): return
    tg.st = "dead"      # (run.gd drops it from the list)
    tg = {}

# ---------- building one
func _build() -> void:
    var lanes := [0, 1, 2, 3]
    lanes.shuffle()
    open_lanes = lanes.slice(0, int(C.open_lanes))
    open_lanes.sort()
    blown = false
    strips = {}
    var z0: float = -float(Game.CFG.world_speed) * float(C.warn_seconds) * maxf(0.6, run.speed) - 60.0
    var shut := range(4).filter(func(l): return not open_lanes.has(l))
    # lanes that lie together get something big across them
    var todo := shut.duplicate()
    while not todo.is_empty():
        var row := [todo.pop_front()]
        while not todo.is_empty() and todo[0] == row[-1] + 1: row.append(todo.pop_front())
        if row.size() == 3:
            if randf() < float(C.bus): _put("bus", 1, _mid(row), z0, PI / 2.0 + randf_range(-0.06, 0.06), row, Vector2(5.1, 1.3), 1.8)
            else:
                var near_end: bool = open_lanes.has(row[-1] + 1)      # the single one stands next to the gap
                _car(float(run.LANES[row[-1] if near_end else row[0]]), z0 + randf_range(-1.5, 1.5), [row[-1] if near_end else row[0]], true)
                _pair([row[0], row[1]] if near_end else [row[1], row[2]], z0)
        elif row.size() == 2: _pair(row, z0)
        else: _car(float(run.LANES[row[0]]), z0 + randf_range(-1.5, 1.5), row, true)
    for side in [-1.0, 1.0]:      # no sneaking round on the shoulder
        _car(side * (run.ROAD_HALF + 1.6), z0 + randf_range(-1.0, 1.0), [], true)
    # fires either side of the gap: you see them before you can read the lane
    for side in [-1.0, 1.0]:
        var x: float = float(run.LANES[open_lanes[0 if side < 0.0 else -1]]) + side * 2.2
        var b := RoadProp.make("burn_barrel")
        _dress(b, Vector3(x, 0.0, z0 + 6.5))
        Fx.fire(b, Vector3(0, 0.95, 0), 1.1)
        if side > 0.0: Fx.smoke(b, Vector3(0, 1.6, 0), 1.5, 22)
    if randf() < float(C.fuel.chance): _fuel(shut, z0)
    for i in range(roundi(randi_range(int(C.zombies[0]), int(C.zombies[1])) * run.threat_n)):
        var lane: int = open_lanes.pick_random()
        if i % 4 == 3:      # a big one never plugs the only gap: it waits behind a wreck and comes for you from there
            run._spawn(true, "W", float(run.LANES[shut.pick_random()]) + randf_range(-0.8, 0.8), z0 - randf_range(6.0, 12.0))
        else:
            run._spawn(false, "W", float(run.LANES[lane]) + randf_range(-1.6, 1.6), z0 + randf_range(-9.0, 7.0))
    mark = MeshInstance3D.new()
    mark.mesh = RunBend.strip(2.2, 70.0)
    mark.material_override = RunBend.paint(Color(Color("4fd17a"), 0.4), true, true)
    mark.material_override.render_priority = -1      # (on the road: under the smoke of a rocket)
    mark.position = Vector3(float(run.LANES[open_lanes[0]]), 0.035, z0 + 35.0)
    mark.extra_cull_margin = 60.0
    add_child(mark)

func _mid(row: Array) -> float: return (float(run.LANES[row[0]]) + float(run.LANES[row[-1]])) / 2.0

func _pair(row: Array, z: float) -> void:      # two lanes: a heap of cars, or one car each
    if randf() < float(C.pile): _put("car_pile", 1, _mid(row), z, 0.0, row, Vector2(2.85, 5.0), 2.2)
    else:
        for l in row: _car(float(run.LANES[l]), z + randf_range(-1.5, 1.5), [l], open_lanes.any(func(o): return absi(o - l) == 1))

# straight = it stands along the road, so what you see is what you hit beside the gap. The others may lie across their lane.
func _car(x: float, z: float, lanes: Array, straight: bool) -> void:
    var across: bool = not straight and randf() < 0.6
    _put("dead_car", randi_range(1, 4), x, z, randf_range(-0.1, 0.1) if straight else randf_range(-0.3, 0.3) + (PI / 2.0 if across else 0.0), lanes, Vector2(2.3 if across else 1.1, 1.0 if across else 2.4), 1.0)

func _put(model: String, variant: int, x: float, z: float, turn: float, lanes: Array, size: Vector2, weight: float) -> void:
    var n := Node3D.new()
    n.position = Vector3(x, 0, z)
    n.rotation.y = turn
    add_child(n)
    run.bend.hold(n)
    var body := RoadProp.make(model, variant, Color(PAINTS.pick_random() if model != "bus" else "c99a3a"), 0.25, 0.7 if model == "dead_car" and randf() < 0.3 else 0.0)
    n.add_child(body)
    var box: AABB = body.mesh.get_aabb()
    box.size.y += minf(0.0, box.position.y)      # (the bottoms of flat tyres lie in the road)
    box.position.y = maxf(0.0, box.position.y)
    blockers.append({"node": n, "box": box, "model": model, "lanes": lanes, "hit": false, "half": size.x, "depth": size.y, "weight": weight, "vel": Vector3.ZERO, "spin": Vector3.ZERO})

func _dress(n: Node3D, at: Vector3) -> void:
    n.position = at
    add_child(n)
    run.bend.hold(n)
    dressing.append(n)

func _fuel(shut: Array, z0: float) -> void:
    var lane: int = shut.pick_random()
    drums = RoadProp.make("fuel_drums")
    drums.position = Vector3(float(run.LANES[lane]), 0.0, z0 + 7.2)      # in front of the wrecks, where a round can reach it
    add_child(drums)
    run.bend.hold(drums)
    # (marked "veh" so nothing treats it as a zombie; "idle": the crew leaves it to you)
    tg = {"veh": true, "drums": true, "who": null, "idle": true, "big": false, "hp": float(C.fuel.hp), "st": "veh", "x": drums.position.x, "y": 0.8, "z": drums.position.z, "r": 0.8, "from": "V"}
    run.zs.append(tg)
