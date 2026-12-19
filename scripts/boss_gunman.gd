class_name BossGunman
extends Raider
# One of the boss's men: he climbs out on the trailer's roof or stands in a side door, shoots from different stances, ducks between bursts,
# and falls off when he is shot. He is a Raider with a person on him and no vehicle, so guns, ragdolls and bounties work as on any other.
# Numbers: CFG.boss.gunmen.

var boss                       # RunBoss
var spot := ""                 # where he stands: a node of the trailer
var shots := 0
var shot_t := 0.0
var rest := 1.0
var flash := 0.0
var up := 0.0                  # how far he has climbed out, 0 to 1

func enter(b, place: String, k: String, tough: float) -> void:
    boss = b
    ev = b.run.raiders
    run = b.run
    kind = k
    c = Game.CFG.boss.gunmen
    spot = place
    rig = EnemyRig.make(k)
    node = rig
    b.hauler.rig.part(place).add_child(rig)
    rig.shadow.visible = false
    rig.position.y = -1.3 if place.contains("Roof") else 0.0
    rig.rotation.y = PI / 2.0 if place.contains("Roof") else (PI * 0.25 if place.ends_with("_L") else PI * 0.75)      # toward the car behind
    side = -1.0 if place.ends_with("_L") else 1.0
    var d: Dictionary = c.people[0].duplicate()
    d.node = rig.def.crew[0].node
    var p := RaiderPerson.new()
    p.setup(self, d, tough)
    people.append(p)
    RaiderDoll.welded(rig, p_rig(p))
    EnemyParts.pose(rig, d.node, "kneel")
    tg = p.tg
    at = float(c.stay)

func tick(dt: float, _v: float) -> void:
    if gone: return
    t += dt
    at -= dt
    up = move_toward(up, 1.0 if at > 0.0 else 0.0, dt / float(c.rise))
    if spot.contains("Roof"): rig.position.y = lerpf(-1.3, 0.0, smoothstep(0.0, 1.0, up))
    if at <= 0.0 and up <= 0.0:
        off()
        return
    flash -= dt
    EnemyParts.flash(rig, 0, flash > 0.0)
    var muzzle := EnemyParts.aim(rig, Vector3(run.car_x, 1.0, 0.2 + sin(t * 1.3) * 0.8), 0)
    rig.pose_crew()
    var here: Vector3 = rig.global_position
    x = here.x
    z = here.z
    own = boss.hauler.own
    vx = boss.hauler.vx
    people[0].follow()
    people[0].tg.idle = up < 0.9
    if up < 1.0 or run.over != "": return
    var m: Dictionary = c.rifle
    rest -= dt
    if rest <= 0.0 and shots <= 0:
        shots = int(m.burst)
        shot_t = float(m.ready)
        EnemyParts.pose(rig, people[0].def.node, ["stand", "brace", "stand"].pick_random())
    if shots <= 0: return
    shot_t -= dt
    if shot_t > 0.0: return
    shot_t = 60.0 / float(m.rpm)
    shots -= 1
    flash = 0.05
    Sfx.play("raider_rifle", 0.04, 0.0, 1.0, muzzle)
    var round_ := m.duplicate()
    round_.round = float(m.round) * boss.hurts()
    ev.round_at_car(muzzle, round_, 1.0 if x > run.car_x else -1.0)
    if shots <= 0:
        rest = float(m.gap) * randf_range(0.8, 1.25)
        EnemyParts.pose(rig, people[0].def.node, "kneel")

func shot_at(_who: RaiderPerson, amount: float) -> void:
    if not gone: people[0].hurt(amount)

func person_down(p: RaiderPerson, how: String) -> void:
    p.gone()
    boss.men_down += 1
    ev.throw_person(self, p, how)
    if how == "shot": pay("Shot a gunman off the trailer", "GUNMAN DOWN", roundf(float(p.def.bounty) * boss.tier_of("bounty") / float(Game.CFG.boss.tier.bounty[0]) / 5.0) * 5.0)
    off()

func off() -> void:      # gone, one way or another
    gone = true
    for p in people: p.gone()
    if is_instance_valid(rig): rig.queue_free()
    forget()
