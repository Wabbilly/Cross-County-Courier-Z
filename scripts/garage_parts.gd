class_name GarageParts
extends RefCounted
# How the garage talks about parts: short names for the pegboard, and what a part changes, before and after.
# Prices and numbers stay in Game.CFG.slots; nothing here changes how the game plays.

const SHORT := {
    "front": ["Stock", "I-beam", "Push bar", "Spiked plow", "Machined ram"],
    "plate": ["Bare doors", "Rusted plates", "Welded steel", "Riveted armor", "Composite"],
    "win": ["Bare glass", "Chain-link", "Mesh guards", "Shutters", "Ballistic glass"],
    "roof": ["Bare roof", "Barbed wire", "Roll cage", "Roof plate", "Tactical rack"],
    "gun": ["Salvaged .30", "Rebuilt .30", "Heavy .50", "Twin-feed .50"],
    "ammo": ["Ball", "Piercing", "Incendiary", "Explosive"],
    "sight": ["Iron sights", "Ring sight", "Reflector", "Scope"],
    "belt": ["Short belt", "Long belt", "Ammo can", "Twin cans"],
    "headgun": ["None", "Pipe guns", "Jacketed .30s", "Heavy .50s", "Twin .50s"],
    "rocket": ["None", "Stovepipe", "Twin pipes", "Big bore", "Twin big bore"],
    "warhead": ["Black powder", "Frag case", "Thermite", "Fuel-air"],
    "rack": ["Loose pair", "Ammo crate", "Side rack", "Trunk rack"],
    "engine": ["Tired 383", "Rebuilt 440", "Tri-carb 440", "Supercharged"],
    "boost": ["No boost", "Nitrous", "Two-stage", "Big bottle"],
    "trans": ["3-speed auto", "4-speed", "Close-ratio", "Race 5-speed"],
    "wheels": ["Steelies", "Mags", "Beadlocks"],
    "tank": ["Stock tank", "Bigger tank", "Fuel cell"],
    "handgun": ["None", "Handgun"], "gloves": ["Bare hands", "Gloves"], "shades": ["None", "Sunglasses"]}

static var trying_head := 0      # which warhead is being looked at: each shows what is new about it

static func short(slot: String, i: int) -> String:
    var names: Array = Game.car().called.get(slot, {}).get("parts", SHORT.get(slot, []))      # (the car may have words of its own)
    return names[i] if i < names.size() else String(Game.CFG.slots[slot].parts[i].name).get_slice(" · ", 1)

# The cut-out picture of a part, or null for the ones with no model (they hang as a tag with their number on it).
static func nothing(slot: String, i: int) -> bool: return i == 0 and Game.car().get("nothing", []).has(slot)      # (no cage, no wing: there is no such thing to show)

static func picture(slot: String, i: int) -> Texture2D:
    if nothing(slot, i): return null
    for from in [String(Game.car().pictures), "res://assets/ui/parts/"]:      # (the car's own first: a part may look different on it)
        var path := "%s%s_%d.webp" % [from, slot, i]
        if ResourceLoader.exists(path): return load(path)
    return null

# The one number that says what this part is, for its tag: [number, unit].
static func number(slot: String, i: int) -> Array:
    if nothing(slot, i): return ["-", ""]
    var p: Dictionary = Game.CFG.slots[slot].parts[i]
    match slot:
        "gun": return [str(int(p.damage)), "damage"]
        "ammo": return ["×%s" % String.num(float(p.mult), 2).trim_suffix("0").trim_suffix("."), "damage"]
        "sight": return ["%d%%" % int(round(float(p.hit) * 100.0)), "hits"]
        "belt": return [str(int(Game.belt_of(i))), "rounds"]
        "boost": return ["-", "speed"] if float(p.power) <= 0.0 else ["+%d%%" % int(round(float(p.power) * 100.0)), "speed"]
        "rack": return [str(_shots(p)), "shots"]
        "trans": return ["%d%%" % int(round(float(p.accel) / float(Game.CFG.slots.trans.parts[0].accel) * 100.0)), "pickup"]
    return ["-", ""]

# What changes when part i goes in: up to two rows of [what, now, then]. The values are the car's, not the part's alone.
static func changes(slot: String, i: int) -> Array:
    var was: int = Game.fitted(slot)
    trying_head = i if slot == "warhead" else 0
    var now := _car(slot)
    Game.state.fit[slot] = i
    var then := _car(slot)
    Game.state.fit[slot] = was
    var out := []
    for k in range(now.size()):
        out.append([now[k][0], now[k][1], then[k][1]])
    return out

static func pct(n: float) -> String: return "%d%%" % int(round(n * 100.0))

static func _car(slot: String) -> Array:
    var p: Dictionary = Game.part(slot)
    match slot:
        "front": return [["Ram damage to you", pct(float(p.ram) * float(Game.car().share.ram))], ["Car health", str(int(Game.max_health()))]]
        "plate": return [["Car health", str(int(Game.max_health()))]]
        "win": return [["Hurt by zombies hanging on", pct(float(p.grab))]]
        "roof": return [["Car health", str(int(Game.max_health()))], ["Miles on a tank", str(int(Game.full_range()))]]
        "gun", "ammo": return [["Damage a round", str(int(round(Game.gun_damage())))]]
        "sight": return [["Rounds that hit", pct(Game.gun_hit())], ["Reach", "%d m" % int(Game.gun_range())]]
        "belt": return [["Rounds in a magazine" if Game.car().gun.has("rounds") else "Rounds before it cools", str(int(Game.belt()))]]
        "headgun": return [["Damage a second", "none" if float(p.damage) <= 0.0 else str(int(round(float(p.damage) * float(p.rate) * float(Game.part("ammo").mult))))], ["Ammo a second", "-" if float(p.damage) <= 0.0 else String.num(float(p.rate) * float(p.rounds), 1)]]
        "rocket": return [["Blast across", "none" if float(p.damage) <= 0.0 else "%d m" % roundi(Game.blast_width())], ["Damage", "none" if float(p.damage) <= 0.0 else str(roundi(Game.rocket_damage() * int(p.tubes)))]]
        "warhead":
            var row: Array = ["Damage", str(roundi(Game.rocket_damage() * int(Game.part("rocket").tubes))) if Game.fitted("rocket") > 0 else "×" + String.num(float(p.hard), 2)]
            if trying_head == 2: row = ["Road burns", "%d s" % int(p.burn) if p.has("burn") else "no"]
            elif trying_head == 3: row = ["Shakes riders off", "yes" if p.has("shock") else "no"]
            return [["Blast across", "%d m" % roundi(Game.blast_width()) if Game.fitted("rocket") > 0 else "×" + String.num(float(p.wide), 1)], row]
        "rack": return [["Shots you carry", str(_shots(p))], ["To fill it", UI.money(_shots(p) * Game.shot_price())]]
        "engine": return [["Top speed", pct(Game.top_speed())]]
        "boost": return [["Burst of speed", "none" if float(p.power) <= 0.0 else "+" + pct(float(p.power))], ["Ready every", "-" if float(p.power) <= 0.0 else "%d s" % int(p.cooldown)]]
        "trans": return [["Speed back after a hit", pct(Game.accel() / float(Game.CFG.slots.trans.parts[0].accel))]]
        "wheels": return [["Lane changes", pct(Game.steer())]]
        "tank": return [["Miles on a tank", str(int(Game.full_range()))]]
        "handgun": return [["Driver shoots his side", "yes" if p.on else "no"]]
        "gloves": return [["Lane changes", pct(Game.steer())], ["Shaking them off", pct(float(p.shake))]]
        "shades": return [["Rounds that hit", pct(Game.gun_hit())]]
    var out := []      # a slot only this car has: what its parts say they change (Game.own)
    if p.has("bend"): out.append(["Pushed wide in bends", pct(Game.own("bend"))])
    if p.has("steer"): out.append(["Lane changes", pct(Game.steer())])
    return out

static func _shots(rack: Dictionary) -> int: return roundi(int(rack.shots) * float(Game.car().share.rockets))
