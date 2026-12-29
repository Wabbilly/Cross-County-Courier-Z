class_name RunPartner
extends RefCounted
# The main gun of a car whose partner is the gun: he stands in it with a rifle in his hands and turns all the way round (a gun of the kind "partner", scripts/cars/convertible.gd).
# RunGuns calls tick() once a frame, where another car has a gun in a window. Who he shoots at, how fast he turns, what gets hit and when he puts in a fresh magazine is decided here;
# how he looks doing it is scripts/partner_rig.gd. He can only hit what his rifle can point at over the car (PartnerRig.aim_at): not the zombie behind the driver's door, not what stands right behind a big wing.
# Headings are radians from straight ahead, + = toward his own side. The game's own way to say it is run.aim: x = 0 straight out of his side, PI/2 straight ahead.
# Nothing gets hot on this car. What counts up as heat everywhere else is rounds gone out of the magazine: run.heat of Game.belt(). run.cool is how long he still needs for a fresh one.

const LEAD := 0.45           # how far the rifle may be behind your finger, radians
const PICK := 0.12           # seconds between two looks round for somebody to shoot at
const KEEP := 4.0            # he stays with the one he is on unless another is this many metres closer
const PER_TURN := 2.5        # and somebody he has to turn to counts as this many metres further, for each radian
const NEAR := 28.0           # nobody this close: time to change a magazine that is half empty
const LANE := 0.1            # shooting ahead for you, the rifle has to be this close to straight ahead

var run: Node
var guns: RunGuns:           # (asked of the run and not kept: they would hold on to each other for ever)
    get: return run.guns
var crew: CrewPartner
var him: PartnerRig
var G: Dictionary
var stand: Vector2           # where he stands on the car: ahead of its middle, to his side
var heading := 0.2           # where the rifle points, for the rules
var tgt = null               # who he is on by himself
var pick_t := 0.0
var owed := 0.0              # what your finger has turned and the rifle has not yet
var left_at := Vector2.ZERO  # run.aim as this left it: what is different now, your finger did
var up := 0.0                # how high you aim, before the rifle is lifted over the car
var lift := -9.0             # how high it has to be for that
var yours := false
var quiet := 0.0             # seconds since the last round
var changing := false

func setup(g: RunGuns) -> void:
    run = g.run
    crew = run.rig.crew
    him = crew.him
    G = g.G
    stand = Vector2(float(G.stand[0]), float(G.stand[1]))
    crew.wears()

func tick(dt: float, firing: bool) -> void:
    var dry: bool = float(Game.state.ammo) <= 0.0
    quiet += dt
    crew.towing = 0 if run.trailer == null else (1 if run.trailer.high < 1.8 else 2)      # (logs on a flatbed stand as high as a box)
    crew.wears()
    _magazine(dt)
    him.pistol = dry and run.over == ""
    him.under = run.over == "wreck"
    crew.busy = false
    if run.mode == "gun": _in_your_hands(dt, firing, dry)
    else: _by_himself(dt, firing, dry)
    yours = run.mode == "gun"
    var pull := -float(run.feel.side_g) / float(G.throw)
    crew.sways = clampf(signf(pull) * maxf(0.0, absf(pull) - 0.25) / 0.75, -1.0, 1.0)

# ---------- the magazine
func _magazine(dt: float) -> void:
    if run.cool > 0.0:
        if not changing: him.change(run.cool, run.mode == "gun" or run.cams.riding() == "cabin")
        changing = true
        run.cool -= dt
        if run.cool <= 0.0:
            run.heat = 0.0
            changing = false
    elif changing:      # (something else ended it)
        changing = false
        him.changed()
    elif run.heat >= Game.belt() * 0.5 and quiet > float(G.idle_change) and tgt == null and float(Game.state.ammo) > Game.belt() - run.heat and run.over == "" and not _anybody(NEAR):
        run.cool = float(Game.CFG.gun_cooldown)      # half empty and nobody near: now, and not in the middle of it

func _anybody(reach: float) -> bool:
    return run.zs.any(func(z): return z.st in ["walk", "grab", "grabT", "veh"] and not z.get("idle", false) and Vector2(z.x - run.car_x, z.z).length() < reach)

# ---------- places. In the car's space: ahead, up, to his side. As you see them: on the bent road
func _place(z: Dictionary) -> Vector3:
    var p: Vector3 = run.bend.point(guns._mid(z))
    return Vector3(-p.z, p.y - run.rig.body.position.y, p.x - run.car_x)

# Where your rounds start, on the straight road of the rules: the line you look down.
func aim_from() -> Vector3:
    var at := him.sight()
    return Vector3(run.car_x + at.z, at.y + run.rig.body.position.y, -at.x)

# What run.aim has to be to hit something, given where you see it. The rifle goes round with him, so where a round starts from changes with the way it points.
func aim_to(at: Vector3) -> Vector2:
    var how := him.aim_at(Vector3(-at.z, at.y - run.rig.body.position.y, at.x - run.car_x))
    return Vector2(wrapf(PI / 2.0 - deg_to_rad(float(how.head)), -PI, PI), clampf(float(how.up), float(G.tilt[0]), float(G.tilt[1])))

# Where he stands, and about how high his rifle is when he is up: what the boss's cover is measured from.
func stands() -> Vector3: return Vector3(run.car_x + stand.y, float(G.high), -stand.x)

func dir() -> Vector3: return Vector3(sin(heading), 0.0, -cos(heading))      # which way he points it, on the straight road of the rules

func brass() -> Vector3: return run.rig.body.global_transform * him.brass().origin      # where the case flies out

func muzzle() -> Vector3: return crew.muzzle("gunner") if him.pistol_out() else crew.mg_tip()

# ---------- you have the rifle
func by_hand(rel: Vector2) -> void:      # how far your finger went, in radians: + = to the right, + = down
    run.aim = Vector2(wrapf(run.aim.x - rel.x, -PI, PI), clampf(run.aim.y - rel.y, float(G.tilt[0]), float(G.tilt[1])))

func _in_your_hands(dt: float, firing: bool, dry: bool) -> void:
    if not yours:      # you take it over where he is looking
        run.aim = Vector2(wrapf(PI / 2.0 - heading, -PI, PI), 0.0)
        left_at = run.aim
        owed = 0.0
        up = 0.0
        tgt = null
    owed = clampf(owed + angle_difference(left_at.x, run.aim.x), -LEAD, LEAD)
    var most := float(G.turns[1]) * dt
    var step := clampf(owed, -most, most)
    owed -= step
    run.aim.x = wrapf(left_at.x + step, -PI, PI)
    heading = wrapf(PI / 2.0 - run.aim.x, -PI, PI)
    var drag: float = run.aim.y - left_at.y
    up = clampf(up + drag, float(G.tilt[0]), float(G.tilt[1])) if drag >= 0.0 or up + drag > lift - 0.05 else maxf(float(G.tilt[0]), minf(up, lift - 0.05))      # (pushing down on what is in the way does not add up)
    # over the windshield, the driver and what is bolted on, the rifle comes up by itself, and your view with it
    var deg := rad_to_deg(heading)
    var least := him.low_at(deg, 0)
    var soon := least
    for i in range(1, 5): soon = maxf(soon, him.low_at(deg - rad_to_deg(signf(owed + step)) * 0.09 * i * minf(1.0, absf(step) / maxf(most, 0.0001)), 0))
    lift = maxf(least, lerpf(maxf(lift, -0.8), soon, 1.0 - exp(-(24.0 if soon > lift else 9.0) * dt)))
    run.aim.y = maxf(up, lift)
    left_at = run.aim
    him.mode = "hand"
    him.heading = deg
    him.goal = deg
    him.elev = run.aim.y
    crew.busy = true
    if dry:
        if him.pistol_ready(): guns.handgun_by_hand(aim_from(), guns.aim_dir())
    elif (run.aim_down or firing) and guns.mg_ready():
        quiet = 0.0
        guns.round_by_hand(aim_from(), guns.aim_dir())

# ---------- he has it
func _by_himself(dt: float, firing: bool, dry: bool) -> void:
    if yours: heading = wrapf(PI / 2.0 - run.aim.x, -PI, PI)
    var on: bool = run.over == ""
    # without headlight guns FIRE takes him for what is ahead. With them fitted they have the front, and he is free to look everywhere: he joins in when he finds nobody
    var front: bool = firing and not guns.has_nose() and not dry and on
    pick_t -= dt
    if front or not on or (tgt != null and (tgt.st in ["dead", "wait"] or not run.zs.has(tgt))): tgt = null
    if on and not front and (tgt == null or pick_t <= 0.0):
        pick_t = PICK
        tgt = pick(float(Game.CFG.gunner_handgun.range) if dry else Game.gun_range() * float(run.R.ai_gunner_reach))
    if front or (firing and on and not dry and tgt == null): return _ahead(dt)
    if tgt == null:
        him.mode = "rest"
        heading = deg_to_rad(round_deg(him.turn.x))
        him.heading = rad_to_deg(heading)
        him.goal = him.heading
        return
    var p := _place(tgt)
    him.tall = _tall(tgt)
    var want := _turn_to(p, dt)
    var far := Vector2(p.x - stand.x, p.z - stand.y).length()
    if absf(angle_difference(heading, want)) > 0.03 + atan2(float(tgt.r), far) or not _up_on_it(p): return
    if dry: return guns.handgun_by_himself(tgt)
    if not guns.mg_ready(): return
    var from := aim_from()
    run._mg_shot()
    quiet = 0.0
    var at: Vector3 = run.bend.point(guns._mid(tgt))
    run._tracer(muzzle(), at, guns.look_color(), true, guns.look_wide())
    if randf() < Game.gun_hit():
        run.shots.landed(at, tgt)
        run.shots.strike(tgt, Game.gun_damage(), from)
    else: run.shots.landed(run.bend.point(Vector3(tgt.x, 0.05, tgt.z)), null)

static func round_deg(d: float) -> float: return fposmod(d + 180.0, 360.0) - 180.0

# Turns the rifle toward a place in the car's space, as fast as he can. Gives back where it has to point.
func _turn_to(p: Vector3, dt: float) -> float:
    var want := deg_to_rad(float(him.aim_at(p).head))
    var most := float(G.turns[0]) * dt
    heading = wrapf(heading + clampf(angle_difference(heading, want), -most, most), -PI, PI)
    him.mode = "aim"
    him.target = p
    him.heading = rad_to_deg(heading)
    him.goal = rad_to_deg(want)
    crew.busy = true
    return want

# The rifle is down from where he rests it, and points as high as it has to.
func _up_on_it(p: Vector3) -> bool:
    return him.c.x < 0.12 and him.d.x < 0.12 and (him.pistol or absf(him.pitch - him.up_to(p)) < 0.06)

# Who he shoots at: the nearest, one that hangs on the car or the trailer before the others, and rather one he does not have to turn round for. Only what the rifle can point at.
func pick(reach: float):
    var list := []
    for z in run.zs:
        if z.st in ["wait", "dead"] or z.get("idle", false): continue
        if absf(z.z) > reach + 8.0: continue
        var p := _place(z)
        var d := Vector2(p.x - stand.x, p.z - stand.y)
        if d.length() > reach: continue
        var like: float = d.length() + PER_TURN * absf(angle_difference(heading, atan2(d.y, d.x)))
        if z.st in ["grab", "grabT"] or z.has("board"): like -= float(run.R.grabber_first)
        if z == tgt: like -= KEEP
        list.append([like, z, p])
    list.sort_custom(func(a, b): return a[0] < b[0])
    for i in range(mini(6, list.size())): if him.aim_at(list[i][2], _tall(list[i][1])).can: return list[i][1]
    return null

func _tall(z: Dictionary) -> float:      # who hangs on the car gets it in the head, and a raider on the trunk lies right at his feet
    return 1.2 if z.has("board") else (0.45 if z.st in ["grab", "grabT"] else 0.0)

# FIRE from the driver's seat: he turns to the front and shoots at what is in the lane.
func _ahead(dt: float) -> void:
    var from := aim_from()
    var cross := float(G.cross)
    var line := func(d: float) -> float: return lerpf(from.x, run.car_x, minf(1.0, d / cross))
    var best: float = Game.gun_range() * float(Game.CFG.stowed_range_mult)
    var hit = null
    for z in run.zs:
        if z.st in ["wait", "dead", "grab", "grabT"]: continue
        var d: float = -float(z.z)
        if d > run.size.long - 0.4 and d < best and (absf(z.x - line.call(d)) < z.r + 0.6 or (d < cross and absf(z.x - run.car_x) < run.size.wide + z.r * 0.5)):
            best = d
            hit = z
    var p := _place(hit) if hit != null else Vector3(36.0, 0.9, 0.0)
    him.tall = 0.0
    var want := _turn_to(p, dt)
    if absf(angle_difference(heading, want)) > LANE or not _up_on_it(p) or not guns.mg_ready(): return
    run._mg_shot()
    quiet = 0.0
    var lean := randf_range(-0.05, 0.05)
    var end := Vector3(float(line.call(best)) + lean * best if hit == null else float(hit.x), 0.05 if hit == null else 1.0, -best)
    var goes := end - from
    var wall: float = run.hazards.stops(from, goes.normalized(), goes.length(), false) if hit == null else goes.length()      # a round that hits nobody ends on a wreck
    end = from + goes.normalized() * wall
    var seen: Vector3 = run.bend.point(end)
    run._tracer(muzzle(), seen, guns.look_color(), true, guns.look_wide())
    run.shots.landed(seen, hit if wall >= goes.length() - 0.01 else RunGuns.METAL)
    if hit != null: run.shots.strike(hit, Game.gun_damage(), from)
