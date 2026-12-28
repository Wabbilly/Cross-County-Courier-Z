class_name BossReady
extends RefCounted
# How a car would do against the one who holds a road (note N38): what the guns do to him against how long he takes to go down, and how much the
# car can take meanwhile. Worked out from the parts' own numbers, so rims and paint do not count, and a change to a part changes this too. The lines
# in CFG.boss.odds were set by playing the fights (tools/playtest/balance.tscn -- --boss=heartland --own=gun:2,plate:2).

static func guns() -> float:      # damage a second over a long fight: the main gun with its pauses to cool, and the headlight guns
    var mult := float(Game.part("ammo").mult)
    var rate := float(Game.CFG.gun_rate)
    var burst := Game.belt() / rate
    var nose: Dictionary = Game.part("headgun")
    return Game.gun_damage() * rate * burst / (burst + float(Game.CFG.gun_cooldown)) + float(nose.damage) * float(nose.rate) * mult * float(Game.CFG.boss.odds.nose)

static func armor() -> float:      # health, and more of it where the front end takes part of a hit
    return Game.max_health() / lerpf(1.0, float(Game.part("front").ram), float(Game.CFG.boss.odds.front)) / float(Game.car().share.ram)

static func odds(region: String) -> float:
    var B: Dictionary = Game.CFG.boss
    var tier := clampi(int(Game.regions.by_id[region].tier), 1, 4) - 1
    var his := float(B.tier.tough[tier]) * lerpf(float(B.with_car[0]), float(B.with_car[1]), Game.upgrade_share())
    var kill := guns() / his
    return minf(kill * armor() / float(B.tier.hurt[tier]) / 100.0 / float(B.odds.one[tier]), kill / float(B.odds.kill))

# How far along the car is, for the bar: 0 = a new car (or one that is no better in a fight), 1 = it should win.
static func share(region: String) -> float:
    var fit: Dictionary = Game.state.fit
    var owned: Dictionary = Game.state.owned
    Game.state.fit = {}
    Game.state.owned = {}
    for slot in Game.slots():
        Game.state.fit[slot] = 0
        Game.state.owned[slot] = [0]
    var stock := odds(region)
    Game.state.fit = fit
    Game.state.owned = owned
    return clampf((odds(region) - stock) / maxf(0.01, 1.0 - stock), 0.0, 1.0)

static func chance(region: String) -> int:      # 0 far from ready, 1 close, 2 ready
    var o := odds(region)
    return 2 if o >= 1.0 else (1 if o >= float(Game.CFG.boss.nearly) else 0)

# The next step of each slot that helps most in this fight for its price, best first: [{gid, slot, i, name, cost}].
static func buys(region: String, most := 3) -> Array:
    var now := odds(region)
    var out := []
    for g in Game.groups():
        for slot in g.slots:
            var parts: Array = Game.CFG.slots[slot].parts
            for i in range(1, parts.size()):
                if Game.owns(slot, i): continue
                var fit: int = Game.fitted(slot)
                Game.state.fit[slot] = i
                Game.state.owned[slot].append(i)
                var gain := odds(region) - now
                Game.state.owned[slot].erase(i)
                Game.state.fit[slot] = fit
                if gain > 0.0: out.append({"gid": g.id, "slot": slot, "i": i, "name": GarageParts.short(slot, i), "cost": float(parts[i].cost), "gain": gain})
                break
    out.sort_custom(func(a, b): return a.gain / a.cost > b.gain / b.cost)
    return out.slice(0, most)

# One of them on the boss's card: its picture (or the number it changes), its name, its price.
static func tile(it: Dictionary, act: Callable) -> Button:
    var b := UI.skin_button("spot", "%s, %s" % [it.name, UI.money(it.cost)])
    b.custom_minimum_size = Vector2(100, 84)
    var pic := GarageParts.picture(it.slot, int(it.i))
    var can: bool = float(Game.state.cash) >= float(it.cost)
    b.draw.connect(func():
        var w := b.size.x
        if pic:
            var s := pic.get_size() * minf((w - 24.0) / pic.get_width(), 36.0 / pic.get_height())
            b.draw_texture_rect(pic, Rect2(Vector2(w / 2.0, 25.0) - s / 2.0, s), false)
        else:
            var num := GarageParts.number(it.slot, int(it.i))
            b.draw_string(UI.font("heavy"), Vector2(0, 27), num[0], HORIZONTAL_ALIGNMENT_CENTER, w, 24, UI.INK)
            b.draw_string(UI.font("body"), Vector2(0, 41), num[1], HORIZONTAL_ALIGNMENT_CENTER, w, 14, UI.MUT)
        b.draw_string(UI.font("bold"), Vector2(4, 59), it.name, HORIZONTAL_ALIGNMENT_CENTER, w - 8.0, UI.fit_size(it.name, w - 10.0, 17, 13, "bold"), UI.INK)
        b.draw_string(UI.font("heavy"), Vector2(4, 77), UI.money(it.cost), HORIZONTAL_ALIGNMENT_CENTER, w - 8.0, 17, UI.GOOD if can else UI.WARN))
    if can: UI.up_mark(b, 17.0)
    b.pressed.connect(act)
    return b
