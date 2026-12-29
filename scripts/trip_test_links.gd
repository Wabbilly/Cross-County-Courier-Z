extends RefCounted
# The trip test's check of the two web pages in Settings, "Privacy policy" and "Help and contact", which Apple wants inside the app: in the garage and on the
# title, whatever the store does, with the exact addresses, and all of Settings on the screen of every iPhone. It never presses the two: that opens a browser.
# Run by scripts/trip_test.gd;  --only=links  runs just this.

const PAGES := {"Privacy policy": "https://wabbilly.github.io/privacy.html", "Help and contact": "https://wabbilly.github.io/support.html"}
# In layout units: the screen, and what the notch and the home bar take of it. The first two are the smallest iPhones iOS 17 runs on.
const PHONES := {"iPhone SE (375 x 667)": [Vector2i(475, 844), Vector2(25, 0)], "iPhone 13 mini (375 x 812)": [Vector2i(390, 844), Vector2(52, 35)],
    "iPhone 16 (393 x 852)": [Vector2i(390, 845), Vector2(59, 34)], "iPhone 16 Pro Max (440 x 956)": [Vector2i(390, 847), Vector2(55, 30)]}

var t: Node

# Stands in for the ads where the law asks for a way back into Google's form, so that "Privacy choices" shows.
class Law extends RefCounted:
    func privacy_required() -> bool: return true
    func interstitial_ready() -> bool: return false
    func rewarded_ready() -> bool: return false
    func free_now() -> void: pass

func _init(test: Node) -> void:
    t = test

func run() -> String:
    var win := t.get_window()
    var kept := [Store.mode, Store.ads, Store.says, win.content_scale_size, win.content_scale_aspect, Game.state.duplicate(true)]
    win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
    SettingsSheet.pretend_phone = true
    var error := ""
    for phone in PHONES:
        win.content_scale_size = PHONES[phone][0]
        UI.pretend_edges = PHONES[phone][1]
        for store in ["off", "mock", "live", "live, no answer"]:
            for place in ["garage", "title"]:
                if error == "": error = await _look(phone, store, place)
                if error != "" and not error.begins_with("Settings"): error = "Settings (%s, %s, store %s): %s" % [place, phone, store, error]
    SettingsSheet.pretend_phone = false
    UI.pretend_edges = Vector2(-1, -1)
    Store.mode = kept[0]
    Store.ads = kept[1]
    Store.says = kept[2]
    win.content_scale_size = kept[3]
    win.content_scale_aspect = kept[4]
    Game.state = kept[5]
    t.main.go("garage")
    await t._frames(3)
    if error == "": print("TRIP links: Privacy policy and Help and contact in the garage and on the title, store off and on, the addresses exact; Settings stay on the screen of %d iPhones" % PHONES.size())
    return error

func _look(phone: String, store: String, place: String) -> String:
    Store.mode = store.get_slice(",", 0)
    Store.ads = Law.new() if Store.mode == "live" else null
    Store.says = Store.NO_STORE if store.contains("no answer") else ""
    t.main.go(place)
    await t._frames(4)
    var at: Node = t.main.current
    if place == "title": at.open_settings()
    else: at._pick("settings")
    await t._frames(5)
    for tap in ["", "Hints", "Start over"]:      # drawn once, and anew after a tap
        if tap != "" and not t._press(tap): return "no %s" % tap
        await t._frames(5)
        var error := _links(at.sheet if place == "title" else at.frame.sheet)
        if error == "": error = _fits(at, place, PHONES[phone][0], PHONES[phone][1])
        if error != "": return error + (", after a tap on %s" % tap if tap != "" else "")
    return ""

func _links(sheet: Control) -> String:
    var found := []
    for b in t._all_buttons(sheet, []):      # the word on a switch: all of it
        var says: String = b.accessibility_name
        if not (says.ends_with(": on") or says.ends_with(": off")): continue
        says = says.get_slice(": ", 0)
        if UI.text_width(says, UI.switch_letters(says, b.size.x), "bold") > b.size.x - 116.0: return "the word \"%s\" is cut off on its switch" % says
    for says in PAGES:
        var b: Array = t._all_buttons(sheet, []).filter(func(x): return x.text == says)
        if b.size() != 1: return "%d buttons \"%s\"" % [b.size(), says]
        if b[0].disabled: return "\"%s\" is grey" % says
        var opens: Array = b[0].pressed.get_connections().map(func(c): return c.callable).filter(func(c): return c.get_object() == OS and c.get_method() == "shell_open")
        if opens.size() != 1 or opens[0].get_bound_arguments() != [PAGES[says]]: return "\"%s\" does not open %s" % [says, PAGES[says]]
        if UI.text_width(says, 19, "bold") > b[0].size.x - 12.0: return "\"%s\" is wider than its button" % says
        found.append(b[0])
    if found[0].get_parent() != found[1].get_parent() or found[0].global_position.y != found[1].global_position.y: return "the two are not side by side"
    var form: int = t._all_buttons(sheet, []).filter(func(x): return x.text == "Privacy choices").size()
    if form != (1 if Store.mode == "live" else 0): return "\"Privacy choices\" shows %d times" % form
    return ""

# Nothing past an edge of the screen, and the end of the list can be reached.
func _fits(at: Node, place: String, screen: Vector2i, edges: Vector2) -> String:
    var fold: SettingsSheet.Fold = at.settings.fold
    if place == "title":
        var r: Rect2 = at.box.get_global_rect()
        if r.position.y < edges.x or absf(r.end.y - screen.y) > 1.0 or r.size.x > screen.x: return "the drawer stands at %s on a screen of %s" % [r, screen]
        if fold.more() > 0.5 and Store.says == "": return "the list has to scroll by %d" % fold.more()
    else:
        var tabs: Rect2 = at.frame.rail.get_global_rect()
        if absf(tabs.end.y - screen.y) > 1.0: return "the tabs end at %d on a screen of %d" % [tabs.end.y, screen.y]
        if at.frame.open_rect().size.y < 20.0: return "the drawer covers the top plate"
    if fold.scroll.size.y < 250.0: return "only %d of the list shows" % fold.scroll.size.y
    if fold.more() > fold.scroll.get_v_scroll_bar().max_value - fold.scroll.get_v_scroll_bar().page + 1.0: return "the end of the list cannot be reached"
    return ""
