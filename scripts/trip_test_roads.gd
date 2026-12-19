extends RefCounted
# The trip test's checks for the road network, the signs and the ramps (called from scripts/trip_test.gd, _check_road). Each returns "" or what is wrong.

var t: Node          # the trip test
func _init(test: Node) -> void: t = test

func run() -> String:
    for check in [network, numbers, signs, ramps]:
        var why: String = await check.call()
        if why != "": return why
    return ""

# The roads added on Dec 18 (note N13) do what they were added for, and world.json keeps the layout that lets two chats change it.
func network() -> String:
    var via := {"LAX:LAS": 270.0, "DFW:HOU": 240.0, "CMH:CLE": 140.0, "PIT:CLE": 130.0, "CHA:BNA": 130.0, "BHM:MEM": 240.0, "SFO:LAX": 380.0, "IND:DTW": 315.0, "PIT:CRW": 220.0, "FLG:LAS": 260.0}
    for k in via:
        var ends: PackedStringArray = k.split(":")
        var got: Dictionary = Game.route(ends[0], ends[1])
        if absf(float(got.miles) - float(via[k])) > 12.0:
            return "%s to %s is %d miles by road, not about %d" % [Game.towns[ends[0]].name, Game.towns[ends[1]].name, int(got.miles), int(via[k])]
    var tow: float = float(Game.CFG.slots.tank.parts[0].gallons) * float(Game.CFG.mpg) / float(Game.CFG.trailer_burn)
    for id in ["LAS", "LAX", "SAN"]:
        if Game.hops("FLG", id, tow).is_empty():
            return "%s cannot be reached from Flagstaff with a trailer on the stock tank" % Game.towns[id].name
    if Game.heading("KNG", "LAS", "US-93") != "NORTH":
        return "US-93 does not run north from Kingman"
    var text := FileAccess.get_file_as_string("res://data/world.json")
    if text.count("\n{\"a\":") != Game.roads.size():
        return "data/world.json is not written one road per line (python3 tools/world/format.py)"
    # no trip is laid out without hills (it happened when the first rise came out too steep)
    var main: Node = t.main
    Game.state.at = "FLG"
    var keep: int = int(Game.state.runs)
    for n in range(6, 10):
        Game.state.runs = n
        Game.pending_run = Game.route("FLG", "ABQ")
        main.go("run")
        await t._frames(2)
        var steep := 0.0
        for v in main.current.bend.slope: steep = maxf(steep, absf(v))
        if steep < 0.01:
            return "run number %d from Flagstaff to Albuquerque has no hills" % n
    Game.state.runs = keep
    main.go("garage")
    await t._frames(3)
    print("TRIP network: Los Angeles to Las Vegas 270 mi, Flagstaff to Las Vegas 260, which puts Las Vegas, Los Angeles and San Diego in reach of a stock tank with a trailer; every road's miles fit the map")
    return ""

# Exit numbers and real miles: what is in world.json reaches a trip, from both ends, and the check catches what is wrong.
func numbers() -> String:
    var a: Dictionary = Game.trip_track(Game.route("FLG", "GAL"))
    var b: Dictionary = Game.trip_track(Game.route("GAL", "FLG"))
    if a.exits.size() < 2 or a.exits[0].name != "Winslow" or a.exits[0].num != "253" or b.exits[-1].num != "253":
        return "Winslow is not exit 253 on the trip from Flagstaff: %s" % str(a.exits)
    var line: float = a.lines[0].at
    if absf(Game.mile_at(a, 0.1) - 198.0) > 2.0 or absf(Game.mile_at(a, line - 0.1) - 360.0) > 2.0 or Game.mile_at(a, line + 0.5) > 3.0:
        return "I-40 east of Flagstaff does not count 198 to 360 and then from 0 in New Mexico (%.1f, %.1f, %.1f)" % [Game.mile_at(a, 0.1), Game.mile_at(a, line - 0.1), Game.mile_at(a, line + 0.5)]
    for x in [5.0, 60.0, 180.0]:
        if absf(Game.mile_at(a, x) - Game.mile_at(b, 190.0 - x)) > 0.01: return "the real miles are not the same from both ends"
    if Game.sign_heading(a, 5.0, "") != "EAST" or Game.sign_heading(b, 5.0, "") != "WEST": return "I-40 is not signed EAST one way and WEST the other"
    if Game.sign_heading(Game.trip_track(Game.route("ORL", "JAX")), 5.0, "WEST") != "EAST": return "I-4 from Orlando to Daytona Beach is not signed EAST"
    if a.towns[0].control != "Albuquerque" or b.towns[0].control != "Flagstaff": return "the control cities are wrong: %s" % str(a.towns)
    # the exit numbers and the miles come from different places: where a state numbers its exits by miles they have to agree
    var agree := 0
    var all := 0
    for r in Game.roads:
        var t2: Dictionary = Game.trip_track({"stops": [r.a, r.b], "to": r.b, "miles": float(r.miles), "legs": [{"to": r.b, "hwy": r.hwy, "miles": float(r.miles), "road": Game.roads.find(r)}]})
        for e in t2.exits:
            if String(e.num) == "" or Game.mile_at(t2, float(e.at)) < 0.0: continue
            all += 1
            if absf(Game.mile_at(t2, float(e.at)) - float(String(e.num).to_int())) <= 5.0: agree += 1
    if all < 480 or float(agree) / all < 0.95: return "only %d of %d exit numbers agree with the mile markers" % [agree, all]
    # the check catches mistakes
    var road: Dictionary = Game.roads[Game.route("FLG", "GAL").legs[0].road]
    var keep: Dictionary = road.duplicate(true)
    var caught := 0
    for spoil in [func(): road.exits[0].num = 253, func(): road.exits[0].num = " ", func(): road.posts[0].to = 100.0, func(): road.posts[1].from = 60.0, func(): road.posts.remove_at(1),
            func(): road.landmarks = [{"at": 500, "name": "x", "kind": "y", "side": "left"}], func(): road.control = ["Flagstaff"], func(): road.miles = 260]:
        spoil.call()
        if not Game.world_problems().is_empty(): caught += 1
        for k in keep: road[k] = keep[k].duplicate(true) if keep[k] is Array else keep[k]
    if caught != 8 or not Game.world_problems().is_empty(): return "world_problems() caught %d of 8 mistakes" % caught
    # a landmark is read from both ends, on the other side
    road.landmarks = [{"at": 40, "name": "Meteor crater", "kind": "crater", "side": "right"}]
    var m1: Dictionary = Game.trip_track(Game.route("FLG", "GAL")).landmarks[0]
    var m2: Dictionary = Game.trip_track(Game.route("GAL", "FLG")).landmarks[0]
    road.landmarks = keep.landmarks
    if m1.side != "right" or m2.side != "left" or absf(float(m1.at) + float(m2.at) - 190.0) > 0.01: return "a landmark is not read from both ends"
    print("TRIP numbers: %d of %d exit numbers agree with the real miles, which start again at state lines; 8 of 8 planted mistakes caught" % [agree, all])
    return ""

# The signs of a trip that passes a depot and ends at another: every depot has its whole sequence, and what is on the signs is real.
func signs() -> String:
    var run: Node = await _start(["FLG", "ABQ", "AMA"])
    var C: Dictionary = Game.CFG.signs
    var mpm: float = run.ramps.mpm
    var all: Array = run.signs.plan(run.run, run.track)
    for town in [["ABQ", "Albuquerque", "159A", "Amarillo"], ["AMA", "Amarillo", "70", "Oklahoma City"]]:
        var r: Dictionary = {}
        for x in run.ramps.list:
            if x.kind == "off" and x.town == town[0]: r = x
        if r.is_empty() or not r.depot: return "there is no way off at the depot in %s" % town[1]
        var got := all.filter(func(s): return String(s.get("town", "")) == town[0])
        var kinds := got.map(func(s): return s.kind)
        if kinds != ["advance", "advance", "exit", "gore"]: return "the signs for the depot in %s are %s, not 1 mile, 1/2 mile, the exit and the fork" % [town[1], str(kinds)]
        if got[0].says != "1 MILE" or got[1].says != "1/2 MILE": return "a depot is not announced at 1 mile and then at 1/2 mile"
        if got.any(func(s): return s.num != town[2]): return "%s is not signed as exit %s" % [town[1], town[2]]
        if float(got[2].at) * mpm > float(r.at) - float(r.lane) or float(got[3].at) * mpm < float(r.at): return "the exit sign in %s is not at its lane, or the EXIT sign is not in the fork" % town[1]
        if String(got[2].hwy) != "I-40" or got[2].heading != "EAST" or got[2].control != town[3]: return "the road past %s is not signed I-40 EAST to %s" % [town[1], town[3]]
        var said: Array = run.signs.draw(got[2]).said
        for words in ["EXIT " + town[2], "DEPOT", "EXIT", "ONLY", town[1], "EAST", "40"]:
            if not said.has(words): return "the gantry in %s does not say %s: %s" % [town[1], words, str(said)]
    # real miles on the markers, counting up going east and starting again at each state line
    var marks := all.filter(func(s): return s.kind == "marker")
    if marks.size() < 20: return "only %d mile markers between Flagstaff and Amarillo" % marks.size()
    for s in marks:
        if absf(Game.mile_at(run.track, s.at) - float(s.miles)) > 1.0 or int(s.miles) % int(C.marker_every) != 0: return "the mile marker at %.1f says %d, the road's mile there is %.1f" % [s.at, s.miles, Game.mile_at(run.track, s.at)]
    if int(marks[0].miles) < 200 or not marks.any(func(s): return int(s.miles) < 20): return "the mile markers do not show the highway's own miles"
    # room to read: nothing but the small sign in a fork stands close to another, and no post stands in a ramp
    for i in range(1, all.size()):
        if all[i].kind == "gore" or all[i - 1].kind == "gore": continue
        if (float(all[i].at) - float(all[i - 1].at)) * mpm < float(C.min_gap) * 0.49: return "a %s sign stands %.0f m after a %s sign" % [all[i].kind, (float(all[i].at) - float(all[i - 1].at)) * mpm, all[i - 1].kind]
    for s in all:
        if not (s.kind in ["exit", "gore", "mileage"]) and run.ramps.takes(float(s.at) * mpm, float(C.side_x), 1.0): return "a %s sign stands in a ramp" % s.kind
    # each kind of shield carries its own number, and no sign has a word nobody should use
    for hwy in [["I-40", "40"], ["I-269", "269"], ["US-93", "93"], ["SR-89", "89"], ["FL Turnpike", "TURNPIKE"]]:
        var said: Array = run.signs.draw({"kind": "shield", "hwy": hwy[0], "heading": "NORTH"}).said
        if not said.has(hwy[1]) or said.has("INTERSTATE"): return "the shield of %s says %s" % [hwy[0], str(said)]
    # one draw call each
    run.prog = float(all.filter(func(s): return s.kind == "exit")[0].at) - 5.0
    run.signs.jump()
    run.ramps.jump()
    await t._frames(2)
    if run.signs.standing.is_empty(): return "no signs stand at an exit"
    for g in run.signs.standing:
        if g.mesh.get_surface_count() != 1 or g.get_child_count() > 0: return "a road sign is more than one draw call"
    for s in run.ramps.standing:
        if s[1].mesh.get_surface_count() != 1: return "a ramp is more than one draw call"
    # a town without a depot has its name over the road, with the next highway where the trip changes there
    run = await _start(["FLG", "LAX"])
    var guides: Array = run.signs.plan(run.run, run.track).filter(func(s): return s.kind == "guide")
    var bar := guides.filter(func(s): return s.name == "Barstow")
    if bar.is_empty() or bar[0].hwy != "I-40" or bar[0].heading != "WEST" or bar[0].then.get("hwy", "") != "I-15" or bar[0].then.get("heading", "") != "SOUTH": return "Barstow is not signed I-40 WEST with I-15 SOUTH next: %s" % str(bar)
    print("TRIP signs: both depots from Flagstaff to Amarillo have 1 mile, 1/2 mile, exit and fork; %d real mile markers; %d signs, none crowded, one draw call each" % [marks.size(), all.size()])
    return ""

# The ramps: their lane, edges and height for anything that drives on them, the way on as the mirror of the way off, and never two in one place.
func ramps() -> String:
    var run: Node = await _start(["LAS", "LAX"])
    var R: Node = run.ramps
    var C: Dictionary = Game.CFG.ramps
    var kinds := {"up": 0, "down": 0, "on": 0}
    for r in R.list:
        var who := "the %s-ramp at %s" % [r.kind, r.name]
        if r.rise > 0.0: kinds.up += 1
        if r.rise < 0.0: kinds.down += 1
        if r.kind == "on": kinds.on += 1
        if R.edges(r, float(r.from) - 1.0) != Vector2.ZERO or R.edges(r, float(r.to) + 1.0) != Vector2.ZERO: return "%s has edges where it is not" % who
        if R.opens(r) >= R.ends(r) or R.gone(r) < R.opens(r) or R.gone(r) > R.ends(r): return "%s does not open before it ends" % who
        var at := float(r.at)
        var full: Vector2 = R.edges(r, at - float(r.lane) * 0.5 if r.kind == "off" else at + float(r.lane) * 0.5)
        if absf(full.x - R.ROAD_HALF) > 0.2 or absf(full.y - full.x - float(C.width)) > 0.01: return "%s has no full lane beside the road: %s" % [who, str(full)]
        if R.height(r, at) != 0.0: return "%s is not level where it meets the road" % who
        var last := Vector2.ZERO
        var h := 0.0
        var most := 0.0
        for m in range(int(ceil(float(r.from))), int(float(r.to))):      # no steps in it
            var e: Vector2 = R.edges(r, m)
            var now: float = R.height(r, m)
            most = maxf(most, absf(now))
            if last != Vector2.ZERO and (absf(e.x - last.x) > 0.75 or absf(e.y - last.y) > 0.85 or absf(now - h) > 0.6): return "%s jumps at metre %d" % [who, m]
            if e.y < e.x: return "%s is inside out at metre %d" % [who, m]
            if not R.takes(m, (e.x + e.y) / 2.0): return "things may stand on %s" % who
            last = e
            h = now
        if absf(most - absf(float(r.rise))) > 0.6: return "%s rises %.1f m, not %.1f" % [who, most, float(r.rise)]
        var far: Vector2 = R.edges(r, R.gone(r))
        if far.x < 40.0: return "%s does not get away from the road: %.0f m" % [who, far.x]
        var spot: Transform3D = R.place(r, R.gone(r), 0.5)
        if absf(spot.origin.x - (far.x + far.y) / 2.0) > 0.01 or absf(spot.origin.z + R.gone(r)) > 0.01: return "place() does not stand a car in the middle of %s" % who
        if (spot.basis * Vector3.FORWARD).x * (1.0 if r.kind == "off" else -1.0) < 0.3: return "a car on %s faces the wrong way" % who
        if float(r.rise) < 0.0:
            var deep := at + float(C.rise_by) * (1.0 if r.kind == "off" else -1.0)
            var e: Vector2 = R.edges(r, deep)
            var hole: Vector2 = R.cut(deep - 5.0, deep + 5.0)
            if hole.x > e.x or hole.y < e.y: return "the land does not open for %s" % who
    if kinds.up == 0 or kinds.down == 0 or kinds.on < 2: return "Las Vegas to Los Angeles has no ramp up, none down or no ways on: %s" % str(kinds)
    var off: Dictionary = R._ramp("off", 1000.0, false, {"rise": 5.0})
    var on: Dictionary = R._ramp("on", 1000.0, false, {"rise": 5.0})
    for s in [10.0, 80.0, 160.0, 220.0]:
        if R.edges(off, 1000.0 + s) != R.edges(on, 1000.0 - s) or R.height(off, 1000.0 + s) != R.height(on, 1000.0 - s): return "a way on is not the mirror of a way off"
    if R.cut(1.0, 2.0) != Vector2.ZERO and R.list[0].rise >= 0.0: return "the land opens where no ramp goes down"
    var next: Dictionary = R.next_off(0.0, true)
    if next.get("town", "") != "LAX" or not next.last: return "next_off() does not find the last depot"
    # on every road of the map, both ways: two ramps never share a place, and each depot has its way off
    var n := 0
    for road in Game.roads:
        for ends in [[road.a, road.b], [road.b, road.a]]:
            var trip: Dictionary = Game.route(ends[0], ends[1])
            R.mpm = Game.metres_per_mile(trip.miles)
            var list: Array = R.plan(trip, Game.trip_track(trip))
            n += list.size()
            for i in range(list.size()):
                for j in range(i + 1, list.size()):
                    if R.near_from(list[i]) < R.near_to(list[j]) and R.near_to(list[i]) > R.near_from(list[j]): return "two ramps share a place between %s and %s" % [ends[0], ends[1]]
            if Game.towns[ends[1]].depot and not list.any(func(x): return x.depot and x.last): return "%s has no way off coming from %s" % [ends[1], ends[0]]
    t.main.go("garage")
    await t._frames(3)
    print("TRIP ramps: %d up, %d down and %d ways on between Las Vegas and Los Angeles, smooth and clear of everything; %d ramps on the whole map, none in another's place" % [kinds.up, kinds.down, kinds.on, n])
    return ""

func _start(stops: Array) -> Node:      # a quiet run along these towns
    Game.state.at = stops[0]
    var trip: Dictionary = Game.route(stops[0], stops[1])
    for i in range(2, stops.size()):
        var more: Dictionary = Game.route(stops[i - 1], stops[i])
        trip.legs = trip.legs + more.legs
        trip.stops = trip.stops + more.stops.slice(1)
        trip.miles = float(trip.miles) + float(more.miles)
        trip.to = stops[i]
    Game.pending_run = trip
    t.main.go("run")
    await t._frames(2)
    t.main.current.calm = true
    return t.main.current
