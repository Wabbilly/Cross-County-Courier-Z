class_name RunTrailer
extends Node3D
# The trailer behind the car. Its nose is pinned to the tow ball and its wheels follow the way real ones do: they roll toward
# the hitch, so it trails through a lane change, swings wide in a hard swerve and settles straight again. It never comes loose.
# Sizes along the road are measured from the car's centre, like everything else in a run (scripts/run.gd).

const BALL := 3.12             # the tow ball behind the car's centre
const AXLE := 4.6              # the trailer's wheels behind the ball
const Z0 := 3.9                # its sides, front and back: what a zombie can hang on to
const Z1 := 9.3

var run: Node
var axle_x := 0.0

func setup(r: Node) -> void:
    run = r
    axle_x = r.car_x
    position = Vector3(r.car_x, 0.0, BALL)
    var paint := Color("5d5138")
    var dark := Color("2a2b2d")
    r._box(self, Vector3(2.1, 1.6, 5.2), Vector3(0, 1.42, 3.4), paint)
    r._box(self, Vector3(2.16, 0.1, 5.26), Vector3(0, 0.6, 3.4), dark)
    r._box(self, Vector3(0.04, 1.4, 0.06), Vector3(0, 1.42, 6.02), dark)      # the seam of the back doors
    for side in [-1.0, 1.0]:
        r._box(self, Vector3(0.12, 0.12, 1.3), Vector3(side * 0.3, 0.45, 0.45), dark).rotation.y = -side * 0.45      # the A-frame to the ball
        r._box(self, Vector3(0.22, 0.12, 0.05), Vector3(side * 0.85, 0.75, 6.02), Color("b3261e"), true)
        for z in [AXLE - 0.45, AXLE + 0.45]:
            var w := MeshInstance3D.new()
            var c := CylinderMesh.new()
            c.top_radius = 0.36
            c.bottom_radius = 0.36
            c.height = 0.24
            c.radial_segments = 12
            c.rings = 1
            w.mesh = c
            w.material_override = r._mat(dark)
            w.rotation.z = PI / 2.0
            w.position = Vector3(side * 1.02, 0.36, z)
            add_child(w)

# Call after the car has moved. v = how fast the road goes by.
func tick(dt: float, v: float) -> void:
    var ball_x: float = run.car_x + BALL * sin(run.rig.rotation.y)
    axle_x += (ball_x - axle_x) * minf(1.0, maxf(v, 6.0) / AXLE * dt)
    axle_x = clampf(axle_x, ball_x - AXLE * 0.6, ball_x + AXLE * 0.6)
    position.x = ball_x
    rotation.y = asin(clampf((axle_x - ball_x) / AXLE, -0.6, 0.6))

# Where the middle of the trailer is across the road, at a point along it.
func x_at(z: float) -> float:
    return position.x + sin(rotation.y) * (z - BALL)
