class_name RunTrailer
extends Node3D
# The trailer behind the car. Its nose is pinned to the tow ball and its wheels follow the way real ones do: they roll toward
# the hitch, so it trails through a lane change, swings wide in a hard swerve and settles straight again. It never comes loose.
# What it looks like goes by the job's trailer type and load (CFG.trailers); the models are tools/scenery_pipeline/models_cargo.py.
# Sizes along the road are measured from the car's centre, like everything else in a run (scripts/run.gd).

const AXLE := 4.6              # its wheels behind the tow ball
const FROM := 0.78             # its sides behind the ball, front and back: what a zombie can hang on to
const TO := 6.18
const TOPS := {               # how high each load stands, for a gun that has to shoot over it: stretches [from, to behind the ball, half its width, its top], by model and variant
    "flatbed": [[[0.85, 5.9, 1.02, 1.69]], [[0.85, 6.2, 1.07, 1.71]], [[0.85, 5.95, 1.02, 2.0]], [[0.85, 1.0, 1.02, 1.69], [1.0, 5.6, 0.9, 1.44]]],
    "box": [[[0.85, 6.2, 1.09, 2.37]], [[0.85, 6.2, 1.12, 2.3]], [[0.85, 6.2, 1.09, 2.3]]], "tanker": [[[0.95, 2.4, 1.0, 2.31], [2.4, 3.0, 1.02, 2.47], [3.0, 6.2, 1.0, 2.33]]],
    "hauler": [[[1.15, 2.8, 0.88, 1.65], [2.8, 5.0, 0.87, 2.07], [5.0, 6.1, 0.9, 1.65]], [[1.0, 2.7, 0.88, 1.76], [2.7, 5.4, 0.87, 2.42], [5.4, 6.2, 0.93, 1.94]], [[1.15, 2.8, 0.88, 1.65], [2.8, 5.8, 0.88, 2.13], [5.8, 6.1, 0.9, 1.65]]]}
const WHEELS := [Transform3D(Basis.IDENTITY, Vector3(0.98, 0.36, AXLE - 0.45)), Transform3D(Basis.IDENTITY, Vector3(0.98, 0.36, AXLE + 0.45)),
    Transform3D(Basis(Vector3.UP, PI), Vector3(-0.98, 0.36, AXLE - 0.45)), Transform3D(Basis(Vector3.UP, PI), Vector3(-0.98, 0.36, AXLE + 0.45))]

var run: Node
var ball := 3.12               # the car's tow ball behind its centre (CarSize)
var z0 := 3.9                  # and from there, where its sides begin and end
var z1 := 9.3
var axle_x := 0.0
var job: Dictionary = {}
var look: Dictionary = {}
var variant := 1
var body: MeshInstance3D
var wheels: MultiMeshInstance3D
var roll := 0.0                # how far the wheels have turned
var lamps: StandardMaterial3D
var worn := -1.0               # how worn it is drawn now

func setup(r: Node) -> void:
    run = r
    axle_x = r.car_x
    ball = r.size.ball
    z0 = ball + FROM
    z1 = ball + TO
    position = Vector3(r.car_x, 0.0, ball)
    job = Game.slot_job("trailer")
    look = look_of(job)
    variant = variant_of(job)
    body = RoadProp.make(look.model, variant)
    add_child(body)
    wheels = MultiMeshInstance3D.new()
    wheels.multimesh = MultiMesh.new()
    wheels.multimesh.transform_format = MultiMesh.TRANSFORM_3D
    wheels.multimesh.use_colors = true      # (always white: without it the phone renderer reads black)
    wheels.multimesh.mesh = RoadProp.mesh("trailer_wheel")
    wheels.multimesh.instance_count = WHEELS.size()
    for i in range(WHEELS.size()): wheels.multimesh.set_instance_color(i, Color.WHITE)
    wheels.material_override = RoadProp.material()
    add_child(wheels)
    var lit := MeshInstance3D.new()
    lit.mesh = RoadProp.mesh("trailer_lamps")
    lamps = StandardMaterial3D.new()
    lamps.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    lit.material_override = lamps
    lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(lit)
    _wear()
    tick(0.0, 0.0)

# The type a job asks for, whatever the case it is written in; an unknown one gets the box.
static func look_of(of: Dictionary) -> Dictionary:
    for type in Game.CFG.trailers:
        if type.to_lower() == String(of.get("trailer", "")).to_lower(): return Game.CFG.trailers[type]
    return Game.CFG.trailers.Box

# Which of its model's loads a job shows: its own if it is listed, else one picked by the job, the same one every time.
static func variant_of(of: Dictionary) -> int:
    var its := look_of(of)
    return int(its.loads.get(String(of.name), 1 + absi(String(of.name).hash() + int(of.id)) % int(RoadProp.info(its.model).variants)))

static func wear_of(of: Dictionary) -> float:
    var now := 0.0
    for step in Game.CFG.trailers.worn:
        if float(of.get("cond", 100.0)) <= float(step[0]): now = float(step[1])
    return now

func tops() -> Array: return TOPS[look.model][clampi(variant, 1, TOPS[look.model].size()) - 1]

# The same trailer standing still (the garage): its tow eye at the node's middle, as on the road.
static func parked(of: Dictionary) -> Node3D:
    var its := look_of(of)
    var n := Node3D.new()
    n.add_child(RoadProp.make(its.model, variant_of(of), Color(String(its.paint)), 0.35, wear_of(of)))
    for w in WHEELS:
        var wheel := RoadProp.make("trailer_wheel")
        wheel.transform = w
        n.add_child(wheel)
    var lit := MeshInstance3D.new()
    lit.mesh = RoadProp.mesh("trailer_lamps")
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.albedo_color = Color("6e140e")
    lit.material_override = m
    n.add_child(lit)
    for c in n.get_children(): c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return n

# It gets darker as the load is knocked about.
func _wear() -> void:
    var now := wear_of(job)
    if now == worn: return
    worn = now
    body.material_override = RoadProp.material(Color(String(look.paint)), 0.35, worn)

# Call after the car has moved. v = how fast the road goes by.
func tick(dt: float, v: float) -> void:
    var ball_x: float = run.car_x + ball * sin(run.rig.rotation.y)
    axle_x += (ball_x - axle_x) * minf(1.0, maxf(v, 6.0) / AXLE * dt)
    axle_x = clampf(axle_x, ball_x - AXLE * 0.6, ball_x + AXLE * 0.6)
    position.x = ball_x
    rotation.y = asin(clampf((axle_x - ball_x) / AXLE, -0.6, 0.6))
    roll = fposmod(roll + v * dt / 0.36, TAU)
    for i in range(WHEELS.size()):
        var side := 1.0 if i < 2 else -1.0      # (the far pair is the same wheel turned round, so it rolls the other way)
        wheels.multimesh.set_instance_transform(i, WHEELS[i] * Transform3D(Basis(Vector3.RIGHT, -roll * side), Vector3.ZERO))
    var braking: bool = run.over == "" and (maxf(run.brake, run._keys().y) if run.mode == "drive" else run.ai_brake) > 0.08
    lamps.albedo_color = Color("ff3a22") if braking else Color("6e140e")
    _wear()

# Where the middle of the trailer is across the road, at a point along it.
func x_at(z: float) -> float:
    return position.x + sin(rotation.y) * (z - ball)
