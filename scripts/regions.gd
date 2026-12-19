class_name Regions
extends RefCounted
# The regions of the map: groups of states, each with a danger tier from 1 (home) to 4 and the extras only its depots sell.
# The data is data/regions.json (the Dev Tool's Map tab edits it); what a tier does is in Game.CFG.danger, CFG.raiders.tier and CFG.jobs.
# A tier changes at the state line, so one run can cross from one into another.
#   gates: [{"id", "a", "b", "boss"}]   roads held shut until their boss is beaten (note N9). a and b are the towns at the road's ends.
#          Empty for now. Everything that looks for a way asks Game.gate_closed(road).

const PATH := "res://data/regions.json"
const TIERS := 4

var list := []
var gates := []
var by_id := {}
var of_state := {}       # state code -> region
var on_road := {}        # road (index into Game.roads) -> the id of the gate on it

func _init() -> void:
    read(JSON.parse_string(FileAccess.get_file_as_string(PATH)))

func read(data: Dictionary) -> void:
    list = data.regions
    gates = data.get("gates", [])
    by_id = {}
    of_state = {}
    for r in list:
        by_id[r.id] = r
        for st in r.states: of_state[st] = r
    on_road = {}
    for g in gates:
        if road_of(g) >= 0: on_road[road_of(g)] = g.id

func of_town(id: String) -> Dictionary: return of_state.get(String(Game.towns[id].st), list[0])
func tier_of(town: String) -> int: return clampi(int(of_town(town).tier), 1, TIERS)
func sells(town: String, what: String) -> String: return String(of_town(town).sells.get(what, ""))

# Where something is sold: the region that has it, or {}.
func seller(what: String, id: String) -> Dictionary:
    for r in list:
        if String(r.sells.get(what, "")) == id: return r
    return {}

# The regions a trip drives through: [{from, to, tier, region}] in miles of the trip. Worked out once and kept on the trip itself.
func spans(trip: Dictionary) -> Array:
    if not trip.has("danger"):
        var out := []
        for s in Game.trip_track(trip).states:
            var r: Dictionary = of_state.get(String(s.st), list[0])
            if not out.is_empty() and out[-1].region == r.id: out[-1].to = float(s.to)
            else: out.append({"from": float(s.from), "to": float(s.to), "tier": clampi(int(r.tier), 1, TIERS), "region": String(r.id)})
        trip.danger = out
    return trip.danger

func span_at(trip: Dictionary, mile: float) -> Dictionary:
    var all := spans(trip)
    for s in all:
        if mile < float(s.to): return s
    return all[-1]

# The road (index into Game.roads) a gate stands on, or -1.
func road_of(gate: Dictionary) -> int:
    for i in range(Game.roads.size()):
        var r: Dictionary = Game.roads[i]
        if (r.a == gate.a and r.b == gate.b) or (r.a == gate.b and r.b == gate.a): return i
    return -1

# What is wrong with the file, in plain sentences (empty = all good). Part of Game.world_problems().
func problems() -> Array:
    var out := []
    var seen := {}
    for r in list:
        if int(r.get("tier", 0)) < 1 or int(r.get("tier", 0)) > TIERS: out.append("region %s needs a danger tier from 1 to %d" % [r.name, TIERS])
        for st in r.states:
            if seen.has(st): out.append("%s is in two regions: %s and %s" % [st, seen[st], r.name])
            if not Game.states.has(st): out.append("region %s lists a state with no name: %s" % [r.name, st])
            seen[st] = r.name
        for what in r.sells:
            var id := String(r.sells[what])
            if not (Game.CFG.special_jobs.has(id) if what == "job" else Game.extra_def(what, id).has("cost")): out.append("region %s sells a %s nobody knows: %s" % [r.name, what, id])
            elif seller(what, id).id != r.id: out.append("%s is sold in two regions" % id)
    for st in Game.states:
        if not seen.has(st): out.append("%s is in no region" % Game.state_name(st))
    if not list.is_empty() and tier_of(Game.start_town) != 1: out.append("the start depot is not in a region of tier 1")
    for g in gates:
        if road_of(g) < 0: out.append("the gate \"%s\" stands on a road that does not exist" % g.get("id", ""))
    return out
