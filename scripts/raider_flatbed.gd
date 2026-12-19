class_name RaiderFlatbed
extends RaiderTechnical
# Raider flatbed: the technical's truck with two riflemen on an open deck instead of a mounted gun. It takes either side of the car. They
# fire in turns, change stance between bursts and duck while the other one shoots. Each has his own health and falls off on his own; when
# both are gone the driver drops back and comes again to ram, as the technical's does.

var guns: Array = []           # [{who: RaiderPerson or null, which, stance, shots, shot_t, rest, flash}]

func start(opts: Dictionary) -> void:
    side = float(opts.get("side", 1.0 if run.mode == "gun" or randf() < float(c.gun_side) else -1.0))
    if absf(run.car_x + side * float(c.gap)) > run.ROAD_HALF + 3.6: side = -side
    x = clampf(run.car_x + side * float(c.gap), -run.ROAD_HALF - 3.6, run.ROAD_HALF + 3.6)
    z = 40.0
    run._say("RAIDER FLATBED · %s" % ("GUN SIDE" if side > 0.0 else "DRIVER SIDE"), 2.4)

func _arm() -> void:
    for i in range(2):
        var man: RaiderPerson = null
        for p in people:
            if p.def.node == rig.def.aim[i].who: man = p
        guns.append({"man": man, "which": i, "shots": 0, "shot_t": 0.0, "rest": 0.6 + i * float(c.rifle.turns), "flash": 0.0})
        EnemyParts.face(rig, i, "left" if side > 0.0 else "right")      # toward the car
        EnemyParts.pose(rig, rig.def.aim[i].who, ["stand", "kneel"][i])

func tick(dt: float, v: float) -> void:
    if rig and guns.is_empty(): _arm()
    if regrouping(dt, v):
        _rolling(dt)
        return
    if fury:
        _fury(dt, v)
        return
    if st == "arrive":
        z = move_toward(z, 1.0, float(c.close_speed) * dt)
        if z <= 1.8: st = "pace"
    elif t > float(c.stay):
        leave("Outlasted a raider flatbed")
        return
    else: z = move_toward(z, 0.2 + sin(t * 0.5) * 1.8, 2.5 * dt)
    steer_to(clampf(run.car_x + side * float(c.gap), -run.ROAD_HALF - 3.6, run.ROAD_HALF + 3.6), float(c.lateral), dt)
    own = v
    _rolling(dt)
    for g in guns: _rifle(g, dt)
    if absf(z) < 4.3 and (x - run.car_x) * side < float(c.contact):
        x = run.car_x + side * float(c.contact)
        if swipe_t <= 0.0:
            swipe_t = 1.0
            run._hurt(float(c.swipe), "shove", side)
            Sfx.play("ram_metal", 0.06)
            run._say("TRADING PAINT WITH THE FLATBED", 1.4)
            hurt_self(float(c.swipe_self))

func _rifle(g: Dictionary, dt: float) -> void:
    if rig == null or g.man == null or not g.man.alive: return
    var m: Dictionary = c.rifle
    g.flash -= dt
    EnemyParts.flash(rig, g.which, g.flash > 0.0)
    var muzzle := EnemyParts.aim(rig, Vector3(run.car_x, 1.0, 0.2 + sin(t * 1.3 + g.which) * 0.8), g.which)
    if st != "pace": return
    g.rest -= dt
    if g.rest <= 0.0 and g.shots <= 0:      # up for a burst
        g.shots = int(m.burst)
        g.shot_t = float(m.ready)
        EnemyParts.pose(rig, g.man.def.node, ["stand", "brace", "lean_out"].pick_random())
    if g.shots <= 0: return
    g.shot_t -= dt
    if g.shot_t > 0.0: return
    g.shot_t = 60.0 / float(m.rpm)
    g.shots -= 1
    g.flash = 0.05
    Sfx.play("raider_rifle", 0.04, 0.0, 1.0, muzzle)
    ev.round_at_car(muzzle, m, side)
    if g.shots <= 0:
        g.rest = float(m.gap) * randf_range(0.8, 1.2)
        EnemyParts.pose(rig, g.man.def.node, "kneel")
