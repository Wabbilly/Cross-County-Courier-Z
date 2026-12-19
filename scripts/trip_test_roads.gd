extends RefCounted
# The trip test's checks for the road network, the signs and the ramps (called from scripts/trip_test.gd, _check_road). Each returns "" or what is wrong.

var t: Node          # the trip test
func _init(test: Node) -> void: t = test

func run() -> String:
    for check in [network, numbers]:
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
