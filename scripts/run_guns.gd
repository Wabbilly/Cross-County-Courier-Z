class_name RunGuns
extends RefCounted
# Every gun on the player's car during a run: the main gun (you, FIRE from the driver's seat, or the AI gunner), the headlight guns,
# the gunner's handgun when the belt ammo is gone, the driver's handgun and the armed passenger. scripts/run.gd calls tick() once a
# frame, after the zombies have moved. Targets are the entries of run.zs (raiders are in there too, marked "veh").
# Where things are is on the straight road of the rules; what is drawn goes through run.bend.point().
# Numbers: the parts in CFG.slots, CFG.headgun, the gun lines in CFG.run, and how the main gun is mounted in the car's file ("gun").
# Its "kind" says who plays it: "side" is the one in the window, below; "ring" turns all the way round (scripts/run_ring.gd), and so does "partner", a man who stands in the car with a rifle (scripts/run_partner.gd).
# one_side says what everybody else has to know.

const HIT_WIDE := 0.55          # from the gunner's seat a round hits this far beside a target's edge
const METAL := {"veh": true}    # what a round struck that only sparks (scripts/run_shots.gd, landed)

var run: Node
var G: Dictionary               # the main gun in the car's file
var one_side := true            # it covers the gun side of the car only: what comes for the gunner comes to that side
var ring: RunRing = null        # a gun that turns all the way round
var partner: RunPartner = null  # or a man on his feet with a rifle, who does too
var R: Dictionary = Game.CFG.run
var gun_t := 0.0                # seconds until the main gun (or the gunner's handgun) can fire again
var hand_t := 0.5
var back_t := 0.7
# headlight guns
var nose_hold := 0.0            # they stay out this much longer
var nose_t := 0.0
var nose_side := 0              # which one fires next
var nose_burst := 0.0           # the AI driver's: seconds left of this burst, then (below zero) of the wait after it
var nose_shots := 0             # fired this run (tests and tuning)

var parked_back := true        # which end of the rail the empty gun is at

func setup(r: Node) -> void:
    run = r
    G = run.rig.car.gun
    one_side = G.kind == "side"
    if G.kind == "ring":
        ring = RunRing.new()
        ring.setup(self)
    elif G.kind == "partner":
        partner = RunPartner.new()
        partner.setup(self)

# The side to come from for whoever wants to meet the gunner: his, or either one if his gun turns all the way round.
func best_side() -> float: return 1.0 if one_side or randf() < 0.5 else -1.0
func side_name(side: float) -> String: return "DRIVER SIDE" if side < 0.0 else ("GUN SIDE" if one_side else "PASSENGER SIDE")
func covers(x: float) -> bool: return x > run.car_x or not one_side      # does the gunner see to what stands there?

# Where the main gun's rounds leave the car on the straight road of the rules, with the gun this far along the road.
func muzzle_at(z: float) -> Vector3: return partner.aim_from() if partner else Vector3(run.car_x + float(G.from[0]), float(G.from[1]), z)

# Where the main gun is now, on the straight road of the rules.
func gun_at() -> Vector3: return ring.from() if ring else muzzle_at(-run.carriage.position.x if run.carriage else 0.0)

# Where your rounds start from the gunner's seat, on the straight road of the rules: the gun, or the handgun once the belt is empty.
func aim_from() -> Vector3:
    if ring: return ring.from()
    if partner: return partner.aim_from()
    var along: float = run.gunview.gx if float(Game.state.ammo) <= 0.0 or run.carriage == null else run.carriage.position.x
    return muzzle_at(-along)

func _mid(z: Dictionary) -> Vector3:      # the middle of a target: a person on a raider sits higher than the rest
    return Vector3(z.x, float(z.get("y", 1.0)), z.z)

# Which way you are aiming from the gunner's seat.
func aim_dir() -> Vector3:
    if ring: return ring.dir()
    return Vector3(cos(run.aim.x) * cos(run.aim.y), sin(run.aim.y), -sin(run.aim.x) * cos(run.aim.y))

# Who the gunner would turn to by himself within that reach (for whoever plays him in the tests and films).
func pick(reach: float):
    if ring: return ring.pick(reach)
    return partner.pick(reach) if partner else run._nearest(1.0, reach, run.car_x + 1.1, false, true)

# What run.aim has to be to hit something, given where the player sees it: as far as this gun turns.
func aim_at(at: Vector3) -> Vector2:
    if ring:
        var way := ring.way_to(at)
        return Vector2(wrapf(PI / 2.0 - float(way[0]), -PI, PI), clampf(float(way[1]), float(G.tilt[0]), float(G.tilt[1])))
    if partner: return partner.aim_to(at)
    var to := at - aim_from()
    return Vector2(clampf(atan2(-to.z, maxf(0.02, to.x)), float(G.swing[0]), float(G.swing[1])), clampf(atan2(to.y, Vector2(to.x, to.z).length()), float(G.tilt[0]), float(G.tilt[1])))

# The aim one step nearer to another one, the short way round. Both steps in radians.
func aim_toward(want: Vector2, x: float, y: float) -> void:
    run.aim.x = wrapf(run.aim.x + clampf(angle_difference(run.aim.x, want.x), -x, x), -PI, PI) if not one_side else clampf(move_toward(run.aim.x, want.x, x), float(G.swing[0]), float(G.swing[1]))
    run.aim.y = clampf(move_toward(run.aim.y, want.y, y), float(G.tilt[0]), float(G.tilt[1]))

# How far off the aim is, in radians, and the whole aim one step nearer (whoever plays the gunner in the tests).
func aim_off(want: Vector2) -> float: return Vector2(angle_difference(run.aim.x, want.x) if not one_side else want.x - run.aim.x, want.y - run.aim.y).length()
func aim_step(want: Vector2, step: float) -> void:
    if not one_side: want.x = run.aim.x + angle_difference(run.aim.x, want.x)
    run.aim = run.aim.move_toward(want, step)

# The middle of where the main gun can be, on the straight road of the rules: what the boss's cover is measured from.
func gun_stand() -> Vector3:
    if ring: return Vector3(run.car_x, ring.high, -float(G.ring.x))
    return partner.stands() if partner else muzzle_at(0.0)

# Your finger on the view or on the grips, in radians: + = to the right, + = down.
func drag(rel: Vector2) -> void:
    if ring: ring.by_hand(rel)
    elif partner: partner.by_hand(rel)
    else: run.aim = Vector2(clampf(run.aim.x - rel.x, float(G.swing[0]), float(G.swing[1])), clampf(run.aim.y - rel.y, float(G.tilt[0]), float(G.tilt[1])))

# ---------- a hand with the aim: a thumb on glass is not a mouse. The gun swings slower over a target, and while you fire it goes along with
# one that is nearly under the mark. It never finds a target for you, and never pulls through your own drag. CFG.aim_help.
var under_sight = null          # what a round would hit now
var near_sight = null           # what is close enough to the mark to help with
var drag_t := 0.0               # seconds since the gun was last dragged

func aim_scale() -> float:
    drag_t = 0.0
    return float(Game.CFG.aim_help.over) if near_sight != null else 1.0

func _look_for_target(dt: float, firing: bool) -> void:
    under_sight = null
    near_sight = null
    drag_t += dt
    if run.mode != "gun" or run.over != "": return
    var H: Dictionary = Game.CFG.aim_help
    var dir := aim_dir()
    var from := aim_from()
    var first := Game.gun_range()
    var closest := float(H.reach)
    for z in run.zs:
        if z.st == "dead": continue
        var c: Vector3 = run.bend.point(_mid(z)) - from
        var along := c.dot(dir)
        if along <= 0.0 or along > Game.gun_range(): continue
        var off := (c - dir * along).length() - float(z.r)
        if off < HIT_WIDE and along < first:
            first = along
            under_sight = z
        if off < closest:
            closest = off
            near_sight = z
    if near_sight != null and firing and drag_t > float(H.rest):      # it follows along
        aim_toward(aim_at(run.bend.point(_mid(near_sight))), float(H.follow) * dt, float(H.follow) * 0.5 * dt)

func has_nose() -> bool: return Game.fitted("headgun") > 0

func mg_ready() -> bool:
    return run.cool <= 0.0 and gun_t <= 0.0 and float(Game.state.ammo) > 0.0 and run.over == ""

func mg_shot() -> void:
    Game.state.ammo = maxf(0.0, float(Game.state.ammo) - 1.0)      # (the headlight guns and a depot's price leave a part of a round)
    run.heat += 1.0
    gun_t = 1.0 / float(Game.CFG.gun_rate)
    run.rig.crew.mg_shot(float(Game.part("gun").kick))
    run.shots.fired(aim_dir() if run.mode == "gun" else (partner.dir() if partner else Vector3.RIGHT))
    if run.mode == "gun": run.feel.shake(float(Game.CFG.feel.knock.mg) * float(Game.part("gun").kick))
    Sfx.play("mg", 0.03)
    Sfx.soon(0.35, "casing", 0.12, 0.12)
    if run.heat >= Game.belt():
        run.cool = float(Game.CFG.gun_cooldown)

# How the rounds look: the ammo sets the colour, the gun how thick they are.
func look_color() -> Color: return Color(String(Game.part("ammo").tracer))
func look_wide() -> float: return float(Game.part("gun").wide)

func tick(dt: float) -> void:
    gun_t -= dt
    hand_t -= dt
    back_t -= dt
    var firing: bool = run.fire_held or (Input.is_key_pressed(KEY_SPACE) and run.over == "")      # the FIRE button, or Space
    _look_for_target(dt, firing or run.aim_down)
    _main_gun(dt, firing)
    _headlight_guns(dt, firing)
    if run.over == "":
        _driver_gun()
        _back_seat_gun()

# ---------- the main gun
func _main_gun(dt: float, firing: bool) -> void:
    match String(G.kind):
        "side": _window_gun(dt, firing)
        "ring": ring.tick(dt, firing)
        "partner": partner.tick(dt, firing)
    if float(Game.state.ammo) <= 0.0 and firing and run.mode == "drive":
        Sfx.play("empty", 0.05, 0.35)
        run._say("OUT OF AMMO", 1.2)
    if partner: return      # (nothing gets hot there: what is gone out of his magazine is gone until he puts in another one)
    if run.cool > 0.0:
        run.cool -= dt
        if run.cool <= 0.0: run.heat = 0.0
    elif gun_t < -float(R.belt_rest):
        run.heat = maxf(0.0, run.heat - Game.belt() * float(R.belt_recover) * dt)

# A round out of your hands: along the line you look down, into the first thing on it.
func round_by_hand(muzzle: Vector3, dir: Vector3) -> void:
    run._mg_shot()
    var hit = null
    var best := Game.gun_range()
    for z in run.zs:
        var center: Vector3 = run.bend.point(_mid(z))      # you aim at what you see
        var t := (center - muzzle).dot(dir)
        if t > 0.0 and t < best and (muzzle + dir * t).distance_to(center) < z.r + HIT_WIDE:
            best = t
            hit = z
    if hit == null and dir.y < -0.01: best = minf(best, muzzle.y / -dir.y)      # into the road
    var wall: float = run.hazards.stops(muzzle, dir, best, true) if hit == null else best      # or into a wreck
    run._tracer(run.rig.crew.mg_tip().move_toward(muzzle + dir * wall, 0.1), muzzle + dir * wall, look_color(), true, look_wide())      # seen to leave the barrel
    run.shots.landed(muzzle + dir * wall, hit if wall >= best else METAL)
    if hit != null: run.shots.strike(hit, Game.gun_damage(), muzzle)

# On its rail in the gun-side window.
func _window_gun(dt: float, firing: bool) -> void:
    var C: Dictionary = Game.CFG
    var out_of_ammo: bool = float(Game.state.ammo) <= 0.0
    var carriage: Node3D = run.carriage
    var car_x: float = run.car_x
    var aim: Vector2 = run.aim
    var zs: Array = run.zs
    var muzzle := muzzle_at(-carriage.position.x if run.mode == "gun" and carriage else float(G.rest))      # from the gunner's seat a round leaves along the line you look down
    var gun_swing := 0.0          # 0 = stowed pointing forward, PI/2 = straight out the window
    var deployed := false
    var tgt = null                # what the AI gunner is on
    if not out_of_ammo and run.mode != "gun":
        # Without headlight guns FIRE takes the main gun for the front. With them fitted they have the front, and he is free to turn to the side.
        if has_nose() or not firing: tgt = _side_target(muzzle.x)
    if out_of_ammo:
        deployed = _gunner_handgun(muzzle)      # the window still comes down, for the handgun
        if run.mode == "gun":      # in your hands the empty gun is pushed to the far end of its rail, so it is never in front of the handgun
            if absf(aim.x) > 0.3: parked_back = aim.x > 0.0
            gun_swing = PI if parked_back else 0.0
    elif run.mode == "gun":
        deployed = true
        gun_swing = PI / 2.0 - aim.x
        if (run.aim_down or firing) and mg_ready(): round_by_hand(muzzle, aim_dir())
    elif tgt != null:             # AI gunner covers the passenger side
        deployed = true
        gun_swing = minf(PI / 2.0 + float(G.back), PI / 2.0 - atan2(-tgt.z, maxf(0.2, tgt.x + run.bend.at(tgt.z).x - muzzle.x)))
        if mg_ready():
            run._mg_shot()
            run._tracer(muzzle, _mid(tgt), look_color(), false, look_wide())
            if randf() < Game.gun_hit():
                run.shots.landed(run.bend.point(_mid(tgt)), tgt)
                run.shots.strike(tgt, Game.gun_damage(), muzzle)
            else: run.shots.landed(run.bend.point(Vector3(tgt.x, 0.05, tgt.z)), null)
    elif firing:
        if mg_ready():
            run._mg_shot()
            var lean := randf_range(-0.05, 0.05)
            var hit = null
            var best := Game.gun_range() * float(C.stowed_range_mult)
            # the gun sits on the side of the car but is set to cross in front of it, so what is dead ahead gets hit
            var line := func(d: float) -> float: return lerpf(muzzle.x, car_x, minf(1.0, d / float(G.cross))) + lean * d
            for z in zs:
                if z.z < -1.0 and -z.z < best and (absf(z.x - line.call(-z.z)) < z.r + 0.6 or (z.z > -float(G.cross) and absf(z.x - car_x) < run.size.wide + z.r * 0.5)):
                    best = -z.z
                    hit = z
            var end := Vector3(line.call(best) if hit == null else float(hit.x), 0.05 if hit == null else 1.0, -best)
            var goes := end - muzzle
            var wall: float = run.hazards.stops(muzzle, goes.normalized(), goes.length(), false) if hit == null else goes.length()      # a round that hits nobody ends on a wreck
            end = muzzle + goes.normalized() * wall
            run._tracer(muzzle, end, look_color(), false, look_wide())
            run.shots.landed(run.bend.point(end), hit if wall >= goes.length() - 0.01 else METAL)
            if hit != null: run.shots.strike(hit, Game.gun_damage(), muzzle)
    var yaw: Node3D = run.gun_yaw
    if yaw: yaw.rotation.y = lerp_angle(yaw.rotation.y, -gun_swing, minf(1.0, dt * 12.0))
    var slide_to: float = -run._rail() if (deployed and not out_of_ammo) else run.carriage_x
    if out_of_ammo and run.mode == "gun": slide_to = float(G.ends[0 if parked_back else 1])
    if carriage: carriage.position.x = lerpf(carriage.position.x, slide_to, minf(1.0, dt * (40.0 if run.mode == "gun" and not out_of_ammo else 6.0)))      # in your hands it keeps up with your aim, so the view never drifts behind the window posts
    if run.win: run.win.position.y = lerpf(run.win.position.y, run.win_y - (float(run.rig.car.crew.window_drop) if deployed or run.view > 0.05 else 0.0), minf(1.0, dt * 6.0))

# What the AI gunner turns to: the nearest on the gun side. With headlight guns fitted, also what chases the car from behind.
func _side_target(from_x: float):
    var reach: float = Game.gun_range() * float(R.ai_gunner_reach)
    var tgt = run._nearest(1.0, reach, from_x, false, true)
    if tgt != null or not has_nose():
        return tgt
    var best := reach
    for z in run.zs:
        if z.z > run.size.long + 0.1 and z.z < best and absf(z.x - run.car_x) < run.size.wide + 1.6 and (z.has("veh") or z.from == "B" or z.st == "grabT") and not z.get("idle", false):
            best = z.z
            tgt = z
    return tgt

# ---------- the headlight guns: the driver's, straight ahead, on the same ammo as the main gun
func _headlight_guns(dt: float, firing: bool) -> void:
    nose_t -= dt
    if not has_nose():
        return
    var c: Dictionary = Game.CFG.headgun
    var p: Dictionary = Game.part("headgun")
    var ammo := float(Game.state.ammo)
    var want := false
    if run.over == "" and ammo > 0.0:
        if run.mode == "drive":
            want = firing
        elif ammo > Game.ammo_max() * float(c.ai.floor):      # you are on the main gun: the AI driver fires short bursts at what is in his lane
            nose_burst -= dt
            if nose_burst < -float(c.ai.wait) and not _ahead(float(c.ai.reach), 0.2, 1).is_empty(): nose_burst = float(c.ai.burst) + (0.0 if run.rig.nose_k >= 1.0 else float(c.deploy))
            want = nose_burst > 0.0
    if want: nose_hold = float(c.linger)
    nose_hold -= dt
    var out: bool = nose_hold > 0.0 and run.over == ""
    if out != run.rig.nose_out:
        run.rig.nose_out = out
        _sound("headgun_deploy", "click", 1.0 if out else 0.85, 0.5)
    if not want or run.rig.nose_k < 1.0 or nose_t > 0.0:
        return
    nose_t = maxf(nose_t, -dt) + 1.0 / float(p.rate)      # what is left over counts toward the next one, so the rate does not depend on the frame rate
    nose_shots += 1
    Game.state.ammo = maxf(0.0, ammo - float(p.rounds))
    var side := "L" if nose_side == 0 else "R"
    nose_side = 1 - nose_side
    run.rig.nose_shot(side)
    run.rig.crew.nose_shot(Game.fitted("headgun"))
    run.feel.shake(float(Game.CFG.feel.knock.headgun) * float(Game.fitted("headgun")))
    _sound("headgun_t%d" % Game.fitted("headgun"), "mg", 1.0, [1.5, 1.35, 0.95, 0.8][Game.fitted("headgun") - 1])
    var reach := float(p.range)
    var hits := _ahead(reach, float(c.aim), 1 + int(p.through)) if randf() < float(c.hit) else []
    var end := Vector3(run.car_x + (-0.4 if side == "L" else 0.4) + randf_range(-0.6, 0.6), 0.8, -run.size.long - reach)
    if not hits.is_empty(): end = Vector3(hits[-1].x, 0.95, hits[-1].z)
    for at in run.rig.nose_muzzles(side):
        var far: Vector3 = run.bend.point(end)
        run._tracer(at.move_toward(far, 0.5), far, Color(String(p.tracer)), true, 0.6)
    for i in range(hits.size()):
        run._damage(hits[i], float(p.damage) * float(Game.part("ammo").mult) * pow(float(c.through_keep), i))

# Plays a sound by its own name, or an older one at another pitch while that file does not exist yet.
func _sound(id: String, stand_in: String, pitch: float, stand_in_pitch: float) -> void:
    if not Sfx.takes(id).is_empty(): Sfx.play(id, 0.06, 0.0, pitch)
    else: Sfx.play(stand_in, 0.06, 0.0, stand_in_pitch)

# What the headlight guns would hit, nearest first: in front of the bumper and no more than "aim" metres beside the car's width.
# A round that goes through takes the next ones standing close to the same line.
func _ahead(reach: float, aim: float, most: int) -> Array:
    var found := []
    for z in run.zs:
        var d: float = -float(z.z) - run.size.long
        if d > -0.6 and d < reach and absf(float(z.x) - run.car_x) < float(z.r) + run.size.wide - 0.4 + aim and z.st in ["walk", "wait", "veh"]:
            found.append(z)
    if found.is_empty():
        return []
    found.sort_custom(func(a, b): return float(a.z) > float(b.z))
    var out := [found[0]]
    for i in range(1, found.size()):
        if out.size() >= most: break
        if absf(float(found[i].x) - float(found[0].x)) < float(found[i].r) + 0.5: out.append(found[i])
    return out

# ---------- handguns
# Out of machine gun ammo: the gunner shoots a handgun out the passenger window. Returns true while he is leaning out.
func _gunner_handgun(muzzle: Vector3) -> bool:
    var g: Dictionary = Game.CFG.gunner_handgun
    if run.mode == "gun":
        handgun_by_hand(aim_from(), aim_dir())
        return true
    var tgt = run._nearest(1.0, float(g.range), muzzle.x, false, true)
    if tgt == null:
        return run.rig.crew.gg > 0.0      # the window stays down until he is back inside
    handgun_by_himself(tgt)
    return true

func handgun_by_hand(from: Vector3, dir: Vector3) -> void:
    var g: Dictionary = Game.CFG.gunner_handgun
    if not (run.aim_down or run.fire_held or Input.is_key_pressed(KEY_SPACE)) or gun_t > 0.0 or run.over != "": return
    gun_t = 1.0 / float(g.rate)
    var hit = null
    var best := float(g.range)
    for z in run.zs:
        var center: Vector3 = run.bend.point(_mid(z))      # you aim at what you see
        var t := (center - from).dot(dir)
        if t > 0.0 and t < best and (from + dir * t).distance_to(center) < z.r + 0.5:
            best = t
            hit = z
    run.rig.crew.shot("gunner")
    run._tracer(run.rig.crew.muzzle("gunner"), from + dir * best, Color("fff3c4"), true)
    Sfx.play("pistol", 0.08)
    if hit != null: run._damage(hit, float(g.damage))

# facing = he is turned to it (a gunner whose whole seat turns).
func handgun_by_himself(tgt: Dictionary, facing := true) -> void:
    var g: Dictionary = Game.CFG.gunner_handgun
    if run.rig.crew.gunner_gun(run.bend.point(_mid(tgt))) and facing and gun_t <= 0.0 and run.over == "":      # he has to draw and lean out first
        gun_t = 1.0 / float(g.rate)
        run.rig.crew.shot("gunner")
        run._tracer(run.rig.crew.muzzle("gunner"), _mid(tgt), Color("fff3c4"))
        Sfx.play("pistol", 0.08)
        if randf() < float(g.hit_chance) + Game.aim_bonus(): run._damage(tgt, float(g.damage))

func _driver_gun() -> void:      # driver's handgun, small ones on the left only. He has to get it out of the window first.
    var C: Dictionary = Game.CFG
    if not bool(Game.part("handgun").on):
        return
    var tgt = run._nearest(-1.0, float(C.handgun_range), run.car_x, true, false)
    if tgt != null and run.rig.crew.driver_gun(run.bend.point(_mid(tgt))) and hand_t <= 0.0:
        hand_t = 1.0 / float(C.handgun_rate)
        run.rig.crew.shot("driver")
        run._tracer(run.rig.crew.muzzle("driver"), _mid(tgt), Color("fff3c4"))
        Sfx.play("pistol", 0.08)
        if randf() < float(C.handgun_hit) + Game.aim_bonus(): run._damage(tgt, float(C.handgun_damage))

func _back_seat_gun() -> void:      # an armed passenger shoots out of his own window, on the side he sits on
    if not run.armed_seat:
        return
    var b: Dictionary = Game.CFG.back_seat_gun
    var tgt = run._nearest(run.rig.crew.armed_side(), float(b.range), run.car_x, true, false)
    if tgt != null and run.rig.crew.armed_gun(run.bend.point(_mid(tgt))) and back_t <= 0.0:
        back_t = 1.0 / float(b.rate)
        run.rig.crew.shot("armed")
        run._tracer(run.rig.crew.muzzle("armed"), _mid(tgt), Color("fff3c4"))
        Sfx.play("pistol", 0.1, 0.0, 0.9)
        if randf() < float(b.hit_chance) + Game.aim_bonus(): run._damage(tgt, float(b.damage))
