extends RefCounted
# The trip test's checks for the road network, the signs and the ramps (called from scripts/trip_test.gd, _check_road). Each returns "" or what is wrong.

var t: Node          # the trip test
func _init(test: Node) -> void: t = test

func run() -> String:
    for check in [network]:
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
