class_name RunBoss
extends Node3D
# The boss who holds the roads into a region (note N9). A run that goes through one of his gates (Game.plan_challenge) has him on it:
#   1. The road there. Extra road is put in before the state line (widen), with painted warnings and a last exit: taking it, or hanging back
#      in the fight until he is gone, turns the car round with its load on board.
#   2. The fight. He stays ahead of the car and attacks one thing at a time: mines, zombies out of the left door, bikes down the ramp behind
#      the right one, gunmen on the roof, and the trailer itself, swung at a car beside it. Each has a warning. Eight striped parts of the
#      trailer can be shot out, and each takes its attack with it (CFG.boss.spots).
#   3. With all eight gone the armor drops off the cab, the trailer drags out to one side on its rims, and from behind the cab the driver can
#      be shot. He throws the trailer from one side to the other.
#   4. The driver dead, the rig jackknifes and goes over. He pays, and every road into his region is open for good.
# Losing is a wreck like any other. The trip's real miles and gas do not count the extra road (extra()).
# The vehicle: scripts/boss_hauler.gd. His men: scripts/boss_gunman.gd. Mines: scripts/run_mines.gd. What you see of it: scripts/boss_bar.gd.
# Numbers: CFG.boss; who he is: data/regions.json.

const EXIT := "Last exit"

var run: Node
var C: Dictionary = Game.CFG.boss
var G := {}                    # run.run.gate: {region, at, pad0, pad1 (the extra road, miles), fight, exit (metres)}; {} on any other run
var who := {}                  # {name, paint, leads}
var state := ""                # "" (no boss on this run), "ahead", "fight", "last", "crash", "won", "gone"
var tier := 3
var t := 0.0                   # seconds of the fight
var mines: RunMines
var hauler: BossHauler
var men: Array[BossGunman] = []
var bar: BossBar
var exit := {}                 # the ramp of the last exit
var told := {}
var say_t := 0.0
var act := ""                  # the attack he is busy with
var act_t := 0.0               # seconds into it
var act_n := 0
var act_data := {}
var next := 0.0
var mine_next := 0.0
var mine_t := -1.0             # seconds into laying mines
var mine_spots: Array = []
var lead_left: Array = []
var weave_t := 0.0
var gap_to := 12.0
var lost_t := 0.0
var crumb_t := 4.0
var strip: MeshInstance3D      # red on the road where the trailer is about to be
var swap_t := 3.0              # the last part: seconds until the trailer comes over
var swap := ""                 # "" | "warn" | "over"
var swap_v := 0.0
var end_t := 0.0
var slow_t := 0.0
var cam0 := Transform3D()
var men_down := 0
var used := {}                 # attack -> times (tests and the playtest tools)
var landed := {}               # the same for those that hit the car
var order: Array = []          # parts in the order they went
var paid := 0.0
var fight_secs := 0.0
var dice := RandomNumberGenerator.new()

# ---------- the road there
# A copy of a trip with room for the fight: extra road just before the gate's state line. Everything the run lays out by (towns, state lines,
# exits, looks, danger) is worked out on the real trip first and then moved along, so it all stays at its real mile.
static func widen(trip: Dictionary) -> Dictionary:
    var R: Dictionary = Game.CFG.boss.road
    var out: Dictionary = trip.duplicate(true)
    out.track = Game.trip_track(out)
    Game.regions.spans(out)
    out.mpm = Game.trip_mpm(out)
    var mpm: float = out.mpm
    var g: Dictionary = out.gate
    var start := float(g.at) - float(g.in_leg)      # where its leg begins
    var at := maxf(start + 0.2, float(g.at) - float(R.before_line) / mpm)
    var depot := 0.0
    for s in out.track.towns:
        if float(s.at) <= at and Game.towns[s.town].depot: depot = float(s.at)
    g.fight = maxf(at * mpm + float(R.lead), depot * mpm + float(R.lead_depot))
    var long: float = float(g.fight) - at * mpm + float(Game.CFG.boss.patience[clampi(int(Game.regions.by_id[g.region].tier), 1, 4) - 1]) * float(Game.CFG.world_speed) * float(R.fastest) + float(R.after)
    stretch(out, at, long / mpm)
    g.pad0 = at
    g.pad1 = at + long / mpm
    out.track.turns = [{"at": (float(g.fight) - float(R.exit_before)) / mpm, "name": EXIT, "num": ""}]
    out.track.boards = []
    for i in range(R.boards.size()): out.track.boards.append({"at": (float(g.fight) - float(R.boards[i])) / mpm, "says": i, "boss": Game.regions.boss(g.region).name})
    return out

# Puts "by" miles of road into a trip at a mile, or (by < 0) takes that much out from there on.
static func stretch(trip: Dictionary, at: float, by: float) -> void:
    var k: Dictionary = trip.track
    for key in ["towns", "lines", "exits", "landmarks"]:
        for q in k[key]:
            if float(q.at) > at: q.at = float(q.at) + by
    if by > 0.0:      # the highway's own miles stand still along the extra road: no markers there
        var posts := []
        for p in k.posts:
            if float(p.from) < at and float(p.to) > at:
                var mid := lerpf(float(p.get("mile0", 0.0)), float(p.get("mile1", 0.0)), (at - float(p.from)) / (float(p.to) - float(p.from)))
                var a: Dictionary = p.duplicate()
                var b: Dictionary = p.duplicate()
                a.to = at
                b.from = at + by
                b.to = float(p.to) + by
                if bool(p.real):
                    a.mile1 = mid
                    b.mile0 = mid
                posts.append_array([a, {"from": at, "to": at + by, "hwy": p.hwy, "real": false, "by": p.get("by", false)}, b])
            else: posts.append(_moved(p, at, by))
        k.posts = posts
    else: k.posts = k.posts.map(func(p): return _moved(p, at, by))
    for s in k.states + k.looks + trip.danger: _moved(s, at, by)
    k.miles = float(k.miles) + by
    trip.miles = float(trip.miles) + by
    trip.legs[int(trip.gate.leg)].miles = float(trip.legs[int(trip.gate.leg)].miles) + by

static func _moved(s: Dictionary, at: float, by: float) -> Dictionary:
    if float(s.from) > at: s.from = float(s.from) + by
    if float(s.to) > at: s.to = float(s.to) + by
    return s

# Miles of extra road between two miles of the run: they are not on the map, cost no gas and count for nothing.
func extra(from: float, to: float) -> float:
    if G.is_empty(): return 0.0
    return maxf(0.0, minf(to, float(G.pad1)) - maxf(from, float(G.pad0)))

# The fight is over early: the rest of the extra road goes, from beyond the haze on. Everything laid out further ahead comes nearer by as much.
func cut() -> void:
    var mpm: float = run.ramps.mpm
    var from: float = float(run.prog) * mpm + float(C.road.haze)
    var by := float(G.pad1) * mpm - 30.0 - from
    if by < 200.0: return
    # taken out where the road points the same way at both ends, so the far hills stay put
    var b: RunBend = run.bend
    var best := INF
    var i0 := 0
    var i1 := 0
    for a in range(0, 200, 10):
        for z in range(0, 200, 10):
            var p := int((from + a) / b.GRAIN)
            var q := int((from + by - z) / b.GRAIN)
            if q - p < 20: continue
            var off := absf(b.turn[p] - b.turn[q]) + absf(b.slope[p] - b.slope[q]) * 4.0
            if off < best:
                best = off
                i0 = p
                i1 = q
    if i1 <= i0: return
    from = i0 * b.GRAIN
    by = (i1 - i0) * b.GRAIN
    b.take_out(i0, i1)
    stretch(run.run, from / mpm, -by / mpm)
    G.pad1 = float(G.pad1) - by / mpm
    run.miles = float(run.run.miles)
    var near := func(list: Array, keys: Array, unit: float) -> void:
        for s in list:
            for k in keys:
                if s.has(k) and float(s[k]) * unit > from: s[k] = maxf(from / unit, float(s[k]) - by / unit)
    near.call(run.ramps.list, ["at", "from", "to"], 1.0)
    near.call(run.signs.queue, ["at", "before"], mpm)
    near.call(run.exits.parts, ["from", "to"], mpm)
    var sc: RunScenery = run.scenery
    near.call(sc.sets, ["from", "to"], 1.0)
    sc.spots = sc.spots.slice(0, sc.spot_next) + sc.spots.slice(sc.spot_next).filter(func(s): return float(s.d) < from or float(s.d) > from + by)
    near.call(sc.spots, ["d"], 1.0)
    for list in ["walls", "raised"]:
        sc.land.set(list, sc.land.get(list).filter(func(w): return float(w.to) < from + 20.0 or float(w.from) > from + by))
        near.call(sc.land.get(list), ["from", "to"], 1.0)
    for list in ["rivers", "over"]:
        sc.land.set(list, sc.land.get(list).filter(func(w): return float(w.at) < from or float(w.at) > from + by))
        near.call(sc.land.get(list), ["at"], 1.0)
    sc.land.pads = sc.land.pads.filter(func(w): return float(w.d) < from or float(w.d) > from + by)
    near.call(sc.land.pads, ["d"], 1.0)

# ---------- the run asks
func setup(r: Node) -> void:
    run = r
    mines = RunMines.new()
    add_child(mines)
    mines.setup(r)
    if not run.run.has("gate"): return
    G = run.run.gate
    who = Game.regions.boss(G.region)
    tier = clampi(int(Game.regions.by_id[G.region].tier), 1, 4)
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--tier="): tier = clampi(int(a.trim_prefix("--tier=")), 1, 4)
    state = "ahead"
    dice.randomize()
    dice.seed = randi()
    for x in run.ramps.list:
        if x.kind == "off" and String(x.name) == EXIT: exit = x
    for e in [run.race, run.roadblock]:
        if holds(run.exits.at_part if run.exits.parts.size() > 0 else 0): e.at_miles = -1.0
    if holds(0): run.raiders.plan.clear()

# The stretch between two depots he is on is his alone: no race, roadblock or other raiders.
func holds(part: int) -> bool:
    if G.is_empty(): return false
    var s: Dictionary = Game.stretches(run.run)[part]
    return float(s.from) <= float(G.pad0) and float(s.to) > float(G.pad0)

func the_region() -> String: return Game.regions.called(G.region)
func busy() -> bool: return state in ["fight", "last", "crash"]
func safe() -> bool: return state == "crash"      # nothing hurts the car while he goes down
func tier_of(what: String) -> float: return float(C.tier[what][tier - 1])
func hurts() -> float: return tier_of("hurt")
func crowd() -> float: return float(C.crowd) if state in ["fight", "last"] else (0.0 if state == "crash" else 1.0)
func lane_right() -> float:      # how far over the last exit lets the car go
    if exit.is_empty() or state != "ahead" or run.exits.metre() < float(exit.from) or run.exits.metre() > float(exit.at) + 4.0: return 0.0
    return run.ramps.edges(exit, run.exits.metre()).y - float(Game.CFG.exits.lane_room)

func slow(dt: float) -> float:
    if slow_t <= 0.0: return dt
    slow_t -= dt
    return dt * lerpf(1.0, float(C.crash.slow_to), minf(1.0, slow_t * 4.0))

func camera(room: Vector2) -> Vector2:
    if hauler == null or not state in ["fight", "last"]: return room
    var beside: bool = hauler.tail_z() > -6.0
    return Vector2(clampf((hauler.x - run.car_x) * (0.45 if beside else 0.2), -2.0, 2.0), maxf(room.y, float(C.camera[1] if beside or state == "last" else C.camera[0])))

func brace() -> float: return 1.0 if hauler and hauler.swinging and hauler.tail_z() > -4.0 else 0.0

# The AI driver (you are on the gun): out of mines and off the trailer's path, and otherwise where you can see what there is to shoot.
func danger(lanes: Array) -> void:
    if hauler == null or not state in ["fight", "last"]: return
    for l in mines.lanes(): lanes[l] += 60.0
    for i in range(4):
        var at: float = run.LANES[i]
        if hauler.tail_z() > -5.0 and absf(at - hauler.x) < 2.7: lanes[i] += 90.0
        if strip and strip.visible and absf(at - strip.position.x) < strip.scale.x * 0.5 + 0.9: lanes[i] += 30.0
        lanes[i] += absf(at - line_up()) * 0.8

# Across the road, where the car has a shot: straight behind a part that is left, beside him for the tires, behind the cab for the driver.
func line_up() -> float:
    if hauler == null: return run.car_x
    if state == "last" and run.mode == "gun": return clampf(hauler.chest().x - float(C.driver.gun_off[1]), -run.ROAD_HALF + 0.8, run.ROAD_HALF - 0.8)
    if state == "last": return clampf(hauler.aim_line(), -run.ROAD_HALF + 0.8, run.ROAD_HALF - 0.8)
    if run.mode == "gun": return clampf(hauler.x - float(C.gunner_back), -run.ROAD_HALF + 0.8, run.ROAD_HALF - 0.8)
    var best := INF
    var to := hauler.x
    for k in hauler.spots:
        if not hauler.alive(k): continue
        var tx: float = hauler.spots[k].tg.x
        if String(k).begins_with("Wheel"): tx = hauler.x + (1.7 if String(k).ends_with("R") else -1.7)
        var far := absf(tx - run.car_x) + (3.0 if String(k).begins_with("Wheel") else 0.0)
        if far < best and absf(tx) < run.ROAD_HALF:
            best = far
            to = tx
    return to

func ai_brakes() -> bool:
    if hauler == null: return false
    if state == "last" and swap != "" and hauler.tail_z() > -7.0: return true
    return act == "swing" and int(act_n) >= 1 and hauler.tail_z() > -6.0 and absf(run.car_x - hauler.x) < 6.5

func say(text: String, secs := 1.8) -> void:
    say_t = secs
    run._say(text, secs)

func once(key: String, text: String, secs := 2.6) -> void:
    if told.has(key): return
    told[key] = true
    say(text, secs)

func sparks(p: Vector3) -> void: Fx.sparks(run, run.bend.point(p), run.road_v())

# ---------- every frame, after the raiders
func tick(dt: float, v: float) -> void:
    if state == "": return
    say_t -= dt
    mines.tick(dt, v)
    _roll_on(dt, v)
    match state:
        "ahead": _ahead(dt, v)
        "fight": _fight(dt, v)
        "last": _last(dt, v)
        "crash": _crash(dt, v)
        "won": _behind(dt, v)
        "gone": _behind(dt, v)
    for m in men.duplicate():
        m.tick(dt, v)
        if m.gone: men.erase(m)
    if bar: bar.follow(self)

func metres_to_fight() -> float: return float(G.fight) - run.exits.metre()

func _ahead(dt: float, v: float) -> void:
    if run.over != "": return
    var left := metres_to_fight()
    if left < float(C.road.boards[0]) + 120.0: once("who", "%s HOLDS THE ROAD INTO\n%s" % [String(who.name).to_upper(), the_region().to_upper()], 4.0)
    if not exit.is_empty():
        var to_exit: float = float(exit.from) - run.exits.metre()
        if to_exit < 170.0 and run.exits.metre() < float(exit.at): once("exit", "LAST EXIT · TAKE IT TO TURN BACK\nWITH YOUR LOAD", 4.5)
        if run.exits.metre() >= float(exit.at) and not told.has("passed"):
            told.passed = true
            if run.car_x > run.ROAD_HALF + float(Game.CFG.exits.take_at):
                turn_back("Turned back before %s" % who.name, exit)
                return
    if hauler == null and left < float(C.road.show):
        _arrive(left)
    if hauler:
        # he rolls along slower than the car and lets it come up
        hauler.own = move_toward(hauler.own, maxf(float(C.drive.least), v * 0.45), 6.0 * dt)
        hauler.z += (v - hauler.own) * dt
        hauler.vx = 0.0
        hauler.place(dt)
        if hauler.gap() < 34.0 or left <= 0.0: _begin()

func _arrive(left: float) -> void:
    var tough := tier_of("tough") * lerpf(float(C.with_car[0]), float(C.with_car[1]), Game.upgrade_share())
    hauler = BossHauler.new()
    hauler.z = -left * 0.62
    hauler.own = run.road_v() * 0.5
    hauler.make(self, tough, Color(String(who.paint)))
    lead_left = who.leads.duplicate()
    Sfx.play("boss_horn", 0.02, 0.0, 1.0, Vector3(hauler.x, 2.0, -60.0))

func _begin() -> void:
    state = "fight"
    t = 0.0
    next = float(C.attacks.first)
    mine_next = float(C.attacks.first) + (0.5 if who.leads.has("mines") else 4.0)
    gap_to = float(C.drive.gap[0]) + 2.0
    bar = BossBar.new()
    run.hud.mid.add_child(bar)
    run.hud.mid.move_child(bar, run.hud.race.get_index() + 1)
    bar.setup(self)
    Sfx.play("boss_horn", 0.02, 0.0, 1.0, Vector3(hauler.x, 2.0, hauler.z))
    say("SHOOT OUT THE STRIPED PARTS", 3.0)
    for z in run.zs:
        if not z.has("veh") and z.z < -30.0 and z.st in ["walk", "wait"]: z.st = "dead"

# What both halves of the fight share. Returns false when it is over.
func _going_on(dt: float, v: float) -> bool:
    t += dt
    fight_secs = t
    hauler.touch(dt, v)
    if run.over != "":      # wrecked: he drives on
        _lost()
        return false
    # too far behind him for too long: he is gone
    lost_t = lost_t + dt if hauler.gap() > float(C.let_go.gap) else 0.0
    if lost_t > 0.4: run._say("HE IS GETTING AWAY · CATCH UP OR TURN BACK", 0.3)
    if lost_t > float(C.let_go.secs):
        turn_back("Let %s go" % who.name)
        return false
    if t > float(C.patience[tier - 1]):
        turn_back("%s got away" % who.name)
        return false
    # out of rounds: there is always something on the road
    crumb_t -= dt
    if crumb_t <= 0.0:
        crumb_t = float(C.crumbs.every)
        if float(Game.state.ammo) < float(Game.CFG.ammo_max) * float(C.crumbs.ammo_below): run.pickups._spawn("ammo")
    return true

func _weave(dt: float, speed: float, wide: float) -> void:
    weave_t -= dt
    if weave_t <= 0.0:
        var W: Array = C.drive.weave
        weave_t = dice.randf_range(float(W[0]), float(W[1]))
        hauler.want_x = dice.randf_range(-wide, wide)
        gap_to = dice.randf_range(float(C.drive.gap[0]), float(C.drive.gap[1]))
    hauler.steer_to(hauler.want_x, speed, dt)

# ---------- the fight, first half: eight parts
func _fight(dt: float, v: float) -> void:
    if not _going_on(dt, v): return
    if act != "swing":
        _weave(dt, float(C.drive.lateral), float(C.drive.keep_in))
        hauler.drive_to(hauler.stand_at_gap(gap_to), dt, v)
    if act == "":
        next -= dt
        if next <= 0.0: _choose()
    else:
        act_t += dt
        match act:
            "zombies": _zombies(dt)
            "bikes": _bikes()
            "gunmen": _gunmen()
            "swing": _swing(dt, v)
    _mines(dt)
    hauler.place(dt)
    if hauler.left() == 0: _expose()

func _choose() -> void:
    var can := {}
    if hauler.can("zombies"): can.zombies = 1.0
    if hauler.can("bikes") and run.raiders.cars.size() < int(C.bikes.most): can.bikes = 1.0
    if hauler.can("gunmen") and men.size() < int(C.gunmen.most): can.gunmen = 1.0
    if hauler.can("swing"): can.swing = 1.0
    while not lead_left.is_empty():      # he opens with his own two
        var k: String = lead_left.pop_front()
        if can.has(k):
            _start(k)
            return
    var sum := 0.0
    for k in can:
        if who.leads.has(k): can[k] *= float(C.attacks.lead)
        can[k] /= 1.0 + 0.5 * int(used.get(k, 0)) / maxf(1.0, can[k])      # and comes round to all of them
        sum += can[k]
    var roll := dice.randf() * sum
    for k in can:
        roll -= can[k]
        if roll <= 0.0:
            _start(k)
            return
    _rest()

func _start(k: String) -> void:
    act = k
    act_t = 0.0
    act_n = 0
    act_data = {}
    used[k] = int(used.get(k, 0)) + 1

func _rest() -> void:
    if act == "swing":
        hauler.swinging = false
        hauler.bend_to = 0.0
        hauler.bend_rate = 1.2
        if strip: strip.visible = false
    act = ""
    var E: Array = C.attacks.every
    next = dice.randf_range(float(E[0]), float(E[1])) / tier_of("pace") * (0.8 if hauler.left() <= 4 else 1.0)

func _door(k: String, share: float) -> void:
    EnemyParts.move(hauler.rig, k, share)
    if hauler.spots.has(k):
        if share > 0.3 and hauler.alive(k): hauler.open[k] = true
        else: hauler.open.erase(k)

# The left door swings open and they tumble out: rolling at his speed first, then on their feet and coming at the car.
func _zombies(_dt: float) -> void:
    var Z: Dictionary = C.zombies
    if act_n == 0:
        act_n = 1
        act_data.many = int(round(dice.randi_range(int(Z.many[0]), int(Z.many[1])) * lerpf(1.0, run.threat_n, 0.5)))
        act_data.out = 0
        say("LEFT DOOR · ZOMBIES", 1.6)
        Sfx.play("big_groan", 0.05, 0.0, 0.9, Vector3(hauler.x, 2.0, hauler.tail_z()))
    if not hauler.alive("Trailer_Door_L"):
        _rest()
        return
    var shut := float(Z.open) + float(Z.gap) * int(act_data.many) + float(Z.stay)
    _door("Trailer_Door_L", smoothstep(0.0, float(Z.open), act_t) * (1.0 - smoothstep(shut, shut + 0.6, act_t)))
    while int(act_data.out) < int(act_data.many) and act_t > float(Z.open) + float(Z.gap) * int(act_data.out):
        act_data.out = int(act_data.out) + 1
        var big: bool = int(act_data.out) % 3 == 0 and dice.randf() < float(Z.big) * 2.0
        var from: Vector3 = hauler.rig.part("Spawn_Zombie_%d" % (1 + int(act_data.out) % 2)).global_position
        run._spawn(big, "W", from.x, hauler.tail_z() + 0.4)
        var z: Dictionary = run.zs[-1]
        z.st = "thrown"      # (ours until it has stopped rolling)
        z.own = hauler.own
        z.aside = dice.randf_range(-1.0, 1.0) * float(Z.wide)
        rolling.append(z)
    if act_t > shut + 0.6: _rest()

var rolling: Array = []
func _roll_on(dt: float, v: float) -> void:
    for z in rolling:
        z.own = move_toward(float(z.own), 0.0, float(C.zombies.slow) * dt)
        z.x = clampf(float(z.x) + float(z.aside) * dt, -run.ROAD_HALF + 0.4, run.ROAD_HALF - 0.4)
        z.z += (v - float(z.own)) * dt
        if float(z.own) < 9.0 or float(z.z) > -9.0:
            z.st = "walk"
            z.k = 1.0
    rolling = rolling.filter(func(z): return z.st == "thrown")

# The right door opens, the ramp runs out and drops, and a bike or two come down it.
func _bikes() -> void:
    var B: Dictionary = C.bikes
    if act_n == 0:
        act_n = 1
        say("RAMP DOWN · RAIDER BIKES", 1.8)
    if not hauler.alive("Trailer_Door_R"):
        EnemyParts.move(hauler.rig, "Ramp", 0.0)
        _rest()
        return
    var out := float(B.open)
    var shut := out + float(B.stay)
    _door("Trailer_Door_R", smoothstep(0.0, out * 0.5, act_t) * (1.0 - smoothstep(shut + 0.3, shut + 0.9, act_t)))
    EnemyParts.move(hauler.rig, "Ramp", smoothstep(out * 0.3, out, act_t) * (1.0 - smoothstep(shut, shut + 0.5, act_t)))
    if act_n == 1 and act_t > out * 0.8:
        act_n = 2
        Sfx.play("ramp_drop", 0.04, 0.0, 1.0, Vector3(hauler.x, 0.3, hauler.tail_z()))
        sparks(Vector3(hauler.x + 0.5, 0.2, hauler.tail_z() + 2.2))
    if act_n == 2 and act_t > out:
        act_n = 3
        var n := mini(dice.randi_range(int(B.many[0]), int(B.many[1]) if tier > 3 or hauler.left() < 6 else 1), int(B.most) - run.raiders.cars.size())
        if n > 0:
            var from: Vector3 = hauler.rig.part("Spawn_Bike_Out").global_position
            var kinds := []
            for i in range(n): kinds.append("bike_smg" if dice.randf() < float(B.smg) else "bike")
            var pack: RaiderPack = run.raiders.spawn_pack(n, {"x": from.x, "z": from.z - 1.0, "quiet": true, "kinds": kinds})
            for i in range(pack.bikes.size()):
                pack.bikes[i].own = hauler.own + 1.0
                pack.bikes[i].z = from.z - 1.0 - 2.6 * i
                pack.bikes[i].seen = true
            Sfx.play("bike_rev", 0.05, 0.0, 1.0, from)
            run.raiders.warn.show_side("F", 1.6)
    if act_t > shut + 0.9: _rest()

# The roof hatch lifts and one or two climb out, or stand in a side door.
func _gunmen() -> void:
    var M: Dictionary = C.gunmen
    if act_n == 0:
        act_n = 1
        say("GUNMEN ON THE ROOF", 1.8)
    if not hauler.alive("Release_Hatch"):
        _rest()
        return
    var out := float(M.open)
    _door("Roof_Hatch", smoothstep(0.0, out, act_t) * (1.0 - smoothstep(out + 1.2, out + 1.9, act_t)))
    if act_t > out * 0.4: hauler.open.Release_Hatch = true
    if act_n == 1 and act_t > out * 0.6:
        act_n = 2
        Sfx.play("ram_metal", 0.1, 0.0, 1.3, Vector3(hauler.x, 4.0, hauler.z))
        var places := ["Spawn_Gunman_Roof_2", "Spawn_Gunman_Roof_1"].filter(func(p): return not men.any(func(m): return m.spot == p))
        var n := mini(dice.randi_range(int(M.many[0]), int(M.many[1])), int(M.most) - men.size())
        for i in range(mini(n, places.size())):
            var m := BossGunman.new()
            m.enter(self, places[i], ["foot_a", "foot_b"][(men_down + i) % 2], tier_of("tough") * lerpf(float(C.with_car[0]), float(C.with_car[1]), Game.upgrade_share()))
            m.rest = 0.8 + 0.9 * i
            men.append(m)
    if act_t > out + 1.9:
        hauler.open.erase("Release_Hatch")
        _rest()

# He lines up in the next lane, drops back until his trailer is beside the car, and swings it over. A red strip shows where. Braking lets it pass.
func _swing(dt: float, v: float) -> void:
    var S: Dictionary = C.swing
    var keep := float(C.drive.keep_in)
    if act_n == 0:      # getting into place
        if act_data.is_empty():
            var side := 1.0 if hauler.x > run.car_x else -1.0
            if run.mode == "gun": side = 1.0      # (where you can shoot at him)
            if absf(run.car_x + side * float(S.line)) > keep + 0.8: side = -side
            act_data.side = side
            say("HE IS DROPPING BACK · %s" % ("GUN SIDE" if side > 0.0 else "DRIVER SIDE"), 1.8)
        var to: float = clampf(run.car_x + float(act_data.side) * float(S.line), -keep, keep)
        hauler.steer_to(to, float(C.drive.lateral) * 1.9, dt)
        var clear: bool = absf(hauler.x - run.car_x) > 3.1
        hauler.drive_to(-NOSE_() - float(S.along) - BossHauler.TAIL if clear else hauler.stand_at_gap(8.0), dt, v, 12.0, 11.0)
        if clear and hauler.tail_z() > -NOSE_() - float(S.along) - 1.2:
            act_n = 1
            act_data.at = act_t
            act_data.v = hauler.own
            act_data.side = signf(hauler.x - run.car_x)
            Sfx.play("boss_horn", 0.03, 0.0, 1.15, Vector3(hauler.x, 2.0, hauler.z))
            say("TRAILER SWING · BRAKE", 1.4)
        elif act_t > float(S.line_time): _rest()
        return
    var since: float = act_t - float(act_data.at)
    var over: float = -float(act_data.side)      # the way the tail goes: at the car
    hauler.steer_to(hauler.x, 1.0, dt)
    hauler.own = move_toward(hauler.own, float(act_data.v), 4.0 * dt)      # he holds his speed: a car that brakes is let by
    hauler.z += (v - hauler.own) * dt
    hauler.z = clampf(hauler.z, -60.0, 2.0)
    if act_n == 1:
        _strip(hauler.x + over * 3.3, 3.6, hauler.z - 1.0, hauler.tail_z() + 0.5)
        hauler.bend_to = -over * 0.1
        hauler.bend_rate = 0.4
        if since > float(S.warn):
            act_n = 2
            hauler.swinging = true
            hauler.swung = false
            hauler.bend_to = over * float(S.angle)
            hauler.bend_rate = (float(S.angle) + 0.1) / float(S.out)
            Sfx.play("skid", 0.05, 0.0, 0.7, Vector3(hauler.x, 0.5, hauler.tail_z()))
    elif act_n == 2:
        _strip(hauler.x + over * 3.3, 3.6, hauler.z - 1.0, hauler.tail_z() + 0.5)
        if since > float(S.warn) + float(S.out) + float(S.hold):
            act_n = 3
            hauler.swinging = false
            hauler.bend_to = 0.001
            hauler.bend_rate = float(S.angle) / float(S.back)
            strip.visible = false
    elif since > float(S.warn) + float(S.out) + float(S.hold) + float(S.back): _rest()

static func NOSE_() -> float: return BossHauler.NOSE

func swing_lands(side: float) -> void:      # (called by the hauler when the trailer meets the car)
    var S: Dictionary = C.swing
    var last: bool = state == "last"
    landed.swing = int(landed.get("swing", 0)) + 1
    run._hurt((float(C.last.hit) if last else float(S.hit)) * hurts(), "shove", -side)
    run._hurt_cargo(float(S.cargo), float(S.cargo))
    if run.over != "": return
    run.car_tx = clampf(run.car_x + side * float(S.shove), -run.ROAD_HALF - 0.6, run.ROAD_HALF + 0.6)
    run.speed *= 0.82
    run.feel.shake(0.8)
    Sfx.play("crash", 0.05, 0.0, 1.1)
    sparks(Vector3(run.car_x - side, 1.0, -1.0))
    say("HIT BY THE TRAILER", 1.6)

# Red on the road: middle across, width, and from where to where along.
func _strip(at: float, wide: float, from: float, to: float) -> void:
    if strip == null:
        strip = MeshInstance3D.new()
        strip.mesh = RunBend.strip(1.0, 1.0)
        strip.mesh.subdivide_depth = 7
        strip.material_override = RunBend.paint(RaiderRammer.RED, true, true).duplicate()
        strip.extra_cull_margin = 60.0
        add_child(strip)
    strip.visible = true
    strip.position = Vector3(at, 0.045, (from + to) * 0.5)
    strip.scale = Vector3(wide, 1.0, maxf(0.5, to - from))
    strip.material_override.set_shader_parameter("albedo", Color(RaiderRammer.RED, 0.3 + 0.3 * absf(sin(t * 9.0))))

# Mines, on a clock of their own: the arm comes down, rings show where they will lie, and there they go.
func _mines(dt: float) -> void:
    var M: Dictionary = C.mines
    if not hauler.can("mines"):
        mine_t = -1.0
        return
    if mine_t < 0.0:
        mine_next -= dt * tier_of("pace")
        if mine_next > 0.0 or act == "swing" or hauler.gap() < 5.0: return
        mine_t = 0.0
        used.mines = int(used.get("mines", 0)) + 1
        var left := hauler.left()
        var n: int = M.rows[0 if left >= 6 else (1 if left >= 3 else 2)].pick_random()
        var lanes := [0, 1, 2, 3]
        lanes.sort_custom(func(a, b): return absf(run.LANES[a] - run.car_x) < absf(run.LANES[b] - run.car_x))      # the car's own lane first, then those beside it
        mine_spots = [run.LANES[lanes[0]]]
        var rest := lanes.slice(1, 3)
        rest.shuffle()
        for l in rest.slice(0, n - 1): mine_spots.append(run.LANES[l])
        for x in mine_spots: mines.aim(x, hauler.tail_z() + 7.0, float(M.wind))
        once("mines", "MINES · STAY OUT OF THE RED RINGS", 2.4)
    mine_t += dt
    var k := clampf(mine_t / float(M.wind), 0.0, 1.0)
    EnemyParts.move(hauler.rig, "Mine_Arm", smoothstep(0.35, 1.0, k))
    hauler.open.Mine_Dropper = true
    for r in mines.rings: r.z = hauler.tail_z() + 7.0      # (they ride along until he lets go)
    if k >= 1.0 and mine_spots.size() > 0:
        var from: Vector3 = hauler.rig.part("Spawn_Mine").global_position + Vector3(0, 0.6, 0)
        for x in mine_spots: mines.drop(from, x, hauler.own)
        mine_spots = []
        if hauler.rig.part("Mine_Held"): hauler.rig.part("Mine_Held").visible = false
    if mine_t > float(M.wind) + 0.9:
        mine_t = -1.0
        EnemyParts.move(hauler.rig, "Mine_Arm", 0.0)
        hauler.open.erase("Mine_Dropper")
        if hauler.rig.part("Mine_Held"): hauler.rig.part("Mine_Held").visible = true
        mine_next = dice.randf_range(float(M.every[0]), float(M.every[1])) * (1.0 if who.leads.has("mines") else 1.3)

# A part is gone (the hauler has drawn it): what that ends.
func broke(k: String) -> void:
    order.append(k)
    var d: Dictionary = hauler.spots[k].def
    var over := {"zombies": "NO MORE ZOMBIES", "bikes": "NO MORE BIKES", "gunmen": "NO MORE GUNMEN", "mines": "NO MORE MINES", "swing": "THE TRAILER CANNOT SWING"}
    if hauler.can(String(d.shuts)): say("%s GONE" % d.says, 1.6)
    else: say("%s GONE · %s" % [d.says, over[d.shuts]], 2.4)
    if String(d.shuts) == "swing" and act == "swing" and not hauler.can("swing"): _rest()
    if String(d.shuts) == "mines":
        for r in mines.rings: r.t = r.all
        mine_spots = []
    if float(Game.state.ammo) < float(Game.CFG.ammo_max) * float(C.crumbs.spot): run.pickups._spawn("ammo")

# ---------- second half: the driver
func _expose() -> void:
    _rest()
    state = "last"
    act_t = 0.0
    act_n = 0
    EnemyParts.move(hauler.rig, "Ramp", 0.0)
    for m in men:      # the roof is no place to be now
        m.person_down(m.people[0], "thrown")
    men.clear()
    swap_t = 2.4
    swap = ""
    hauler.bend_to = float(C.last.angle) * (1.0 if hauler.x < 0.0 or run.mode == "gun" else -1.0)      # out over the emptier half of the road
    hauler.bend_rate = 0.7
    say("HIS TRAILER IS FINISHED · THE ARMOR IS COMING OFF", 2.4)
    Sfx.play("boss_horn", 0.03, 0.0, 0.85, Vector3(hauler.x, 2.0, hauler.z))

func _last(dt: float, v: float) -> void:
    if not _going_on(dt, v): return
    var L: Dictionary = C.last
    act_t += dt
    while act_n < 3 and act_t > 0.6 + float(L.armor_gap) * act_n:      # plate by plate
        EnemyParts.knock_off(hauler.rig, ["Armor_Cab_L", "Armor_Cab_R", "Armor_Cab_Front"][act_n], run, v)
        Sfx.play("panel_tear", 0.08, 0.0, 0.8, Vector3(hauler.x, 3.0, hauler.z))
        act_n += 1
        if act_n == 3:
            hauler.expose(float(C.driver.hp) * tier_of("tough") * lerpf(float(C.with_car[0]), float(C.with_car[1]), Game.upgrade_share()))
            say("THE CAB IS OPEN · SHOOT THE DRIVER" if run.mode == "gun" else "GET BEHIND THE CAB · SHOOT THE DRIVER", 3.0)
    var gun: bool = run.mode == "gun"      # with you on the gun he is beside the car, over on that side
    if gun: hauler.steer_to(float(L.gun_x), float(L.lateral), dt)
    else: _weave(dt, float(L.lateral), float(L.weave))
    var side := hauler.trailer_side()
    var stand := float(L.gun_stand if gun else L.stand)
    swap_t -= dt
    match swap:
        "":
            if swap_t <= 0.0 and act_n == 3:
                swap = "warn"
                swap_t = float(L.warn)
                swap_v = v
                Sfx.play("boss_horn", 0.03, 0.0, 1.1, Vector3(hauler.x, 2.0, hauler.z))
                say("THE TRAILER IS COMING OVER · BRAKE", 1.6)
        "warn":
            if not gun: stand += 7.5      # he drops back into you for it
            _strip(hauler.x - side * 3.0, 4.6, hauler.z + 0.5, hauler.tail_z() + 0.5)
            if swap_t <= 0.0:
                swap = "over"
                swap_t = float(L.over)
                used.over = int(used.get("over", 0)) + 1
                hauler.swinging = true
                hauler.swung = false
                hauler.bend_to = -side * float(L.angle)
                hauler.bend_rate = float(L.angle) * 2.0 / float(L.over)
                Sfx.play("skid", 0.05, 0.0, 0.65, Vector3(hauler.x, 0.5, hauler.tail_z()))
        "over":
            if not gun: stand += 7.5
            if swap_t <= 0.0 and absf(hauler.bend - hauler.bend_to) < 0.03:
                swap = ""
                swap_t = dice.randf_range(float(L.stay[0]), float(L.stay[1])) * (1.0 if not gun else float(L.gun_stay[0 if hauler.bend_to > 0.0 else 1]))
                hauler.swinging = false
                strip.visible = false
    # while the trailer is on its way he keeps the speed the car had: one that brakes is let by
    var his := maxf(v, swap_v) if swap != "" else v
    hauler.drive_to(stand, dt, his, -1.0, 1.0 if v < his - 2.0 else -1.0)
    hauler.z = maxf(hauler.z + (v - his) * dt, -60.0)
    hauler.place(dt)

# ---------- how it ends
func driver_dead() -> void:
    if state == "crash": return
    state = "crash"
    end_t = 0.0
    act_n = 0
    slow_t = float(C.crash.slow_for)
    if strip: strip.visible = false
    hauler.swinging = false
    hauler.forget()
    mines.clear()
    for m in men: m.off()
    men.clear()
    for r in run.raiders.cars.duplicate(): r.leave("", false)
    run.raiders.cars = run.raiders.cars.filter(func(r): return not r.gone)
    for z in run.zs:
        if not z.has("veh") and z.st != "dead": run._kill(z, false, "drop")
    act_data = {"away": 1.0 if hauler.x >= run.car_x else -1.0}      # he goes off to the side the car is not on
    run.car_tx = run.LANES[1] if act_data.away > 0.0 else run.LANES[2]
    run.ai_lane = 1 if act_data.away > 0.0 else 2
    hauler.bend_to = float(C.crash.bend) * act_data.away
    hauler.bend_rate = 1.5
    run.feel.shake(0.6)
    Sfx.play("skid", 0.03, 0.0, 0.6, Vector3(hauler.x, 0.5, hauler.z))
    run._say("", 0.1)
    cam0 = run.cam.global_transform
    run.takeover = _cam

func _crash(dt: float, v: float) -> void:
    var K: Dictionary = C.crash
    end_t += dt
    var away: float = act_data.away
    run.car_tx = move_toward(run.car_tx, -away * 3.7, 5.0 * dt)
    if end_t < float(K.camera) - 0.8: run.speed = move_toward(run.speed, float(K.car), 0.9 * dt)      # your driver lifts off to watch
    hauler.vx = move_toward(hauler.vx, away * float(K.aside) * clampf(hauler.own / 18.0, 0.0, 1.0), 16.0 * dt)
    hauler.x += hauler.vx * dt
    if absf(hauler.x) > 12.5: hauler.vx *= 0.8
    hauler.own = move_toward(hauler.own, 0.0, float(K.brakes) * dt)
    hauler.z += (v - hauler.own) * dt
    if act_n == 0:
        hauler.place(dt)
        hauler.rig.rotation.y = lerp_angle(hauler.rig.rotation.y, away * float(K.turn), minf(1.0, dt * 3.5))      # the cab snaps round
    else: _lay_wreck(dt)
    if act_n == 0 and end_t > float(K.boom):
        act_n = 1
        _boom()
    if act_n == 1 and end_t > float(K.pay_at):
        act_n = 2
        _win()
    if act_n == 2 and end_t > float(K.camera):
        run.takeover = Callable()
        state = "won"
        cut()

func _lay_wreck(dt: float) -> void:      # it slides on, the trailer goes over
    var K: Dictionary = C.crash
    var away: float = act_data.away
    hauler.bend = move_toward(hauler.bend, hauler.bend_to, 1.1 * dt)
    hauler.roll = move_toward(hauler.roll, float(K.roll) * away, dt * (0.6 + 2.2 * absf(hauler.roll)) * 1.6)
    hauler.rig.position = Vector3(hauler.x, 0.0, hauler.z)
    if hauler.own > 1.0: hauler.rig.rotation.y = lerp_angle(hauler.rig.rotation.y, away * float(K.turn) * 1.5, minf(1.0, dt * 1.6))
    EnemyParts.bend(hauler.rig, hauler.bend)
    var box := hauler.rig.part("Trailer")
    box.rotation.x = hauler.roll
    box.position.y = 1.25 - 0.1 * absf(sin(hauler.roll))
    for q in hauler.scrape: q.emitting = false
    if hauler.own > 3.0 and fposmod(end_t, 0.09) < dt: sparks(box.global_transform * Vector3(-8.0, -1.0, 1.2 * away))

func _boom() -> void:
    var at: Vector3 = run.bend.point(Vector3(hauler.x, 2.0, hauler.z + 3.0))
    for k in hauler.spots: EnemyParts.weak(hauler.rig, k, "destroyed")
    hauler.rig.set_state("wrecked", run, run.road_v())
    for i in range(4): run.shots.puff(at + Vector3(0, 0.8 * i, 1.5 * i), Vector3.ZERO, 6.0 - i, 13.0, 0.18 + 0.06 * i, Color(1.0, 0.9, 0.65, 0.95), false, true)
    for i in range(40): run.shots.puff(at + Vector3(randf_range(-1.5, 1.5), randf_range(-1, 2), randf_range(-5, 6)), Vector3(randf_range(-9, 9), randf_range(3, 14), randf_range(-8, 8)), randf_range(1.6, 3.2), 3.6, randf_range(0.5, 1.2), Color(1.0, randf_range(0.28, 0.6), 0.08, 0.95), false, true)
    for i in range(16): run.shots.puff(at + Vector3(randf_range(-2, 2), randf_range(0.5, 3.0), randf_range(-5, 6)), Vector3(randf_range(-3, 3), randf_range(4, 9), randf_range(-3, 3)), randf_range(1.6, 2.8), 4.0, randf_range(1.2, 2.2), Color(0.13, 0.12, 0.12, 0.75), false)
    Fx.sparks(run, at, hauler.own, 70)
    run.feel.shake(1.0)
    Sfx.play("mine_blast", 0.03, 0.0, 0.75, Vector3(hauler.x, 1.0, hauler.z))
    Sfx.play("crash", 0.03, 0.0, 0.75, Vector3(hauler.x, 1.0, hauler.z))
    Sfx.soon(0.5, "big_hit", 0.05, 0.0, 0.7, Vector3(hauler.x, 1.0, hauler.z))
    Sfx.soon(0.9, "panel_tear", 0.05, 0.0, 0.7, Vector3(hauler.x, 1.0, hauler.z))

func _win() -> void:
    paid = Game.boss_bounty(G.region) * Game.perk("bounty")
    paid = roundf(paid / 5.0) * 5.0
    Game.state.cash = float(Game.state.cash) + paid
    Game.state.stats["bosses"] = int(Game.state.stats.get("bosses", 0)) + 1
    run.events.push_front("Beat %s: +%s" % [who.name, UI.money(paid)])
    run.events.insert(1, "Every road into %s is open" % the_region())
    Game.open_gate(G.region)
    run._say("%s IS DOWN · +%s\nEVERY ROAD INTO %s IS OPEN" % [String(who.name).to_upper(), UI.money(paid), the_region().to_upper()], 5.0)
    Sfx.play("win")
    if bar: bar.visible = false

# The camera lets go of the car, rises beside it and watches him go over; then it comes back to wherever it was.
func _cam(cam: Camera3D, _k: float) -> void:
    run.takeover = Callable()
    run._camera(1.0)
    run.takeover = _cam
    var home := cam.global_transform
    var home_fov := cam.fov
    var K := float(C.crash.camera)
    var into := smoothstep(0.0, 0.7, end_t)
    var back := smoothstep(K - 0.9, K, end_t)
    var look: Vector3 = run.bend.point(Vector3(hauler.x, 1.8, clampf(hauler.z + 2.0, -60.0, 12.0)))
    var eye := Vector3(run.car_x - float(act_data.away) * 1.5, 5.6, 13.0 + clampf(hauler.z + 10.0, 0.0, 22.0) * 0.6)
    var there := Transform3D(Basis.IDENTITY, eye).looking_at(look, Vector3.UP)
    cam.global_transform = home.interpolate_with(there, into * (1.0 - back))
    cam.fov = lerpf(home_fov, 60.0, into * (1.0 - back))
    run.cams.outside()

# Round with the load still on board. ramp = the last exit, if it was that.
func turn_back(why: String, ramp := {}) -> void:
    state = "gone"
    run.events.push_front(why)
    _lost_him()
    run.over = "turn"
    run.over_t = float(run.R.end_wait.wreck)
    if not ramp.is_empty(): run.ramp_drive.leave(ramp)
    else: run._say("HE IS GONE · TURNING BACK", 3.0)

func _lost() -> void:
    state = "gone"
    _lost_him()
    run.events.push_front(hint())

func _lost_him() -> void:
    if hauler:
        hauler.forget()
        hauler.swinging = false
        hauler.bend_to = 0.0
    for m in men: m.off()
    men.clear()
    mines.clear()
    if strip: strip.visible = false
    if bar: bar.visible = false

# Why it did not work, in a line for the chalkboard.
func hint() -> String:
    var gone: int = hauler.spots.size() - hauler.left()
    var gun := 0.0
    var armor := 0.0
    for s in ["gun", "ammo", "belt", "headgun"]: gun += float(Game.fitted(s)) / (Game.CFG.slots[s].parts.size() - 1) / 4.0
    for s in ["front", "plate", "win", "roof"]: armor += float(Game.fitted(s)) / (Game.CFG.slots[s].parts.size() - 1) / 4.0
    var how := "Try again, steadier on the mines"
    if Game.boss_chance(G.region) < 2: how = "Bring a bigger gun" if gun <= armor else "Bring more armor"
    return "%s won: %d of 8 parts broken. %s" % [who.name, gone, how] if state != "last" else "%s won, with his driver in the open. %s" % [who.name, how]

func _behind(dt: float, v: float) -> void:      # won or gone: what is left of him passes out of the picture
    if hauler == null: return
    if state == "won":
        hauler.own = move_toward(hauler.own, 0.0, float(C.crash.brakes) * dt)
        hauler.z += (v - hauler.own) * dt
        _lay_wreck(dt)
        if hauler.z > 60.0: _drop()
    else:
        hauler.own = move_toward(hauler.own, hauler.top_speed() * 0.85, 10.0 * dt)
        hauler.z += (v - hauler.own) * dt
        hauler.place(dt)
        if hauler.z < -260.0: _drop()

func _drop() -> void:
    for q in hauler.scrape: q.queue_free()
    hauler.rig.queue_free()
    hauler = null

func _exit_tree() -> void:      # (he, his parts and the run's list point at each other)
    for m in men: m.forget()
    if hauler:
        hauler.forget()
        for k in hauler.spots: hauler.spots[k].tg.erase("boss")
        for a in hauler.armor: a.erase("boss")
        hauler.body.erase("boss")
        hauler.driver = {}
        hauler.b = null
        hauler = null
