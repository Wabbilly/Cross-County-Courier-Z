class_name RunPacks
extends Node3D
# Road event: a pack of zombies right across the road (note N57), 26 of them for the smallest launcher and up to 90 for the largest. It is what the rockets are for, so it
# only comes for who has a launcher, and not before there is a shot for it. One lane of the four holds fewer: that is the way through without one.
#
# What a phone can take (Billy, Dec 27: as large as an iPhone can handle). Measured on its test rides and in tools/playtest/rockets.tscn:
# - Draw calls are what runs short on an iPhone in Low Power Mode, and a pack needs none of its own: the whole crowd is a handful of meshes drawn many times over
#   (scripts/zombie_crowd.gd). Far off each zombie is 180 triangles, and its shadow too, so ninety of them are less than ten used to be up close.
# - They are put on the road a few a frame, far ahead, and nobody else comes while a pack is out: so there is never more on the road than CFG.packs.room.
# - When one goes up, five of them are limp bodies with physics and all the others play recorded falls.
# - A phone that has fallen back to a coarser picture (scripts/quality.gd) gets a smaller pack.
# It rolls its own dice, so whether there is a pack never changes how the rest of a run rolls. Numbers: CFG.packs (scripts/rockets_cfg.gd).

var run: Node
var C: Dictionary = Game.CFG.packs
var rng := RandomNumberGenerator.new()
var state := "idle"            # idle -> out -> idle (one at most between two depots)
var at_miles := -1.0
var todo: Array = []           # who is still to be put on the road, the furthest first: [big, x, how far behind the front, facing away]
var who: Array = []            # the pack
var front := 0.0               # where its front is, metres from the car (negative = ahead)
var thin := 0                  # the lane with fewer
var had := 0                   # rockets' tally when it came, to know how many of it they took
var met := {"packs": 0, "zombies": 0, "blown": 0}      # this run (tests and the playtest tools)

func setup(r: Node) -> void:
    run = r
    rng.seed = hash("pack %s>%s#%d" % [run.run.stops[0], run.run.to, int(Game.state.runs)])
    var first: Dictionary = Game.stretches(run.run)[0]
    roll(float(first.from), float(first.to))

# Is there one on the stretch between two depots? Rolled again for every stretch (scripts/run_exits.gd): the longer it is, the likelier.
func roll(from: float, to: float) -> void:
    if busy(): return
    state = "idle"
    at_miles = -1.0
    if not bool(C.on) or not run.rockets.has() or run.guide != null and run.guide.on: return
    if rng.randf() < minf(float(C.most), (to - from) * run.scenery.metres_per_mile / float(C.every)):
        at_miles = from + (to - from) * rng.randf_range(float(C.at[0]), float(C.at[1]))

# For the road director (scripts/run_director.gd): the mile it is due (-1 = none), the seconds of road it needs, and moving it.
func due() -> float: return at_miles if state == "idle" and run.rockets.shots() > 0 else -1.0
func needs() -> float: return float(C.needs)
func bring() -> void: at_miles = run.prog
func put_off(mile: float) -> void: at_miles = mile

func busy() -> bool: return state == "out"

# While a pack is ahead nobody else comes: it is instead of them, not on top.
func crowd() -> float: return 0.0 if busy() else 1.0

func _free() -> bool:
    if run.race.busy() or run.roadblock.active() or run.raiders.busy() or run.boss.busy() or run.hazards.in_way() or run.guide.on: return false
    if run.rockets.shots() <= 0: return false      # (it waits for the next crate)
    return run.exits.road_left() > run.mi_per_sec * needs()      # never right on top of the depot

func tick(dt: float, v: float) -> void:
    if state == "idle":
        if at_miles < 0.0 or run.prog < at_miles or run.over != "" or run.calm or not _free(): return
        if bool(C.sight) and not run.hazards.in_sight(run.prog * run.scenery.metres_per_mile + float(C.from)):      # behind a crest: a little further on, then
            at_miles = run.prog + 25.0 / run.scenery.metres_per_mile
            return
        form()
        return
    front += v * dt
    for i in range(mini(int(C.a_frame), todo.size())):
        var q: Array = todo.pop_back()
        run._spawn(q[0], "W", q[1], front - q[2])
        var z: Dictionary = run.zs[-1]
        if q[3] != 0.0: z.away = q[3]
        who.append(z)
    if not todo.is_empty() or who.any(func(z): return z.st in ["wait", "walk"] and z.z < 3.0): return
    met.blown += run.rockets.log.killed - had
    state = "idle"
    at_miles = -1.0
    who = []

# A pack right now, its front so many metres ahead. n = how many (0 = by the launcher that is fitted).
func form(ahead := 0.0, n := 0) -> void:
    var t := Game.fitted("rocket")
    var share := float(C.phone[clampi(Quality.level, 0, C.phone.size() - 1)])
    var many := n if n > 0 else roundi(float(C.size[t]) * share)
    many = clampi(many, 0, maxi(0, int(C.room) - run.zs.size()))
    var bigs := mini(roundi(float(C.big[t]) * many / maxf(1.0, float(C.size[t]))), many)
    state = "out"
    front = -(ahead if ahead > 0.0 else float(C.from))
    had = run.rockets.log.killed
    met.packs += 1
    met.zombies += many
    who = []
    var others := range(4)
    others.erase(run._nearest_lane(run.car_x))      # (the way through is never the lane you are in already)
    thin = others[rng.randi() % others.size()]
    # rows from edge to edge, each a little out of line, and fewer of them in the thin lane
    var gap := 1.0 / sqrt(float(C.dense))
    var wide := float(C.wide)
    var each := int(wide * 2.0 / gap)
    var places := []
    var row := 0
    while places.size() < many:
        var line := []
        for c in range(each):
            var x := -wide + (c + 0.5) * wide * 2.0 / each + rng.randf_range(-0.42, 0.42) * gap
            if absf(x - float(run.LANES[thin])) < 1.85 and rng.randf() > float(C.thin): continue
            line.append([clampf(x, -wide, wide), row * gap + rng.randf_range(-0.42, 0.42) * gap])
        while places.size() + line.size() > many: line.remove_at(rng.randi() % line.size())      # (the last row has gaps, not a missing half)
        places.append_array(line)
        row += 1
    var big := {}      # the big ones: not in the front row, and not in the way through
    for k in range(200):
        if big.size() >= bigs: break
        var i := rng.randi() % many
        if places[i][1] > gap * 0.8 and absf(places[i][0] - float(run.LANES[thin])) > 2.6: big[i] = true
    todo = range(many).map(func(i): return [big.has(i), places[i][0], places[i][1], rng.randf_range(1.2, 5.0) if rng.randf() < 0.45 else 0.0])
    todo.sort_custom(func(a, b): return a[2] < b[2])      # (the last is taken first: they fill in from the back)
    run._say("ZOMBIE PACK AHEAD", 2.6)
    Sfx.play("big_groan", 0.05, 0.0, 0.8)
    Sfx.soon(0.35, "groan", 0.1, 0.0, 0.85)
