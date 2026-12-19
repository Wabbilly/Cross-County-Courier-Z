class_name RunRoadblock
extends Node3D
# Road event: an ambush. Wrecks block every lane but one, the shoulders are blocked too, and zombies wait at the gap.
# Hitting a wreck hurts the car and whatever it carries. Numbers are in Game.CFG.roadblock.

const LANE_NAMES := ["FAR LEFT", "LEFT", "RIGHT", "FAR RIGHT"]

var run: Node
var mark: MeshInstance3D     # green strip on the road leading into the gap
var state := "idle"         # idle -> warned -> live -> done
var at_miles := -1.0
var blockers := []
var open_lanes := []
var warn_t := 0.0

func setup(r: Node) -> void:
    run = r
    var first: Dictionary = Game.stretches(run.run)[0]
    roll(float(first.from), float(first.to))

# Is there one on the stretch between two depots? Rolled again for every stretch (scripts/run_exits.gd).
func roll(from: float, to: float) -> void:
    if active(): return
    state = "idle"
    at_miles = -1.0
    var c: Dictionary = Game.CFG.roadblock
    if randf() < float(c.chance):
        at_miles = from + (to - from) * randf_range(float(c.at[0]), float(c.at[1]))

func active() -> bool:
    return state == "warned" or state == "live"

# Lanes the AI driver must stay out of right now (used by run._ai_drive).
func blocked_lanes() -> Array:
    var out := []
    if not active():
        return out
    for b in blockers:
        if b.lane >= 0 and not b.hit and b.node.position.z < 3.0 and b.node.position.z > -140.0:
            out.append(b.lane)
    return out

func tick(dt: float, v: float) -> void:
    var c: Dictionary = Game.CFG.roadblock
    if state == "idle":
        var room: bool = run.exits.road_left() > run.mi_per_sec * (float(c.warn_seconds) + 10.0)      # never right on top of the depot
        if at_miles >= 0.0 and run.over == "" and run.prog >= at_miles and not run.race.busy() and not run.raiders.busy() and room:
            state = "warned"
            warn_t = float(c.warn_seconds)
            _build()
            run.events.append("Roadblock ambush")
            Sfx.play("horn", 0.0, 0.0, 0.8)
        return
    if state == "done":
        return
    if state == "warned":
        warn_t -= dt
        run._say("ROADBLOCK · TAKE THE %s LANE" % LANE_NAMES[open_lanes[0]], 0.3)
        if warn_t <= 0.0:
            state = "live"
    mark.position.z += v * dt
    var gone := true
    for b in blockers:
        var n: Node3D = b.node
        n.position.z += v * dt
        if b.hit:
            n.position.x += b.fling * dt
            n.rotation.y += dt * 3.0
            b.fling *= 0.96
        elif run.over == "" and absf(n.position.z) < 2.6 + b.depth and absf(n.position.x - run.car_x) < 1.0 + b.half:
            b.hit = true
            b.fling = (1.0 if n.position.x > run.car_x else -1.0) * 9.0
            run._hurt(float(c.hit_damage) * lerpf(1.0, Game.ram_factor(), 0.5), "roadblock", n.position.x - run.car_x)
            run.speed *= float(c.hit_slow)
            run._hurt_cargo(float(c.cargo_jolt), float(c.cargo_jolt))
            run._say("HIT THE ROADBLOCK", 1.6)
            Sfx.play("crash")
        if n.position.z < 40.0:
            gone = false
    if gone:
        for b in blockers:
            b.node.queue_free()
        blockers = []
        mark.queue_free()
        state = "done"

func _build() -> void:
    var c: Dictionary = Game.CFG.roadblock
    var lanes := [0, 1, 2, 3]
    lanes.shuffle()
    open_lanes = lanes.slice(0, int(c.open_lanes))
    open_lanes.sort()
    var z0: float = -float(Game.CFG.world_speed) * float(c.warn_seconds) * maxf(0.6, run.speed) - 60.0
    for lane in range(4):
        if open_lanes.has(lane):
            continue
        _wreck(float(run.LANES[lane]), z0 + randf_range(-1.5, 1.5), lane, open_lanes.any(func(o): return absi(o - lane) == 1))
    for side in [-1.0, 1.0]:      # no sneaking round on the shoulder
        _wreck(side * (run.ROAD_HALF + 1.6), z0, -1, true)
    for i in range(roundi(randi_range(int(c.zombies[0]), int(c.zombies[1])) * run.threat_n)):
        var lane: int = open_lanes.pick_random()
        if i % 4 == 3:      # a big one never plugs the only gap: it waits behind a wreck and comes for you from there
            var shut := range(4).filter(func(l): return not open_lanes.has(l))
            run._spawn(true, "W", float(run.LANES[shut.pick_random()]) + randf_range(-0.8, 0.8), z0 - randf_range(6.0, 12.0))
        else:
            run._spawn(false, "W", float(run.LANES[lane]) + randf_range(-1.6, 1.6), z0 + randf_range(-9.0, 7.0))
    mark = MeshInstance3D.new()
    mark.mesh = RunBend.strip(2.2, 70.0)
    mark.material_override = RunBend.paint(Color(Color("4fd17a"), 0.4), true, true)
    mark.position = Vector3(float(run.LANES[open_lanes[0]]), 0.035, z0 + 35.0)
    mark.extra_cull_margin = 60.0
    add_child(mark)

# straight = it stands along the road, so what you see is what you hit beside the gap. The others may lie across their lane.
func _wreck(x: float, z: float, lane: int, straight: bool) -> void:
    var n := Node3D.new()
    n.position = Vector3(x, 0, z)
    var across: bool = not straight and randf() < 0.6
    n.rotation.y = randf_range(-0.1, 0.1) if straight else randf_range(-0.3, 0.3) + (PI / 2.0 if across else 0.0)
    add_child(n)
    run.bend.hold(n)
    var paint: Color = [Color("6b3a22"), Color("4a4f52"), Color("57482f"), Color("3d2b26")].pick_random()
    run._box(n, Vector3(1.9, 0.75, 4.4), Vector3(0, 0.6, 0), paint)
    run._box(n, Vector3(1.6, 0.6, 2.0), Vector3(0, 1.25, -0.2), paint.darkened(0.25))
    run._box(n, Vector3(2.0, 0.5, 0.3), Vector3(0, 0.45, 2.3), Color("2a2b2d"))
    blockers.append({"node": n, "lane": lane, "hit": false, "fling": 0.0, "half": 2.2 if across else 1.2, "depth": 1.0 if across else 2.2})
