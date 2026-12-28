class_name RaiderDrops
extends Node3D
# What the bikes leave on the road ahead of the car. Caltrops cut a tire: the car is slow and pulls to one side until it seals again.
# Oil: the tires let go for a moment and the car slides. Both lie still on the road, so they come at the car at full speed; the bike
# shows where it will drop them first (raider_bike.gd). Numbers: CFG.raiders.drops.

const MODELS := "res://assets/enemies/raider_props.glb"

static var _meshes := {}       # prop name -> [mesh, its transform in the file]

var run: Node
var C: Dictionary
var _glow: StandardMaterial3D
var items: Array = []          # {node, x, z, y, kind, hit}
var flat_t := 0.0
var flat_side := 1.0
var slip_t := 0.0
var slip_dir := 1.0
var hits := {}                 # kind -> times the car drove over one (tests)

func setup(r: Node, cfg: Dictionary) -> void:
    run = r
    C = cfg

static func model(id: String) -> MeshInstance3D:
    if _meshes.is_empty() and ResourceLoader.exists(MODELS):
        var s: Node = load(MODELS).instantiate()
        for n in s.find_children("*", "MeshInstance3D", true, false):
            var at := n.name if String(n.name).begins_with("Prop_") else n.get_parent().name
            if not _meshes.has(String(at)): _meshes[String(at)] = n.mesh
        s.free()
    if not _meshes.has(id): return null
    var m := MeshInstance3D.new()
    m.mesh = _meshes[id]
    m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return m

# kind: caltrops or oil. It falls from hand height onto the road at x, z.
func drop(kind: String, x: float, z: float) -> void:
    var n := Node3D.new()
    add_child(n)
    var m := model({"caltrops": "Prop_Caltrops", "oil": "Prop_OilSlick"}[kind])
    if m:
        m.rotation.y = PI / 2.0
        m.scale = Vector3.ONE * float(C.size)
        n.add_child(m)
    else: run._box(n, Vector3(1.9, 0.05, 1.9), Vector3.ZERO, Color("1a1a1c") if kind == "oil" else Color("8d8f92"))
    run.bend.hold(n)
    var glow := MeshInstance3D.new()      # a red patch under it, so it shows from far off
    glow.mesh = QuadMesh.new()
    glow.mesh.size = Vector2(2.6, 3.0) * float(C.size)
    glow.rotation.x = -PI / 2.0
    glow.position.y = 0.015
    if _glow == null:
        _glow = StandardMaterial3D.new()
        _glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        _glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    glow.material_override = _glow
    glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    n.add_child(glow)
    n.position = Vector3(x, 1.2, z)
    items.append({"node": n, "x": x, "z": z, "y": 1.2, "kind": kind, "hit": false, "fast": run.road_v()})
    Sfx.play("caltrops" if kind == "caltrops" else "oil", 0.06, 0.0, 1.0, Vector3(x, 0.4, z))

func lanes() -> Array:      # for the AI driver
    return items.filter(func(i): return i.z < -3.0 and not i.hit).map(func(i): return run._nearest_lane(i.x))

func grip() -> float:      # share of its grip the car has left
    return float(C.oil.grip) if slip_t > 0.0 else 1.0

func tick(dt: float, v: float) -> void:
    if _glow and not items.is_empty(): _glow.albedo_color = Color(RaiderRammer.RED, 0.35 + 0.25 * absf(sin(float(items[0].z) * 0.25)))
    for i in items:
        i.y = maxf(0.02, float(i.y) - 5.0 * dt)
        i.fast = move_toward(float(i.fast), 0.0, (20.0 if i.y > 0.05 else 90.0) * dt)      # it still has the bike's speed when it leaves the hand
        i.z = float(i.z) + (v - float(i.fast)) * dt
        i.node.position = Vector3(i.x, i.y, i.z)
        if float(i.z) > 0.0: i.node.get_child(-1).visible = false      # passed: no more warning
        i.node.scale = Vector3.ONE * clampf(1.3 - float(i.y), 0.25, 1.0)
        if not i.hit and run.over == "" and float(i.z) > run.size.front - 0.3 and float(i.z) < run.size.rear + 0.55 and absf(float(i.x) - run.car_x) < float(C.reach) + run.size.extra:
            i.hit = true
            _over(i)
    items = items.filter(func(i):
        if float(i.z) > 30.0:
            i.node.queue_free()
            return false
        return true)
    if run.over != "": return
    if flat_t > 0.0:
        flat_t -= dt
        run.speed = minf(run.speed, Game.top_speed() * float(C.caltrops.speed))
        run.car_tx = clampf(run.car_tx + flat_side * float(C.caltrops.pull) * dt, -run.ROAD_HALF - 0.6, run.ROAD_HALF + 0.6)
        run.feel.heave[1] += sin(flat_t * 38.0) * 0.16      # the flat slaps the road
        if flat_t <= 0.0: run._say("TIRE FIXED", 1.6)
    if slip_t > 0.0:
        slip_t -= dt
        run.car_tx = clampf(run.car_tx + slip_dir * float(C.oil.slide) * dt, -run.ROAD_HALF - 0.6, run.ROAD_HALF + 0.6)
        run.feel.yaw += slip_dir * float(C.oil.spin) * dt * sin(slip_t * 5.0)

func _over(i: Dictionary) -> void:
    hits[i.kind] = int(hits.get(i.kind, 0)) + 1
    if i.kind == "caltrops":
        flat_side = signf(float(i.x) - run.car_x) if absf(float(i.x) - run.car_x) > 0.2 else (1.0 if randf() < 0.5 else -1.0)
        flat_t = float(C.caltrops.secs)
        run._hurt(float(C.caltrops.hurt), "side_front", flat_side)
        run.feel.shake(0.35)
        Sfx.play("tire_pop", 0.05)
        run._say("FLAT TIRE", 2.6)
    else:
        slip_t = float(C.oil.secs)
        slip_dir = signf(run.car_vx) if absf(run.car_vx) > 0.5 else (1.0 if randf() < 0.5 else -1.0)
        Sfx.play("skid", 0.05, 0.0, 1.1)
        run._say("OIL · SLIDING", 1.6)
