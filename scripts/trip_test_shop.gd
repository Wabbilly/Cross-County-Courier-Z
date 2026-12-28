extends RefCounted
# The trip test's checks of what upgrades and cars cost, of buying a car, changing into it, and what becomes of the loads (notes N58 and N59). One stage per thing:  -- --trip-test --only=shop
# or one of them:  --only=shop_wait.   They play with stand-ins (scripts/stand_ins.gd), whatever cars are in the game by now.

var t: Node      # trip_test.gd
var names := {}      # what a load was called, for the messages

func _init(test: Node) -> void: t = test

const CHECKS := ["prices", "list", "sale", "page", "buy", "mix", "card", "wait", "late", "auto", "boards", "tag", "wreck", "risk", "saves", "try"]
const PLACES := {"muscle": ["trailer", "trunk", "seat"], "pickup": ["trailer", "seat"], "convertible": ["trailer", "trunk"]}

func run(one := "") -> String:
    if one != "" and not CHECKS.has(one): return "there is no check called \"shop_%s\"" % one
    var before: Dictionary = Game.state.duplicate(true)
    var lent := OS.get_cmdline_user_args().has("--drive=test")
    for check in CHECKS:
        if one != "" and one != check: continue
        if not check in ["prices", "list"]:      # (those two look at what is really in the game)
            if lent: load("res://scripts/trip_test_cars.gd")._take_back()      # (the made-up car the whole test may be running in would be a fourth one)
            _alone()      # (and so would the real ones, once they are in)
            for id in StandIns.CARS: StandIns.put(id)
        var error: String = await call("_" + check)
        StandIns.take_back()
        Cars._open.clear()
        Cars._made.clear()
        if lent: load("res://scripts/trip_test_cars.gd").lend(true)
        if OS.get_cmdline_user_args().has("--stand-ins"): StandIns.lend()
        Game.state = before.duplicate(true)
        if error != "": return "shop, %s: %s" % [check, error]
    Game.gates_changed()
    Game.save_game()
    t.main.go("garage")
    await t._frames(3)
    return ""

# ---------- helpers
# A player who has got this far, at this depot, with this much cash.
func _far(upgrades: int, cash := 5000.0, at := "ABQ", own := []) -> void:
    Game.new_game(at)
    _home()
    for j in Game.state.board: j.id = int(j.id) + 1000      # (the loads these checks make up have small numbers, and nobody else may have one of those)
    Game.state.seq = int(Game.state.seq) + 1000
    Game.state.settings.auto_pick = false
    t._open_gates()
    TryShop.buy_cheapest(upgrades)
    CarShop.look()
    Game.state.merge({"cash": cash, "day": 40.0, "health": Game.max_health(), "gas": Game.tank_gal(), "ammo": Game.ammo_max(), "rockets": Game.rack(), "runs": 30}, true)
    Game.state.stats.miles = 8000.0
    Game.state.hints = Hints.all().map(func(h): return h.id)
    for id in own: MyCars.add(id)

func _home() -> void:      # in the first car and with no other, also when the whole test is played in another one (--drive=<id>)
    if Game.state.car != Cars.FIRST: MyCars.take(Cars.FIRST)
    Game.state.parked = {}

func _garage(open := {}) -> Node:
    t.main.go("garage", open)
    await t._frames(4)
    return t.main.current

func _cars(id: String) -> Node:      # the page, with this car on it
    var g := await _garage({"tab": "custom"})
    GarageCars.open(g, id)
    await t._frames(3)
    return g

func _main_button() -> Button:      # the big one, pressable or not (104: one with a car on it)
    var big: Array = t._all_buttons(t.main.current, []).filter(func(b): return b.custom_minimum_size.y in [62.0, 104.0] and not b.has_meta("bare"))
    return big[-1] if not big.is_empty() else null

func _yellow() -> int: return t._all_buttons(t.main.current, []).filter(func(b): return b.custom_minimum_size.y in [62.0, 104.0] and not b.disabled and b.get_theme_stylebox("normal").get("tex") == UI.art("btn")).size()

# Billy, Dec 28, about the first version of these pages: "overly wordy, very AI like". They show it now, and this counts what is still written.
func _written(n: Node) -> int:
    var words := 0
    if n is Label or n is Button: words = String(n.text).split(" ", false).size()
    for c in n.get_children(): words += _written(c)
    return words

func _tile() -> Button:
    for b in t._all_buttons(t.main.current, []): if b.get_meta("tile", "") == "cars": return b
    return null

func _card_up() -> LoadCard:
    var g: Node = t.main.current
    for c in g.layer.get_children(): if c is LoadCard and not c.is_queued_for_deletion(): return c
    return null

func _load(id: int, slot: String, dest: String, pay: float, from := "PHX", due := 60.0, paid := 0.0, person := "") -> Dictionary:
    var j := {"id": id, "name": "%s %d" % [{"trailer": "Lumber", "trunk": "Crate", "seat": "Prisoner" if person != "" else "Cooler"}[slot], id], "slot": slot, "trailer": "Flatbed" if slot == "trailer" else "", "person": person, "special": "", "long": false, "fragile": false,
        "from": from, "dest": dest, "miles": 600.0, "pay": pay, "due": due, "cond": 100.0}
    if paid > 0.0: j.paid = paid
    return j

func _same(a: Dictionary, b: Dictionary) -> bool:      # two loads, one of them out of a file, where every number is one with a point
    return a.keys().size() == b.keys().size() and a.keys().all(func(k): return b.has(k) and (is_equal_approx(float(a[k]), float(b[k])) if a[k] is int or a[k] is float else a[k] == b[k]))

func _ids(jobs: Array) -> Array:
    var out: Array = jobs.map(func(j): return int(j.id))
    out.sort()
    return out

# A menu of the garage as a phone shows it: one next step at most, nothing too small, and the car still to be seen, also with a notch.
func _fits(what: String) -> String:
    var g: Node = t.main.current
    for edges in [Vector2(-1, -1), Vector2(59, 34)]:
        UI.pretend_edges = edges
        g.frame.edges = UI.safe_edges(g.frame)
        g.frame.plate.custom_minimum_size.y = ScreenFrame.PLATE + maxf(10.0, g.frame.edges.x)
        g.frame.rail.custom_minimum_size.y = ScreenFrame.RAIL + maxf(10.0, g.frame.edges.y - 2.0)
        await t._frames(2)
        var bad: String = _looked(what + (" (notch)" if edges.x > 0.0 else ""), g.frame.sheet, g.frame.open_rect(), 160.0 if edges.x > 0.0 else 190.0)
        UI.pretend_edges = Vector2(-1, -1)
        if bad != "": return bad
    g.frame.edges = Vector2.ZERO
    g.frame.plate.custom_minimum_size.y = ScreenFrame.PLATE + 10.0
    g.frame.rail.custom_minimum_size.y = ScreenFrame.RAIL + 10.0
    await t._frames(1)
    return ""

func _looked(what: String, sheet: Control, open: Rect2, least: float) -> String:
    for b in t._all_buttons(sheet, []):
        var r: Rect2 = b.get_global_rect()
        if (r.size.x < 43.9 or r.size.y < 43.9) and b.accessibility_name != "Settings": return "%s: the button \"%s\" is only %d by %d" % [what, b.text + b.accessibility_name, int(r.size.x), int(r.size.y)]
    if _yellow() > 1: return "%s: %d yellow buttons" % [what, _yellow()]
    var small: String = t._small_text(sheet)
    if small != "": return "%s: \"%s\" is too small to read" % [what, small]
    if sheet.get_combined_minimum_size().x > open.size.x - 30.0: return "%s: the drawer is wider than the screen (%d)" % [what, int(sheet.get_combined_minimum_size().x)]
    if open.size.y < least: return "%s: only %d of the screen is left for the car" % [what, int(open.size.y)]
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
    _home()
    Game.state.cash = 100000.0
    for slot in Game.slots():
        for i in range(1, Game.CFG.slots[slot].parts.size()): if not Game.buy_part(slot, i) and not Game.needs_launcher(slot): return "could not buy %s %d with $%d" % [slot, i, int(Game.state.cash)]
    for slot in ["warhead", "rack"]: for i in range(1, Game.CFG.slots[slot].parts.size()): Game.buy_part(slot, i)      # (they need a launcher first)
    if MyCars.upgrades(Cars.FIRST) != [58, 58] or roundi(100000.0 - float(Game.state.cash)) != TOGETHER: return "a finished car has %s upgrades and took $%d" % [str(MyCars.upgrades(Cars.FIRST)), roundi(100000.0 - float(Game.state.cash))]
    print("TRIP prices: %d upgrades for $%d, each what Billy's list says, and that is what a finished car took off the cash" % [n, sum])
    return ""

# ---------- the cars that are in the game: each says how he gets it, and has what its card needs
func _list() -> String:
    for id in Cars.ids():
        var car := Cars.of(id)
        if id == "test" or not car.ready: continue
        if not String(car.had.how) in ["start", "cash", "store"] or (car.had.how == "start") != (id == Cars.FIRST): return "the %s is had by \"%s\"" % [id, str(car.had.how)]
        if car.had.how == "cash" and (CarShop.price(id) < 1000.0 or CarShop.price(id) != roundf(CarShop.price(id))): return "the %s costs $%s" % [id, str(car.had.get("price"))]
        for what in ["card", "top"]:
            for part in [what, what + "_paint"]: if CarShop.picture(id, part) == null: return "the %s has no %s.webp: tools/menu_art/car_card.tscn -- --car=%s, then import" % [id, part, id]
            if CarShop.picture(id, what).get_size() != CarShop.picture(id, what + "_paint").get_size(): return "the %s's %s.webp and the one with its paint are not the same size" % [id, what]
        if CarShop.picture(id, "top").get_size() != Vector2(120, 260): return "the %s from above is %s, not 120 by 260 (3 by 6.5 metres)" % [id, str(CarShop.picture(id, "top").get_size())]
        for pin in car.spots.map(func(s): return s.id) + ["gun"]: if not car.garage.pins.has(pin): return "the %s's file does not say where its %s is (garage.pins), so it cannot be marked on it" % [id, pin]
        var dials := CarShop.dials(id)
        if id != Cars.FIRST and not (dials.any(func(d): return d[1] > 1.02) and dials.any(func(d): return d[1] < 0.98)): return "the dials of the %s are not some green and some red: every car has its good and its bad sides" % id
        for d in dials:      # better goes up, worse goes down, far enough to be seen, and nothing is drawn for the same
            var far := GarageCars.Dials.far(d[1])
            if signf(far) != (0.0 if absf(d[1] - 1.0) < 0.02 else signf(d[1] - 1.0)) or far != 0.0 and (absf(far) < 0.3 or absf(far) > 1.0): return "%s of the %s is %d%% of the first car's, and its arrow goes %.2f" % [d[2], id, roundi(d[1] * 100.0), far]
        var box := Vector2(112, 112)
        var L := GarageCars.laid(box, id)
        var red := Rect2(L.gun - Vector2(L.far, L.far), Vector2(L.far, L.far) * 2.0) if GarageCars._round(car) else Rect2(L.gun, Vector2(L.far, 1.0))
        if L.far < 38.0 or not Rect2(Vector2.ZERO, box).encloses(red): return "the reach of the %s's gun is cut off on its plate: %s in %s" % [id, str(red), str(box)]
        for q in L.spots: if not Rect2(Vector2.ZERO, box).encloses(Rect2(L.spots[q] - Vector2(9.5, 9.5), Vector2(19, 19))): return "the sign of the %s's %s is cut off on its plate" % [id, q]
    print("TRIP shop, list: %s, each with a way to get it, its four pictures, a place for its gun and every load, and good and bad sides on its dials" % ", ".join(Cars.ready().map(CarShop.name_of)))
    return ""

func _alone() -> void:      # nobody can have any car but the first
    StandIns.take_back()
    for id in Cars.ids(): if id != Cars.FIRST: Cars.of(id).ready = false

# ---------- when the others go on sale: both at once, at 44 of the first car's 58 upgrades, for good; said once, and the tile is lit until he has looked
func _sale() -> String:
    if Cars.of("pickup").had.price != 15000.0 or Cars.of("convertible").had.price != 25000.0: return "the stand-ins cost $%d and $%d" % [int(Cars.of("pickup").had.price), int(Cars.of("convertible").had.price)]
    # no tile without another car, and none while the guide is up
    _alone()
    _far(20)
    await _garage({"tab": "custom"})
    if CarShop.up() or _tile() != null: return "there is a tile for cars with only one car to have"
    _far(50, 90000.0)
    await _garage({"tab": "custom"})
    if CarShop.any() or not CarShop.afford(90000.0).is_empty(): return "something is for sale with only one car to have"
    for id in StandIns.CARS: StandIns.put(id)
    Game.new_game("FLG", false, true)
    _home()
    await _garage({"tab": "custom"})
    if not Guide.up() or _tile() != null: return "the tile is there during the guided start"
    Guide.skip()
    await _garage({"tab": "custom"})
    if _tile() == null or not _tile().accessibility_name.contains("Pickup: 0 of 44 upgrades"): return "after the guided start the tile says \"%s\"" % (_tile().accessibility_name if _tile() else "nothing")
    # on the way: bought one after the other on the real buttons' path, nothing is for sale until the 44th
    _far(0, 200000.0)
    var tile_first := false
    for n in range(1, 46):
        var best := []
        for slot in Game.slots():
            for i in range(1, Game.CFG.slots[slot].parts.size()):
                if Game.part_state(slot, i) == "buy" and (best.is_empty() or Game.CFG.slots[slot].parts[i].cost < Game.CFG.slots[best[0]].parts[best[1]].cost): best = [slot, i]
        Game.buy_part(best[0], best[1])
        if MyCars.upgrades(Cars.FIRST)[0] != n: return "after %d upgrades he owns %d" % [n, MyCars.upgrades(Cars.FIRST)[0]]
        if CarShop.goal() != [mini(n, 44), 44]: return "with %d upgrades the goal says %s" % [n, str(CarShop.goal())]
        for id in ["pickup", "convertible"]: if CarShop.for_sale(id) != (n >= 44) or CarShop.can_buy(id) != (n >= 44) or CarShop.buy(id) and n < 44: return "the %s is %sfor sale with %d upgrades" % [id, "" if CarShop.for_sale(id) else "not ", n]
        if n in [1, 31, 43, 44]:
            for id in ["pickup", "convertible"]: Game.state.parked.erase(id)
            Game.state.shop.seen = []
            Game.state.shop.told = []
            var g := await _garage({"tab": "custom"})
            var kids: Array = g.sheet.get_children()
            var says: String = _tile().accessibility_name
            if n < 44 and not says.contains("Pickup: %d of 44 upgrades" % n) or n == 44 and not says.contains("Pickup: for sale, $15,000"): return "with %d upgrades the tile says \"%s\"" % [n, says]
            var lit: bool = _tile().get_theme_stylebox("normal").get("tex") == UI.art("on")
            var line: Array = kids.filter(func(c): return c.has_meta("tells"))
            if lit != (n == 44) or line.size() != (1 if n == 44 else 0): return "with %d upgrades the tile is %slit and %d lines say so" % [n, "" if lit else "not ", line.size()]
            if n == 44 and line[0].accessibility_name != "The pickup and the convertible are for sale now": return "the line says \"%s\"" % line[0].accessibility_name
            var bad := await _fits("customize with %d" % n)
            if bad != "": return bad
            tile_first = kids.find(_tile()) <= 2
        if n == 44:      # only two were bought back into the state above, so buy no more: said once, lit until the page was open
            var g := await _garage({"tab": "custom"})
            if g.sheet.get_children().any(func(c): return c.has_meta("tells")): return "it says so a second time"
            if CarShop.news().size() != 2: return "%d cars are news" % CarShop.news().size()
            _tile().pressed.emit()
            await t._frames(3)
            if g.sel != "cars" or GarageCars.picked(g) != "pickup": return "the tile leads to %s, %s" % [g.sel, GarageCars.picked(g)]
            g._pick("")
            await t._frames(2)
            if not CarShop.news().is_empty() or _tile().get_theme_stylebox("normal").get("tex") == UI.art("on"): return "he has looked, and the tile is still lit"
            break
    if not tile_first: return "the tile is not the first thing on Customize"
    # once on sale they stay on sale, whatever a later build adds; and a car that comes later is news again
    Game.state.owned.front = [0]
    CarShop.look()
    if CarShop.goal()[0] >= 44 or not CarShop.for_sale("pickup"): return "fewer upgrades than it takes, and they are off the market again"
    var late := StandIns.make("pickup")
    late.merge({"id": "late", "name": "Van"}, true)
    Cars.lend(late)
    if CarShop.news() != ["late"] or CarShop.untold() != ["late"] or GarageCars.words(CarShop.untold()) != "The van is for sale now": return "a car that came later is no news: %s" % str(CarShop.news())
    Cars.take_back("late")
    print("TRIP shop, sale: both on sale at the 44th of 58 upgrades, not before, and for good; the tile shows the goal from the end of the guided start, is lit until he has looked, and it is said once")
    return ""

# ---------- the page: what the button says for every state a car can be in, one yellow one at most, everything big enough, and the car he looks at stands in the garage
func _page() -> String:
    var seen := 0
    for c in [      # upgrades, cash, owns, drives, looks at, what the button says, can it be pressed, is there a pin
            [31, 90000.0, [], "", "muscle", "You drive this one", false, false], [31, 90000.0, [], "", "pickup", "For sale at 44 upgrades of the muscle car. You have 31", false, false], [31, 90000.0, [], "", "convertible", "For sale at 44 upgrades of the muscle car. You have 31", false, false],
            [44, 8200.0, [], "", "pickup", "$8,200 of $15,000", false, true], [44, 15000.0, [], "", "pickup", "Buy the pickup, $15,000", true, false], [44, 14999.0, [], "", "pickup", "$14,999 of $15,000", false, true],
            [50, 21300.0, [], "", "convertible", "$21,300 of $25,000", false, true], [50, 26000.0, ["pickup"], "", "convertible", "Buy the convertible, $25,000", true, false],
            [50, 300.0, ["pickup"], "", "pickup", "Drive this one", true, false], [50, 300.0, ["pickup"], "pickup", "pickup", "You drive this one", false, false], [50, 300.0, ["pickup"], "pickup", "muscle", "Drive this one", true, false],
            [50, 300.0, ["pickup"], "pickup", "convertible", "$300 of $25,000", false, true], [58, 99999.0, ["pickup", "convertible"], "convertible", "pickup", "Drive this one", true, false]]:
        _far(c[0], c[1], "ABQ", c[2])
        if c[3] != "": MyCars.take(c[3])
        var g := await _cars(c[4])
        var what := "%d upgrades, $%d, driving the %s, looking at the %s" % [c[0], int(c[1]), Game.state.car, c[4]]
        if g.rig.car.id != c[4] or not g.rig.visible or g.cars_up.values().any(func(r): return r != g.rig and (r.visible or r.process_mode != Node.PROCESS_MODE_DISABLED)): return "%s: another car stands in the garage (%s)" % [what, g.rig.car.id]
        var under: GarageFloor = g.room.get_node_or_null("UnderTheCar")      # (the first car's shadow is painted on the floor; under any other one it is covered)
        if (under != null and under.visible) != (c[4] != Cars.FIRST) or under != null and absf(under.dark.position.z) > 0.2: return "%s: the shadow on the floor is not its own" % what
        var b := _main_button()
        if b == null or not b.accessibility_name.begins_with(c[5]) or b.disabled == c[6]: return "%s: the button says \"%s\"%s" % [what, b.accessibility_name if b else "nothing", " and cannot be pressed" if b and b.disabled else ""]
        if (t._buttons_named("Save up for the ") == 1) != c[7]: return "%s: %d pins" % [what, t._buttons_named("Save up for the ")]
        if _written(g.sheet) > 4: return "%s: %d words are written on the page" % [what, _written(g.sheet)]
        for id in ["muscle", "pickup", "convertible"]: if t._buttons_named(CarShop.name_of(id) + ", ") != 1: return "%s: %d cards for the %s" % [what, t._buttons_named(CarShop.name_of(id) + ", "), id]
        var bad := await _fits(what)
        if bad != "": return bad
        # its own dents, paint and parts are on it, and the other page's car comes back
        var look: Dictionary = Game.look() if c[4] == Game.state.car else MyCars.as_if(c[4], GarageCars.things(c[4]), func(): return Game.look())
        if g.rig.look.paint != look.paint or g.rig.look.front != look.front: return "%s: it stands there in %s with front end %d" % [what, g.rig.look.paint, int(g.rig.look.front)]
        g._pick("")
        await t._frames(2)
        if g.rig.car.id != Game.state.car or not g.rig.visible: return "%s: back on Customize the %s stands there" % [what, g.rig.car.id]
        seen += 1
    # the ones he has not looked at are put up out of sight while nothing moves, so that a tap shows them at once
    _far(50, 300.0)
    var garage := await _cars("pickup")
    var first_one: CarRig = garage.rig
    await t._frames(120)
    if garage.cars_up.size() != 3 or garage.rig != first_one or garage.cars_up.values().filter(func(r): return r.visible).size() != 1: return "after four seconds on the page %d cars are up, %d of them to be seen" % [garage.cars_up.size(), garage.cars_up.values().filter(func(r): return r.visible).size()]
    var there: CarRig = garage.cars_up.convertible
    GarageCars.look_at(garage, "convertible")
    if garage.rig != there or not there.visible or first_one.visible: return "a car that was put up ahead of time is built again"
    # six cars: a row that slides, every one can be reached, a car from the App Store says so and has nothing to press
    _far(50, 300.0)
    for k in range(3):
        var car := StandIns.make("pickup")
        car.merge({"id": "more%d" % k, "name": "More %d" % k, "had": {"how": "cash", "price": 30000.0 + k} if k > 0 else {"how": "store", "product": "x"}}, true)
        Cars.lend(car)
    for id in CarShop.all():
        var g := await _cars(id)
        var bad := await _fits("six cars, " + id)
        if bad != "": return bad
        var cards: Array = t._all_buttons(g.sheet, []).filter(func(b): return b.has_meta("on"))
        if cards.size() != 6 or not cards.any(func(b): return b.get_parent().get_parent() is ScrollContainer): return "six cars show as %d cards" % cards.size()
        if id == "more0" and (_main_button() == null or not _main_button().accessibility_name.begins_with("App Store") or not _main_button().disabled or CarShop.for_sale(id) or CarShop.buy(id)): return "a car from the App Store has a button to buy it"
    for k in range(3): Cars.take_back("more%d" % k)
    # what the dials show is what the car does
    var first: Dictionary = Cars.of(Cars.FIRST)
    for id in Cars.ready():
        if id == Cars.FIRST: continue
        for what in [["heart", Game.max_health], ["speed", Game.top_speed], ["pump", Game.full_range], ["wheel", Game.steer], ["shell", Game.ammo_max]]:
            var its: float = MyCars.as_if(id, MyCars.stock(id), what[1])
            var one: float = MyCars.as_if(Cars.FIRST, MyCars.stock(Cars.FIRST), what[1])
            var dial: float = CarShop.dials(id).filter(func(d): return d[0] == what[0])[0][1]
            if absf(its / one - dial) > 0.01: return "the dial \"%s\" of the %s stands at %.2f, and it has %.2f of what the first car has" % [what[0], id, dial, its / one]
        if CarShop.dials(id).filter(func(d): return d[0] == "ram")[0][1] >= 1.0 or first.spots.size() <= Cars.of(id).spots.size(): return "the %s rams as well as the first car, or carries as much" % id
    print("TRIP shop, page: %d states of three cars, and six side by side: the button says what can be done, one yellow one at most, and the one he looks at stands in the garage" % seen)
    return ""

# ---------- buying: two taps, the price once, stock and full in its own colour, the crew's gear along; it rolls in, a tap skips that; drive it now or keep the other one; its first parts
func _buy() -> String:
    for stay in [true, false]:
        _far(46, 21300.0)
        Game.set_paint(2)
        Game.state.health = 61.0
        Savings.toggle({"car": "pickup"})
        var g := await _cars("pickup")
        t._press("Buy the pickup")
        await t._frames(2)
        if MyCars.has("pickup") or float(Game.state.cash) != 21300.0: return "one tap bought it"
        var bad := await _fits("tap again")
        if bad != "": return bad
        if not t._press("Tap again. -$15,000"): return "the second tap is \"%s\"" % _main_button().accessibility_name
        if not MyCars.has("pickup") or float(Game.state.cash) != 6300.0 or Game.state.car != Cars.FIRST: return "it cost $%d, and he sits in the %s" % [int(21300.0 - float(Game.state.cash)), Game.state.car]
        if not Savings.pin().is_empty(): return "he has it and still saves up for it"
        var its: Dictionary = Game.state.parked.pickup
        var new := MyCars.stock("pickup")
        for k in MyCars.ITS: if str(its[k]) != str(new[k]): return "it is not as new: %s is %s" % [k, str(its[k]).left(80)]
        if int(its.paint) != -1 or float(its.health) != 80.0 or float(its.gas) != 20.0 or absf(float(its.ammo) - 1035.0) > 0.5: return "it is not whole and full, in its own colour: paint %d, %d health, %.1f gallons, %d rounds" % [int(its.paint), int(its.health), float(its.gas), int(its.ammo)]
        # it rolls in: the drawer is empty, the door goes up, it comes from outside and stands in the middle
        var a: CarArrival = g.arrival
        if a == null or not a.rolling or g.rig.car.id != "pickup" or not g.sheet.get_children().filter(func(c): return not c.is_queued_for_deletion()).is_empty(): return "it does not roll in"
        if a.slats.size() < 20 or a.old_wall == null: return "the door is not found in the room: %d slats" % a.slats.size()
        var far: float = g.rig.position.z
        var frames := 0
        var low: float = a.slats[5].position.y
        var wall: Node = a.old_wall
        if stay:
            while g.arrival.rolling and frames < 400:
                await t._frames(1)
                frames += 1
                if g.rig.position.z < far - 0.001 or g.rig.position.z > 0.001: return "it drives to %.1f" % g.rig.position.z
                if not a.under.visible or absf(a.under.dark.position.z - g.rig.position.z) > 0.2 or absf(g.room.shade.position.z - g.rig.position.z) > 0.01: return "it is at %.1f and its shadow at %.1f" % [g.rig.position.z, a.under.dark.position.z]
                if g.rig.position.z > CarArrival.WALL - 3.5 and g.rig.position.z < CarArrival.WALL + 3.5 and a.slats[1].position.y < 2.2: return "it drives through the door while that is only %.1f up" % a.slats[1].position.y
            if far > -14.0 or a.slats[5].position.y < low + 3.0 or a.slats.slice(1).any(func(s): return s.visible): return "the door did not go up, or it did not come from outside"
            var secs: float = Game.CFG.shop.arrival.door * 0.55 + Game.CFG.shop.arrival.roll + Game.CFG.shop.arrival.rest
            if secs < 2.0 or secs > 3.2 or absf(frames / 30.0 - secs) > 0.2: return "it takes %.1f seconds" % (frames / 30.0)
        else:      # a tap skips it
            await t._frames(3)
            var at: Vector2 = g.arrival.get_viewport().get_screen_transform() * g.frame.open_rect().get_center()
            t._touch(0, at, true)
            await t._frames(2)
            t._touch(0, at, false)
            await t._frames(2)
            if g.arrival == null or g.arrival.rolling: return "a tap does not skip it"
        await t._frames(2)
        if absf(g.rig.position.z) > 0.001 or not _main_button().accessibility_name.begins_with("Drive it now") or t._buttons_named("Keep driving the muscle car") != 1: return "it stands at %.2f and the page asks \"%s\"" % [g.rig.position.z, _main_button().accessibility_name]
        bad = await _fits("drive it now?")
        if bad != "": return bad
        if stay:
            t._press("Keep driving the muscle car")
            await t._frames(3)
            if g.arrival != null or Game.state.car != Cars.FIRST or float(Game.state.health) != 61.0 or g.rig.rotation.y != 0.0 or g.room.walls.north != wall: return "keeping the old one left something behind"
            if g.sel != "cars" or not _main_button().accessibility_name.begins_with("Drive this one"): return "after that the page says \"%s\"" % _main_button().accessibility_name
            continue
        t._press("Drive it now")
        await t._frames(3)
        if Game.state.car != "pickup" or g.sel != "first" or g.arrival != null or g.rig.rotation.y != 0.0 or g.rig.car.id != "pickup": return "taking it leads to \"%s\" in the %s" % [g.sel, Game.state.car]
        if not Game.owns("gloves", 1) or not Game.owns("shades", 1) or not Game.owns("handgun", 1) or Game.fitted("gloves") != 1: return "the crew left their gear behind"
        if g.room.walls.north != wall: return "the room still has its hole"
        # its first parts, one after the other: the twelve cheapest, $2,850 together, and then it says so
        var cash: float = Game.state.cash
        for n in range(12):
            if CarShop.own_parts("pickup") != n or not CarShop.bare(): return "after %d it has %d" % [n, CarShop.own_parts("pickup")]
            bad = await _fits("first parts, %d" % n)
            if bad != "": return bad
            var it := GarageCars.lit(g)
            if g.rig.look.get({"tank": "fuel", "wheels": "rim"}.get(it.slot, it.slot), null) != null and int(g.rig.look[{"tank": "fuel", "wheels": "rim"}.get(it.slot, it.slot)]) != int(it.i): return "the %s is not tried on" % it.name
            if not t._press("Buy and fit it"): return "part %d: the button says \"%s\"" % [n + 1, _main_button().accessibility_name]
            await t._frames(2)
        if roundi(cash - float(Game.state.cash)) != 2850 or CarShop.bare() or not CarShop.first_parts().is_empty(): return "its first 12 parts cost $%d" % roundi(cash - float(Game.state.cash))
        if absf(float(Game.CFG.shop.bare.keep) - 2850.0) > 200.0: return "the card says to keep $%d for parts that cost $2,850" % int(Game.CFG.shop.bare.keep)
        bad = await _fits("first parts, done")
        if bad != "": return bad
        # any paint he owns goes on it, its own is free on it, and the muscle car stands where it was left
        g._pick("paint")
        await t._frames(2)
        if not GaragePaint.groups("color")[0][1].any(func(q): return int(q.key) == -1 and q.on) or not GaragePaint.groups("color")[0][1].any(func(q): return int(q.key) == 2): return "its own colour or one he owns is not on the paint page"
        Game.set_paint(2)
        if int(Game.state.paint) != 2 or int(Game.state.parked.muscle.paint) != 2 or float(Game.state.parked.muscle.health) != 61.0: return "the paint did not go on, or the other car changed"
    # not for sale, not enough: nothing happens
    _far(43, 99999.0)
    if CarShop.buy("pickup") or MyCars.has("pickup") or float(Game.state.cash) != 99999.0: return "it can be bought before it is for sale"
    _far(44, 14999.0)
    if CarShop.buy("pickup") or MyCars.has("pickup"): return "it can be bought with too little"
    Game.state.cash = 40000.0
    if not CarShop.buy("convertible") or not CarShop.buy("pickup") or float(Game.state.cash) != 0.0 or CarShop.buy("pickup"): return "both, the dear one first, left $%d" % int(Game.state.cash)
    if CarShop.next() != "": return "he has them all, and the next one is %s" % CarShop.next()
    print("TRIP shop, buying: two taps and the price once; new, full, in its own colour, the crew's gear comes along; it rolls in through the door in under three seconds and a tap skips it; its first 12 parts cost $2,850")
    return ""

# ---------- changing there and back, with every mix of loads. Nothing gets lost, nothing costs what was not said, and what the card says is what happens
# From Albuquerque: what there is to carry. Two of each kind of goods and people, near and out of reach of a small tank, from here and from elsewhere, one that has been paid in part, one that is late, one that is too late to wait.
func _cargo() -> Array:
    return [_load(1, "trailer", "AMA", 900.0), _load(2, "trailer", "ABQ", 700.0, "ABQ"), _load(3, "trunk", "PHX", 400.0, "DEN", 60.0, 90.0), _load(4, "trunk", "DFW", 300.0, "ABQ"), _load(5, "trunk", "ELP", 800.0, "DEN", 38.0),
        _load(6, "seat", "PHX", 500.0, "DEN", 60.0, 0.0, "helpless"), _load(7, "seat", "AMA", 650.0, "ABQ", 60.0, 120.0, "helpless"), _load(8, "seat", "DFW", 450.0, "DEN", 35.0, 60.0, "armed"), _load(9, "seat", "ELP", 200.0, "DEN")]

func _count(id: int) -> Dictionary:      # where a load is: on board, on the board, waiting
    var S: Dictionary = Game.state
    var has := func(l: Array) -> int: return l.filter(func(j): return int(j.id) == id).size()
    return {"cargo": has.call(S.cargo), "board": has.call(S.board), "waiting": has.call(S.waiting)}

func _mix() -> String:
    _far(50, 5000.0, "ABQ", ["pickup", "convertible"])
    Game.state.parked.pickup.merge({"health": 44.0, "gas": 9.5, "dmg": {"hood": 0.6}, "ammo": 612.0, "paint": 1}, true)
    Game.state.parked.convertible.owned.engine = [0, 1]
    Game.state.parked.convertible.fit.engine = 1
    Game.state.health = 77.0
    Game.state.glass = {"ws": 0.6}
    var clean: Dictionary = Game.state.duplicate(true)
    var all := _cargo()
    var per := {"trailer": [null], "trunk": [null], "seat": [null]}      # what can be in each spot of the first car
    for j in all: per[j.slot].append(j)
    for j in all: if j.slot == "trunk": per.seat.append(j.duplicate(true).merged({"id": int(j.id) + 20, "slot": "seat", "name": "Second " + j.name}, true))      # (its back seat takes goods too)
    var fates := {"waits": 0, "board": 0, "gone": 0}
    var whys := {"no spot": 0, "too far": 0, "full": 0}
    var seen := 0
    for a in per.trailer: for b in per.trunk: for c in per.seat:
        for tour in [["pickup", "muscle"], ["convertible", "muscle"], ["pickup", "convertible", "pickup", "muscle"], ["convertible", "pickup", "convertible", "muscle"]]:
            if tour.size() > 2 and seen % 3 != 0:      # (the long way round for every third mix)
                continue
            Game.state = clean.duplicate(true)
            for id in ["pickup", "convertible"]:      # (every fourth time in cars that do not get far)
                Cars.of(id).share.tank = 0.6 if seen % 4 == 1 else 1.0
                Game.state.parked[id].gas = minf(float(Game.state.parked[id].gas), 20.0 * float(Cars.of(id).share.tank))
            var S: Dictionary = Game.state
            S.cargo = [a, b, c].filter(func(j): return j != null).map(func(j): return (j as Dictionary).duplicate(true))
            S.board = []
            var ids: Array = S.cargo.map(func(j): return int(j.id))
            var owed := {}
            for j in S.cargo: owed[int(j.id)] = Early.owed(j)
            var gone := []
            for to in tour:
                var from: String = S.car
                var cash := float(S.cash)
                var its := {}
                for id in MyCars.ids(): its[id] = {}
                for id in its: for k in MyCars.ITS: its[id][k] = str(GarageCars.things(id)[k] if id != from else S[k])
                var says := CarChange.left(to)
                var text := LoadCard.lines(says) if not says.is_empty() else []
                var aboard: Array = S.cargo.map(func(j): return int(j.id))
                if float(S.cash) != cash or S.car != from or not S.waiting.all(func(j): return not aboard.has(int(j.id))): return "asking what would stay behind changes something"
                if not CarChange.into(to) or S.car != to: return "he is not in the %s" % to
                var what := "%s, from the %s into the %s" % [str(aboard), from, to]
                var cost := 0.0
                for it in says:
                    cost += float(it.cost)
                    fates[it.fate] += 1
                    var id := int(it.job.id)
                    if it.why == "" or it.why.contains("%"): return "%s: no reason is given for %s" % [what, it.job.name]
                    whys["too far" if it.why.begins_with("too far") else ("full" if it.why.contains("full") else "no spot")] += 1
                    var where := _count(id)
                    var want: Dictionary = {"waits": {"cargo": 0, "board": 1, "waiting": 1}, "board": {"cargo": 0, "board": 1, "waiting": 0}, "gone": {"cargo": 0, "board": 0, "waiting": 0}}[it.fate]
                    if where != want: return "%s: %s was to be \"%s\" and is %s" % [what, it.job.name, it.fate, str(where)]
                    if it.fate == "gone": gone.append(id)
                if text.is_empty() != says.is_empty(): return "%s: the card has nothing to say" % what
                if absf(cash - float(S.cash) - cost) > 0.01: return "%s: it cost $%.0f, the card said $%.0f" % [what, cash - float(S.cash), cost]
                for id in aboard: if not says.any(func(it): return int(it.job.id) == id) and _count(id) != {"cargo": 1, "board": 0, "waiting": 0}: return "%s: %d did not come along, and nobody said so" % [what, id]
                # what is on board has a spot of this car for itself, and gets where it goes
                var spots: Array = S.cargo.map(func(j): return j.slot)
                for j in S.cargo:
                    if not PLACES[to].has(j.slot) or spots.count(j.slot) != 1 or not MyCars._gets_there(j): return "%s: %s rides in \"%s\"" % [what, j.name, j.slot]
                    if to == "convertible" and j.person != "": return "%s: a passenger in the convertible" % what
                # the trailer stays on wherever it can be brought, and of the others the one worth most a mile comes along
                for it in says:
                    if Spots.what(it.job) == "trailer" and not it.why.begins_with("too far"): return "%s: the trailer stayed behind: %s" % [what, it.why]
                    if it.why.contains("full"): for j in S.cargo: if j.slot != "trailer" and MyCars.worth(j) < MyCars.worth(it.job) - 0.001: return "%s: %s stayed behind for %s, which is worth less a mile" % [what, it.job.name, j.name]
                # nothing was repaired, filled or swapped: every car has what it had, the two crew's things aside
                for id in its:
                    for k in MyCars.ITS:
                        if k in ["owned", "fit"]: continue
                        var now := str(GarageCars.things(id)[k] if id != S.car else S[k])
                        if now != its[id][k]: return "%s: the %s's %s was %s and is %s" % [what, id, k, its[id][k], now]
            # home again in the first car: whatever is not gone is here, once, and still owes what it owed
            for id in ids:
                var n := _count(id)
                if gone.has(id): continue
                if n.cargo + maxi(n.board, n.waiting) != 1: return "after %s load %d is %s" % [str(tour), id, str(n)]
            for j in S.cargo + S.waiting: if absf(Early.owed(j) - float(owed[int(j.id)])) > 0.01: return "after %s %s owes $%.0f, not $%.0f" % [str(tour), j.name, Early.owed(j), owed[int(j.id)]]
            for j in S.waiting: if j.from == "ABQ": return "%s was taken on here and waits here" % j.name
            if S.waiting.any(func(j): return j.waits != "ABQ"): return "something waits in another town"
            # and everything that waits can be put back on, for nothing
            var had := float(S.cash)
            for j in S.waiting.duplicate(): if Depot.can_take(j) and not Game.take_job(int(j.id)): return "%s cannot be picked up again" % j.name
            if float(S.cash) != had: return "picking them up again cost something"
        seen += 1
    for k in fates: if fates[k] < 20: return "of all these mixes only %d ended \"%s\"" % [fates[k], k]
    for k in whys: if whys[k] < 20: return "of all these mixes only %d were \"%s\"" % [whys[k], k]
    print("TRIP shop, changing: %d mixes of loads there and back between three cars: %d waited, %d went back on the board, %d were too late to wait; each with its reason (%d no spot, %d too far, %d full), what the card said is what happened, and no car lost or gained a scratch" % [seen, fates.waits, fates.board, fates.gone, whys["no spot"], whys["too far"], whys["full"]])
    return ""

# ---------- the card: it comes before anything happens, says what, how much, why and what becomes of it; keep, or change anyway. Nothing that fits brings it up
func _card() -> String:
    _far(50, 5000.0, "ABQ", ["convertible"])
    Game.state.cargo = [_load(1, "seat", "OKC", 1785.0, "PHX", 44.0, 0.0, "helpless")]
    for how in ["Keep the muscle car", "Back to the garage"]:
        var g := await _cars("convertible")
        t._press("Drive this one")
        await t._frames(2)
        var card := _card_up()
        if card == null or Game.state.car != "muscle" or Game.state.cargo.size() != 1: return "with a prisoner on board the convertible is taken without a word"
        var says := " / ".join(_words(card))
        for want in ["1 load won't fit", "Prisoner 1 to Oklahoma City", "$1,785", "the convertible has no place for a passenger", "Waits for you in Albuquerque", "Due Day 44", "Gone after Day 48: -$180"]:
            if not says.contains(want): return "the card does not say \"%s\": %s" % [want, says]
        if t._buttons_named("Switch, leave him here") != 1: return "there is no button to change anyway"
        if _written(card) > 6: return "%d words are written on the card" % _written(card)
        var bad := _looked("the card", card.box, Rect2(0, 0, 390, 400), 100.0)
        if bad != "" and not bad.contains("yellow"): return bad      # (the page behind it has its yellow one, in the dark)
        if card.card.get_global_rect().position.y < 0.0 or card.card.get_global_rect().end.y > 844.0: return "the card is taller than the screen"
        if not t._press(how): return "no \"%s\"" % how
        await t._frames(2)
        if _card_up() != null or Game.state.car != "muscle" or Game.state.cargo.size() != 1 or not Game.state.waiting.is_empty(): return "\"%s\" changed something" % how
        g._pick("")
    # change anyway
    await _cars("convertible")
    t._press("Drive this one")
    await t._frames(2)
    t._press("Switch, leave him here")
    await t._frames(3)
    if _card_up() != null or Game.state.car != "convertible" or not Game.state.cargo.is_empty() or Game.state.waiting.size() != 1 or float(Game.state.cash) != 5000.0: return "changing anyway did not leave him here for free"
    if t.main.current.rig.car.id != "convertible" or not _main_button().accessibility_name.begins_with("You drive this one"): return "after that the %s stands there and the button says \"%s\"" % [t.main.current.rig.car.id, _main_button().accessibility_name]
    # back in the muscle car: nothing to leave, no card
    await _cars("muscle")
    t._press("Drive this one")
    await t._frames(2)
    if _card_up() != null or Game.state.car != "muscle": return "a card comes up with nothing to say"
    # several, each with what becomes of it; it still fits the screen
    for S in [Game.state]:
        S.waiting = []
        S.board = []
        S.cargo = [_load(2, "trunk", "PHX", 400.0, "ABQ", 60.0, 90.0), _load(3, "seat", "OKC", 1500.0, "PHX", 34.0, 0.0, "armed"), _load(4, "trailer", "AMA", 900.0)]
    Cars.of("convertible").share.tank = 0.1
    var out := CarChange.left("convertible")
    if out.map(func(it): return it.fate) != ["gone", "waits", "board"]: return "of three loads it says %s" % str(out.map(func(it): return "%s %s" % [it.job.name, it.fate]))
    await _cars("convertible")
    t._press("Drive this one")
    await t._frames(2)
    var says := " / ".join(_words(_card_up()))
    for want in ["3 loads won't fit", "Too late to wait: dropped for $150", "Goes back on the board here, and so does what it paid on the way: -$90", "Gone after Day 64: -$90", "too far for the convertible's tank", "Switch without them"]:
        if not says.contains(want): return "the card for three does not say \"%s\": %s" % [want, says]
    if _card_up().card.get_global_rect().position.y < 0.0 or _card_up().card.get_global_rect().end.y > 844.0: return "the card for three is taller than the screen (%d)" % int(_card_up().card.size.y)
    # drawn on its two buttons: who rides along with the one, and what becomes of whom with the other
    var signs := [["seat", "cross"], ["trailer", "pin"], ["trunk", "swap"]]
    for b in _card_up().find_children("*", "Button", true, false):
        if b.accessibility_name.begins_with("Keep") and [b.get_meta("aboard"), b.get_meta("stays")] != [signs, []]: return "on Keep it is drawn that %s ride along and %s stay" % [str(b.get_meta("aboard")), str(b.get_meta("stays"))]
        if b.accessibility_name.begins_with("Switch") and [b.get_meta("aboard"), b.get_meta("stays")] != [[], signs]: return "on Switch it is drawn that %s ride along and %s stay" % [str(b.get_meta("aboard")), str(b.get_meta("stays"))]
    var cash: float = Game.state.cash
    t._press("Switch without them")
    await t._frames(2)
    if absf(cash - float(Game.state.cash) - 240.0) > 0.01: return "leaving three behind cost $%d, the card said $240" % int(cash - float(Game.state.cash))
    print("TRIP shop, card: which load, what it pays, why it does not fit and what becomes of it, before anything happens; keep, or change anyway; for three loads it still fits the screen")
    return ""

func _words(n: Node) -> Array:
    var out := []
    if n is Label: out.append(n.text)
    if n is Button: out.append(n.accessibility_name if n.text == "" else n.text)
    elif n is Control and n.accessibility_name != "": out.append(n.accessibility_name)      # (drawn, with its words for who has the screen read out)
    for c in n.get_children(): out.append_array(_words(c))
    return out

# ---------- a load that waits: there and nowhere else, first of all; picked up and taken off again for nothing; delivered later; forgotten, with the fee
func _drive(to: String, how := "arrive") -> Dictionary:      # a run without driving it: to that depot, over everything on the way
    Game.pending_run = Game.route(Game.state.at, to)
    Game.pending_run.final = to
    return Game.finish_run(how, {"driven": float(Game.pending_run.miles) * (1.0 if how == "arrive" else 0.6), "stop": to})

func _wait() -> String:
    _far(50, 5000.0, "ABQ", ["convertible"])
    var man := _load(1, "seat", "OKC", 1785.0, "PHX", 60.0, 0.0, "helpless")
    Game.state.cargo = [man, _load(2, "trunk", "PHX", 400.0)]
    CarChange.into("convertible")
    if _ids(Game.state.waiting) != [1] or Game.state.waiting[0].waits != "ABQ" or _ids(Game.state.cargo) != [2]: return "the prisoner does not wait in Albuquerque: %s" % str(Game.state.waiting)
    # still in the car that has no seat for him: the page says that he is here, and leads to the car that has
    var g := await _garage({"tab": "jobs"})
    var bad := await _fits("jobs with one waiting that does not fit")
    if bad != "": return bad
    if t._buttons_named("Prisoner 1 waits here for the muscle car") != 1 or Game.take_job(1): return "Jobs does not say who waits here"
    t._press("Prisoner 1 waits here")
    await t._frames(3)
    if g.sel != "cars" or GarageCars.picked(g) != "muscle": return "that line leads to \"%s\"" % g.sel
    # on another depot's board he is not, the map marks where he is, and the depot's own drawer says so
    _drive("PHX")
    if Game.state.at != "PHX" or Game.state.board.any(func(j): return int(j.id) == 1) or _ids(Game.state.waiting) != [1]: return "he turns up in Phoenix"
    t.main.go("map", {})
    await t._frames(4)
    var m: Node = t.main.current
    m._select("", false)
    await t._frames(2)
    var marks: Array = m.jobs.tickets.filter(func(q): return q.get("wait", false))
    if marks.size() != 1 or marks[0].town != "ABQ" or not marks[0].text.contains("$1,785"): return "the map marks %s" % str(marks)
    if m.jobs.tapped(m._to_screen(m._town_pos("ABQ")) + marks[0].at) != "ABQ": return "a tap on the mark leads to \"%s\"" % m.jobs.tapped(m._to_screen(m._town_pos("ABQ")) + marks[0].at)
    m._select("ABQ", false)
    await t._frames(2)
    if not " / ".join(_words(m.sheet)).contains("Prisoner 1 waits there until day 64"): return "the depot's drawer does not say who waits there"
    bad = t._menu_ok("map to a depot where one waits", m.sheet, m.frame.open_rect())
    if bad != "": return bad
    # back there in the muscle car: first on the page, with the tag, lit, and Load takes him
    CarChange.into("muscle")
    _drive("ABQ")
    if int(Game.state.board[0].id) != 1 or Game.state.board.filter(func(j): return int(j.id) == 1).size() != 1: return "he is not first on the board, once"
    g = await _garage({"tab": "jobs"})
    if g._filling() != "seat" or int(g._board_in_order("seat")[0].id) != 1: return "Jobs opens on \"%s\"" % g._filling()
    if not " / ".join(_words(g.sheet)).contains("waits for you"): return "his tag does not say that he waits"
    bad = await _fits("jobs with one waiting")
    if bad != "": return bad
    t._press("Load Prisoner 1")
    await t._frames(3)
    if _ids(Game.state.cargo) != [1] or not Game.state.waiting.is_empty() or Game.state.board.any(func(j): return int(j.id) == 1): return "taking him left %s" % str(_count(1))
    # taken off again before leaving: he waits on, for nothing
    var cash: float = Game.state.cash
    g._pick("seat")
    await t._frames(2)
    if Game.drop_fee(Game.slot_job("seat")) != 0.0: return "taking him off again is said to cost $%d" % int(Game.drop_fee(Game.slot_job("seat")))
    if t._buttons_named("Drop it") != 0 or not t._press("Take it off"): return "on the spot he comes off as \"%s\"" % str(_words(g.sheet))
    if _count(1) != {"cargo": 0, "board": 1, "waiting": 1} or float(Game.state.cash) != cash: return "taken off again he is %s, for $%d" % [str(_count(1)), int(cash - float(Game.state.cash))]
    # driven off with, he is a load like any other: leaving him somewhere else costs what it does today
    Game.take_job(1)
    _drive("AMA")
    var j: Dictionary = Game.state.cargo[0]
    if j.has("waits") or Game.drop_fee(j) != Early.paid(j) + 180.0: return "after driving off with him dropping him costs $%d" % int(Game.drop_fee(j))
    var paid := Early.paid(j)
    cash = Game.state.cash
    # and he can wait again, in the next town, with what he has paid already
    CarChange.into("convertible")
    if Game.state.waiting[0].waits != "AMA" or Early.paid(Game.state.waiting[0]) != paid or float(Game.state.cash) != cash: return "waiting a second time is not like the first"
    # the save: all of it comes back, and the board of that town has him once
    var was: Dictionary = Game.state.waiting[0].duplicate()
    Game.save_game()
    if not Game.load_game() or not _same(Game.state.waiting[0], was) or _count(1) != {"cargo": 0, "board": 1, "waiting": 1}: return "after a restart he is %s" % str(_count(1))
    CarChange.into("muscle")
    if not Game.take_job(1) or _count(1) != {"cargo": 1, "board": 0, "waiting": 0}: return "after a restart he cannot be picked up: %s, %s" % [str(_count(1)), str(Game.state.board.map(func(q): return int(q.id)))]
    # his spot is full: the page says so
    Game.state.cargo = []
    CarChange.into("muscle")
    Game.state.cargo = [_load(5, "seat", "OKC", 300.0)]
    Game.state.waiting = [_load(6, "seat", "OKC", 900.0).merged({"waits": Game.state.at})]
    Game.refresh_board()
    await _garage({"tab": "jobs"})
    if t._buttons_named("Cooler 6 waits here") != 1: return "with his spot full Jobs says %s" % str(_words(t.main.current.sheet)).left(200)
    print("TRIP shop, waiting: first on the board of the town it waits in and on no other, marked on the map, picked up and put back for nothing, a load like any other once you have left with it, and all of it in the save")
    return ""

# ---------- how it ends: paid late at its drop as today, or given up after the fourth day it is late, with the fee dropping it would have cost and a line on the board
func _late() -> String:
    for late in [0, 2, 4]:
        _far(50, 5000.0, "ABQ", ["convertible"])
        Game.state.cargo = [_load(1, "seat", "OKC", 1000.0, "PHX", 50.0, 0.0, "helpless")]
        CarChange.into("convertible")
        CarChange.into("muscle")
        Game.state.day = 50.0 + late - Game.run_days(Game.depot_miles("ABQ", "OKC"))
        Game.take_job(1)
        var cash: float = Game.state.cash
        var sum := _drive("OKC")
        var want: float = 1000.0 * [1.0, 0.7, 0.4][late / 2]
        if sum.delivered.size() != 1 or absf(float(sum.delivered[0].net) - want) > 0.01 or absf(float(Game.state.cash) - cash - want) > 0.01: return "%d days late it paid $%s, not $%d" % [late, str(sum.delivered.map(func(d): return d.net)), int(want)]
    # given up: not before the fourth day after it was due is over ("Gone after Day 54"), wherever he is by then, also at the depot where it was taken on
    for c in [["PHX", 3.5, 0.0, false], ["PHX", 4.0, 0.0, false], ["ABQ", 4.5, 0.0, false], ["PHX", 5.0, 0.0, true], ["DEN", 9.0, 90.0, true], ["ABQ", 5.0, 0.0, true]]:
        _far(50, 5000.0, "ABQ", ["convertible"])
        Game.state.cargo = [_load(1, "seat", "OKC", 1000.0, "PHX", 50.0, c[2], "helpless")]
        CarChange.into("convertible")
        var fee := Game.drop_fee(_load(1, "seat", "OKC", 1000.0, "PHX", 50.0, c[2], "helpless"))      # what dropping it costs today, in a town it does not come from
        if fee != 100.0 + c[2]: return "dropping it costs $%d" % int(fee)
        var from: String = "FLG" if c[0] != "FLG" else "ABQ"
        Game.state.at = from
        Game.state.day = 50.0 + float(c[1]) - Game.run_days(Game.depot_miles(from, c[0]))
        var cash: float = Game.state.cash
        var sum := _drive(c[0])
        var gone: bool = Game.state.waiting.is_empty()
        if gone != c[3]: return "%.1f days after it was due it is %s (in %s)" % [c[1], "gone" if gone else "still waiting", c[0]]
        if absf(cash - float(Game.state.cash) - (fee if gone else 0.0)) > 0.01: return "given up it cost $%d, not $%d" % [int(cash - float(Game.state.cash)), int(fee)]
        if sum.given_up.size() != int(gone) or gone and (sum.given_up[0].fee != fee or sum.given_up[0].town != "ABQ"): return "the run says %s" % str(sum.given_up)
        if gone and Game.state.board.any(func(j): return int(j.id) == 1): return "given up, and still on the board"
        if not gone and (c[0] == "ABQ") != Game.state.board.any(func(j): return int(j.id) == 1): return "it still waits, but not on its board"
    # the days of a wreck, an empty tank and a run called off count too, and the board after the run has a line for it
    for how in ["wreck", "gas", "quit", "arrive"]:
        _far(50, 5000.0, "FLG", ["convertible"])
        Game.state.waiting = [_load(1, "seat", "OKC", 1000.0, "PHX", 50.0, 0.0, "helpless").merged({"waits": "DEN"})]
        Game.state.day = 54.5
        var s: RunSummary = await load("res://scripts/trip_test_depot.gd").new(t)._end(how)
        var says := " / ".join(_words(s.list))
        if not Game.state.waiting.is_empty() or not says.contains("Prisoner 1") or not says.contains("too late") or not says.contains("-$100"): return "after \"%s\" the board says %s" % [how, says]
        if absf(s.net - (float(Game.state.cash) - 5000.0)) > 0.01: return "the total of the run leaves the fee out"
    # there is no cheaper way out of a load: whatever is left behind is either still owed, or was paid for as dropping it would have been
    print("TRIP shop, late: a load that waited pays 100, 70 and 40 percent on time, two and four days late; when the fourth day is over it is gone and costs what dropping it would have, with a line on the board")
    return ""

# ---------- auto-pick: what waits comes first; after a change of cars it picks again for the other car, without a card, and what he took off himself stays off
func _auto() -> String:
    var first := 0
    var again := 0
    for n in range(24):
        seed(7700 + n)
        _far(50, 5000.0, ["ABQ", "DEN", "OKC", "DFW", "ATL", "CHI"][n % 6], ["pickup", "convertible"])
        Game.state.settings.auto_pick = true
        var at: String = Game.state.at
        var near: Array = Game.towns.keys().filter(func(id): return Game.towns[id].depot and id != at and Game.depot_miles(at, id) < 420.0)
        var cheap := _load(1, ["seat", "trunk"][n % 2], near[n % near.size()], 90.0)      # (nobody would pick it for its pay)
        cheap.waits = at
        Game.state.waiting = [cheap]
        Game.state.board = []
        Game.refresh_board()
        Game.state.auto = AutoPick.fresh()
        AutoPick.visit()
        if not Game.state.cargo.any(func(j): return int(j.id) == 1) or not Game.state.waiting.is_empty(): return "in %s auto-pick left what waits there on the board" % at
        first += 1
        var mine: Array = _ids(Game.state.cargo)
        # another car: no card, whatever was picked for the first one is picked anew, and the one that waited is still the first choice
        for to in ["convertible", "pickup", "muscle"]:
            if not CarChange.left(to).is_empty(): return "a card for what auto-pick loaded a moment ago"
            var cash: float = Game.state.cash
            CarChange.into(to)
            if float(Game.state.cash) != cash: return "picking again cost something"
            var spot := Spots.of(cheap)
            if spot != "" and not Game.state.cargo.any(func(j): return int(j.id) == 1): return "in the %s it does not pick what waits there first" % to
            if not Game.state.cargo.all(func(j): return AutoPick.picked(j)) or not Game.state.auto.done: return "in the %s something is on board that nobody picked" % to
            var all: Array = Game.state.cargo + Game.state.board
            for q in all: if all.filter(func(o): return int(o.id) == int(q.id)).size() != 1: return "in the %s load %d is there twice" % [to, int(q.id)]
            for q in Game.state.waiting: if not Game.state.board.any(func(o): return int(o.id) == int(q.id)): return "what waits here is not on the board"
        if _ids(Game.state.cargo) != mine: again += 1
        # one from elsewhere is his: that one brings up the card, and does not lose its spot to what is picked
        Game.state.cargo = [_load(50, "seat", near[0], 120.0, "PHX" if at != "PHX" else "FLG", 60.0, 0.0, "helpless")]
        AutoPick.again([])
        if CarChange.left("convertible").map(func(it): return int(it.job.id)) != [50]: return "with a passenger from elsewhere the card is about %s" % str(CarChange.left("convertible").map(func(it): return it.job.name))
        CarChange.into("pickup")
        if Game.slot_job("seat") == null or int(Game.slot_job("seat").id) != 50: return "a load he brought lost its seat to one that was picked for him"
    if again > 4: return "back in the first car it picked something else %d times of 24" % again
    # what he took off himself stays off after a change
    seed(7801)
    _far(50, 5000.0, "ABQ", ["pickup"])
    Game.state.settings.auto_pick = true
    Game.refresh_board()
    AutoPick.visit()
    if Game.state.cargo.is_empty(): return "nothing was picked in Albuquerque"
    var off: Array = Game.state.cargo.map(func(j): return int(j.id))
    for j in Game.state.cargo.duplicate(): Game.drop_load(j)
    CarChange.into("pickup")
    if Game.state.cargo.any(func(j): return off.has(int(j.id))): return "what he took off is back on board after the change"
    # switched off, it keeps its hands off
    Game.state.settings.auto_pick = false
    Game.state.cargo = []
    CarChange.into("muscle")
    if not Game.state.cargo.is_empty(): return "switched off, it loads after a change of cars"
    print("TRIP shop, auto-pick: %d times what waited came first, though it paid least; after a change of cars it picks again for that one, never touches a load he brought, and leaves off what he took off" % first)
    return ""

# ---------- the boards go by the car you drive: three jobs at least that it can take, everywhere, bare or finished, towing or not; and the line about another car
func _boards() -> String:
    var depots: Array = Game.towns.keys().filter(func(id): return Game.towns[id].depot)
    var looked := 0
    var least := 99
    var for_others := 0
    var towed := 0
    var lines := 0
    for car in ["muscle", "pickup", "convertible"]:
        for tank in [0, 2]:
            for i in range(depots.size()):
                seed(8800 + i + tank * 100)
                _far(0, 500.0, depots[i], ["pickup", "convertible"])
                if car != "muscle": MyCars.take(car)
                Game.state.owned.tank = range(tank + 1)
                Game.state.fit.tank = tank
                Game.state.cargo = [_load(1, "trailer", _next_to(depots[i]), 500.0)] if i % 3 == 0 else []
                if not Game.state.cargo.all(func(j): return Game.job_reach(j).ok): Game.state.cargo = []      # (nobody gets there with a trailer on that tank)
                towed += Game.state.cargo.size()
                Game.refresh_board()
                var can: Array = Game.state.board.filter(Boards.fits)
                least = mini(least, can.size())
                if can.size() < 3: return "%s has %d jobs for the %s%s with tank %d" % [Game.towns[depots[i]].name, can.size(), CarShop.called(car), ", towing," if not Game.state.cargo.is_empty() else "", tank]
                var spots: Array = can.map(func(j): return Spots.of(j))
                if spots.any(func(s): return not PLACES[car].has(s)): return "the %s has no %s" % [car, str(spots)]
                looked += 1
                var out: Array = Game.state.board.filter(func(j): return not Boards.fits(j))
                if car != "muscle": for_others += out.size()
                if Game.state.cargo.is_empty():      # (a trailer puts some of them out of reach for the moment)
                    for j in out: if Boards.who_takes(j) == "": return "a job on the board in %s that none of his cars can take: %s" % [depots[i], j.name]
                    if out.size() > int(Game.CFG.shop.others[1]): return "%d jobs in %s are for another car" % [out.size(), depots[i]]
                if _ids(Game.state.board).size() != Game.state.board.map(func(j): return int(j.id)).reduce(func(a, id): return a if a.has(id) else a + [id], []).size(): return "two jobs with one number"
                # changing here: the other car gets its three as well, and going back does not bring new ones
                if i % 6 == 0:
                    var to: String = "convertible" if car != "convertible" else "pickup"
                    CarChange.into(to)
                    if Game.state.board.filter(Boards.fits).size() < 3: return "after changing in %s there are %d jobs for the %s" % [depots[i], Game.state.board.filter(Boards.fits).size(), to]
                    var n: int = Game.state.board.size()
                    for k in range(3):
                        CarChange.into(car)
                        CarChange.into(to)
                    if Game.state.board.size() > n: return "changing back and forth fills the board: %d jobs, then %d" % [n, Game.state.board.size()]
    if for_others < 20: return "only %d jobs for the cars at home on all these boards" % for_others
    # with one car there is never one it has no spot for
    for i in range(depots.size()):
        _far(0, 500.0, depots[i])
        if Game.state.board.any(func(j): return Spots.of(j) == ""): return "with one car there is a job nobody can take in %s" % depots[i]
    # the line: how many more, for which car, and where it leads
    _far(50, 5000.0, "ABQ", ["convertible", "pickup"])
    MyCars.take("convertible")
    Game.state.board = [_load(11, "trunk", "PHX", 100.0, "ABQ"), _load(12, "seat", "PHX", 100.0, "ABQ", 60.0, 0.0, "helpless"), _load(13, "seat", "ELP", 100.0, "ABQ", 60.0, 0.0, "armed")]
    for c in [[2, "2 more fit the "], [1, "1 more fits the "], [0, ""]]:
        while Game.state.board.size() > c[0] + 1: Game.state.board.pop_back()
        var g := await _garage({"tab": "jobs"})
        if t._buttons_named(" more fit") != (1 if c[0] > 0 else 0) or c[0] > 0 and t._buttons_named(c[1]) != 1: return "with %d jobs for another car Jobs says %s" % [c[0], str(_words(g.sheet)).left(200)]
        var bad := await _fits("jobs, %d for another car" % c[0])
        if bad != "": return bad
        if c[0] == 0: break
        t._press(" more fit")
        await t._frames(3)
        if g.sel != "cars" or not GarageCars.picked(g) in ["muscle", "pickup"]: return "the line leads to \"%s\"" % g.sel
        lines += 1
    if towed < 40: return "only %d of %d boards with a trailer on the hitch" % [towed, looked]
    print("TRIP shop, boards: %d boards in three cars, bare and with the big tank, %d of them towing: never fewer than %d jobs to take; %d more were for a car at home, one line says so and leads there" % [looked, towed, least, for_others])
    return ""

func _next_to(town: String) -> String:
    var near: Array = Game.towns.keys().filter(func(id): return Game.towns[id].depot and id != town)
    near.sort_custom(func(a, b): return Game.depot_miles(town, a) < Game.depot_miles(town, b))
    return near[0]

# ---------- the tag after a run names a car when the cash is there, the pin saves up for one and comes along when he changes, and the marks are green
func _tag() -> String:
    for c in [[43, 90000.0, [], ""], [44, 14999.0, [], ""], [44, 15001.0, [], "Pickup"], [44, 26000.0, [], "Convertible"], [44, 26000.0, ["convertible"], "Pickup"], [58, 90000.0, ["pickup", "convertible"], ""]]:
        _far(c[0], c[1], "FLG", c[2])
        Game.state.extras = Game.CFG.extras.keys()
        var it := Depot.afford()
        if (it.get("name", "") if it.has("car") else "") != c[3]: return "with %d upgrades and $%d the tag names %s" % [c[0], int(c[1]), str(it)]
        if CarShop.any() != (c[3] != ""): return "the green mark is wrong with $%d" % int(c[1])
    _far(44, 15001.0, "FLG")
    Game.state.health = 20.0      # Service comes first
    if Depot.afford().has("car"): return "the tag forgets what Service costs"
    _far(44, 16000.0, "FLG")
    await load("res://scripts/trip_test_depot.gd").new(t)._end("arrive")
    if not t._press("You can buy the Pickup, $15,000"): return "no tag for the pickup after a run"
    await t._frames(4)
    if t.main.screen != "garage" or t.main.current.sel != "cars" or GarageCars.picked(t.main.current) != "pickup": return "the tag leads to \"%s\"" % t.main.current.get("sel")
    # the pin
    _far(44, 8200.0, "FLG", [])
    await _cars("pickup")
    t._press("Save up for the Pickup")
    await t._frames(2)
    if Savings.pin() != {"car": "pickup"} or Savings.cost(Savings.pin()) != 15000.0 or t._buttons_named("Stop saving for the Pickup") != 1: return "the pin is %s" % str(Savings.pin())
    t.main.current._pick("")
    await t._frames(2)
    if t._buttons_named("Saving for the Pickup: $8,200 of $15,000") != 1: return "Customize does not show how far he is"
    t._press("Saving for the Pickup: $8,200")
    await t._frames(2)
    if t.main.current.sel != "cars" or GarageCars.picked(t.main.current) != "pickup": return "the bar leads to \"%s\"" % t.main.current.sel
    Game.save_game()
    if not Game.load_game() or Savings.pin().get("car", "") != "pickup": return "the pin is not in the save"
    Game.state.cash = 15500.0
    if Depot.afford().get("car", "") != "pickup" or not Depot.afford().get("pin", false): return "saved up, the tag says %s" % str(Depot.afford())
    # one at a time: a part's pin takes its place, and a car's comes along into another car while a part's stays with its own
    Savings.toggle({"slot": "engine", "i": 3})
    if Savings.pin().has("car"): return "two pins"
    _far(44, 8200.0, "FLG", ["pickup"])
    Savings.toggle({"car": "convertible"})
    Game.state.parked.pickup.pin = {"slot": "gun", "i": 1}
    CarChange.into("pickup")
    if Savings.pin() != {"car": "convertible"} or not Game.state.parked.muscle.pin.is_empty(): return "saving up for the convertible got lost on the way into the pickup: %s" % str(Savings.pin())
    Savings.toggle({"slot": "gun", "i": 1})
    CarChange.into("muscle")
    if not Savings.pin().is_empty() or Game.state.parked.pickup.pin.get("slot", "") != "gun": return "a part's pin does not stay with its car"
    for bad in [{"car": "nothing"}, {"car": "muscle"}, {"car": 3}, {"car": "pickup"}]:
        Game.state.pin = bad
        Savings.tidy()
        if not Savings.pin().is_empty(): return "a pin on %s stays" % str(bad)
    print("TRIP shop, tag: after a run it names the car the cash pays for once Service is paid; the pin saves up for one, is in the save and comes along when he changes cars")
    return ""

# ---------- a wreck is one car's: the others stand where they stood
func _wreck() -> String:
    for car in ["muscle", "pickup"]:
        _far(50, 5000.0, "FLG", ["pickup", "convertible"])
        Game.state.parked.pickup.merge({"health": 41.0, "gas": 3.0, "dmg": {"qL": 0.4}}, true)
        if car != "muscle": MyCars.take(car)
        Game.state.waiting = [_load(3, "trunk", "OKC", 500.0).merged({"waits": "DEN"})]
        Game.state.cargo = [_load(1, "trailer", "ABQ", 900.0)]
        var parked := JSON.stringify(Game.state.parked)
        var waiting := JSON.stringify(Game.state.waiting)
        var sum := _drive("ABQ", "wreck")
        if sum.kind != "wreck" or not Game.state.cargo.is_empty() or Game.state.dmg.is_empty(): return "that was no wreck"
        if JSON.stringify(Game.state.parked) != parked: return "a wreck in the %s changed a parked car" % car
        if JSON.stringify(Game.state.waiting) != waiting: return "a wreck in the %s changed what waits in Denver" % car
        Game.repair()
        if JSON.stringify(Game.state.parked) != parked: return "a repair of the %s changed a parked car" % car
        var hurt: float = Game.state.parked.pickup.health if car == "muscle" else Game.state.health
        if car == "muscle" and hurt != 41.0: return "parking repaired the pickup"
    print("TRIP shop, wreck: only the car it happened to; parking and Service leave the others as they are")
    return ""

# ---------- a bare car into tougher country: said once, nothing is locked. Not for the first car, not at home, not with its first parts on
func _risk() -> String:
    var need := int(Game.CFG.shop.bare.first)
    for c in [["pickup", 0, "DEN", true], ["pickup", need - 1, "DEN", true], ["pickup", need, "DEN", false], ["pickup", 0, "PHX", false], ["convertible", 0, "DEN", true], ["muscle", 0, "DEN", false]]:
        _far(0, 5000.0, "ABQ", ["pickup", "convertible"])
        if c[0] != "muscle": MyCars.take(c[0])
        TryShop.buy_cheapest(0)
        for n in range(c[1]):
            var it: Dictionary = CarShop.first_parts(1)[0]
            Game.state.cash = 9999.0
            Game.buy_part(it.slot, int(it.i))
        Game.state.merge({"cash": 5000.0, "health": Game.max_health(), "board": []}, true)
        for slot in MyCars.CREW: Game.state.owned[slot] = [0, 1]      # (what the crew wears does not count)
        t.main.go("map", {})
        await t._frames(4)
        var m: Node = t.main.current
        m._select(c[2], false)
        await t._frames(2)
        m._drive(false)
        await t._frames(3)
        var cards: Array = m.get_children().filter(func(n): return n is MapAlong and not n.is_queued_for_deletion()) if t.main.screen == "map" else []
        var what := "the %s with %d parts to %s" % [c[0], c[1], c[2]]
        if (cards.size() == 1) != c[3]: return "%s: %s" % [what, "no word" if c[3] else "a warning"]
        if not c[3]: continue
        if not cards[0].bare.is_empty() != c[3] or t._buttons_named("The %s has %d of its first %d upgrades" % [CarShop.called(c[0]), c[1], need]) != 1: return "%s: the card says %s" % [what, str(_words(cards[0].box))]
        var bad := _looked(what, cards[0].box, Rect2(0, 0, 390, 400), 100.0)
        if bad != "" and not bad.contains("yellow"): return bad
        if c[1] > 0:      # the way to its first parts
            t._press("See its first parts")
            await t._frames(4)
            if t.main.screen != "garage" or t.main.current.sel != "first": return "%s: the button leads to %s" % [what, t.main.screen]
        else:      # and no lock
            if not t._press("Drive anyway"): return "%s: he cannot drive anyway" % what
            await t._frames(4)
            if t.main.screen != "run": return "%s: Drive anyway leads to %s" % [what, t.main.screen]
    # in rough shape as well: one card for both, and Fix comes first. Without cash it says so and lets him go
    _far(0, 5000.0, "ABQ", ["pickup"])
    MyCars.take("pickup")
    for cash in [5000.0, 60.0]:
        Game.state.merge({"cash": cash, "health": 20.0 if cash > 100.0 else Game.max_health(), "board": []}, true)
        t.main.go("map", {})
        await t._frames(4)
        t.main.current._select("DEN", false)
        t.main.current._drive(false)
        await t._frames(3)
        var says := str(_words(t.main.current.get_children().filter(func(n): return n is MapAlong)[0].box))
        if cash > 100.0 and not (says.contains("Rough shape") and says.contains("Fix and drive") and says.contains("of its first")): return "hurt and bare, the card says %s" % says
        if cash < 100.0 and (says.contains("See its first parts") or not says.contains("Drive anyway") or not says.contains("of its first")): return "bare and broke, the card says %s" % says
    # how hard it gets goes by the car he drives
    _far(58, 5000.0, "ABQ", ["pickup"])
    var hard := [Game.zombie_count_mult(), Game.hurt_mult(), Game.zombie_tough_mult()]
    MyCars.take("pickup")
    var easy := [Game.zombie_count_mult(), Game.hurt_mult(), Game.zombie_tough_mult()]
    _far(0, 5000.0)
    var new := [Game.zombie_count_mult(), Game.hurt_mult(), Game.zombie_tough_mult()]
    for i in range(3):
        if easy[i] >= hard[i] or absf(easy[i] - new[i]) > 0.06: return "a stock second car meets %s, a new car %s, a finished one %s" % [str(easy), str(new), str(hard)]
    print("TRIP shop, bare car: with fewer than %d parts of its own the card speaks up before danger 2, once, with the way to them; nothing is locked, and it is not for the first car" % need)
    return ""

# ---------- the save: every new field, there and back; saves from before, with and without 44 upgrades; broken ones
func _write(d: Dictionary) -> void:
    var w := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
    w.store_string(JSON.stringify(d))
    w.close()

func _saves() -> String:
    _far(46, 21300.0)
    CarShop.saw()
    CarShop.buy("pickup")
    Game.state.cargo = [_load(1, "trunk", "OKC", 500.0), _load(2, "seat", "PHX", 900.0, "PHX", 60.0, 0.0, "helpless")]
    Game.state.cargo[1].paid = 35.0
    CarChange.into("pickup")
    Game.save_game()
    var S: Dictionary = Game.state.duplicate(true)
    if not Game.load_game(): return "the save does not load"
    if Game.state.car != "pickup" or not Game.state.parked.has("muscle") or MyCars.upgrades(Cars.FIRST)[0] != 46: return "after a restart he sits in the %s" % Game.state.car
    if not Game.state.shop.open or Game.state.shop.seen != ["pickup", "convertible"]: return "after a restart the shop is %s" % str(Game.state.shop)
    if _ids(Game.state.waiting) != _ids(S.waiting) or _ids(Game.state.cargo) != _ids(S.cargo) or Game.state.waiting.size() != 1 or float(Game.state.cash) != float(S.cash): return "after a restart %d wait and %d are on board" % [Game.state.waiting.size(), Game.state.cargo.size()]
    if not is_same(Game.state.board.filter(func(j): return j.has("waits"))[0], Game.state.waiting[0]): return "after a restart the board has a copy of what waits here"
    # from before there was a shop: everything he owns is still there
    for n in [20, 43, 44, 58]:
        _far(n, 3210.0)
        var old: Dictionary = Game.state.duplicate(true)
        for k in ["shop", "waiting", "car", "parked"]: old.erase(k)
        old.cargo = [_load(1, "trunk", "OKC", 500.0)]
        old.pin = {"slot": "gun", "i": 3}
        _write(old)
        if not Game.load_game(): return "a save from before does not load"
        if float(Game.state.cash) != 3210.0 or MyCars.upgrades(Cars.FIRST)[0] != n or _ids(Game.state.cargo) != [1] or not Game.state.waiting.is_empty() or Game.state.car != Cars.FIRST or not Game.state.parked.is_empty(): return "a save from before with %d upgrades came back with %d, $%d" % [n, MyCars.upgrades(Cars.FIRST)[0], int(Game.state.cash)]
        if CarShop.open() != (n >= 44) or CarShop.news().size() != (2 if n >= 44 else 0) or CarShop.untold().size() != CarShop.news().size(): return "a save from before with %d upgrades: on sale %s, %d are news" % [n, CarShop.open(), CarShop.news().size()]
        var g := await _garage({"tab": "custom"})
        if g.sheet.get_children().any(func(c): return c.has_meta("tells")) != (n >= 44): return "a save from before with %d upgrades is%s told" % [n, " not" if n >= 44 else ""]
    # broken ones
    _far(46, 5000.0, "ABQ", ["pickup"])
    var good: Dictionary = Game.state.duplicate(true)
    for broken in [{"shop": 3}, {"shop": {}}, {"shop": {"open": "x", "seen": 4, "told": [3, "pickup"]}}, {"waiting": 5}, {"waiting": [3, {}, {"id": 1}]}, {"waiting": [_load(1, "seat", "OKC", 100.0)]}, {"waiting": [_load(1, "seat", "OKC", 100.0).merged({"waits": "NOWHERE"})]},
            {"waiting": [_load(1, "seat", "NOWHERE", 100.0).merged({"waits": "ABQ"})]}, {"waiting": [_load(1, "seat", "OKC", 100.0).merged({"waits": "ABQ"})], "cargo": [_load(1, "seat", "OKC", 100.0)]}, {"pin": {"car": "nothing"}}, {"pin": {"car": []}}]:
        _write(good.duplicate(true).merged(broken, true))
        if not Game.load_game(): return "a save with %s does not load" % str(broken).left(120)
        if not Game.state.waiting.is_empty() and _count(1).cargo + _count(1).waiting != 1 or _count(1).cargo + _count(1).waiting > 1: return "with %s a load is there twice" % str(broken).left(120)
        await _cars("pickup")
        await _garage({"tab": "jobs"})
    # started over: nothing of it is left
    _write(S)
    Game.load_game()
    Game.new_game("FLG", true, true)
    if MyCars.ids().size() > (1 if Game.state.car == Cars.FIRST else 2) or not Game.state.waiting.is_empty() or Game.state.shop.open or not Game.state.shop.seen.is_empty(): return "starting over keeps a car, a load or the shop"
    # a load whose road was closed by a newer build is to go to the nearest open depot, also when it waits
    _far(46, 5000.0, "ABQ")
    Game.state.gates = []
    Game.gates_changed()
    Game.state.waiting = [_load(1, "seat", "NYC", 100.0).merged({"waits": "FLG"})]
    Game.gates_changed()
    if Game.depot_miles("ABQ", Game.state.waiting[0].dest) == INF: return "a load that waits goes behind a closed road"
    print("TRIP shop, save: two cars, the shop, and what waits come back as they were; saves from before keep everything, and with 44 upgrades the others are on sale at once; broken ones open")
    return ""

# ---------- trying it with a save of its own: 44 upgrades and $60,000, in another folder, and the real save is not touched
func _try() -> String:
    _far(12, 777.0)
    Game.save_game()
    Game.save_game()      # (twice, so that there is one before it as well)
    var mine: Array = [Game.SAVE_PATH, Game.SAVE_BACKUP].map(FileAccess.get_file_as_string)
    TryShop.start()
    Game.new_game("FLG", false, true)      # (Start over in Settings does the same)
    var S: Dictionary = Game.state
    var why := ""
    if MyCars.upgrades(Cars.FIRST) != [44, 58] or float(S.cash) != 60000.0 or not CarShop.open() or CarShop.news().size() != 2: why = "it starts with %s upgrades and $%d" % [str(MyCars.upgrades(Cars.FIRST)), int(S.cash)]
    if S.guide != "": why = "the guided start begins on a car with 44 upgrades"
    if S.cargo.size() != 3 or CarChange.left("pickup").is_empty() and why == "": why = "it starts with %d loads, and all of them fit the pickup" % S.cargo.size()
    if S.cargo.any(func(j): return Game.depot_miles(S.at, j.dest) == INF or float(j.due) < float(S.day)): why = "a load it starts with cannot be delivered"
    if not CarShop.buy("pickup") or not CarShop.buy("convertible"): why = "$60,000 does not buy both"
    Game.save_game()
    Game.load_game()
    if Game.state.parked.size() != 2: why = "its save does not come back"
    var its: String = Game.SAVE_PATH
    TryShop.on = false
    Game.save_name = "save"
    if why != "": return why
    if [Game.SAVE_PATH, Game.SAVE_BACKUP].map(FileAccess.get_file_as_string) != mine or its == Game.SAVE_PATH or not FileAccess.file_exists(its): return "trying the shop wrote into the real save"
    if not Game.load_game() or float(Game.state.cash) != 777.0 or MyCars.upgrades(Cars.FIRST)[0] != 12: return "the real save is not what it was"
    print("TRIP shop, trying it: a save of its own beside the real one, 44 upgrades and $60,000; the real one is not touched")
    return ""
