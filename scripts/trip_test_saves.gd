extends RefCounted
# The trip test's check of damaged saves, a part of --only=save. A full save is damaged at every place there is, one place at a time: what stood
# there is gone, or it is a number that is none, or one this build does not have. Every one of them has to load, and nothing in it may be broken after.
# (An error in a script while it loads is found by tools/trip_test.sh, which reads the log.)

const HOWS := ["gone", "none", "odd"]
var t: Node      # trip_test.gd

func _init(test: Node) -> void: t = test

func run() -> String:
    var before: Dictionary = Game.state.duplicate(true)
    var full := _full()
    var places := []
    _places(full, [], places)
    var bad := ""
    var tried := 0
    for at in places:
        for how in HOWS:
            if bad != "" or at == ["v"] or at == ["at"] and how != "odd": continue      # (without a version or a town it is not a save: that one falls back to the backup)
            var data: Dictionary = full.duplicate(true)
            if not _damage(data, at, how): continue
            var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
            f.store_string(JSON.stringify(data))
            f.close()
            Game.state = {}
            tried += 1
            var what := "a save with %s %s" % ["/".join(at.map(func(x): return str(x))), how]
            if not Game.load_game() or Game.state.is_empty(): bad = "%s does not load" % what
            else: bad = _whole(what)
    if bad == "": bad = _no_room()
    Game.state = before
    Game.save_game()
    if bad == "" and tried < 500: bad = "only %d damaged saves tried" % tried
    if bad == "": print("TRIP damaged saves: %d of them, a full save with one thing gone, none or unknown at a time; every one loads and is whole again; on a phone with no room left the save before stays" % tried)
    return bad

# A phone with no room left: the new file comes out short, or empty. However often that happens, the save before stays, and the first one that fits again is whole.
func _no_room() -> String:
    Game.state = _full()
    Game.state.crew_name = "Ümit"      # (a letter that takes two places in the file)
    Game.save_game()
    var good := FileAccess.get_file_as_string(Game.SAVE_PATH)
    for room in [0, 1, good.length() / 2, good.length() - 1]:
        Game.test_room = room
        for i in range(3):
            Game.state.cash = float(Game.state.cash) + 1.0
            Game.save_game()
        Game.test_room = -1
        if FileAccess.get_file_as_string(Game.SAVE_PATH) != good: return "three saves on a phone with room for %d letters replaced the one before them" % room
        if FileAccess.file_exists(Game.SAVE_TEMP): return "the short file of a phone without room stays"
    var cash := float(Game.state.cash)
    Game.save_game()
    Game.state = {}
    if not Game.load_game() or float(Game.state.cash) != cash: return "with room again the game is not saved"
    return ""

# As much in it as a save can hold: two cars, loads on board and waiting, parts, damage, paint, something pinned.
func _full() -> Dictionary:
    Game.new_game("DEN")
    t._open_gates()
    Game.state.cash = 60000.0
    for slot in ["engine", "gun", "plate", "tank"]: Game.buy_part(slot, 1)
    Game.state.parked["convertible"] = Game.state.parked.get("convertible", {"fit": {}, "owned": {}, "health": 50.0, "gas": 5.0, "ammo": 100.0, "dmg": {}, "glass": {}})
    for spot in t._spots(): Game.state.cargo.append(t._test_job(spot, "OKC"))
    Game.state.waiting = [t._test_job(t._spots()[0], "ABQ")]
    Game.state.waiting[0].merge({"at": "DEN", "until": 9.0}, true)
    Game.state.merge({"health": 55.0, "gas": 6.0, "ammo": 210.0, "dmg": {"hood": 0.4}, "glass": {"ws": 0.7}, "pin": {"slot": "engine", "i": 2}, "trip": "OKC"}, true)
    Game.state.cans = {"4": 1.0}
    return JSON.parse_string(JSON.stringify(Game.state))

func _places(d: Variant, at: Array, out: Array) -> void:
    if at.size() > 4: return
    for k in (d.keys() if d is Dictionary else range(mini(d.size(), 2)) if d is Array else []):      # (two of a list say as much as all of them)
        out.append(at + [k])
        _places(d[k], at + [k], out)

func _damage(data: Dictionary, at: Array, how: String) -> bool:
    var box: Variant = data
    for k in at.slice(0, -1): box = box[k]
    var k: Variant = at[-1]
    match how:
        "gone":
            if box is Array: box.remove_at(k)
            else: box.erase(k)
        "none": box[k] = NAN if box[k] is float else null
        "odd":
            if box[k] is float: box[k] += 7.0
            elif box[k] is String: box[k] = "GONE"
            else: return false
    return true

func _whole(what: String) -> String:
    var s: Dictionary = Game.state
    for key in ["cash", "day", "health", "gas", "ammo"]:
        if not (s.get(key) is float or s.get(key) is int) or not is_finite(float(s[key])): return "%s: %s is %s" % [what, key, s.get(key)]
    if not Game.towns.has(s.at) or not Game.towns[s.at].depot: return "%s: the car stands in %s" % [what, s.at]
    if float(s.health) < 1.0 or float(s.health) > Game.max_health() + 0.01: return "%s: health %s of %s" % [what, s.health, Game.max_health()]
    for j in s.cargo + s.board + s.waiting:
        for key in ["pay", "due", "cond", "miles"]: if not is_finite(float(j[key])): return "%s: a load's %s is %s" % [what, key, j[key]]
    Spots.board()
    Game.range_miles()
    return ""
