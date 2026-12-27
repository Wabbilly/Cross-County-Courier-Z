extends RefCounted
# The trip test's checks for the closed exits (note N25; called from scripts/trip_test.gd, _check_exits; alone: --only=exits). Each returns "" or
# what is wrong.

var t: Node          # the trip test
func _init(test: Node) -> void: t = test

func run() -> String:
    for check in [models, country, signs, steering]:
        var why: String = await check.call()
        if why != "": return why
    return ""

# Every blockade: there, cheap, and clear of the road. It is built in the ramp's own place, so what holds for the model holds at every exit.
func models() -> String:
    var B: Dictionary = Game.CFG.blocks
    var most := 0
    for id in B.set:
        if not RunBlocks.index().has(id): return "there is no model for the blockade %s" % id
        var m: Mesh = RunBlocks.mesh(id)
        if m.get_surface_count() != 1: return "the blockade %s is more than one draw call" % id
        var a: Array = m.surface_get_arrays(0)
        var tris: int = a[Mesh.ARRAY_INDEX].size() / 3
        most = maxi(most, tris)
        if tris > 5000: return "the blockade %s has %d triangles" % [id, tris]
        var wide := Vector2(INF, -INF)
        for v in a[Mesh.ARRAY_VERTEX]:
            if v.x < float(B.near) - 0.01: return "the blockade %s reaches to %.2f m from the middle of the road" % [id, v.x]
            if v.z < -57.1: return "the blockade %s reaches %.1f m up the ramp, where it may climb or drop" % [id, -v.z]
            if v.z < -28.0: wide = Vector2(minf(wide.x, v.x), maxf(wide.y, v.x))
        if wide.x > 10.6 or wide.y < 14.4: return "the blockade %s does not shut the ramp: it goes from %.1f to %.1f m" % [id, wide.x, wide.y]
    for id in RunBlocks.index():
        if not B.set.has(id): return "the blockade %s stands nowhere" % id
    # the car's side at the edge of the road stays short of them, and no ramp climbs or drops yet where they stand
    var C: Dictionary = Game.CFG.ramps
    var up := smoothstep(float(C.rise_after), float(C.rise_by), 57.0) * float(C.rise[1])
    if up > 0.1: return "a ramp has already risen %.2f m where a blockade stands" % up
    print("TRIP exits: %d blockades, %d triangles at most, none nearer than %.1f m to the middle of the road" % [B.set.size(), most, float(B.near)])
    return ""

# Every road, both ways: one blockade at each ramp nobody can use, none at a depot or the last exit before a boss, always the same one at the
# same exit, and never the same twice in a row.
func country() -> String:
    var run: Node = await _start(["LAS", "LAX"])
    var R: RunRamps = run.ramps
    var keep := R.list
    var keep_mpm := R.mpm
    var seen := {}
    var by_kind := {}
    var says := {}
    var shut := 0
    var open := 0
    var bare := 0
    var all := 0
    for road in Game.roads:
        var kinds := []
        for ends in [[road.a, road.b], [road.b, road.a]]:
            var leg := {"to": ends[1], "hwy": road.hwy, "miles": float(road.miles), "road": Game.roads.find(road)}
            var trip := {"stops": ends, "to": ends[1], "miles": float(road.miles), "legs": [leg]}
            var track: Dictionary = Game.trip_track(trip)
            R.mpm = Game.trip_mpm(trip)
            R.list = R.plan(trip, track)
            all += track.exits.size()
            var todo: Array = R.blocks._todo()
            var offs := R.list.filter(func(r): return r.kind == "off")
            if todo.size() != offs.size(): return "%d of %d ways off between %s and %s have a blockade or lamps" % [todo.size(), offs.size(), ends[0], ends[1]]
            bare += track.exits.size() - offs.filter(func(r): return r.has("road")).size()
            var row := []
            for r in offs:
                var p: Dictionary = RunBlocks.mark(r)
                if RunBlocks.open(r):
                    open += 1
                    if not p.is_empty(): return "the depot's exit at %s is marked as closed" % r.name
                    continue
                if p.is_empty(): return "the exit at %s on %s has no blockade" % [r.name, road.hwy]
                shut += 1
                row.append(p.kind)
                by_kind[p.kind] = int(by_kind.get(p.kind, 0)) + 1
                says[p.says] = int(says.get(p.says, 0)) + 1
                var key := "%d:%d" % [int(r.road), int(r.exit)]
                if String(Game.roads[r.road].exits[r.exit].name) != String(r.name): return "the ramp at %s thinks it is another exit" % r.name
                if seen.has(key) and seen[key] != p: return "the exit at %s has another blockade coming the other way" % r.name
                seen[key] = p
                for other in R.list:      # it stands clear of every other ramp
                    if other == r: continue
                    for s in [10.0, 30.0, 50.0]:
                        var e := R.edges(other, float(r.at) + s)
                        if e != Vector2.ZERO and e.y > 9.0 and e.x < 18.0: return "the blockade at %s stands in the ramp at %s" % [r.name, other.name]
            kinds.append(row)
        if Game.CFG.blocks.set.size() > 3:
            for row in kinds:
                for i in range(1, row.size()):
                    if row[i] == row[i - 1]: return "two exits in a row on %s between %s and %s have the blockade %s" % [road.hwy, road.a, road.b, row[i]]
    R.list = keep
    R.mpm = keep_mpm
    if by_kind.size() < Game.CFG.blocks.set.size(): return "%s never stand anywhere" % str(Game.CFG.blocks.set.keys().filter(func(k): return not by_kind.has(k)))
    var before := RunBlocks.picks().duplicate(true)      # picked again from nothing: the same
    RunBlocks.forget()
    if RunBlocks.picks() != before: return "the blockades are not the same when they are picked again"
    # the last exit before a boss is a real way out
    Game.state.stats.miles = 2000.0
    var gates = Game.state.gates
    Game.pending_run = BossBot.stage("heartland")
    t.main.go("run")
    await t._frames(2)
    run = t.main.current
    var last: Array = run.ramps.list.filter(func(r): return r.kind == "off" and String(r.name) == RunBoss.EXIT)
    if last.size() != 1 or not RunBlocks.open(last[0]) or not RunBlocks.mark(last[0]).is_empty(): return "the last exit before the boss does not look open"
    Game.state.gates = gates
    Game.gates_changed()
    print("TRIP exits: %d exits on %d roads, both ways %d: %d blockades, %d open exits with lamps, %d without a ramp. %s. Signs %s" % [RunBlocks.picks().size(), Game.roads.size(), all, shut, open, bare, str(by_kind), str(says)])
    return ""

# The boards: the word is there, the real number and name still are, a depot's signs have none.
func signs() -> String:
    var run: Node = await _start(["FLG", "ABQ", "AMA"])
    var all: Array = run.signs.plan(run.run, run.track)
    var n := 0
    for s in all:
        if not s.kind in ["advance", "exit", "gore"]: continue
        var said: Array = run.signs.draw(s).said
        var board: bool = said.any(func(w): return Game.CFG.blocks.says.has(w))
        if bool(s.open):
            if board: return "the %s sign of the depot at %s says it is closed: %s" % [s.kind, s.name, str(said)]
            continue
        n += 1
        if not said.has(String(s.shut.says)): return "the %s sign at %s has no board: %s" % [s.kind, s.name, str(said)]
        if s.kind != "gore" and (not " ".join(said).contains(String(s.name)) or not said.has("EXIT " + String(s.num))): return "the real name or number is gone from the %s sign at %s: %s" % [s.kind, s.name, str(said)]
    if n < 9: return "only %d signs of closed exits between Flagstaff and Amarillo" % n
    for style in Game.CFG.blocks.sign:      # what was done to it never makes it heavy
        var k: SignKit = run.signs.draw({"kind": "exit", "name": "Truth or Consequences", "num": "79A", "depot": false, "shut": {"says": "INFECTED", "sign": style, "salt": 3}})
        var mesh := k.done()
        var tris: int = mesh.surface_get_array_len(0) / 3 if mesh.surface_get_array_index_len(0) == 0 else mesh.surface_get_array_index_len(0) / 3
        if mesh.get_surface_count() != 1 or tris > 2600: return "a %s sign has %d triangles" % [style, tris]
    print("TRIP exits: %d signs of closed exits say so and keep their number and name; the depots' are clean" % n)
    return ""

# Hard over at a closed exit: the car stays on the highway, loses no health and drives on.
func steering() -> String:
    var run: Node = await _start(["FLG", "ABQ"])
    var r: Dictionary = run.ramps.list.filter(func(x): return x.kind == "off" and not RunBlocks.open(x))[0]
    run.zs.clear()
    run.raiders.plan.clear()
    run.hazards.clear()
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.speed = Game.top_speed()
    run.prog = (float(r.from) - 20.0) / run.ramps.mpm
    for q in [run.scenery, run.signs, run.ramps, run.exits]: q.jump()
    var health: float = Game.state.health
    var far := 0.0
    var slowest := INF
    var guard := 0
    if not run.ramps.blocks.standing.any(func(s): return s[0] == r): return "no blockade stands at %s" % r.name
    while run.prog * run.ramps.mpm < float(r.at) + 90.0:
        run.car_tx = minf(run.car_tx + 1.0, run.exits.right())      # a thumb held hard to the right
        await t.get_tree().process_frame
        far = maxf(far, run.car_x)
        slowest = minf(slowest, run.speed)
        guard += 1
        if guard > 900: return "the car got stuck at a closed exit"
    if run.over != "" or not run.exits.taken.is_empty(): return "steering at a closed exit ended the run (%s)" % run.over
    if far + 1.0 > float(Game.CFG.blocks.near): return "the car gets to %.1f m, into the blockade" % far
    if float(Game.state.health) < health: return "steering at a closed exit cost %.0f health" % (health - float(Game.state.health))
    # a raider beside the car squeezes past too
    run.prog = float(r.at) / run.ramps.mpm
    for q in [run.scenery, run.signs, run.ramps, run.exits]: q.jump()
    if run.ramps.blocks.room(float(r.at) + 20.0, 1.0) > float(Game.CFG.blocks.near) or run.ramps.blocks.room(float(r.at) + 200.0, 1.0) != INF: return "nothing keeps raiders out of a blockade"
    t.main.go("garage")
    await t._frames(3)
    print("TRIP exits: hard over at %s the car gets to %.1f m, keeps all its health and %d%% of its speed, and drives on" % [r.name, far, int(100.0 * slowest / Game.top_speed())])
    return ""

func _start(stops: Array) -> Node: return await load("res://scripts/trip_test_roads.gd").new(t)._start(stops)
