extends RefCounted
# The trip test's checks of what upgrades and cars cost, of buying a car, changing into it, and what becomes of the loads (notes N58 and N59). One stage per thing:  -- --trip-test --only=shop_prices

var t: Node      # trip_test.gd

func _init(test: Node) -> void: t = test

const CHECKS := ["prices"]

func run(one := "") -> String:
    if one != "" and not CHECKS.has(one): return "there is no check called \"shop_%s\"" % one
    var before: Dictionary = Game.state.duplicate(true)
    for check in CHECKS:
        if one != "" and one != check: continue
        var error: String = await call("_" + check)
        Game.state = before.duplicate(true)
        if error != "": return "shop, %s: %s" % [check, error]
    t.main.go("garage")
    await t._frames(3)
    return ""

# ---------- the prices Billy asked for on Dec 28 (note N59): T1 and T2 as they were, T3 about 40% more, T4 about 80% more, the same for every car
const PRICES := {"front": [180, 420, 1200, 2700], "plate": [220, 480, 1250, 2900], "win": [150, 360, 1000, 2250], "roof": [160, 380, 1050, 2350], "headgun": [260, 540, 1400, 3050], "rocket": [320, 680, 1750, 3600],
    "gun": [350, 1100, 2700], "ammo": [280, 900, 2150], "sight": [200, 700, 1700], "belt": [300, 1000, 2150], "warhead": [300, 1000, 2350], "rack": [250, 850, 2000],
    "engine": [350, 1100, 2700], "boost": [300, 1000, 2350], "trans": [260, 850, 2000], "wheels": [240, 850], "tank": [300, 1150], "handgun": [150], "gloves": [120], "shades": [180]}
const WING := [120, 300, 850, 2000]      # only the convertible has one
const TOGETHER := 62830

func _prices() -> String:
    var sum := 0
    var n := 0
    for slot in Game.CFG.slots:
        var costs: Array = Game.CFG.slots[slot].parts.map(func(p): return int(p.cost))
        if costs[0] != 0: return "what a new car comes with costs $%d (%s)" % [costs[0], slot]
        if slot == "wing":
            if Cars.has("test"): continue      # (the made-up car has a wing of its own)
            if costs.slice(1) != WING: return "the wing costs %s, not %s" % [str(costs.slice(1)), str(WING)]
            continue
        if not PRICES.has(slot): return "there is a slot \"%s\" with no price on Billy's list" % slot
        if costs.slice(1) != PRICES[slot]: return "%s costs %s, not %s" % [slot, str(costs.slice(1)), str(PRICES[slot])]
        for c in costs: sum += c
        n += costs.size() - 1
    if n != 58 or sum != TOGETHER: return "%d upgrades for $%d, not 58 for $%d" % [n, sum, TOGETHER]
    if Cars.slots(Cars.of(Cars.FIRST)).size() != PRICES.size(): return "the first car has %d slots, not %d" % [Cars.slots(Cars.of(Cars.FIRST)).size(), PRICES.size()]
    # and it is what is taken off the cash, on the page and in the save
    Game.new_game("FLG")
    Game.state.cash = 100000.0
    for slot in Game.slots():
        for i in range(1, Game.CFG.slots[slot].parts.size()): if not Game.buy_part(slot, i) and not Game.needs_launcher(slot): return "could not buy %s %d with $%d" % [slot, i, int(Game.state.cash)]
    for slot in ["warhead", "rack"]: for i in range(1, Game.CFG.slots[slot].parts.size()): Game.buy_part(slot, i)      # (they need a launcher first)
    if MyCars.upgrades(Cars.FIRST) != [58, 58] or roundi(100000.0 - float(Game.state.cash)) != TOGETHER: return "a finished car has %s upgrades and took $%d" % [str(MyCars.upgrades(Cars.FIRST)), roundi(100000.0 - float(Game.state.cash))]
    print("TRIP prices: %d upgrades for $%d, each what Billy's list says, and that is what a finished car took off the cash" % [n, sum])
    return ""
