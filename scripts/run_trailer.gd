class_name RunTrailer
extends Node3D
# The trailer behind the car. Its nose is pinned to the tow ball and its wheels follow the way real ones do: they roll toward
# the hitch, so it trails through a lane change, swings wide in a hard swerve and settles straight again. It never comes loose.
# What it looks like goes by the job's trailer type and load (CFG.trailers); the models are tools/trailers/trailers.py.
# Sizes along the road are measured from the car's centre, like everything else in a run (scripts/run.gd).

const AXLE := 4.6              # its wheels behind the tow ball
const FROM := 0.78             # its sides behind the ball, front and back: what a zombie can hang on to
const TO := 6.18
const YARD := Color("3a332c")      # the depot's floor at its door, and the dark round the room (the garage)
const NIGHT := Color("12100e")
const RIMS := [1.0, 0.0, 0.35, 1.0]      # no two wheels came from the same place: how much of the trailer's paint each rim has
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
var high := 0.0                # its highest spot, load and all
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
    for s in tops(): high = maxf(high, float(s[3]))
    body = RoadProp.make(look.model, variant)
    add_child(body)
    wheels = MultiMeshInstance3D.new()
    wheels.multimesh = MultiMesh.new()
    wheels.multimesh.transform_format = MultiMesh.TRANSFORM_3D
    wheels.multimesh.use_colors = true      # (white, its alpha the rim's share of the paint; without it the phone renderer reads black)
    wheels.multimesh.mesh = RoadProp.mesh("trailer_wheel")
    wheels.multimesh.instance_count = WHEELS.size()
    for i in range(WHEELS.size()): wheels.multimesh.set_instance_color(i, Color(1, 1, 1, RIMS[i]))
    add_child(wheels)
    var lit := MeshInstance3D.new()
    lit.mesh = RoadProp.mesh("trailer_lamps")
    lamps = _glass()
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

# How high its load stands, for a gun that has to shoot over it: stretches [from, to behind the ball, half its width, its top]. The build measures them (tools/trailers).
func tops() -> Array:
    var all: Array = RoadProp.info(look.model).tops
    return all[clampi(variant, 1, all.size()) - 1]

# The same trailer standing still (the garage): its tow eye at the node's middle, as on the road.
static func parked(of: Dictionary) -> Node3D:
    var its := look_of(of)
    var n := Node3D.new()
    n.add_child(RoadProp.make(its.model, variant_of(of), Color(String(its.paint)), 0.35, wear_of(of)))
    for w in WHEELS:
        var wheel := RoadProp.make("trailer_wheel", 1, Color(String(its.paint)), 0.35, wear_of(of))
        wheel.transform = w
        n.add_child(wheel)
    var lit := MeshInstance3D.new()
    lit.mesh = RoadProp.mesh("trailer_lamps")
    lit.material_override = _glass()
    n.add_child(lit)
    var yard := MeshInstance3D.new()
    yard.mesh = _yard(float(Game.car().size.ball))
    var ground := lit.material_override.duplicate()
    ground.albedo_color = Color.WHITE
    yard.material_override = ground
    n.add_child(yard)
    for c in n.get_children(): c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return n

# The ground outside the depot's door. A trailer is longer than the room (GarageRoom), so its tail stands out there, where the floor's picture is black: the floor's colour, going dark.
static func _yard(from: float) -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var rows := [[6.68, YARD], [7.6, YARD.lerp(NIGHT, 0.35)], [9.4, YARD.lerp(NIGHT, 0.8)], [13.0, NIGHT]]
    for i in range(rows.size() - 1):
        for corner in [[-1, i], [1, i], [1, i + 1], [-1, i], [1, i + 1], [-1, i + 1]]:
            st.set_color(rows[corner[1]][1])
            st.add_vertex(Vector3(9.0 * corner[0], 0.009, float(rows[corner[1]][0]) - from))
    return st.commit()

# The glass of its lamps: lit by itself, its ribs are in the colour of its corners.
static func _glass() -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.vertex_color_use_as_albedo = true
    m.albedo_color = Color("6e140e")
    return m

# It gets rustier and dirtier as the load is knocked about.
func _wear() -> void:
    var now := wear_of(job)
    if now == worn: return
    worn = now
    body.material_override = RoadProp.rig(Color(String(look.paint)), worn)
    wheels.material_override = body.material_override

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
