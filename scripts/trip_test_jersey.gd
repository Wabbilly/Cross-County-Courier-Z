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
    for check in [drives, clock, badges, mistakes]:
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

# "secs" on a road: it takes that long, alone and as part of a longer trip; a road without it takes what its miles make.
func clock() -> String:
    for way in DRIVES:
        var run: Node = await _start(way)
        var took: float = run.miles / run.mi_per_sec
        if absf(took - 80.0) > 0.1: return "%s takes %.0f seconds, not 80" % [way, took]
        if absf(Game.stretch_seconds(run.run, 0.0, run.miles) - 80.0) > 0.01: return "the race and the raiders think %s takes %.0f seconds" % [way, Game.stretch_seconds(run.run, 0.0, run.miles)]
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

# What data/world.json may not say about a road or a town.
func mistakes() -> String:
    if not Game.world_problems().is_empty(): return "data/world.json: %s" % Game.world_problems()[0]
    var road: Dictionary = _road("PHL", "ACY")
    var keep: Dictionary = road.duplicate(true)
    var missed := []
    var spoils := {"a direction that is none": func(): road.posts[3].dir = "EASTWARD", "a direction that is a number": func(): road.posts[1].dir = 3,
        "less time than its miles take": func(): road.secs = 20, "more time than any drive may take": func(): road.secs = 2000, "a time in words": func(): road.secs = "80"}
    for what in spoils:
        spoils[what].call()
        if Game.world_problems().is_empty(): missed.append(what)
        for k in keep: road[k] = keep[k].duplicate(true) if keep[k] is Array else keep[k]
    if not missed.is_empty(): return "the check of data/world.json lets this through: %s" % str(missed)
    if not Game.world_problems().is_empty(): return "the planted mistakes were not taken out again"
    print("TRIP jersey: %d of %d planted mistakes in the roads caught" % [spoils.size(), spoils.size()])
    return ""
