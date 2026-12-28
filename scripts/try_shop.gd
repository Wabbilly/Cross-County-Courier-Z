class_name TryShop
extends RefCounted
# Trying the shop, the change of cars and the loads that wait without playing for it first:   godot --path . -- --try-shop      ("Try the car shop.command" beside the launcher on Billy's Mac)
# It plays on a save of its own beside yours (Game.save_name, like --game=<name>), so your real one is never read and never written. That save starts with 44 of the 58 upgrades, $60,000 and three loads
# on board.
# Start over in Settings puts it back to that. A car that is not in the game yet has a stand-in (scripts/stand_ins.gd).

const SWITCH := "--try-shop"
const NAME := "save-car-shop"

static var on := false

static func begin() -> void:      # before the save is read (Game._ready)
    if OS.get_cmdline_user_args().has("--stand-ins"): StandIns.lend()      # (for the test tools: --stand-ins --drive=pickup)
    if OS.get_cmdline_user_args().has(SWITCH): start()

static func start() -> void:
    on = true
    Game.save_name = NAME
    StandIns.lend()

# A player who has driven for a good while (Game.new_game calls it).
static func fill() -> void:
    var S: Dictionary = Game.state
    if S.car != Cars.FIRST: MyCars.take(Cars.FIRST)      # (--drive beside it)
    S.parked = {}
    S.merge({"cash": 60000.0, "day": 61.0, "runs": 36, "guide": ""}, true)
    S.settings.auto_pick = true
    S.stats.miles = 8000.0
    S.hints = Hints.all().map(func(h): return h.id)      # (he knows the game)
    for r in Game.regions.list: if int(r.tier) == 2 and Game.held(r.id): Game.open_gate(r.id)      # so that there is tougher country to drive into
    buy_cheapest(44)
    S.health = roundf(Game.max_health() * 0.82)
    S.dmg = {"fenL": 0.55, "bumpR": 0.6}      # a few dents: parking does not repair them
    S.gas = Game.tank_gal()
    S.ammo = Game.ammo_max()
    S.rockets = Game.rack()
    CarShop.look()
    load_up()

static func buy_cheapest(most: int) -> void:      # the cheapest next one each time, as somebody would who wants to see something for his money
    for n in range(most):
        var best := []
        for slot in Game.slots():
            var i: int = Game.owned_count(slot)
            if i >= Game.CFG.slots[slot].parts.size() or Game.needs_launcher(slot): continue
            var cost := float(Game.CFG.slots[slot].parts[i].cost)
            if best.is_empty() or cost < float(best[2]): best = [slot, i, cost]
        if best.is_empty(): return
        Game.state.owned[best[0]].append(best[1])
        Game.state.fit[best[0]] = best[1]

# One load for each spot, taken on somewhere else, so that a car with less room cannot take them all.
static func load_up() -> void:
    var S: Dictionary = Game.state
    var far: Array = Game.towns.keys().filter(func(id): return Game.towns[id].depot and id != S.at and Game.depot_miles(S.at, id) < INF and Game.depot_miles(S.at, id) > 250.0)
    far.sort_custom(func(a, b): return Game.depot_miles(S.at, a) < Game.depot_miles(S.at, b))
    var from: String = far[-1]
    S.cargo = []
    for i in range(3):
        var kind: String = Spots.KINDS[i]
        var what: Dictionary = {"trailer": Game.CARGO.trailer[0], "trunk": Game.CARGO.trunk[5], "seat": Game.CARGO.seat[2]}[kind]
        var to: String = far[mini(i * 2 + 1, far.size() - 1)]
        var j: Dictionary = Game.new_job(from, to, Game.depot_miles(from, to), kind, what, 1.0)
        j.due = float(S.day) + 5.0 + i
        S.cargo.append(j)
