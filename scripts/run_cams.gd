class_name RunCams
extends RefCounted
# The cameras that ride on the car (an entry in CFG.run.cams with "on_car"): "nose" sits at the very front, "cabin" is the driver's eye. Where they sit is in the car's file ("cams").
# scripts/run.gd asks for the spot and the aim every frame (_camera) and blends it with the gunner's view; this also decides which
# parts of the car are drawn from there. The chase cameras need none of this.

var run: Node
var R: Dictionary = Game.CFG.run
var cabin := RunCabin.new()      # what moves in the cockpit (scripts/run_cabin.gd)
var on := "?"                   # what is showing now: "" = from outside, "nose", "cabin"

func setup(r: Node) -> void:
    run = r
    cabin.setup(r)

func current() -> Dictionary: return Game.cams()[run.cam_view]

# "nose" or "cabin" while the driver looks out from the car, else "". The gunner's seat is its own view.
# Changing seats from the driver's eye, the camera goes across the cabin, so it stays inside until it is half way.
func riding() -> String:
    var what := String(current().get("on_car", ""))
    return what if run.mode == "drive" or what == "cabin" else ""

# The camera has left the car (a chase camera, the gunner's seat, the exit camera): everything outside is drawn again.
func outside() -> void:
    _show("")

func _show(what: String) -> void:
    if what == on: return
    on = what
    run.rig.nose_seen = what == "nose"
    cabin.show(what == "cabin")
    run.cam.cull_mask = CarRig.SEEN[what]

# Something went under the bumper: in the bumper camera it hits the view itself.
func ran_down(big: bool) -> void:
    if on == "nose": run.hud_ctl.splat(big)
    elif on == "cabin": cabin.splat(big)

# Degrees from side to side, as the camera list gives it. On a screen wider than a phone held upright the driver would look at a slice of the
# picture, so there he sees at least "tall" degrees from top to bottom.
func fov() -> float:
    var c := current()
    var wide: float = float(cabin.K.head.wide) * cabin.back if on == "cabin" else 0.0      # (his own gun is out)
    if not c.has("tall"): return float(c.fov) + wide
    var screen: Vector2 = run.get_viewport().get_visible_rect().size
    return maxf(float(c.fov), rad_to_deg(2.0 * atan(tan(deg_to_rad(float(c.tall)) * 0.5) * screen.x / maxf(1.0, screen.y)))) + wide

# Where the camera is and what it looks at, for the view that is picked: [place, aim, roll].
func spot() -> Array:
    var c := current()
    var b: Transform3D = run.rig.body.global_transform
    var inside: bool = on == "cabin"
    if inside: cabin.tick(run.get_process_delta_time())
    var eye: Vector3 = b * (cabin.place(c.at) + cabin.head if inside else Vector3(float(c.at[0]), float(c.at[1]), float(c.at[2])))
    # it turns, dives and leans with the car, but less than the car does: a head steadies itself
    var ahead: Vector3 = b.basis.x.normalized()
    var sway: float = float(c.sway)
    var way := Vector3(ahead.x * sway, ahead.y * sway + tan(deg_to_rad(float(c.look))), -1.0)
    var into: Vector3 = run.bend.at(-float(R.look_into)) / float(R.look_into) * float(c.into)      # and looks a little way into a bend and over a rise
    way += into
    var lean: float = b.basis.z.y * sway
    if inside: lean += cabin.roll
    return [eye, eye + way * 20.0, lean]
