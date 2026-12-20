extends RefCounted
# The trip test's checks of how hard a run hits (the balance pass of Dec 19, audit D1 to D3): hits grow with how far the car is upgraded, not in a boss
# fight; a big one shot up first hits softer, and softer too while the AI drives. Run by scripts/trip_test.gd;  --only=balance  runs just these.
# How a whole run comes out is measured with tools/playtest/balance.tscn, not here: that is luck, and luck has no place in a test.

var t: Node
var boss: RefCounted

func _init(test: Node) -> void:
    t = test
    boss = load("res://scripts/trip_test_boss.gd").new(test)

func run() -> String:
    for check in ["_grows", "_rams", "_boss"]:
        var before: Dictionary = Game.state.duplicate(true)
        var error: String = await call(check)
        Game.state = before
        Game.gates_changed()
        if error != "": return error
    t.main.go("garage")
    await t._frames(3)
    return ""

func _near(a: float, b: float, by := 0.01) -> bool: return absf(a - b) <= by

# What one hit takes off the car.
func _cost(hit: Callable) -> float:
    Game.state.health = Game.max_health()
    Game.state.dmg = {}      # (a torn-off front protects nothing)
    hit.call()
    return Game.max_health() - float(Game.state.health)

func _grows() -> String:
    var T: Dictionary = Game.CFG.threat
    var shares := []
    for share in [0.0, 0.5, 1.0]:
        boss._car(share)
        Game.pending_run = Game.route("FLG", "ABQ")
        var run: Node = await _ride()
        var want: float = lerpf(float(T.hurt[0]), float(T.hurt[1]), Game.armor_share())
        if not _near(run.threat_hurt, want) or (share != 0.5 and not _near(want, float(T.hurt[int(share)]))): return "a car with %d%% of the upgrades is hit %.2f times as hard" % [int(share * 100), run.threat_hurt]
        if share != 0.5 and not _near(run.threat_big, float(T.big_hit[int(share)])): return "big ones hit a car with %d%% of the upgrades %.2f times as hard" % [int(share * 100), run.threat_big]
        var bare: float = _cost(func(): Game.hit(10.0, "rear", "R"))
        var got: float = _cost(func(): run._hurt(10.0, "rear", 0.0))
        if not _near(got, bare * want, 0.05): return "a hit of 10 takes %.1f off the car, not %.1f" % [got, bare * want]
        shares.append("%.1f%%" % (got / Game.max_health() * 100.0))
    boss._car(0.0)      # a sight, gloves and a belt are no armor: such a car is hit like a new one
    for slot in ["sight", "gloves", "belt", "handgun", "shades", "tank", "boost"]:
        Game.state.owned[slot] = range(Game.CFG.slots[slot].parts.size())
        Game.state.fit[slot] = Game.CFG.slots[slot].parts.size() - 1
    if Game.hurt_mult() != float(T.hurt[0]) or Game.big_hit_mult() != float(T.big_hit[0]): return "a car with no armor on is hit as if it had some"
    for slot in ["front", "plate", "roof"]:      # each piece of armor is worth its money: any hit takes a smaller share of the car than before
        boss._car(0.0)
        var last := [INF, INF]
        for i in range(Game.CFG.slots[slot].parts.size()):
            Game.state.owned[slot] = range(i + 1)
            Game.state.fit[slot] = i
            var one: float = Game.hurt_mult() / Game.max_health()
            var big: float = one * Game.big_hit_mult() * Game.ram_factor()
            if one >= last[0] or big >= last[1]: return "%s makes a hit cost more of the car than the part before it" % Game.CFG.slots[slot].parts[i].name
            last = [one, big]
    if float(T.hurt[0]) != 1.0 or float(T.big_hit[0]) != 1.0: return "a new car is not hit as written"
    print("TRIP balance: a hit of 10 costs a new, a half upgraded and a finished car %s of its health" % ", ".join(shares))
    return ""

func _ride() -> Node:      # on the road with the car as it is
    Game.pending_run.depart = false
    t.main.go("run")
    await t._frames(2)
    return t.main.current

func _big(run: Node, share: float) -> Dictionary:
    run.speed = 1.0      # (the one before slowed the car down)
    run._spawn(true, "F")
    var z: Dictionary = run.zs[-1]
    z.hp = float(Game.CFG.big.hp) * run.threat_t * share
    return z

func _rams() -> String:
    boss._car(0.5)
    Game.pending_run = Game.route("FLG", "ABQ")
    var run: Node = await _ride()
    var R: Dictionary = Game.CFG.run
    var c: Dictionary = Game.CFG.big
    var full: float = _cost(func(): run._ram(_big(run, 1.0), c))
    var weak: float = _cost(func(): run._ram(_big(run, 0.02), c))
    if full <= 0.0 or weak / full > float(R.ram_weak) + 0.03: return "a big one shot up first still deals %d%% of its hit" % int(weak / maxf(full, 0.01) * 100.0)
    run.mode = "gun"
    var gunner: float = _cost(func(): run._ram(_big(run, 1.0), c))
    run.mode = "drive"
    if not _near(gunner / full, float(R.ai_ram), 0.02): return "with you on the gun a big one deals %d%% of its hit" % int(gunner / full * 100.0)
    print("TRIP balance: running a fresh big one down costs %d%% of a half upgraded car, %d%% shot up first, %d%% with you on the gun" % [int(full / Game.max_health() * 100.0), int(weak / Game.max_health() * 100.0), int(gunner / Game.max_health() * 100.0)])
    return ""

# The bosses have numbers of their own (scripts/boss_cfg.gd): what makes the road harder leaves them alone.
func _boss() -> String:
    boss._shut_all()
    var r: Node = await boss._fight("heartland", 0.9)
    if r.boss.state != "fight": return "no boss fight to measure a hit in"
    if r.threat_hurt <= 1.0: return "the car in the fight is hit like a new one"
    var bare: float = _cost(func(): Game.hit(10.0, "rear", "R"))
    var got: float = _cost(func(): r._hurt(10.0, "rear", 0.0))
    if not _near(got, bare, 0.05): return "a hit of 10 in a boss fight takes %.1f, not %.1f" % [got, bare]
    print("TRIP balance: hits in a boss fight are left as they were")
    return ""
