class_name RaiderBoarder
extends RefCounted
# A pillion who has jumped from his bike onto the back of the car (the trunk, or over the tailgate into the bed). He holds on and beats at the car until he is thrown off by swerving hard, or
# shot by whoever covers his side. He is a ragdoll that is posed by hand while he holds, so letting go is the same body falling.
# Numbers: CFG.raiders.board.

const LYING := {"Chest": -0.12, "Head": 0.75, "LeftUpperArm": 2.75, "RightUpperArm": 2.6, "LeftLowerArm": 0.35, "RightLowerArm": 0.5,
    "LeftUpperLeg": -0.15, "RightUpperLeg": 0.25, "LeftLowerLeg": -0.25, "RightLowerLeg": -0.5}

var ev: RunRaiders
var run: Node
var C: Dictionary
var lies: Array                # where on the car: aside, how high, how far behind its middle (the car's file)
var doll: RaiderDoll
var tg := {}
var side := 1.0
var hp := 20.0
var grip := 1.0
var t := 0.0
var held := 0.0
var beat := 0.0
var remind := 0.0
var from := Transform3D.IDENTITY
var over := false

func _init(owner: RunRaiders, b: RaiderBike, d: RaiderDoll) -> void:
    ev = owner
    run = owner.run
    C = owner.C.board
    lies = run.rig.car.size.trunk
    doll = d
    side = 1.0 if randf() < float(C.gun_side) else -1.0
    hp = float(C.hp)
    grip = float(C.grip)
    beat = 0.8
    from = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(b.x, 1.45, b.z))
    tg = {"veh": true, "board": self, "who": self, "big": false, "hp": hp, "st": "crew", "x": b.x, "y": 1.4, "z": b.z, "r": 0.45, "from": "V", "idle": true}
    run.zs.append(tg)
    doll.hold(from, {})

# Where his hips are on the car, lying face down on the trunk with his head toward the back glass.
func _spot() -> Transform3D:
    var sway: float = clampf(-run.car_vx * 0.045, -0.5, 0.5) + sin(t * 9.0) * 0.04
    var loose := 1.0 - clampf(grip / float(C.grip), 0.0, 1.0)
    var place: Vector3 = run.rig.transform * Vector3(side * float(lies[0]) + sway * 0.4, float(lies[1]), float(lies[2]) + loose * 0.35)
    return Transform3D(Basis(Vector3.UP, run.rig.rotation.y + PI / 2.0 + sway) * Basis(Vector3.BACK, -1.36), place)

func tick(dt: float) -> void:
    t += dt
    var jump := float(C.jump)
    if t < jump:      # in the air
        var k := smoothstep(0.0, 1.0, t / jump)
        var to := _spot()
        var at := Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)), from.origin.lerp(to.origin, k) + Vector3(0, sin(k * PI) * 0.7, 0))
        doll.hold(at, _limbs(k))
        _follow(at.origin)
        return
    if held == 0.0:
        run.feel.heave[1] -= 0.7
        Sfx.play("body_thud", 0.05, 0.0, 0.9)
        Sfx.play("grab", 0.08)
        tg.idle = false
    held += dt
    var at := _spot()
    doll.hold(at, _limbs(1.0))
    _follow(at.origin)
    remind -= dt
    if remind <= 0.0 and run.over == "":
        remind = 6.0
        run._say("RAIDER ON THE CAR · SWERVE", 2.2)
    beat -= dt
    if beat <= 0.0:
        beat = float(C.every)
        run._hurt(float(C.hurt), "side_rear", side)
        Sfx.play("bat_hit", 0.15, 0.0, 0.8)
    if held > float(C.stay):      # his arms give out
        fall("slip")
        return
    if run.thrown > float(Game.CFG.swerve_speed):
        grip -= dt * run.thrown / float(Game.CFG.swerve_speed) * Game.shake()
        if grip <= 0.0: fall("shake")

func _follow(p: Vector3) -> void:
    tg.x = run.car_x + side * (float(lies[0]) + 0.13) if t >= float(C.jump) else p.x
    tg.y = p.y + 0.15
    tg.z = p.z - 0.3
    tg.hp = hp

func _limbs(k: float) -> Dictionary:      # arms over his head on the edge of the glass, legs kicking behind
    var out := {}
    for b in LYING: out[b] = LYING[b] * k
    out.LeftUpperLeg += sin(t * 8.0) * 0.22 * k
    out.RightUpperLeg += sin(t * 8.0 + 2.0) * 0.22 * k
    out.RightUpperArm -= maxf(0.0, sin(clampf(1.0 - beat / 0.35, 0.0, 1.0) * PI)) * 1.1 * k      # the blow
    return out

func hurt(amount: float) -> void:
    if over: return
    hp -= amount
    run.crowd.splat(Vector3(tg.x, tg.y, tg.z), 5, Vector3(side, 1.2, 1.0))
    if hp <= 0.0: fall("shot")

# how: shake, shot, slip (he lost his hold by himself) or end (the run is over).
func fall(how: String) -> void:
    if over: return
    over = true
    tg.st = "dead"
    tg.erase("board")      # (they point at each other, and nothing would ever free them)
    tg.erase("who")
    var out: float = signf(run.car_vx) if absf(run.car_vx) > 2.0 else side
    doll.let_go(Vector3(out * ev.rng.randf_range(3.0, 5.5), 2.4, ev.rng.randf_range(2.0, 5.0)), Vector3(ev.rng.randf_range(2.0, 5.0), 0.0, -out * 4.0), ev.rng)
    if how == "slip":
        ev.off += 1
        run._say("HE FELL OFF", 1.8)
    elif how != "end":
        ev.off += 1
        var money := roundf(float(C.bounty) * ev._tier(ev.C.tier.bounty, run.prog) / 5.0) * 5.0
        Game.state.cash = float(Game.state.cash) + money
        run.events.append("%s a raider off the %s: +%s" % ["Threw" if how == "shake" else "Shot", run.rig.car.size.lid, UI.money(money)])
        run._say("HE IS OFF · +%s" % UI.money(money), 1.8)
        Sfx.soon(float(Game.SOUND_MIX.thud_after), "body_thud", 0.12, 0.0, 1.0, Vector3(tg.x, 0.3, 4.0))
