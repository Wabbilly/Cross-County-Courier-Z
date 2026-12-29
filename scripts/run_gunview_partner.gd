class_name RunGunViewPartner
extends RunGunView
# What you see when the gun is a man on his feet (a car with a gun of the kind "partner"): you look down his rifle, all the way round, or over his shoulder. The same two views as RunGunView, in the same order.
# The camera goes by where his rifle is when he aims, not by where he has it: while he puts in a fresh magazine you keep looking where you looked. There is no roof, no window and no post to get past,
# so the way here from a chase camera is a straight one, and from the driver's seat it goes up between the two of them.

var him: PartnerRig
var was := 0.0
var bare := false      # on the way into his eyes, and for a moment on the way out, his arms and the rifle are not drawn: he moves it right through where you look from

func setup(r: Node) -> void:
    run = r
    S = run.rig.car.gunner
    him = run.rig.crew.him
    var saved = Game.state.get("settings", {}).get("gun_cam", 0)
    run.gun_view = clampi(int(saved), 0, cams().size() - 1) if saved is float or saved is int else 0
    mix = float(run.gun_view)

func _eye(c: Dictionary) -> Array:
    var ride: Array = c.ride
    var dir: Vector3 = run.guns.aim_dir()
    return [him.sight(float(ride[0]), float(ride[1]), float(ride[2])), dir + Vector3(0, float(c.look), 0)]

func spot(dt: float) -> Array:
    mix = move_toward(mix, float(run.gun_view), dt / float(Game.CFG.gun_cam_change))
    var k := smoothstep(0.0, 1.0, mix)
    var a := _eye(cams()[0])
    var b := _eye(cams()[1])
    return [run.rig.body.global_transform * (a[0] as Vector3).lerp(b[0], k), (a[1] as Vector3).lerp(b[1], k), lerpf(float(cams()[0].fov), float(cams()[1].fov), k)]

func way(from: Vector3, to: Vector3, view: float, cabin: bool) -> Vector3:
    if view <= 0.0: return from
    if view >= 1.0: return to
    var W: Dictionary = S.way
    if not cabin: return from.lerp(to, view) + Vector3(0, float(W.over) * sin(PI * view), 0)
    var via: Vector3 = run.rig.body.global_transform * _at(W.via[0])
    var cut := float(W.turn[0])
    return from.lerp(via, view / cut) if view < cut else via.lerp(to, (view - cut) / (1.0 - cut))

func tick(view: float, cabin := false) -> String:
    var on_the_way := mix > 0.5 and view > (0.0 if cabin else 0.45) and (view > was or (bare and view >= was)) and (view < 0.995 or him.c.x > 0.08) or mix > 0.5 and view < was and view > 0.7
    was = view
    if on_the_way != bare:
        bare = on_the_way
        for id in ["Rifle", "Crew_Gunner_ArmL_Up", "Crew_Gunner_ArmL_Lo", "Crew_Gunner_ArmL_Hand", "Crew_Gunner_ArmR_Up", "Crew_Gunner_ArmR_Lo", "Crew_Gunner_ArmR_Hand"]:
            if run.rig.part(id): run.rig.part(id).visible = not bare
    return String(cams()[0 if mix < 0.5 else 1].id) if view > 0.8 or cabin else ""
