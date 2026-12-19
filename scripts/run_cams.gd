class_name RunCams
extends RefCounted
# The cameras that ride on the car (an entry in CFG.run.cams with "on_car"): "nose" sits at the very front, "cabin" is the driver's eye.
# scripts/run.gd asks for the spot and the aim every frame (_camera) and blends it with the gunner's view; this also decides which
# parts of the car are drawn from there. The chase cameras need none of this.

var run: Node
var R: Dictionary = Game.CFG.run
var on := "?"                   # what is showing now: "" = from outside, "nose", "cabin"

func setup(r: Node) -> void:
    run = r

func current() -> Dictionary: return R.cams[run.cam_view]

# "nose" or "cabin" while the driver looks out from the car, else "". The gunner's seat is its own view.
func riding() -> String:
    return String(current().get("on_car", "")) if run.mode == "drive" else ""

# The camera has left the car (a chase camera, the gunner's seat, the exit camera): everything outside is drawn again.
func outside() -> void:
    _show("")

func _show(what: String) -> void:
    if what == on: return
    on = what
    run.rig.nose_seen = what == "nose"
    run.cam.cull_mask = CarRig.SEEN[what]

# Something went under the bumper: in the bumper camera it hits the view itself.
func ran_down(big: bool) -> void:
    if on == "nose": run.hud_ctl.splat(big)

# Where the camera is and what it looks at, for the view that is picked: [place, aim, roll].
func spot() -> Array:
    var c := current()
    var b: Transform3D = run.rig.body.global_transform
    var eye: Vector3 = b * Vector3(float(c.at[0]), float(c.at[1]), float(c.at[2]))
    # it turns, dives and leans with the car, but less than the car does: a head steadies itself
    var ahead: Vector3 = b.basis.x.normalized()
    var sway: float = float(c.sway)
    var way := Vector3(ahead.x * sway, ahead.y * sway + tan(deg_to_rad(float(c.look))), -1.0)
    var into: Vector3 = run.bend.at(-float(R.look_into)) / float(R.look_into) * float(c.into)      # and looks a little way into a bend and over a rise
    return [eye, eye + (way + into) * 20.0, b.basis.z.y * sway]
