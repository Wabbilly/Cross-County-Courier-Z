extends RefCounted
# The trip test's checks for Atlantic City (note N62): its two roads both ways, exit by exit and sight by sight, the badges of the three toll roads, what "dir"
# and "secs" on a road do, and what data/world.json may not say. Called from scripts/trip_test.gd; --only=jersey runs just these.

var t: Node          # the trip test
func _init(test: Node) -> void: t = test

# What each drive has to be: the exits in order, the highways with the direction they are signed for, the state line, and the number on the last depot's sign.
const DRIVES := {
    "NYC>ACY": {"exits": ["Elizabeth 13", "Red Bank 109", "Toms River 82", "Long Beach Island 63"], "last": "2", "line": ["NY", "NJ", 3.0],
        "roads": ["NJ Turnpike SOUTH", "Garden State Parkway SOUTH", "AC Expressway EAST"]},
    "ACY>NYC": {"exits": ["Long Beach Island 63", "Toms River 82", "Red Bank 109", "Elizabeth 13"], "last": "16E", "line": ["NJ", "NY", 122.0],
        "roads": ["AC Expressway WEST", "Garden State Parkway NORTH", "NJ Turnpike NORTH"]},
    "PHL>ACY": {"exits": ["Williamstown 38", "Hammonton 28", "Egg Harbor 17"], "last": "2", "line": ["PA", "NJ", 7.0],
        "roads": ["I-76 EAST", "NJ-42 SOUTH", "AC Expressway EAST"]},
    "ACY>PHL": {"exits": ["Egg Harbor 17", "Hammonton 28", "Williamstown 38"], "last": "345", "line": ["NJ", "PA", 53.0],
        "roads": ["AC Expressway WEST", "NJ-42 NORTH", "I-76 WEST"]},
}
const MILES := {"13": 99.4, "109": 110.1, "82": 82.4, "63": 64.1, "38": 38.4, "28": 27.8, "17": 16.8}      # where these exits really stand on their highway
const MAP := preload("res://scripts/map_screen.gd")
const BADGES := {"NJ Turnpike": ["NEW JERSEY", "TURNPIKE"], "Garden State Parkway": ["GARDEN STATE", "PARKWAY"], "AC Expressway": ["AC", "EXPRESSWAY"]}

func run() -> String:
    for check in [drives, sights, weight, wings, clock, badges, jobs, mistakes]:
        var before: Dictionary = Game.state.duplicate(true)
        var why: String = await check.call()
        Game.state = before
        if why != "": return why
    t.main.go("garage")
    await t._frames(3)
    return ""

func _start(way: String) -> Node:
    var ends := way.split(">")
    Game.state.at = ends[0]
    Game.pending_run = Game.route(ends[0], ends[1])
    t.main.go("run")
    await t._frames(2)
    t.main.current.calm = true
    return t.main.current

func _road(a: String, b: String) -> Dictionary:
    for r in Game.roads:
        if (r.a == a and r.b == b) or (r.a == b and r.b == a): return r
    return {}

# Both roads, both ways: every exit announced, signed and with its fork, every highway under its own sign with the right direction, every sight in its place.
func drives() -> String:
    var sights := 0
    var signs := 0
    for way in DRIVES:
        var D: Dictionary = DRIVES[way]
        var run: Node = await _start(way)
        if run.run.legs.size() != 1: return "%s is not one road" % way
        var track: Dictionary = run.track
        var got: Array = track.exits.map(func(e): return "%s %s" % [e.name, e.num])
        if got != D.exits: return "%s passes %s, not %s" % [way, str(got), str(D.exits)]
        if track.lines.size() != 1 or track.lines[0].from != D.line[0] or track.lines[0].to != D.line[1] or absf(float(track.lines[0].at) - float(D.line[2])) > 0.01: return "%s has the wrong state line: %s" % [way, str(track.lines)]
        var all: Array = run.signs.plan(run.run, track)
        signs += all.size()
        for e in track.exits:      # each has its ramp and the signs that belong to it
            for kind in ["exit", "gore"]:
                if not all.any(func(s): return s.kind == kind and s.name == e.name and s.num == e.num): return "%s: no %s sign for exit %s, %s" % [way, kind, e.num, e.name]
            var soon: float = (float(e.at) - 1.0) * run.ramps.mpm - float(Game.CFG.signs.advance[0]) - float(Game.CFG.signs.first_after)      # (an exit right after the start has no room for it)
            if soon > 80.0 and not all.any(func(s): return s.kind == "advance" and s.name == e.name): return "%s: exit %s, %s is not announced" % [way, e.num, e.name]
        var roads := []
        for s in all.filter(func(s): return s.kind == "shield" or (s.kind == "exit" and s.depot)):      # (the last highway may have its sign only over the depot's lane)
            var said := "%s %s" % [s.hwy, s.heading]
            if roads.is_empty() or roads[-1] != said: roads.append(said)
        if roads != D.roads: return "%s is signed %s, not %s" % [way, str(roads), str(D.roads)]
        if not all.any(func(s): return s.kind == "welcome" and s.st == D.line[1]): return "%s: no welcome sign at the state line" % way
        var gantry: Array = all.filter(func(s): return s.kind == "exit" and s.depot)
        if gantry.size() != 1 or gantry[0].num != D.last or "%s %s" % [gantry[0].hwy, gantry[0].heading] != D.roads[-1]: return "%s: the depot's sign reads %s" % [way, str(gantry)]
        if gantry[0].control != "": return "%s: the road past the last depot is signed to %s, and it goes nowhere" % [way, gantry[0].control]
        for e in track.exits:
            if absf(Game.mile_at(track, float(e.at)) - float(MILES[e.num])) > 1.0: return "%s: exit %s stands at the road's mile %.1f, really at %.1f" % [way, e.num, Game.mile_at(track, float(e.at)), float(MILES[e.num])]
        # every sight found room, close to where it belongs, and none stands in a ramp
        var sc: Node = run.scenery
        for m in track.landmarks:
            var d: float = float(m.at) * sc.metres_per_mile
            var off := INF
            for q in sc.land.rivers + sc.spots:
                if q.name == m.name: off = minf(off, absf((float(q.at) if q.has("at") else float(q.d)) - d))
            for q in sc.land.raised:
                if q.name == m.name: off = minf(off, absf((float(q.from) + float(q.to)) / 2.0 - d))
            if off > 360.0: return "%s: %s at mile %d has no room" % [way, m.name, int(m.at)]
            sights += 1
    print("TRIP jersey: both roads to Atlantic City both ways: 14 exits, %d signs, %d sights in their places" % [signs, sights])
    return ""

# The country at the end of both roads, whichever way you drive: the sea and what stands on the beach on the left, the casinos on the right, the highway on legs
# over open water before the city, and a toll plaza over the road that everything goes through.
func sights() -> String:
    var low := INF
    for v in RunScenery.mesh("toll_plaza").surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
        if absf(v.x) < 8.6: low = minf(low, v.y)
    for v in Game.cams():      # the cameras that ride above the car go under its roof
        if float(v.get("y", 0.0)) > low - 0.8: return "the %s camera would go through the roof of the toll plaza (%.1f m)" % [v.name, low]
    if low < 8.0: return "something of the toll plaza hangs %.1f m over the lanes" % low
    for way in DRIVES:
        Game.state.runs = 0      # (a layout in which no set of props begins in the marsh, on three of the four drives)
        var run: Node = await _start(way)
        var sc: Node = run.scenery
        var there := {}
        for m in run.track.landmarks:
            var parts: Array = sc.spots.filter(func(q): return q.name == m.name)
            there[m.kind] = parts.size()
            if not m.kind in ["lighthouse", "pier", "elephant", "boardwalk_casinos"]: continue
            for q in parts:
                if m.kind == "boardwalk_casinos":
                    if float(q.x) < 16.0: return "%s: the %s stands on the beach" % [way, q.shape]
                elif float(q.x) > -16.0: return "%s: %s does not stand on the beach" % [way, m.name]
                elif float(sc.land._at(float(q.d)).sea) < 0.95: return "%s: there is no sea at %s" % [way, m.name]
        for kind in ["toll_plaza", "fire_tower", "lighthouse", "pier", "elephant"]:
            if int(there.get(kind, 0)) != 1: return "%s has %d of %s, not one" % [way, int(there.get(kind, 0)), kind]
        if int(there.boardwalk_casinos) < 8: return "%s: only %d things stand in the street of the casinos" % [way, int(there.boardwalk_casinos)]
        if sc.land.raised.size() != 1 or float(sc.land.raised[0].to) - float(sc.land.raised[0].from) < 130.0: return "%s: the highway does not stand on legs in the marsh: %s" % [way, str(sc.land.raised)]
        for q in sc.spots:      # a raised highway takes the ground away: nothing big may stand in the water there by mistake
            if absf(float(q.x)) > 1.0 and float(q.d) + float(q.long) - 6.0 > float(sc.land.raised[0].from) - 6.0 and float(q.d) - float(q.long) + 6.0 < float(sc.land.raised[0].to) + 6.0 and q.shape != "turbine": return "%s: a %s stands in the water at metre %d" % [way, q.shape, int(q.d)]
        var plaza: Dictionary = sc.spots.filter(func(q): return q.shape == "toll_plaza")[0]
        if absf(float(plaza.size) - 1.0) > 0.01: return "%s: the toll plaza is %.1f times its size, and its roof was measured at 1" % [way, float(plaza.size)]
        for s in run.signs.plan(run.run, run.track):
            if absf(float(s.at) * sc.metres_per_mile - float(plaza.d)) < 9.0: return "%s: a %s sign stands inside the toll plaza" % [way, s.kind]
        for s in run.track.looks:      # short as it is, the marsh has its grass and its islands
            if s.look != "back_bay": continue
            run.prog = (float(s.from) + float(s.to)) / 2.0 - 2.0
            sc.jump()
            for shape in ["wheat_field", "marsh_island"]:
                if not sc.pools.has(shape) or int(sc.pools[shape].top) < 5: return "%s: the marsh has no %s" % [way, shape]
    print("TRIP jersey: both ways the sea is on the left and the casinos on the right, the highway stands on legs over the bay, and the toll plaza leaves %.1f m over the lanes" % low)
    return ""

# How much of the country is drawn at once, all the way down both roads both ways (scripts/trip_test_scenery.gd looks at one stretch of each look).
func weight() -> String:
    var S: Dictionary = Game.CFG.scenery
    var most := [0, 0, ""]
    for way in DRIVES:
        var run: Node = await _start(way)
        for k in range(60):
            run.prog = run.miles * (k + 0.5) / 60.0
            run.scenery.tick(0.0)
            var st: Dictionary = run.scenery.stats()
            if int(st.triangles) > int(most[1]): most[2] = "%s mile %d" % [way, int(run.prog)]
            most = [maxi(int(most[0]), int(st.in_view)), maxi(int(most[1]), int(st.triangles)), most[2]]
            if int(st.triangles) > int(S.most_triangles): return "%d triangles of scenery at once at mile %d of %s; the limit is %d" % [int(st.triangles), int(run.prog), way, int(S.most_triangles)]
            if int(st.in_view) > int(S.most_drawn): return "%d models are in view at once at mile %d of %s; the limit is %d" % [int(st.in_view), int(run.prog), way, int(S.most_drawn)]
            if k % 10 == 9: await t._frames(1)
    print("TRIP jersey: at most %d models and %d triangles of scenery drawn at once on the way to Atlantic City and back (%s)" % most)
    return ""

# What crosses the road in the pines: on about one trip in seven, only there, high over the road, and it does nothing.
func wings() -> String:
    var trips := 0
    for way in ["NYC>ACY", "PHL>ACY", "ACY>NYC", "ACY>PHL"]:
        var trip: Dictionary = Game.route(way.get_slice(">", 0), way.get_slice(">", 1))
        var track: Dictionary = Game.trip_track(trip)
        for n in range(250):
            var at := RunWings.plan(trip, track, n)
            if at < 0.0: continue
            trips += 1
            if Game.CFG.scenery.wings.look != _look_at(track, at): return "something flies at mile %.0f of %s, and there are no pines" % [at, way]
            for m in track.landmarks:
                if m.kind == "toll_plaza" and at < float(m.at) and (float(m.at) - at) * Game.trip_mpm(trip) < 300.0: return "it flies in front of the toll plaza, at mile %.0f of %s" % [at, way]
    if trips < 90 or trips > 200: return "it comes on %d trips of 1000" % trips
    RunWings.always = true
    for r in Game.roads:
        if r.a == "ACY" or r.b == "ACY": continue
        var trip: Dictionary = Game.route(r.a, r.b)
        if RunWings.plan(trip, Game.trip_track(trip), 1) >= 0.0: return "it flies between %s and %s too" % [r.a, r.b]
    var run: Node = await _start("PHL>ACY")
    RunWings.always = false
    var it: RunWings = null
    for c in run.get_children():
        if c is RunWings: it = c
    if it == null or it.visible: return "it is not there, or already seen at the start"
    var was := [run.zs.size(), run.kills, Game.state.health, run.hud.msg.text]
    run.prog = it.mile + 0.01
    var sides := {}
    var frames := 0
    while is_instance_valid(it) and not it.is_queued_for_deletion() and frames < 400:
        it._process(1.0 / 30.0)
        frames += 1
        if not it.visible: continue
        var p: Vector3 = it.position - run.bend.at(it.position.z)
        sides[signf(p.x)] = true
        if absf(p.x) < 14.0 and p.y < 7.0: return "it comes down to %.1f m over the road" % p.y
        if p.z > -30.0: return "it comes as close as %.0f m" % -p.z
    if sides.size() < 2 or frames < 60 or frames > 200: return "it does not cross the road (%d frames, sides %s)" % [frames, str(sides.keys())]
    if was != [run.zs.size(), run.kills, Game.state.health, run.hud.msg.text]: return "it did something to the run"
    print("TRIP jersey: something with wings crosses the road in the pines on %d trips of 1000, on no other road, and does nothing" % trips)
    return ""

func _look_at(track: Dictionary, mile: float) -> String:
    for s in track.looks:
        if mile >= float(s.from) and mile <= float(s.to): return String(s.look)
    return ""

# "secs" on a road: it takes that long, alone and as part of a longer trip; a road without it takes what its miles make.
func clock() -> String:
    for way in DRIVES:
        var run: Node = await _start(way)
        var took: float = run.miles / run.mi_per_sec
        if absf(took - 80.0) > 0.1: return "%s takes %.0f seconds, not 80" % [way, took]
        if absf(Game.stretch_seconds(run.run, 0.0, run.miles) - 80.0) > 0.01: return "the race and the raiders think %s takes %.0f seconds" % [way, Game.stretch_seconds(run.run, 0.0, run.miles)]
        if absf(Game.stretch_seconds(run.run, 0.0, 400.0) - Game.run_seconds(400.0)) > 0.01: return "400 miles take %.0f seconds because the trip begins on %s" % [Game.stretch_seconds(run.run, 0.0, 400.0), way]
    var long: Dictionary = Game.route("NYC", "ACY")
    var more: Dictionary = Game.route("ACY", "PHL")
    long.legs = long.legs + more.legs
    long.stops = long.stops + more.stops.slice(1)
    long.miles = float(long.miles) + float(more.miles)
    long.to = "PHL"
    if absf(Game.trip_seconds(long) - 160.0) > 0.01: return "New York to Philadelphia by way of Atlantic City takes %.0f seconds, not 160" % Game.trip_seconds(long)
    var plain: Dictionary = Game.route("PHL", "NYC")
    if absf(Game.trip_seconds(plain) - Game.run_seconds(float(plain.miles))) > 0.01: return "a road without \"secs\" does not take what its miles make"
    print("TRIP jersey: both drives take 80 seconds, %d together, and Philadelphia to New York still %d" % [int(Game.trip_seconds(long)), int(Game.trip_seconds(plain))])
    return ""

# The badges of the three toll roads: each its own, one draw call, on the shield by the road with a TOLL plate and on the depot's gantry, and on the paper map.
func badges() -> String:
    var run: Node = await _start("NYC>ACY")
    var seen := {}
    for hwy in BADGES:
        var k: SignKit = run.signs.draw({"kind": "shield", "hwy": hwy, "heading": "SOUTH"})
        for words in BADGES[hwy] + ["SOUTH", "TOLL"]:
            if not k.said.has(words): return "the sign of the %s does not say %s: %s" % [hwy, words, str(k.said)]
        if k.said.has("INTERSTATE"): return "the %s is signed as an interstate" % hwy
        var m: Mesh = k.done()
        if m.get_surface_count() != 1: return "the sign of the %s is more than one draw call" % hwy
        var tris: int = m.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3 if m.surface_get_arrays(0)[Mesh.ARRAY_INDEX] != null else m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() / 3
        if tris > 1200: return "the sign of the %s has %d triangles" % [hwy, tris]
        # what makes it its own: the colours it is painted in, by how much of each there is
        var paint := {}
        for c in m.surface_get_arrays(0)[Mesh.ARRAY_COLOR]: paint[c.to_html(false)] = int(paint.get(c.to_html(false), 0)) + 1
        for other in seen:
            if seen[other].keys().all(func(c): return paint.has(c)) and paint.keys().all(func(c): return seen[other].has(c)): return "the %s and the %s have the same badge" % [hwy, other]
        seen[hwy] = paint
        var gantry: SignKit = run.signs.draw({"kind": "exit", "name": "Atlantic City", "num": "2", "depot": true, "open": true, "hwy": hwy, "heading": "EAST", "control": "New York"})
        if not BADGES[hwy].all(func(w): return gantry.said.has(w)): return "the gantry of a depot does not carry the badge of the %s: %s" % [hwy, str(gantry.said)]
        var plate: Array = MAP.plate_of(hwy)
        if plate.size() != 2 or plate[0] != "toll" or String(plate[1]).length() > 3: return "the %s has no plate of its own on the paper map: %s" % [hwy, str(plate)]
    for hwy in [["I-40", "interstate", "40"], ["US-93", "us", "93"], ["FL Turnpike", "toll", "TPK"]]:
        if MAP.plate_of(hwy[0]) != [hwy[1], hwy[2]]: return "%s has the wrong plate on the paper map: %s" % [hwy[0], str(MAP.plate_of(hwy[0]))]
    if run.signs.draw({"kind": "shield", "hwy": "I-76", "heading": "EAST"}).said.has("TOLL") or run.signs.draw({"kind": "shield", "hwy": "NJ-42", "heading": "SOUTH"}).said.has("TOLL"): return "a road without a toll is signed as one"
    if Game.road_called("I-40") != "I-40" or Game.road_called("Garden State Parkway") != "the Garden State Parkway": return "a toll road is not called by its name"
    print("TRIP jersey: the Turnpike, the Parkway and the Expressway have a badge each, by the road, on the gantry and on the paper map")
    return ""

# Jobs from 60 miles up, so Philadelphia and Atlantic City trade, but from 80 where everybody starts; and what only the two casino towns ship (CFG.town_jobs, "ships" in data/world.json).
func jobs() -> String:
    var J: Dictionary = Game.CFG.town_jobs
    var ships: Array = Game.towns.keys().filter(func(id): return Game.towns[id].has("ships"))
    ships.sort()
    if ships != ["ACY", "LAS"]: return "casino loads come from %s" % str(ships)
    # whatever goes on a trailer, from a region or from a town: the trailer shows that load and never somebody else's
    for c in Game.CFG.special_jobs.values() + J.values():
        if c.slot == "trailer" and not Game.CFG.trailers[c.trailer].loads.has(c.name): return "the trailer does not know what %s look like" % c.name
    seed(62)
    # Philadelphia and Atlantic City, both ways
    for way in [["PHL", "ACY"], ["ACY", "PHL"]]:
        Game.state.at = way[0]
        var dist: Dictionary = Game.distances(way[0]).dist
        var got := 0
        for i in range(400):
            var j: Dictionary = Game.make_job(way[0], dist)
            if j.is_empty(): continue
            if float(j.miles) < 60.0: return "a job of %d miles" % int(j.miles)
            if j.dest == way[1]: got += 1
        if got == 0: return "nobody in %s has a load for %s" % [Game.towns[way[0]].name, Game.towns[way[1]].name]
    # in the easy country a neighbour town takes nobody's place on the board: the start has to earn what it did
    for at in ["ABQ", "SAF"]:
        Game.state.at = at
        for i in range(30):
            Game.refresh_board()
            for j in Game.state.board:
                if float(j.miles) < 80.0: return "a new player in %s is offered a job of %d miles" % [Game.towns[at].name, int(j.miles)]
    # one on every board there, beside what the region ships, paid like it; none on any other
    var pays := {}
    for id in Game.towns:
        if not Game.towns[id].depot: continue
        Game.state.at = id
        for i in range(24 if ships.has(id) else 3):
            Game.refresh_board()
            var casino: Array = Game.state.board.filter(func(j): return J.has(String(j.special)))
            if not ships.has(id):
                if not casino.is_empty(): return "%s ships %s" % [Game.towns[id].name, casino[0].name]
                continue
            if casino.size() != 1: return "%d casino loads on a board in %s" % [casino.size(), Game.towns[id].name]
            var j: Dictionary = casino[0]
            var plain: float = Game.job_pay(j.slot, id, j.dest, float(j.miles)) * float(Game.CFG.jobs.special_pay) * (float(Game.CFG.person_bonus) if j.person != "" else 1.0)
            if float(j.pay) < plain * 0.85 - 5.0 or float(j.pay) > plain * 1.2 + 5.0: return "%s from %s pays $%d, a load of a region would pay $%d" % [j.name, Game.towns[id].name, int(j.pay), int(plain)]
            pays[j.name] = true
            var region: int = Game.own_loads(id, "special").size()      # (none if this car has no spot for it: the convertible and a bank guard)
            if Game.state.board.filter(func(q): return String(q.special) != "" and not J.has(String(q.special))).size() != region: return "%s has lost what its region ships" % Game.towns[id].name
    if pays.size() != J.values().filter(func(c): return Spots.of(c) != "").size(): return "of the casino loads only %s ever came" % str(pays.keys())
    # a car that cannot carry one of them gets one of the others
    var car: Dictionary = Game.car()
    var spots: Array = car.spots
    var why := ""
    Game.state.at = "LAS"
    for keep in [["trailer", "trunk"], ["trailer"], []]:      # a car with no seat to spare, one that only tows, and one that carries nothing at all
        car.spots = spots.filter(func(s): return keep.has(s.id))
        for i in range(16):
            Game.refresh_board()
            var casino: Array = Game.state.board.filter(func(j): return J.has(String(j.special)))
            if casino.size() != (0 if keep.is_empty() else 1): why = "%d casino loads for a car that carries %s" % [casino.size(), str(keep)]
            elif not keep.is_empty() and not keep.has(casino[0].slot): why = "%s for a car that carries only %s" % [casino[0].name, str(keep)]
    car.spots = spots
    if why != "": return why
    print("TRIP jersey: jobs from 60 miles up, Philadelphia and Atlantic City trade, from 80 where everybody starts; one casino load on every board in Atlantic City and Las Vegas, whatever the car carries, and none anywhere else")
    return ""

# What data/world.json may not say about a road or a town.
func mistakes() -> String:
    if not Game.world_problems().is_empty(): return "data/world.json: %s" % Game.world_problems()[0]
    var road: Dictionary = _road("PHL", "ACY")
    var keep: Dictionary = road.duplicate(true)
    var missed := []
    var spoils := {"a direction that is none": func(): road.posts[3].dir = "EASTWARD", "a direction that is a number": func(): road.posts[1].dir = 3,
        "a sight on no side": func(): road.landmarks[0].side = "above", "less time than its miles take": func(): road.secs = 20, "more time than any drive may take": func(): road.secs = 2000, "a time in words": func(): road.secs = "80"}
    for what in spoils:
        spoils[what].call()
        if Game.world_problems().is_empty(): missed.append(what)
        for k in keep: road[k] = keep[k].duplicate(true) if keep[k] is Array else keep[k]
    var small: String = Game.towns.keys().filter(func(id): return not Game.towns[id].get("depot", false))[0]
    var plants := [["LAS", ["slots", "roulette"]], [small, ["slots"]]]      # a load nobody knows, and one from a town that is no depot
    for p in plants:
        var town: Dictionary = Game.towns[p[0]]
        var was = town.get("ships")
        town.ships = p[1]
        if Game.world_problems().is_empty(): missed.append("%s ships %s" % [town.name, str(p[1])])
        if was == null: town.erase("ships")
        else: town.ships = was
    if not missed.is_empty(): return "the check of data/world.json lets this through: %s" % str(missed)
    if not Game.world_problems().is_empty(): return "the planted mistakes were not taken out again"
    print("TRIP jersey: %d of %d planted mistakes in the roads and the towns caught" % [spoils.size() + plants.size(), spoils.size() + plants.size()])
    return ""
