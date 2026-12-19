class_name RunPickups
extends Node3D
# Things lying on the road during a run: gas cans, ammo packs and paint cans. Drive over one to take it.
# Rates and amounts are in Game.CFG.pickups; which paint turns up depends on the region the trip ends in.

const LOOK := {
    "gas": {"color": Color("c8322a"), "label": "GAS", "size": Vector3(0.55, 0.7, 0.4)},
    "ammo": {"color": Color("5b6b3a"), "label": "AMMO", "size": Vector3(0.7, 0.45, 0.45)},
    "paint": {"color": Color.WHITE, "label": "PAINT", "size": Vector3(0.45, 0.5, 0.45)},
}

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
    return float(lanes.pick_random() if not lanes.is_empty() else run.LANES.pick_random())

func _spawn(kind: String) -> void:
    var look: Dictionary = LOOK[kind]
    var n := Node3D.new()
    n.position = Vector3(_free_lane(), 0.0, -190.0)
    add_child(n)
    run.bend.hold(n)
    var color: Color = look.color
    if kind == "paint":
        color = Color(String(Game.CFG.paints[paint_index].color))
    var body: MeshInstance3D
    if kind == "paint":
        body = MeshInstance3D.new()
        var c := CylinderMesh.new()
        c.top_radius = 0.24
        c.bottom_radius = 0.24
        c.height = 0.5
        c.radial_segments = 10
        c.rings = 1
        body.mesh = c
        body.material_override = run._mat(color, 0.5)
        body.position.y = 0.75
        n.add_child(body)
    else:
        body = run._box(n, look.size, Vector3(0, 0.4 + look.size.y / 2.0, 0), color)
        if kind == "gas":
            run._box(body, Vector3(0.3, 0.1, 0.12), Vector3(0, look.size.y / 2.0 + 0.08, 0), color.darkened(0.3))
    var ring: MeshInstance3D = run._box(n, Vector3(1.6, 0.02, 1.6), Vector3(0, 0.02, 0), Color(color, 1.0).lightened(0.3), true)      # a bright pad so it reads from far off
    ring.rotation.y = PI / 4.0
    var l := Label3D.new()
    l.text = look.label
    l.font_size = 96
    l.pixel_size = 0.009
    l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    l.outline_size = 24
    l.position.y = 1.9
    n.add_child(l)
    items.append({"kind": kind, "node": n, "body": body})

func tick(dt: float, v: float) -> void:
    spin += dt
    if run.over == "":
        for kind in timers:
            if kind == "paint" and paint_index < 0:
                continue
            timers[kind] -= dt * minf(1.0, run.speed)
            if timers[kind] <= 0.0:
                timers[kind] = _wait(kind)
                if run.prog < run.miles - run.mi_per_sec * 8.0:      # nothing in the last stretch before the depot
                    _spawn(kind)
    for it in items:
        var n: Node3D = it.node
        n.position.z += v * dt
        it.body.rotation.y = spin * 1.6
        it.body.position.y += sin(spin * 3.0) * 0.002
        if run.over == "" and absf(n.position.z) < 2.6 and absf(n.position.x - run.car_x) < float(Game.CFG.pickups.reach):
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
            run._say("GAS CAN · +%.1f GAL" % g if g > 0.05 else "GAS CAN · TANK IS FULL", 1.6)
        "ammo":
            var r: float = minf(float(Game.CFG.pickups.ammo.rounds) * Game.perk("pickup"), float(Game.CFG.ammo_max) - float(Game.state.ammo))
            Game.state.ammo = float(Game.state.ammo) + r
            run.taken.ammo += r
            run._say("AMMO PACK · +%d ROUNDS" % int(r), 1.6)
        "paint":
            var p: Dictionary = Game.CFG.paints[paint_index]
            var done: bool = Game.add_paint_can(paint_index)
            if done:
                run.events.append("New paint unlocked: %s" % p.name)
                run._say("%s UNLOCKED · PAINT IT AT ANY DEPOT" % String(p.name).to_upper(), 3.0)
                paint_index = Game.paint_for_region(Game.region_of(run.run.to))
            else:
                run.events.append("Paint can: %s (%d of %d)" % [p.name, Game.cans_of(paint_index), int(Game.CFG.paint_cans_needed)])
                run._say("%s PAINT · %d OF %d CANS" % [String(p.name).to_upper(), Game.cans_of(paint_index), int(Game.CFG.paint_cans_needed)], 2.2)
