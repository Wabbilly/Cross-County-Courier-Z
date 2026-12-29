class_name RaiderRammer
extends Raider
# The rammer: a heavy armored truck that fights like a light boss. It stays until it is wrecked or outrun. Between moves it hangs
# behind the car for a breather; then it picks the next move from a shuffled set of four:
#   swipe   pulls up alongside, roars, lunges sideways and pins the car against the shoulder.   Out: brake, or steer away early.
#   block   gets in front, pumps its brake lights, then stands on the brakes.                    Out: change lanes, or brake first.
#   push    lines up behind, lunges, locks onto the rear bumper and shoves.                       Out: swerve off its line, or boost.
#   charge  a run at the car from behind, or from far ahead head-on, with a red strip on its lane. Out: change lanes.
# Every move has a warning you can see (the strip, its brake lights, smoke from the stacks) before it commits to its line.
# It drives like a vehicle (Raider.drive_to): it can only speed up and brake so hard, so braking makes it shoot past and nitrous loses it.
# st: warn (coming, not in sight yet), station (breather), line (getting into place), ready (warning), go (committed), hold (pinned
# or locked on), after (it pulls out and lets the car by), away and turn (far ahead, or turning round out of sight).

const MOVES := ["swipe", "block", "push", "charge"]
const RED := Color("ff3b30")

var move := ""
var dir := "rear"              # the charge: from behind or head-on
var bag: Array = []
var last := ""
var hit := false
var lost := 0.0                # seconds the car has been clear of it
var seen_t := 0.0              # seconds it has been in sight
var tick_t := 0.0
var moves_done: Array = []     # what it has tried, and how each ended (the trip test and the film tool read it)
var mark: MeshInstance3D       # red strip on the road where it is about to be
var half := 3.9

func start(_opts: Dictionary) -> void:
    half = float(c.half_length)
    go_to("warn", float(c.warn))
    dir = ev.test_dir if ev.test_dir != "" else ("rear" if randf() < float(c.rear_share) else "front")
    node.visible = false
    if dir == "front":
        move = "charge"
        go_to("turn", float(c.warn))

func title() -> String: return "Rammer"

func camera() -> Vector2:
    if not node.visible and st != "warn": return Vector2.ZERO
    if st == "warn" or z > half: return Vector2(0.0, float(c.camera_back))
    if z > -half: return Vector2(1.1 * signf(x - run.car_x), float(c.camera_beside))
    return Vector2.ZERO

func bracing() -> bool:
    if st == "hold": return true
    return st == "go" and not hit and (move == "swipe" or absf(run.car_x - x) < float(c.width) + 0.6)

func about_to_hit() -> bool:
    return st in ["ready", "go", "hold"]

func danger_lanes() -> Array:
    if not node.visible or since < float(c.ai_react) and st in ["ready", "go"]: return []
    if (move == "charge" and st == "go") or (move in ["block", "push"] and st in ["ready", "go", "hold"]): return [run._nearest_lane(x)]
    return []

func ai_brakes() -> bool:
    return move == "swipe" and (st == "go" or st == "hold") and since > float(c.ai_react) * 0.5

# Fresh, it drives harder: a strong engine alone does not lose it in the first half minute. Nitrous does, at any time.
func top_speed() -> float:
    var fresh: bool = t < float(c.fresh) and not _nitrous_lately(8.0)
    return maxf(super(), (Game.top_speed() * float(c.fresh_top) + run.floored()) * float(Game.CFG.world_speed)) if fresh else super()

func _nitrous_lately(secs: float) -> bool:
    return run.boost_cool > 0.0 and run.boost_t > -secs

# ---------- every frame
func tick(dt: float, v: float) -> void:
    var was_z := z
    var was_dx: float = x - run.car_x
    var boosting: bool = run.boost_t > 0.0
    var flat_out := top_speed()
    var surge := flat_out if boosting else maxf(flat_out, v + float(c.surge))      # in a move it has a little in hand; nitrous beats it all the same
    match st:
        "warn":
            run._say("RAMMER BEHIND", 0.3)
            if at <= 0.0:
                node.visible = true
                z = back_of_car() + half + 40.0
                own = v + 12.0
                _face(true)
                go_to("station", randf_range(float(c.breather[0]), float(c.breather[1])))
        "station": _station(dt, v, surge)
        "turn":      # out of sight, coming about
            if at <= 0.0: _come_back(v)
        _:
            match move:
                "swipe": _swipe(dt, v, surge, flat_out)
                "block": _block(dt, v, surge)
                "push": _push(dt, v, surge)
                "charge": _charge(dt, v, surge)
    if gone: return
    if node.visible: _solid(was_z, was_dx, v)
    if gone: return
    if node.visible and rig:
        rig.drive(dt, absf(own) * dt, clampf(vx * 0.12, -1.0, 1.0))
        rig.rotation.y = lerp_angle(rig.rotation.y, -atan2(vx, maxf(absf(own), 9.0)) * 0.8 * rig.facing, minf(1.0, dt * 8.0))
    # outrun, or it has had enough
    seen_t = seen_t + dt if node.visible else 0.0
    var settled: bool = seen_t > 4.0 and (st == "station" or (move != "charge" and st in ["line", "ready", "after"]))
    var behind: bool = node.visible and z - half - back_of_car() > float(c.lost_gap) and (settled or _nitrous_lately(1.5))
    lost = lost + dt if behind else 0.0
    if lost > float(c.lost_time):
        leave("Outran the rammer")
    elif t > float(c.give_up) and st == "station": leave("The rammer gave up the chase")

# Between moves: it sits behind the car where you can see it, drifting across the lane.
func _station(dt: float, v: float, surge: float) -> void:
    var gap: float = z - half - back_of_car()
    steer_to(clampf(run.car_x + sin(t * 1.1) * 1.4 + (2.6 if run.mode == "gun" else 0.0), -run.ROAD_HALF, run.ROAD_HALF), float(c.lateral), dt)
    # once it has arrived it keeps up only as fast as it can drive: that is what makes outrunning it possible
    drive_to(back_of_car() + half + float(c.station), float(c.close), 9.0, surge if seen_t < 4.0 and not _nitrous_lately(1.5) else top_speed(), dt, v)
    if at <= 0.0 and gap < float(c.station) + 4.0: _next_move()

func _next_move() -> void:
    if bag.is_empty():
        bag = ev.test_moves.duplicate() if not ev.test_moves.is_empty() else MOVES.duplicate()
        if ev.test_moves.is_empty():
            bag.shuffle()
            if bag[0] == last: bag.push_back(bag.pop_front())
    move = bag.pop_front()
    last = move
    hit = false
    go_to("line", float(c.line_time))
    if move in ["swipe", "block"]: side = _open_side()
    if move == "charge":
        dir = ev.test_dir if ev.test_dir != "" else ("rear" if randf() < float(c.rear_share) else "front")
        if dir == "front":
            side = _open_side()
            run._say("RAMMER GONE AHEAD", 1.8)

# The side with more road on it: from there it shoves the car toward the nearer shoulder.
# With you on the gun it keeps to the gun side, where you can shoot at it.
func _open_side() -> float:
    if run.mode == "gun" and run.guns.one_side: return 1.0
    return -signf(run.car_x) if absf(run.car_x) > 0.5 else (-1.0 if randf() < 0.5 else 1.0)

func _done(how: String) -> void:
    moves_done.append([move if move != "charge" else "charge " + dir, how])
    if rig:
        rig.brake(false)
        rig.ram(0.0)
    if mark: mark.visible = false

func _breathe() -> void:
    go_to("station", randf_range(float(c.breather[0]), float(c.breather[1])))

# Ahead of the car or beside it after a move: it pulls out to the open side and lets the car go by, then it is behind again.
func _fall_back(how: String) -> void:
    _done(how)
    side = signf(x - run.car_x) if absf(x - run.car_x) > 0.8 else _open_side()
    if absf(run.car_x + side * float(c.berth)) > run.ROAD_HALF + 1.2: side = -side
    seen_t = 0.0      # it gets a moment to find its speed again before it can be called outrun
    go_to("after", 6.0)

func _after(dt: float, v: float) -> void:
    var clear: bool = absf(x - run.car_x) > float(c.width) + 0.35
    _keep_to(float(c.lateral) * 1.3, dt)
    if not clear and z < -half: drive_to(minf(z, -half - half_car - 5.0), 12.0, 4.0, v + 8.0, dt, v)      # not out of the way yet: it holds its place in front
    else: drive_to(back_of_car() + half + float(c.station), 4.0, 13.0, v + 2.0, dt, v)
    if z > back_of_car() + half + 1.0 or at <= 0.0: _breathe()

# Getting past the car: out to the side first, then forward.
func _pull_alongside(want_z: float, close: float, dt: float, v: float, surge: float) -> void:
    var clear: bool = absf(x - run.car_x) > float(c.width) + 0.5 and signf(x - run.car_x) == side
    var tail: float = back_of_car() + half + 0.6
    if _keep_to(float(c.lateral) * 1.5, dt): drive_to(want_z if clear or z < tail - 1.0 else maxf(want_z, tail), close, 10.0, surge, dt, v)
    else: drive_to(tail + 1.0, close, 10.0, surge, dt, v)

# Steers to its side of the car. Is it beside the car on the other one, it stays there and is told so (false): it has to drop behind and go round. Until Dec 28 it went straight across, and
# because it is solid it pushed the car along in front of it, off the road and 14 metres into the country.
func _keep_to(speed: float, dt: float) -> bool:
    var here: float = signf(x - run.car_x)
    var across: bool = here != side and here != 0.0 and _overlaps()
    steer_to(run.car_x + (here if across else side) * float(c.berth), speed, dt)
    return not across

# ---------- 1. sideswipe and pin
func _swipe(dt: float, v: float, surge: float, flat_out: float) -> void:
    var m: Dictionary = c.swipe
    var name_side: String = "LEFT" if side < 0.0 else ("GUN SIDE" if run.guns.one_side else "RIGHT")
    match st:
        "line":
            run._say("RAMMER ON YOUR %s" % name_side, 0.3)
            _pull_alongside(float(m.along), 12.0, dt, v, surge)
            if absf(z - float(m.along)) < 1.6 and absf(x - run.car_x - side * float(c.berth)) < 0.9: _roar("ready", float(m.warn))
            elif at <= 0.0: _fall_back("never got there")
        "ready":
            run._say("SIDESWIPE · BRAKE", 0.3)
            steer_to(run.car_x + side * float(c.berth), float(c.lateral) * 1.5, dt)
            drive_to(float(m.along), 6.0, 6.0, surge, dt, v)
            _mark(run.car_x + side * 0.2, z - half - 9.0, z + half + 1.0, false)
            if not _overlaps(): _fall_back("braked")      # the car let it go by before it even started
            elif at <= 0.0:
                go_to("go", float(m.reach) / float(m.speed))
                vx = -side * float(m.speed) * 0.4
        "go":      # it has committed: across it comes, whether the car is there or not
            vx = move_toward(vx, -side * float(m.speed), 60.0 * dt)
            x += vx * dt
            drive_to(float(m.along), 3.0, 3.0, flat_out, dt, v)
            _mark(x - side * 2.6, z - half - 9.0, z + half + 1.0, true)
            if _overlaps() and (x - run.car_x) * side <= float(c.width):
                _land(float(m.hit), "shove", side, float(m.cargo), "SIDESWIPED · BRAKE TO GET OFF IT")
                if gone: return
                hit = true
                tick_t = 0.35
                go_to("hold", float(m.pin))
            elif at <= 0.0: _fall_back("missed")
        "hold":      # pinned: it leans on the car and walks it toward the shoulder until the car slips out or it lets go
            run._say("PINNED · BRAKE", 0.3)
            if mark: mark.visible = false
            run.car_tx = clampf(run.car_tx - side * float(m.push) * dt, -run.ROAD_HALF - 0.6, run.ROAD_HALF + 0.6)
            vx = clampf((run.car_x + side * float(c.width) - x) / maxf(dt, 0.001), -float(m.follow), float(m.follow))
            x += vx * dt
            drive_to(float(m.along), 4.0, 4.0, flat_out, dt, v)
            _grind(dt, float(m.dps), "shove", side, float(m.cargo_dps))
            if gone: return
            if not _overlaps(): _fall_back("shaken off")
            elif (x - run.car_x) * side > float(c.width) + 0.5: _fall_back("steered off")
            elif at <= 0.0: _fall_back("let go")
        "after": _after(dt, v)

# ---------- 2. block and brake-check
func _block(dt: float, v: float, surge: float) -> void:
    var m: Dictionary = c.block
    var ahead: float = -(half_car + half + float(m.ahead))
    match st:
        "line":
            if z > ahead + 1.5 and z > -half - half_car - 1.0:
                run._say("RAMMER OVERTAKING", 0.3)
                _pull_alongside(ahead, float(m.close), dt, v, surge)
            else:      # past the nose: it cuts in
                steer_to(run.car_x, float(c.lateral) * 1.4, dt)
                drive_to(ahead, float(m.close), 8.0, surge, dt, v)
                if absf(x - run.car_x) < 1.2 and z < ahead + 2.5: _roar("ready", float(m.warn))
            if st == "line" and at <= 0.0: _fall_back("never got there")
        "ready":      # its brake lights pump while it sits on your lane
            run._say("BRAKE CHECK · CHANGE LANES", 0.3)
            steer_to(run.car_x, float(m.track_ready), dt)      # slower than a lane change: leave its lane at the first warning and it misses
            drive_to(ahead, 8.0, 8.0, surge, dt, v)
            if rig: rig.brake(fposmod(since * 5.0, 1.0) < 0.5)
            _mark(x, z + half, -half_car, false)
            if at <= 0.0:
                go_to("go", float(m.slam))
                Sfx.play("skid", 0.05, 0.0, 0.85, Vector3(x, 0.5, z))
        "go":      # it stands on the brakes, on the line it was on
            vx = 0.0
            if rig: rig.brake(true)
            own = move_toward(own, v * float(m.down_to), float(m.brake) * dt)
            var was := z
            z += (v - own) * dt
            if z + half < -half_car: _mark(x, z + half, -half_car, true)
            elif mark: mark.visible = false
            if not hit and was + half < -half_car + 0.4 and z + half >= -half_car and absf(x - run.car_x) < float(c.width):
                hit = true
                var how_hard := clampf((v - own) / float(m.full_at), float(m.least), 1.0)
                z = -half_car - half
                run.speed *= lerpf(1.0, float(m.slow), how_hard)
                own = float(Game.CFG.world_speed) * run.speed + 5.0
                _land(float(m.hit) * how_hard * lerpf(1.0, Game.ram_factor(), 0.5), "ram_big", 0.0, float(m.cargo) * how_hard, "BRAKE-CHECKED")
                if gone: return
                hurt_self(float(m.self))
                if gone: return
                _fall_back("hit")
            elif z > half: _fall_back("dodged")
            elif at <= 0.0 and z + half < -half_car: _fall_back("braked")
        "after": _after(dt, v)

# ---------- 3. push from behind
func _push(dt: float, v: float, surge: float) -> void:
    var m: Dictionary = c.push
    var tail := back_of_car() + half
    match st:
        "line", "ready":
            run._say("RAMMER BEHIND · SWERVE", 0.3)
            steer_to(run.car_x, float(m.track) if st == "line" else float(m.track_ready), dt)
            drive_to(tail + float(m.gap), 8.0, 8.0, surge, dt, v)
            _mark(x, back_of_car(), z - half, false)
            if st == "line" and absf(x - run.car_x) < 0.7 and z < tail + float(m.gap) + 2.0: _roar("ready", float(m.warn))
            elif st == "line" and at <= 0.0: _fall_back("never got there")
            elif st == "ready" and at <= 0.0: go_to("go", 2.5)
        "go":
            vx = 0.0
            drive_to(-20.0, float(m.lunge), 4.0, surge, dt, v)
            _mark(x, back_of_car(), z - half, true)
            if z <= tail and absf(x - run.car_x) < float(c.width) - 0.2:
                hit = true
                z = tail
                tick_t = 0.35
                _rear_hit(float(m.hit), float(m.cargo), "SHOVED FROM BEHIND · SWERVE OFF IT")
                if gone: return
                go_to("hold", float(m.time))
            elif z < tail - 1.5: _fall_back("dodged")
            elif at <= 0.0: _fall_back("outrun" if run.boost_t > 0.0 else "never got there")
        "hold":      # locked on: it drives the car along, faster than it wants to go, and the tail wanders
            run._say("ON YOUR BUMPER · SWERVE", 0.3)
            if mark: mark.visible = false
            z = tail
            own = v
            steer_to(run.car_x, float(m.follow), dt)
            run.speed = maxf(run.speed, minf(Game.top_speed() * float(m.speed) + run.floored(), run.speed + 1.2 * dt))
            run.car_tx = clampf(run.car_tx + sin(since * 6.0) * float(m.wander) * dt, -run.ROAD_HALF - 0.6, run.ROAD_HALF + 0.6)
            _grind(dt, float(m.dps), "rear", 0.0, float(m.cargo_dps))
            if gone: return
            if absf(x - run.car_x) > float(m.slip): _fall_back("shaken off")
            elif run.boost_t > 0.0: _fall_back("outrun")
            elif at <= 0.0: _fall_back("let go")
        "after": _after(dt, v)

# ---------- 4. the charge
func _charge(dt: float, v: float, surge: float) -> void:
    if dir == "front":
        _charge_front(dt, v, surge)
        return
    var tail := back_of_car() + half
    match st:
        "line":      # it drops back for a run-up
            run._say("RAMMER BEHIND · CHANGE LANES", 0.3)
            steer_to(run.car_x, float(c.track), dt)
            drive_to(tail + float(c.rear_run), 4.0, 16.0, surge, dt, v)
            _mark(x, back_of_car(), minf(z - half, back_of_car() + 16.0), false)
            if z > tail + float(c.rear_run) - 3.0: _roar("ready", 6.0)
            elif at <= 0.0: _roar("ready", 6.0)
        "ready":      # coming, still following your lane
            run._say("RAMMER BEHIND · CHANGE LANES", 0.3)
            steer_to(run.car_x, float(c.track), dt)
            drive_to(-20.0, float(c.rear_close), 4.0, surge, dt, v)
            _mark(x, back_of_car(), minf(z - half, back_of_car() + 16.0), false)
            if z - tail <= float(c.rear_commit): go_to("go", 4.0)
            elif at <= 0.0: _fall_back("never got there")
        "go":
            vx = 0.0
            drive_to(-20.0, float(c.rear_lunge), 4.0, surge, dt, v)
            _mark(x, back_of_car(), z - half, true)
            if z <= tail and absf(x - run.car_x) < float(c.width):
                hit = true
                z = tail
                _rear_hit(float(c.rear_hit), float(c.cargo_jolt), "RAMMED FROM BEHIND")
                if gone: return
                run.car_tx = clampf(run.car_tx + (1.0 if run.car_x >= x else -1.0) * float(c.rear_shove), -run.ROAD_HALF - 0.6, run.ROAD_HALF + 0.6)
                own = v - 9.0      # it bounces off and drops back
                _done("hit")
                _breathe()
            elif z < tail - 2.5: _fall_back("dodged")
            elif at <= 0.0: _fall_back("outrun" if run.boost_t > 0.0 else "never got there")
        "after": _after(dt, v)

func _charge_front(dt: float, v: float, surge: float) -> void:
    match st:
        "line":      # past the car and away up the road, until it is far enough ahead to turn round
            if z > -half - half_car - 1.0: _pull_alongside(-60.0, float(c.block.close), dt, v, surge)
            else:
                steer_to(run.car_x * 0.5, float(c.lateral), dt)
                own = move_toward(own, v + float(c.away_speed), float(c.away_accel) * dt)
                z += (v - own) * dt
            if z < -float(c.front_from):
                node.visible = false
                go_to("turn", float(c.front_turn))
            elif at <= -6.0: _fall_back("never got there")
        "ready", "go":
            own = -float(c.front_speed)
            z += (v - own) * dt
            if st == "ready":
                run._say("RAMMER AHEAD · CHANGE LANES", 0.3)
                steer_to(run.car_x, float(c.track), dt)
                if z >= -(v - own) * float(c.front_commit): go_to("go", 9.0)      # it stops following your lane this many seconds out
            else: vx = move_toward(vx, 0.0, 30.0 * dt)
            if z + half < -half_car: _mark(x, -half_car - 6.0, maxf(z + half, -half_car - 48.0), st == "go")
            elif mark: mark.visible = false
            if not hit and absf(x - run.car_x) < float(c.width) and z + half >= -half_car and z - half <= half_car:
                hit = true
                vx = signf(x - run.car_x if x != run.car_x else 1.0) * 9.0      # it glances off instead of driving through
                var away := signf(vx)
                _land(float(c.front_hit) * lerpf(1.0, Game.ram_factor(), 0.5), "ram_big", away, float(c.cargo_jolt), "RAMMED HEAD-ON")
                if gone: return
                run.speed *= float(c.front_slow)
                hurt_self(float(c.front_self))
                if gone: return
            if hit: x += vx * dt
            if z > back_of_car() + half + 40.0:      # gone by: it turns round out of sight
                _done("hit" if hit else "dodged")
                move = ""
                node.visible = false
                go_to("turn", float(c.turn))

# Out of "turn": head-on for a front charge, else it is behind you again.
func _come_back(v: float) -> void:
    node.visible = true
    vx = 0.0
    hit = false
    x = run.car_x
    if move == "charge" and dir == "front":
        z = -190.0
        _face(false)
        if rig: rig.ram(1.0)
        go_to("ready", 9.0)
        Sfx.play("rammer_roar", 0.03)
        return
    _face(true)
    z = back_of_car() + half + 34.0
    own = v + 12.0
    _breathe()

func _face(same_way: bool) -> void:
    if rig:
        rig.face(same_way)
        rig.rotation.y = 0.0

# ---------- what the moves share
# The last warning before it commits: smoke from the stacks, the roar, the plow down.
func _roar(to: String, secs: float) -> void:
    go_to(to, secs)
    Sfx.play("rammer_roar", 0.03)
    if rig:
        rig.roar(secs)
        rig.ram(1.0)

func _overlaps() -> bool:      # side by side with the car (or its trailer)
    return z - half < back_of_car() - 0.4 and z + half > -half_car + 0.4

func _land(amount: float, source: String, from: float, cargo: float, says: String) -> void:
    run._hurt(amount, source, from)
    run._hurt_cargo(cargo, cargo)
    run._say(says, 1.8)
    var head_on := source == "ram_big"
    Sfx.play("crash" if head_on else "ram_metal", 0.05, 0.0, 0.85)
    sparks()

func _rear_hit(amount: float, cargo: float, says: String) -> void:
    if run.trailer:      # the trailer takes it
        run._hurt_trailer(float(c.trailer_hit) * amount / float(c.rear_hit))
        _land(amount * 0.4, "rear", 0.0, cargo, says)
    else: _land(amount, "rear", 0.0, cargo, says)

# Leaning on the car: the damage comes in jolts, twice a second.
func _grind(dt: float, dps: float, source: String, from: float, cargo: float) -> void:
    tick_t -= dt
    if tick_t > 0.0: return
    tick_t = 0.5
    if source == "rear" and run.trailer: run._hurt_trailer(dps * 0.5)
    else: run._hurt(dps * 0.5, source, from)
    run._hurt_cargo(cargo * 0.5, cargo * 0.5)
    Sfx.play("ram_metal", 0.12)
    sparks()

func sparks() -> void:
    var p := Vector3((x + run.car_x) * 0.5, 1.05, 1.6)
    if move in ["push", "charge"] and z > 0.0: p.z = back_of_car()
    if move == "block" or (move == "charge" and dir == "front"): p.z = -half_car
    Fx.sparks(run, run.bend.point(p), float(Game.CFG.world_speed) * run.speed)

# It is solid, whatever it is doing. Bumping noses and tails outside its moves costs a little; so does trading paint.
func _solid(was_z: float, was_dx: float, v: float) -> void:
    var dx: float = x - run.car_x
    if absf(dx) >= float(c.width) or st == "hold" or not _overlaps(): return
    if move == "charge" and dir == "front" and st in ["ready", "go"]: return      # (its own hit)
    if absf(dx) > float(c.width) - 0.4 and absf(z) > 2.0:      # only the corners meet: it slides by
        x = run.car_x + signf(dx) * float(c.width)
        return
    if was_z - half >= back_of_car() - 0.5 and absf(was_dx) < float(c.width):      # nose to tail
        z = back_of_car() + half
        var hard := own - v
        own = minf(own, v)
        if hard > 4.0 and swipe_t <= 0.0:
            swipe_t = 1.0
            _rear_hit(float(c.bump) * clampf(hard / 12.0, 0.3, 1.0), 2.0, "BUMPED FROM BEHIND")
        return
    if was_z + half <= -half_car + 0.5 and absf(was_dx) < float(c.width):      # the car ran into the back of it
        z = -half_car - half
        var hard := v - own
        run.speed = minf(run.speed, maxf(own, 4.0) / float(Game.CFG.world_speed))
        if hard > 4.0 and swipe_t <= 0.0:
            swipe_t = 1.0
            _land(float(c.bump) * clampf(hard / 12.0, 0.3, 1.0), "ram_big", 0.0, 2.0, "YOU HIT THE RAMMER")
            hurt_self(float(c.swipe_self))
        return
    var away: float = signf(was_dx) if was_dx != 0.0 else 1.0      # side by side: the car is the one that moves, as far as the edge of the shoulder
    var edge: float = maxf(run.ROAD_HALF + 0.6, absf(run.car_x))
    run.car_x = clampf(x - away * float(c.width), -edge, edge)
    x = run.car_x + away * float(c.width)
    if (x - run.car_tx) * away < float(c.width): run.car_tx = run.car_x
    if swipe_t <= 0.0:
        swipe_t = 1.2
        run._hurt(float(c.swipe_hurt), "shove", away)
        run.car_tx = clampf(run.car_x - away * 1.2, -run.ROAD_HALF - 0.6, run.ROAD_HALF + 0.6)
        Sfx.play("ram_metal", 0.06)
        sparks()
        hurt_self(float(c.swipe_self))

# The red strip on the road: pale while it can still follow you, strong once it has committed to its line.
func _mark(at_x: float, from_z: float, to_z: float, set_on: bool) -> void:
    if mark == null:
        mark = MeshInstance3D.new()
        mark.mesh = RunBend.strip(1.9, 1.0)
        mark.mesh.subdivide_depth = 15
        mark.material_override = RunBend.paint(RED, true, true).duplicate()
        mark.extra_cull_margin = 60.0
        ev.add_child(mark)
    var long := absf(to_z - from_z)
    mark.visible = long > 0.6
    mark.position = Vector3(at_x, 0.04, (from_z + to_z) * 0.5)
    mark.scale.z = maxf(0.5, long)
    mark.material_override.set_shader_parameter("albedo", Color(RED, 0.35 + 0.3 * absf(sin(t * (9.0 if set_on else 5.0)))))

func lose_control() -> void:
    if mark: mark.queue_free()
    super()

func leave(why: String, say := true) -> void:
    if mark: mark.queue_free()
    super(why, say)

func wreck() -> void:
    if mark: mark.queue_free()
    if rig: rig.brake(false)
    super()
