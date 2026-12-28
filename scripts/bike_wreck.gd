class_name BikeWreck
extends RefCounted
# A raider bike that has gone down: knocked over, it slides on its side with sparks and a scrape, spins, and throws off parts; run into from
# behind it goes end over end; thrown at the shoulder it can dig in and flip. It burns for a moment before the road takes it away.
# Nothing here changes the fight except that the car can still run into what lies in its lane. Numbers: CFG.raiders.crash.

const OFF := {"side": ["Mirror_L", "Mirror_R", "Shield", "Exhaust", "Saddlebag"], "rear": ["Fender_Rear", "Saddlebag", "Seat", "Mirror_R", "Headlight"],
    "head": ["Headlight", "Shield", "Fender_Front", "Mirror_L", "Mirror_R", "Wheel_Front", "Tank"], "tail": ["Headlight", "Shield", "Fender_Front", "Mirror_L"], "drop": ["Mirror_L", "Shield", "Exhaust"]}

var ev: RunRaiders
var run: Node
var K: Dictionary
var rig: EnemyRig
var p := Vector3.ZERO          # where it is, on the straight road
var vel := Vector3.ZERO        # x aside, y up, z = how fast it still travels down the road
var turn := Basis.IDENTITY
var spin := Vector3.ZERO       # turning: x end over end, y flat on the road, z rolling over
var lies := 1.0                # which side it lies on
var age := 0.0
var down := false
var flipped := false
var lit := false
var wheel := 30.0
var sparks: CPUParticles3D
var key := ""
var hit_again := false
var slid := 0.0                # metres it slid on its side (tests)

func _init(owner: RunRaiders, b: RaiderBike, how: String, hard: float) -> void:
    ev = owner
    run = owner.run
    K = owner.C.crash
    rig = b.rig
    key = "scrape%d" % rig.get_instance_id()
    p = Vector3(b.x, 0.0, b.z)
    var away := signf(b.x - run.car_x) if b.x != run.car_x else b.side
    var r := ev.rng
    var v: float = run.road_v()
    lies = away
    vel = Vector3(b.vx, 0.0, b.own)
    match how:
        "side":
            vel = Vector3(away * r.randf_range(0.8, 1.2) * float(K.impulse) * hard, 1.2 * hard, b.own * 0.96)
            spin = Vector3(0.0, -away * r.randf_range(1.5, 4.0) * hard, -away * 7.0)
        "rear":
            vel = Vector3(r.randf_range(-2.5, 2.5), 5.0 * hard, v * 1.1)
            spin = Vector3(-r.randf_range(6.0, 9.0), r.randf_range(-1.5, 1.5), r.randf_range(-1.0, 1.0))
        "head":
            vel = Vector3(away * r.randf_range(2.0, 5.0), 6.0, v * 0.55)
            spin = Vector3(r.randf_range(6.0, 10.0), r.randf_range(-5.0, 5.0), -away * r.randf_range(3.0, 7.0))
        "tail":
            vel = Vector3(r.randf_range(-2.0, 2.0), 2.4, v * 0.9)
            spin = Vector3(-r.randf_range(4.0, 6.0), r.randf_range(-2.0, 2.0), 1.0)
        "drop":
            vel = Vector3(b.vx * 0.7 + b.veer, 0.6, b.own)
            spin = Vector3(0.0, -b.veer * r.randf_range(0.8, 2.0), -b.veer * 5.0)
            lies = b.veer
    turn = Basis(Vector3.UP, rig.rotation.y)
    rig.set_state("damaged", run, v)
    var bits: Array = OFF[how].duplicate()
    var most := int(round(float(K.parts) * hard)) + (2 if how == "head" else 0)
    for i in range(mini(most, bits.size())):
        var id: String = bits[i]
        if id == "Mirror_L" and away > 0.0 and how == "side": id = "Mirror_R"
        EnemyParts.knock_off(rig, id, run, v)
    EnemyParts.refresh(rig)
    if rig.shadow: rig.shadow.visible = false
    sparks = Fx.scrape(run, float(K.sparks))
    Fx.sparks(run, run.bend.point(p + Vector3(-away * 0.5, 0.7, 0.0)), v, int(K.burst * hard))
    Fx.dust(run, run.bend.point(p + Vector3(0, 0.3, 0)), v, run.scenery.ground_under_car().lightened(0.3), int(K.dust * hard))

# False once it is out of sight.
func tick(dt: float, v: float) -> bool:
    age += dt
    var flying := p.y > 0.02 or vel.y > 0.0
    if flying:
        vel.y -= float(K.gravity) * dt
        turn = Basis(turn.x.normalized(), spin.x * dt) * Basis(Vector3.BACK, spin.z * dt) * Basis(Vector3.UP, spin.y * dt) * turn
    p += Vector3(vel.x, vel.y, v - vel.z) * dt
    if p.y <= 0.0:
        p.y = 0.0
        if vel.y < -2.5:      # it lands: a bounce, a clank, more sparks
            vel.y *= -0.32
            spin *= 0.6
            Fx.sparks(run, run.bend.point(p + Vector3(0, 0.2, 0)), v, int(float(K.burst) * 0.5))
            Sfx.play("bike_crash", 0.15, 0.12, 1.15, p)
        else: vel.y = 0.0
    if not flying or p.y <= 0.0 and vel.y == 0.0:      # on its side: it turns on the road while it slides
        var yaw := atan2(-turn.z.x, turn.z.z) if absf(turn.z.y) < 0.9 else 0.0
        yaw = -yaw + spin.y * dt
        spin.y = move_toward(spin.y, 0.0, 1.2 * dt)
        var flat := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -lies * 1.42)
        turn = turn.orthonormalized().slerp(flat.orthonormalized(), minf(1.0, dt * 12.0))
        var off: bool = absf(p.x) > run.ROAD_HALF + 0.6
        var rub := float(K.friction) * (1.6 if off else 1.0)
        var along := Vector2(vel.x, vel.z)
        along = along.move_toward(Vector2.ZERO, rub * dt)
        slid += along.length() * dt
        if off and not flipped and absf(vel.x) > 2.4 and along.length() > 8.0:      # it digs into the shoulder and goes over
            flipped = true
            vel.y = float(K.flip)
            spin = Vector3(ev.rng.randf_range(-3.0, 3.0), ev.rng.randf_range(-3.0, 3.0), -signf(vel.x) * 9.0)
            Fx.dust(run, run.bend.point(p), v, run.scenery.ground_under_car().lightened(0.3), int(K.dust))
        vel.x = along.x
        vel.z = along.y
        down = true
    if not lit and age > 0.45:
        lit = true
        if ev.rng.randf() < float(K.burns): rig.burn()
    var speed := Vector2(vel.x, vel.z).length()
    var rubbing: bool = down and p.y < 0.05 and speed > 4.0 and absf(p.x) < run.ROAD_HALF + 0.6
    sparks.emitting = rubbing
    sparks.position = run.bend.point(p + Vector3(0, 0.12, 0.4))
    sparks.initial_velocity_max = 4.0 + (v - vel.z + 8.0) * 0.6
    if rubbing: Sfx.loop(key, "bike_scrape", clampf(speed / 25.0, 0.2, 1.0), 0.8 + speed * 0.012, p)
    else: Sfx.stop(key)
    wheel = move_toward(wheel, 0.0, 9.0 * dt)
    for w in rig.wheels: w.rotation.z -= wheel * dt * 3.0
    # what lies in the car's lane gets hit again, and knocked out of it
    if not hit_again and down and p.z < 0.6 - run.size.solid and p.z > -run.size.solid - 1.2 and absf(p.x - run.car_x) < run.size.wide + 0.35 and run.over == "":
        hit_again = true
        vel.x = (signf(p.x - run.car_x) if p.x != run.car_x else lies) * 7.0
        vel.z = v * 0.7
        vel.y = 2.0
        spin.z = -signf(vel.x) * 6.0
        run._hurt(1.0, "ram", 0.0)
        run.feel.shake(0.3)
        Sfx.play("ram_metal", 0.1, 0.0, 1.2)
    rig.transform = Transform3D(turn.orthonormalized(), p + Vector3(0, float(K.lie_height) if down else 0.0, 0))
    if p.z > 45.0 or p.z < -240.0 or age > 14.0:
        done()
        return false
    return true

func done() -> void:
    Sfx.stop(key)
    if is_instance_valid(sparks): sparks.queue_free()
    if is_instance_valid(rig): rig.queue_free()
