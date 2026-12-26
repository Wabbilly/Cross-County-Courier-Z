class_name SettingsSheet
extends RefCounted
# The Settings: sound, camera shake, vibration (a phone's only), hints, the size of the hit marker, starting over, and with the store switched on
# remove ads, Restore Purchases and privacy choices. The garage shows them in its drawer, the title screen in one of its own.

var note := ""                # what a restore came to
var reset_armed := false      # Start over needs a second tap
static var pretend_phone := false      # for the trip test

static func phone() -> bool: return pretend_phone or OS.has_feature("mobile")

# again = draw the sheet anew, restarted = the save was wiped.
func fill(sheet: VBoxContainer, again: Callable, restarted: Callable) -> void:
    var flip := func(key: String): return func():
        Game.state.settings[key] = not bool(Game.state.settings.get(key, true))
        Game.save_game()
        if key == "vibrate" and Game.state.settings.vibrate: Buzz.go(60, 0.6)      # so you feel what you switched on
        again.call()
    sheet.add_child(UI.switch("sound", "Sound", Sfx.on(), func():
        Sfx.set_on(not Sfx.on())
        again.call()))
    var feel := UI.hbox(8)
    feel.add_child(UI.grow(UI.switch("swerve", "Camera shake" if not phone() else "Shake", bool(Game.state.settings.shake), flip.call("shake"))))
    if phone(): feel.add_child(UI.grow(UI.switch("phone", "Vibration", bool(Game.state.settings.vibrate), flip.call("vibrate"))))
    sheet.add_child(feel)
    var tips := UI.hbox(8)
    tips.add_child(UI.grow(UI.switch("bulb", "Hints", Hints.on(), flip.call("hints"))))
    var show := UI.button("Show them again", false, 18)
    show.custom_minimum_size.x = 150
    show.disabled = Game.state.hints.is_empty()
    show.pressed.connect(func():
        Hints.again()
        again.call())
    tips.add_child(show)
    sheet.add_child(tips)
    sheet.add_child(_hit_size_row())
    if Store.enabled(): _store(sheet, again)
    var wipe := UI.button("Tap again: erase this save and start over" if reset_armed else "Start over", false, 19)
    if reset_armed: UI._letters(wipe, UI.BAD, 19, "bold")
    wipe.pressed.connect(func():
        if reset_armed:
            reset_armed = false
            Game.new_game(Game.start_town, true, true)      # the switches and a remove-ads purchase are kept
            note = ""
            restarted.call()
        else:
            reset_armed = true
            again.call())
    sheet.add_child(wipe)
    var stamp := FileAccess.get_file_as_string("res://build.txt").strip_edges()
    sheet.add_child(UI.label("Build %s. Fonts: Barlow, Saira Stencil, Kalam and Overpass, under the SIL Open Font License." % (stamp if stamp != "" else "unknown"), 16, UI.MUT))

func _store(sheet: VBoxContainer, again: Callable) -> void:
    if Store.no_ads():
        sheet.add_child(UI.label("Ads removed. Thank you. Reward ads stay available if you want a bonus.", 18, UI.GOOD))
    else:
        var price: String = Store.price_text()
        var buy := UI.button("Remove ads" + (", " + price if price != "" else ""), true, 21)
        buy.custom_minimum_size = Vector2(0, 52)
        buy.disabled = Store.busy
        buy.pressed.connect(Store.buy_remove_ads)
        sheet.add_child(buy)
        sheet.add_child(UI.label("One purchase, kept for good. It removes the ads that show at a depot after a run. Reward ads you choose to watch stay.", 17, UI.MUT))
    var restore := UI.button("Restore Purchases", false, 19)
    restore.disabled = Store.busy
    restore.pressed.connect(func():
        Store.restore(func(found: int):
            note = "Purchases restored." if found > 0 else Store.NO_STORE if found < 0 else "Nothing to restore on this account."
            again.call()))
    sheet.add_child(restore)
    if note != "" or Store.says != "": sheet.add_child(UI.label(Store.says if Store.says != "" else note, 17, UI.MUT))
    if Store.privacy_available():
        var privacy := UI.button("Privacy choices", false, 19)
        privacy.pressed.connect(Store.show_privacy)
        sheet.add_child(privacy)

# How big the mark is on a hit: a slider, with a hit and a kill as they will look on a bright road and on a dark one.
static func _hit_size_row() -> Control:
    var C: Dictionary = Game.CFG.sight
    var col := UI.vbox(0)
    var top := UI.hbox(8)
    top.add_child(UI.grow(UI.line("Hit marker size", 19, UI.INK, "bold")))
    var says := UI.line("", 19, UI.WARN, "bold", HORIZONTAL_ALIGNMENT_RIGHT)
    says.custom_minimum_size.x = 60.0
    top.add_child(says)
    col.add_child(top)
    var row := UI.hbox(14)
    var s := UI.slider(float(C.hit_least) * 100.0, float(C.hit_most) * 100.0, 5.0, "Hit marker size")
    row.add_child(UI.grow(s))
    var show := Control.new()
    show.custom_minimum_size = Vector2(116, 58)
    show.mouse_filter = Control.MOUSE_FILTER_IGNORE
    show.draw.connect(func():
        for i in range(2):
            var r := Rect2(i * 59.0, 0, 57, 58)
            show.draw_rect(r, Color("d2ad7c") if i == 0 else Color("2b2a2c"))
            RunSight.aim_mark(show, r.get_center(), 0.3, RunSight.INK if i == 0 else Color("ff4a35"), Game.hit_size())
            RunSight.cross(show, r.get_center(), 0.8, i == 1, Game.hit_size()))
    row.add_child(show)
    col.add_child(row)
    var tell := func(): says.text = "%d%%" % int(round(Game.hit_size() * 100.0))
    s.set_value_no_signal(Game.hit_size() * 100.0)
    tell.call()
    s.value_changed.connect(func(v: float):
        Game.state.settings.hit_size = v / 100.0
        tell.call()
        show.queue_redraw())
    s.drag_ended.connect(func(_changed: bool): Game.save_game())
    return col
