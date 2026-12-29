class_name SettingsSheet
extends RefCounted
# The Settings: sound, music, camera shake, vibration (a phone's only), hints, the size of the hit marker, starting over, and with the store switched on
# remove ads, Restore Purchases and privacy choices. The two web pages are always there. The garage shows them in its drawer, the title screen in one of its own.

# Apple wants both inside the app (App Review guidelines 5.1.1(i) and 1.5). The pages are written by build.py in the repo Wabbilly/wabbilly.github.io.
const POLICY_URL := "https://wabbilly.github.io/privacy.html"
const HELP_URL := "https://wabbilly.github.io/support.html"

var note := ""                # what a restore came to
var reset_armed := false      # Start over needs a second tap
var armed_at := 0.0           # (OneTap.now)
var fold: Fold                # the list, when it is up
static var pretend_phone := false      # for the trip test

static func phone() -> bool: return pretend_phone or OS.has_feature("mobile")

# again = draw the sheet anew, restarted = the save was wiped, room = how high all of "into" may be on this screen.
func fill(into: VBoxContainer, again: Callable, restarted: Callable, room: Callable) -> void:
    fold = Fold.new(room, fold.scroll.scroll_vertical if is_instance_valid(fold) else 0)
    into.add_child(fold)
    var sheet := fold.list
    var flip := func(key: String): return func():
        Game.state.settings[key] = not bool(Game.state.settings.get(key, true))
        Game.save_game()
        if key == "vibrate" and Game.state.settings.vibrate: Buzz.go(60, 0.6)      # so you feel what you switched on
        again.call()
    var ears := UI.hbox(8)
    ears.add_child(UI.grow(UI.switch("sound", "Sound", Sfx.on(), func():
        Sfx.set_on(not Sfx.on())
        again.call())))
    ears.add_child(UI.grow(UI.switch("note", "Music", Music.on(), func():
        Music.set_on(not Music.on())
        again.call())))
    sheet.add_child(ears)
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
    sheet.add_child(_pages())
    var wipe := UI.button("Tap again: erase this save and start over" if reset_armed else "Start over", false, 19)
    if reset_armed: UI._letters(wipe, UI.BAD, 19, "bold")
    wipe.pressed.connect(func():
        if reset_armed:
            if OneTap.now - armed_at < float(Game.CFG.one_tap.erase): return      # what it says now has to be read first
            reset_armed = false
            Game.new_game(Game.start_town, true, true)      # the switches and a remove-ads purchase are kept
            note = ""
            restarted.call()
        else:
            reset_armed = true
            armed_at = OneTap.now
            again.call())
    sheet.add_child(wipe)
    var stamp := FileAccess.get_file_as_string("res://build.txt").strip_edges()
    sheet.add_child(UI.label("Build %s. Fonts: Barlow, Saira Stencil, Kalam and Overpass, under the SIL Open Font License." % (stamp if stamp != "" else "unknown"), 16, UI.MUT))
    for b in sheet.find_children("*", "Button", true, false): b.mouse_filter = Control.MOUSE_FILTER_PASS      # a finger can drag the list by its buttons

# The privacy policy and the help page, in the phone's browser. With the store off too. (Not "Privacy choices" below: that is Google's consent form.)
static func _pages() -> Control:
    var row := UI.hbox(8)
    for page in [["Privacy policy", POLICY_URL], ["Help and contact", HELP_URL]]:
        var b := UI.button(page[0], false, 19)
        b.pressed.connect(OS.shell_open.bind(page[1]))
        row.add_child(UI.grow(b))
    return row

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

# The list itself: as high as what is in it, and where the screen is too short for that it scrolls, with a shade over the edge that has more behind it.
class Fold extends MarginContainer:
    const SHADE := 22.0
    var list := UI.vbox(6)
    var scroll := ScrollContainer.new()
    var shade := UI.space()
    var room: Callable
    var back: int                 # where it was scrolled to before a switch drew it anew
    var made := Engine.get_process_frames()

    func _init(room_: Callable, back_: int) -> void:
        room = room_
        back = back_
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
        scroll.add_child(UI.grow(list))
        add_child(scroll)
        add_child(shade)
        shade.draw.connect(_paint)
        scroll.get_v_scroll_bar().value_changed.connect(func(_v: float): shade.queue_redraw())
        list.minimum_size_changed.connect(fit)

    func _ready() -> void:
        get_viewport().size_changed.connect(fit)
        fit.call_deferred()

    func fit() -> void:
        if not is_inside_tree(): return
        var left: float = room.call()
        for c in get_parent().get_children():      # what stands above and below it: the heading, Done
            if c != self and c is Control and c.visible: left -= c.get_combined_minimum_size().y + get_parent().get_theme_constant("separation")
        custom_minimum_size.y = minf(left, list.get_combined_minimum_size().y)
        if Engine.get_process_frames() - made < 4: scroll.set_deferred("scroll_vertical", back)      # (the words need a frame or two to find their lines)
        shade.queue_redraw()

    func more() -> float: return list.size.y - scroll.size.y      # what does not fit

    func _paint() -> void:
        for k in range(11):
            var a := 0.075 * k
            if scroll.scroll_vertical > 2: shade.draw_rect(Rect2(0, SHADE - (k + 1) * 2.0, shade.size.x, 2), Color(0, 0, 0, a))
            if scroll.scroll_vertical < more() - 2.0: shade.draw_rect(Rect2(0, shade.size.y - SHADE + k * 2.0, shade.size.x, 2), Color(0, 0, 0, a))
