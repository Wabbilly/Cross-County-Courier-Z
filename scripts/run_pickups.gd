class_name RunPickups
extends Node3D
# Things lying on the road during a run: gas cans, ammo packs and paint cans. Drive over one to take it.
# Rates and amounts are in Game.CFG.pickups; which paint turns up depends on the region the trip ends in.

const LOOK := {
    "gas": {"color": Color("ff5a3c"), "label": "GAS"},
    "ammo": {"color": Color("b9d25a"), "label": "AMMO"},
    "paint": {"color": Color.WHITE, "label": "PAINT"},
}
const UP := 0.45        # how high they hang over their ring
const SIZE := 1.25      # a bit larger than life, so they read from far off
const LAST := 8.0       # nothing is put down in the last seconds before the end of the run
static var ring_mesh: TorusMesh

var run: Node
var items := []
var timers := {}
var paint_index := -1
var spin := 0.0

func setup(r: Node) -> void:
    run = r
    paint_index = Game.paint_for_region(Game.region_of(run.run.to))
    var first: float = float(Game.CFG.pickups.first_after)
    for kind in ["gas", "ammo", "paint"]:
        timers[kind] = first + _wait(kind) * randf()

func _wait(kind: String) -> float:      # seconds until the next one, around 60 / rate
    return 60.0 / maxf(0.01, float(Game.CFG.pickups[kind].rate)) * randf_range(0.6, 1.4)

# A lane with nothing lying in it near the far end, so two things never share a spot.
func _free_lane() -> float:
    var lanes: Array = run.LANES.duplicate()
    for it in items:
        if it.kind != "" and it.node.position.z < -150.0:
            lanes.erase(run.LANES[run._nearest_lane(it.node.position.x)])
    for l in run.hazards.taken(-190.0, 12.0): lanes.erase(run.LANES[l])      # nor in a wreck
    return float(lanes.pick_random() if not lanes.is_empty() else run.LANES.pick_random())

static func word(text: String) -> Label3D:      # what it is, over it (scripts/run_warm.gd makes one ahead of time)
    var l := Label3D.new()
    l.text = text
    l.font_size = 96
    l.pixel_size = 0.009
    l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    l.outline_size = 24
    l.position.y = 1.95
    return l

# For the road director (scripts/run_director.gd): seconds until the next one of a kind (-1 = none), and having it now. The one after it still comes when it would have.
func due(kind: String) -> float: return -1.0 if kind == "paint" and paint_index < 0 else float(timers[kind])
func bring(kind: String) -> void:
    timers[kind] = float(timers[kind]) + _wait(kind)
    _spawn(kind)

func _spawn(kind: String) -> void:
    var look: Dictionary = LOOK[kind]
    var n := Node3D.new()
    n.position = Vector3(_free_lane(), 0.0, -190.0)
    add_child(n)
    run.bend.hold(n)
    var color: Color = look.color
    if kind == "paint":
        color = Color(String(Game.CFG.paints[paint_index].color))
    var body := RoadProp.make("pick_" + kind, 1, color if kind == "paint" else Color.WHITE)
    body.scale = Vector3.ONE * SIZE
    body.position.y = UP
    n.add_child(body)
    if ring_mesh == null:
        ring_mesh = TorusMesh.new()
        ring_mesh.inner_radius = 0.82
        ring_mesh.outer_radius = 1.0
        ring_mesh.rings = 28
        ring_mesh.ring_segments = 4
    var ring := MeshInstance3D.new()      # a bright ring on the road under it
    ring.mesh = ring_mesh
    ring.material_override = run._mat(color.lightened(0.25), 0.9, true)
    ring.scale.y = 0.18
    ring.position.y = 0.03
    ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    n.add_child(ring)
    n.add_child(word(look.label))
    items.append({"kind": kind, "node": n, "body": body})

func tick(dt: float, v: float) -> void:
    spin += dt
    if run.over == "":
        for kind in timers:
            if kind == "paint" and paint_index < 0:
                continue
            timers[kind] -= dt * minf(1.0, run.speed) * run.rush()
            if timers[kind] <= 0.0:
                timers[kind] = _wait(kind)
                if run.prog < run.miles - run.mi_per_sec * LAST:
                    _spawn(kind)
    for it in items:
        var n: Node3D = it.node
        n.position.z += v * dt
        it.body.rotation.y = spin * 1.6
        it.body.position.y = UP + sin(spin * 3.0) * 0.06
        if run.over == "" and absf(n.position.z) < run.size.solid and absf(n.position.x - run.car_x) < float(Game.CFG.pickups.reach) + run.size.extra:
            _take(it)
            it.kind = ""
        elif n.position.z > 30.0:
            it.kind = ""
    for it in items:
        if it.kind == "":
            it.node.queue_free()
    items = items.filter(func(i): return i.kind != "")

func _take(it: Dictionary) -> void:
    Sfx.play("pickup")
    match String(it.kind):
        "gas":
            var g: float = minf(float(Game.CFG.pickups.gas.gallons) * Game.perk("pickup"), Game.tank_gal() - float(Game.state.gas))
            Game.state.gas = float(Game.state.gas) + g
            run.taken.gas += g
            run._say("GAS +%.1f GAL" % g if g > 0.05 else "TANK FULL", 1.6)
        "ammo":
            var r: float = minf(float(Game.CFG.pickups.ammo.rounds) * Game.perk("pickup"), float(Game.CFG.ammo_max) - float(Game.state.ammo))
            Game.state.ammo = float(Game.state.ammo) + r
            run.taken.ammo += r
            var rockets := Game.add_rockets(int(Game.CFG.rockets.crate))      # and a rocket, if there is a launcher and room in the rack
            run._say("AMMO +%d%s" % [int(r), " · ROCKET +%d" % rockets if rockets > 0 else ""], 1.6)
        "paint":
            var p: Dictionary = Game.CFG.paints[paint_index]
            var done: bool = Game.add_paint_can(paint_index)
            if done:
                run.events.append("New paint unlocked: %s" % p.name)
                run._say("%s PAINT UNLOCKED" % String(p.name).to_upper(), 3.0)
                paint_index = Game.paint_for_region(Game.region_of(run.run.to))
            else:
                run.events.append("Paint can: %s (%d of %d)" % [p.name, Game.cans_of(paint_index), int(Game.CFG.paint_cans_needed)])
                run._say("%s PAINT · %d/%d" % [String(p.name).to_upper(), Game.cans_of(paint_index), int(Game.CFG.paint_cans_needed)], 2.2)
