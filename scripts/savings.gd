class_name Savings
extends RefCounted
# Saving up for one thing (note N36): any part, an exclusive, or another car, that is not owned yet. state.pin holds it: {} for nothing, {"slot", "i"} for a part,
# {"extra": "part" | "paint" | "livery", "id"} for what only one region sells, {"car": id} for a car (note N58; it comes along when you change cars, MyCars.take). The tiers before a part count too,
# because they have to be bought first.
# It is only a mark and a sum: the cash stays the player's to spend.

static func pin() -> Dictionary: return Game.state.pin

static func same(a: Dictionary, b: Dictionary) -> bool:
    if a.is_empty() or b.is_empty(): return false
    if a.has("car") or b.has("car"): return a.get("car", "") == b.get("car", "")
    if a.has("slot"): return b.has("slot") and a.slot == b.slot and int(a.i) == int(b.i)
    return b.has("extra") and a.extra == b.extra and a.id == b.id

static func on(it: Dictionary) -> bool: return same(pin(), it)

static func toggle(it: Dictionary) -> void:      # one at a time: a new pin takes the place of the old one
    Game.state.pin = {} if on(it) else it.duplicate()
    tidy()
    Game.save_game()

# A pin on something that is owned by now, that this build does not have, or that has no place on this car, comes off.
static func tidy() -> void:
    var p = Game.state.get("pin", {})
    if not p is Dictionary or not _real(p) or owned(p): Game.state.pin = {}

static func _real(p: Dictionary) -> bool:
    if p.has("car"): return p.car is String and Cars.has(p.car) and CarShop.for_cash(p.car)
    if p.has("slot"): return Game.slots().has(p.slot) and p.has("i") and int(p.i) > 0 and int(p.i) < Game.CFG.slots[p.slot].parts.size()
    return p.get("extra", "") in ["part", "paint", "livery"] and not Game.extra_def(p.extra, String(p.get("id", ""))).is_empty() and Game.extra_def(p.extra, p.id).has("cost") and Game.fits_car(p.extra, p.id)

static func owned(p: Dictionary) -> bool:
    if p.has("car"): return MyCars.has(p.car)
    return Game.owns(p.slot, int(p.i)) if p.has("slot") else Game.extra_owned(p.extra, p.id)

static func steps(p: Dictionary) -> Array:      # the tiers still to buy, in order
    return range(1, int(p.i) + 1).filter(func(i): return not Game.owns(p.slot, i)) if p.has("slot") else []

# What has to be bought first of all: the lowest tier still missing, or a launcher, for what goes into one (note N57).
static func next(p: Dictionary) -> Dictionary: return {"slot": "rocket", "i": 1} if Game.needs_launcher(p.slot) else {"slot": p.slot, "i": int(steps(p)[0])}

static func cost(p: Dictionary) -> float:      # everything still to pay for it
    if p.is_empty(): return 0.0
    if p.has("car"): return CarShop.price(p.car)
    if p.has("extra"): return float(Game.extra_def(p.extra, p.id).cost)
    var sum := 0.0
    for i in steps(p): sum += float(Game.CFG.slots[p.slot].parts[i].cost)
    if Game.needs_launcher(p.slot): sum += float(Game.CFG.slots.rocket.parts[1].cost)
    return sum

static func title(p: Dictionary) -> String:
    if p.has("car"): return CarShop.name_of(p.car)
    return GarageParts.short(p.slot, int(p.i)) if p.has("slot") else String(Game.extra_def(p.extra, p.id).name)
static func ready() -> bool: return not pin().is_empty() and float(Game.state.cash) >= cost(pin())
static func share() -> float: return clampf(float(Game.state.cash) / maxf(1.0, cost(pin())), 0.0, 1.0)
static func here(p: Dictionary) -> bool: return p.has("slot") or p.has("car") or Game.regions.sells(Game.state.at, p.extra) == p.id      # can this depot sell it

static func group(slot: String) -> String:
    for g in Game.groups():
        if g.slots.has(slot): return g.id
    return ""

# The pinned thing as the arrival board's tag, when this much cash pays for all of it here (Depot.afford). {} when it does not.
static func afford(cash: float) -> Dictionary:
    var p := pin()
    if p.is_empty() or not here(p) or cost(p) > cash: return {}
    if p.has("car"): return {"car": p.car, "name": title(p), "cost": cost(p), "pin": true}
    if p.has("extra"): return {"extra": p.id, "what": p.extra, "name": title(p), "cost": cost(p), "pin": true}
    if Game.needs_launcher(p.slot): p = next(p)      # (the launcher first)
    return {"gid": group(p.slot), "slot": p.slot, "i": int(steps(p)[0]), "show": int(p.i), "name": title(p), "cost": cost(p), "pin": true}

# Where a tap on the bar leads: what the garage opens on, or {} for something this depot does not sell.
static func opens() -> Dictionary:
    var p := pin()
    if p.is_empty() or not here(p): return {}
    if p.has("car"): return {"car": p.car}
    return {"extra": p.id, "what": p.extra} if p.has("extra") else {"gid": group(p.slot), "slot": next(p).slot, "i": next(p).i}

# The bar: a pin, what it is for, and how much of it is there. Green when it can be paid.
static func meter(act: Callable) -> Button:
    var p := pin()
    var need := cost(p)
    var full := ready()
    var name_ := title(p)
    var sums := "%s of %s" % [UI.money(maxf(0.0, float(Game.state.cash))), UI.money(need)] if not full else ("%s saved" % UI.money(need) if here(p) else String(Depot.only_in(p.extra, p.id)))
    var b := UI.skin_button("spot", "Saving for the %s: %s" % [name_, sums])
    b.custom_minimum_size = Vector2(130, 52)
    b.draw.connect(func():
        var color := UI.MARK if full else UI.ACC.darkened(0.12)
        UI.icon(b, "pin", Vector2(11, 9), 18, UI.GOOD if full else UI.INK)
        var room := b.size.x - 46.0
        var sw := UI.text_width(sums, 16, "bold")
        var wide := UI.text_width(name_, 18, "heavy") + 12.0 + sw <= room
        b.draw_string(UI.font("heavy"), Vector2(35, 24), name_, HORIZONTAL_ALIGNMENT_LEFT, room, UI.fit_size(name_, room, 18, 13, "heavy"), UI.INK)
        if wide: b.draw_string(UI.font("bold"), Vector2(b.size.x - 11.0 - sw, 23), sums, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.GOOD if full else UI.MUT)
        var r := Rect2(12, 32, b.size.x - 24.0, 11) if wide else Rect2(12, 30, b.size.x - 24.0, 16)
        b.draw_rect(r, Color("0d0e0f"))
        b.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2((r.size.x - 2.0) * share(), r.size.y - 2.0)), color)
        if not wide:      # beside the tag there is less room: the sum stands on the bar
            var fs := UI.fit_size(sums, r.size.x - 6.0, 15, 13, "heavy")
            b.draw_string_outline(UI.font("heavy"), r.position + Vector2(0, 13), sums, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, 4, Color(0, 0, 0, 0.85))
            b.draw_string(UI.font("heavy"), r.position + Vector2(0, 13), sums, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, UI.INK))
    b.pressed.connect(act)
    return b

# The pin beside a page's yellow button: lit while this is the thing being saved for.
static func pin_button(it: Dictionary, after: Callable) -> Button:
    var lit := on(it)
    var b := UI.skin_button("on" if lit else "spot", "Stop saving for the %s" % title(it) if lit else "Save up for the %s" % title(it))
    b.custom_minimum_size = Vector2(56, 60)
    b.draw.connect(func(): UI.icon(b, "pin", (b.size - Vector2(26, 26)) / 2.0, 26, UI.DARK if lit else UI.INK))
    b.pressed.connect(func():
        toggle(it)
        after.call())
    return b
