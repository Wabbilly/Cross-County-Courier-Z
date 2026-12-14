extends Node
# Game state, tuning numbers and save data. Autoloaded as "Game".

const SAVE_PATH := "user://save.json"
const SLOTS := ["trailer", "trunk", "seat"]
const SLOT_NAME := {"trailer": "Trailer", "trunk": "Trunk", "seat": "Back seat"}

# ---- every tuning number in one place
var CFG := {
    "start_cash": 350, "tank_gal": 20.0, "mpg": 17.0, "trailer_burn": 1.25,
    "ammo_max": 600, "tow_fee": 150, "repair_per_point": 2.0,
    "miles_per_day": 300.0, "late_fee_per_day": 0.15, "late_floor": 0.4,
    "run_sec_per_mile": 0.45, "run_min_sec": 60.0, "run_max_sec": 210.0,
    "job_min_miles": 80.0, "job_max_miles": 900.0, "board_jobs": [5, 7],
    "pay_base": 60.0, "pay_per_mile": {"trailer": 1.15, "trunk": 0.7, "seat": 0.9},
    "fragile_bonus": 1.2, "person_bonus": 1.25, "arrival_restore": 25.0,
    "armor": [
        {"name": "Stock body", "health": 100, "cost": 0, "tier": 0},
        {"name": "T1 Scavenged", "health": 150, "cost": 400, "tier": 1},
        {"name": "T3 Convoy", "health": 210, "cost": 900, "tier": 3}],
    "engine": [
        {"name": "Tired 383", "speed": 1.0, "cost": 0, "tier": 0},
        {"name": "Rebuilt 440", "speed": 1.1, "cost": 350, "tier": 1},
        {"name": "Supercharged big block", "speed": 1.22, "cost": 800, "tier": 3}],
    "gun": [
        {"name": "Short belt", "capacity": 40, "cost": 0},
        {"name": "Long belt", "capacity": 65, "cost": 300},
        {"name": "Ammo can feed", "capacity": 95, "cost": 700}],
    # the run
    "world_speed": 30.0, "max_lateral": 11.0, "swerve_speed": 7.0, "shake_power": 2.4,
    "small_rate": 0.45, "big_rate": 0.1,
    "small": {"hp": 20.0, "speed": 5.0, "grab_dps": 0.5, "grip": 1.0, "hit": 1.5},
    "big": {"hp": 150.0, "speed": 3.2, "grab_dps": 2.5, "grip": 2.4, "hit": 10.0},
    "gun_damage": 14.0, "gun_rate": 11.0, "gun_range": 30.0, "gun_cooldown": 2.6,
    "handgun_damage": 8.0, "handgun_rate": 1.1, "handgun_range": 11.0,
    # the look of the car (names and numbers match the Dev Tool garage)
    "paints": [
        {"name": "Surf blue", "color": "#2d6aa3"}, {"name": "Factory primer", "color": "#7d8285"}, {"name": "Desert tan", "color": "#c4a272"},
        {"name": "Oxidized red", "color": "#9a3b2b"}, {"name": "Seafoam", "color": "#79c2ae"}, {"name": "Taxi yellow", "color": "#efbd2c"},
        {"name": "Gloss black", "color": "#0f1012"}, {"name": "Barn red", "color": "#7a1d18"}, {"name": "Tractor green", "color": "#2e6a3a"},
        {"name": "Bone white", "color": "#e4e1d8"}],
    "stances": [{"name": "Lowered", "radius": 0.34, "width": 0.27, "body": -0.06}, {"name": "Stock", "radius": 0.36, "width": 0.26, "body": 0.0},
        {"name": "Lifted", "radius": 0.41, "width": 0.32, "body": 0.17}],
    "roof_sign_lift": [0.0, 0.0, 0.17, 0.045, 0.095],
}
var CARGO := {
    "trailer": [{"name": "Lumber", "trailer": "Flatbed"}, {"name": "Scrap steel", "trailer": "Flatbed"}, {"name": "Canned food", "trailer": "Box"},
        {"name": "Water barrels", "trailer": "Box"}, {"name": "Diesel", "trailer": "Tanker", "fragile": true}, {"name": "Salvaged cars", "trailer": "Car hauler"}],
    "trunk": [{"name": "Medicine crate", "fragile": true}, {"name": "Ammo crate"}, {"name": "Seed stock"}, {"name": "Radio parts", "fragile": true},
        {"name": "Moonshine jars", "fragile": true}, {"name": "Tool chest"}],
    "seat": [{"name": "Generator"}, {"name": "Vaccine cooler", "fragile": true}, {"name": "Prisoner", "person": "helpless"},
        {"name": "Captured raider", "person": "helpless"}, {"name": "Hired gun", "person": "armed"}, {"name": "Marshal", "person": "armed"}],
}

var towns := {}
var roads := []
var map := {}
var adj := {}            # town id -> [{to, miles, hwy}]
var state := {}
var pending_run := {}    # {to, miles, stops, hwy} set by the map, read by the run
var last_summary := {}
var start_town := "FLG"

func _ready() -> void:
    var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
    towns = world.towns
    roads = world.roads
    map = world.map
    for id in towns:
        adj[id] = []
    for r in roads:
        adj[r.a].append({"to": r.b, "miles": float(r.miles), "hwy": r.hwy})
        adj[r.b].append({"to": r.a, "miles": float(r.miles), "hwy": r.hwy})
    start_town = String(world.start)
    if not load_game():
        new_game(start_town)

# ---------- derived numbers
func armor() -> Dictionary: return CFG.armor[int(state.up.armor)]
func engine() -> Dictionary: return CFG.engine[int(state.up.engine)]
func gun() -> Dictionary: return CFG.gun[int(state.up.gun)]
func max_health() -> float: return float(armor().health)
func tank_gal() -> float: return float(CFG.tank_gal)
func slot_job(slot: String):
    for j in state.cargo:
        if j.slot == slot:
            return j
    return null
func burn() -> float: return float(CFG.trailer_burn) if slot_job("trailer") != null else 1.0
func range_miles() -> float: return float(state.gas) * float(CFG.mpg) / burn()
func gallons_for(miles: float) -> float: return miles / float(CFG.mpg) * burn()
func run_days(miles: float) -> float: return maxf(0.5, roundf(miles / float(CFG.miles_per_day) * 2.0) / 2.0)
func run_seconds(miles: float) -> float: return clampf(miles * float(CFG.run_sec_per_mile), float(CFG.run_min_sec), float(CFG.run_max_sec))

# What the car looks like right now, for CarRig: which part is fitted in each slot and what is on board.
func look() -> Dictionary:
    var a := int(armor().tier)
    var trunk = slot_job("trunk")
    var seat = slot_job("seat")
    var seat_kind := ""
    if seat != null:
        seat_kind = "item" if seat.person == "" else String(seat.person)
    return {"front": a, "plate": a, "win": a, "roof": a, "engine": int(engine().tier) + 1, "fuel": 0, "rim": 1, "stance": 1,
        "paint": CFG.paints[0].color, "livery": "", "trunk": "Crate" if trunk != null else "", "seat": seat_kind,
        "driver_handgun": true, "gunner_handgun": false}

# ---------- roads: shortest path over the interstate network
func distances(from: String) -> Dictionary:
    var dist := {from: 0.0}
    var prev := {}
    var open := [from]
    while not open.is_empty():
        var best := 0
        for i in range(open.size()):
            if dist[open[i]] < dist[open[best]]:
                best = i
        var cur: String = open[best]
        open.remove_at(best)
        for e in adj[cur]:
            var nd: float = dist[cur] + e.miles
            if not dist.has(e.to) or nd < dist[e.to]:
                dist[e.to] = nd
                prev[e.to] = {"from": cur, "hwy": e.hwy, "miles": e.miles}
                if not open.has(e.to):
                    open.append(e.to)
    return {"dist": dist, "prev": prev}

func route(from: String, to: String) -> Dictionary:
    var d := distances(from)
    if not d.dist.has(to):
        return {}
    var stops := [to]
    var legs := []
    var cur := to
    while cur != from:
        var p: Dictionary = d.prev[cur]
        legs.push_front({"to": cur, "hwy": p.hwy, "miles": p.miles})
        cur = p.from
        stops.push_front(cur)
    return {"to": to, "miles": float(d.dist[to]), "stops": stops, "legs": legs}

# ---------- jobs
func make_job(from: String, dist: Dictionary) -> Dictionary:
    var slot: String = ["trailer", "trunk", "trunk", "seat", "seat"].pick_random()
    var c: Dictionary = CARGO[slot].pick_random()
    var options := []
    for id in dist:
        if id != from and towns[id].depot and dist[id] >= float(CFG.job_min_miles) and dist[id] <= float(CFG.job_max_miles):
            options.append(id)
    var dest: String = options.pick_random()
    var miles: float = dist[dest]
    var pay: float = (float(CFG.pay_base) + miles * float(CFG.pay_per_mile[slot])) * randf_range(0.85, 1.2)
    if c.get("fragile", false): pay *= float(CFG.fragile_bonus)
    if c.has("person"): pay *= float(CFG.person_bonus)
    state.seq = int(state.seq) + 1
    return {"id": int(state.seq), "name": c.name, "slot": slot, "trailer": c.get("trailer", ""), "person": c.get("person", ""),
        "fragile": c.get("fragile", false), "from": from, "dest": dest, "miles": miles, "pay": roundf(pay / 5.0) * 5.0,
        "due": ceilf(float(state.day) + run_days(miles) * 1.6 + 1.0), "cond": 100.0}

func refresh_board() -> void:
    var dist: Dictionary = distances(state.at).dist
    state.board = []
    for i in range(randi_range(int(CFG.board_jobs[0]), int(CFG.board_jobs[1]))):
        state.board.append(make_job(state.at, dist))

func board_for(slot: String) -> Array:
    return state.board.filter(func(j): return j.slot == slot)

func take_job(id: int) -> bool:
    for j in state.board:
        if int(j.id) == id:
            if slot_job(j.slot) != null:
                return false
            state.board.erase(j)
            state.cargo.append(j)
            save_game()
            return true
    return false

func put_back(id: int) -> void:   # changed your mind before leaving: the job goes back on the board
    for j in state.cargo:
        if int(j.id) == id:
            state.cargo.erase(j)
            state.board.append(j)
            save_game()
            return

func drops() -> Array:   # where your cargo has to go, nearest first
    var dist: Dictionary = distances(state.at).dist
    var seen := {}
    for j in state.cargo:
        if not seen.has(j.dest):
            seen[j.dest] = {"town": j.dest, "miles": float(dist.get(j.dest, 0.0)), "jobs": []}
        seen[j.dest].jobs.append(j)
    var out := seen.values()
    out.sort_custom(func(a, b): return a.miles < b.miles)
    return out

# ---------- money
func fill_cost() -> Dictionary:
    var t: Dictionary = towns[state.at]
    var rounds: float = float(CFG.ammo_max) - float(state.ammo)
    var hp: float = ceilf(max_health() - float(state.health))
    return {"ammo": rounds / 100.0 * float(t.ammo), "repair": hp * float(CFG.repair_per_point)}

func buy_ammo() -> void:
    var price: float = float(towns[state.at].ammo)
    var n: float = minf(float(CFG.ammo_max) - float(state.ammo), floorf(maxf(0.0, state.cash) / price * 100.0))
    state.ammo = float(state.ammo) + n
    state.cash = float(state.cash) - n / 100.0 * price
    save_game()

func repair() -> void:
    var n: float = minf(ceilf(max_health() - float(state.health)), floorf(maxf(0.0, state.cash) / float(CFG.repair_per_point)))
    state.health = minf(max_health(), float(state.health) + n)
    state.cash = float(state.cash) - n * float(CFG.repair_per_point)
    save_game()

func buy_upgrade(track: String) -> bool:
    var lv := int(state.up[track])
    if lv + 1 >= CFG[track].size():
        return false
    var nx: Dictionary = CFG[track][lv + 1]
    if state.cash < nx.cost:
        return false
    var before := max_health()
    state.cash = float(state.cash) - float(nx.cost)
    state.up[track] = lv + 1
    if track == "armor":
        state.health = float(state.health) + max_health() - before
    save_game()
    return true

# ---------- how a run ends
func finish_run(kind: String, info: Dictionary) -> Dictionary:
    var run := pending_run
    var sum := {"kind": kind, "to": run.to, "miles": run.miles, "driven": info.get("driven", 0.0), "kills": info.get("kills", 0),
        "day0": state.day, "cash0": state.cash, "delivered": [], "lost": info.get("lost", []), "from": state.at}
    state.runs = int(state.runs) + 1
    if kind == "arrive":
        state.at = run.to
        state.day = float(state.day) + run_days(run.miles)
        for j in state.cargo.duplicate():
            if j.dest != state.at:
                continue
            var late: float = maxf(0.0, ceilf(float(state.day) - float(j.due)))
            var share: float = 1.0 if late <= 0.0 else maxf(float(CFG.late_floor), 1.0 - late * float(CFG.late_fee_per_day))
            var net: float = roundf(float(j.pay) * share)
            state.cash = float(state.cash) + net
            sum.delivered.append({"name": j.name, "slot": j.slot, "pay": j.pay, "net": net, "late": late, "cond": j.cond})
            state.cargo.erase(j)
    elif kind == "wreck":
        # towed to whichever end of the trip is closer; everything on board is lost
        if float(sum.driven) / maxf(1.0, float(run.miles)) >= 0.5:
            state.at = run.to
        state.day = float(state.day) + 0.5
        for j in state.cargo:
            sum.lost.append({"name": j.name, "why": "lost in the wreck"})
        state.cargo = []
        state.cash = float(state.cash) - float(CFG.tow_fee)
        state.health = roundf(max_health() * 0.4)
    else:   # out of gas: towed back to where the run started, cargo kept
        state.day = float(state.day) + 0.5
        state.cash = float(state.cash) - float(CFG.tow_fee)
    state.health = maxf(1.0, float(state.health))
    state.gas = maxf(0.0, float(state.gas))
    for j in state.cargo:
        j.cond = minf(100.0, float(j.cond) + float(CFG.arrival_restore))
    sum.at = state.at
    refresh_board()
    save_game()
    last_summary = sum
    return sum

# ---------- save
func new_game(start: String = "FLG") -> void:
    state = {"v": 1, "cash": float(CFG.start_cash), "day": 1.0, "at": start, "up": {"armor": 0, "engine": 0, "gun": 0},
        "cargo": [], "board": [], "seq": 0, "runs": 0}
    state.health = max_health()
    state.gas = tank_gal()
    state.ammo = float(CFG.ammo_max)
    refresh_board()
    save_game()

func save_game() -> void:
    var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if f:
        f.store_string(JSON.stringify(state))

func load_game() -> bool:
    if not FileAccess.file_exists(SAVE_PATH):
        return false
    var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
    if typeof(data) != TYPE_DICTIONARY or not data.has("at") or not towns.has(data.at) or not data.has("up"):
        return false
    state = data
    return true
