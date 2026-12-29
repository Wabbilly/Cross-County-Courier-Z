class_name RunPause
extends CanvasLayer
# The pause menu of a run: back to the road, what is on board, sound and music, and calling the run off. run.gd adds it and calls open(); run._resume() takes it away.

func open(run: Node3D) -> void:
    Sfx.play("click")
    Sfx.stop_engine()
    get_tree().paused = true
    process_mode = Node.PROCESS_MODE_ALWAYS
    layer = 5
    var shade := ColorRect.new()
    shade.color = Color(0, 0, 0, 0.66)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(shade)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.add_child(center)
    var p := PanelContainer.new()
    var face := UI.skin("drawer")
    face.content_margin_left = 18
    face.content_margin_right = 18
    face.content_margin_top = 10
    face.content_margin_bottom = 18
    p.add_theme_stylebox_override("panel", face)
    p.custom_minimum_size = Vector2(336, 0)
    center.add_child(p)
    var v := UI.vbox(9)
    p.add_child(v)
    var head := UI.hbox(8)
    head.custom_minimum_size.y = 30
    head.add_child(UI.middle(UI.grow(UI.shaded(UI.line("Paused", 25, UI.INK, "heavy")))))
    var left := "%s, %d mi" % [Game.towns[run.run.to].name, int(ceil(run.miles_left(run.miles)))]
    var fs := UI.fit_size(left, 190.0, 19, 14, "bold")
    var l := UI.shaded(UI.line(left, fs, UI.MUT, "bold", HORIZONTAL_ALIGNMENT_RIGHT))
    l.custom_minimum_size.x = UI.text_width(left, fs, "bold") + 4.0
    head.add_child(UI.middle(l))
    v.add_child(head)
    for j in Game.state.cargo: v.add_child(_load(j))
    var sound := UI.space()      # (its own box, so that only it is made anew)
    v.add_child(sound)
    _sound(sound)
    _quit(run, v)
    var go := UI.go_button("Back to the road")
    go.pressed.connect(run._resume)
    v.add_child(go)

# What is riding along: its spot on the car, where it goes and by when, what it pays and how it is holding up.
func _load(j: Dictionary) -> Control:
    var plate := UI.skinned("plate")
    var pf: SkinBox = plate.get_theme_stylebox("panel")
    pf.content_margin_top = 7
    pf.content_margin_bottom = 7
    pf.content_margin_left = 16
    pf.content_margin_right = 16
    var row := UI.hbox(10)
    var spot := UI.space(34, 34)
    spot.draw.connect(func():
        spot.draw_rect(Rect2(0, 0, 34, 34), UI.SLOT[j.slot])
        UI.icon(spot, j.slot, Vector2(8, 8), 18, UI.INK))
    row.add_child(UI.middle(spot))
    var words := UI.vbox(-3)
    words.add_child(UI.stamped(UI.line(String(j.name), 20, UI.DARK, "heavy")))
    words.add_child(UI.stamped(UI.line("%s, %s" % [Game.towns[j.dest].name, UI.day(float(j.due))], 17, UI.DARK, "bold")))
    row.add_child(UI.grow(words))
    var nums := UI.vbox(-3)
    nums.custom_minimum_size.x = 62
    nums.add_child(UI.stamped(UI.line(UI.money(Early.owed(j)), 20, UI.DARK, "heavy", HORIZONTAL_ALIGNMENT_RIGHT)))
    nums.add_child(UI.stamped(UI.line("%d%%" % int(ceil(float(j.cond))), 18, UI.DARK if float(j.cond) >= float(Game.CFG.cargo.full_pay) else UI.DARK_BAD, "heavy", HORIZONTAL_ALIGNMENT_RIGHT)))
    row.add_child(nums)
    plate.add_child(row)
    return plate

func _sound(on: Control) -> void:
    for c in on.get_children(): c.queue_free()
    var row := UI.hbox(8)
    var b := UI.switch("sound", "Sound", Sfx.on(), func():
        Sfx.set_on(not Sfx.on())
        _sound(on), false)
    row.add_child(UI.grow(b))
    row.add_child(UI.grow(UI.switch("note", "Music", Music.on(), func():
        Music.set_on(not Music.on())
        _sound(on), false)))
    on.custom_minimum_size.y = b.custom_minimum_size.y
    row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    on.add_child(row)

# Calling the run off (decided Dec 19): the fee is on the button, and it takes a second tap. In a boss fight it is turning back, which is free.
func _quit(run: Node3D, v: VBoxContainer) -> void:
    var cost: Dictionary = run.quit_costs()
    var boss: bool = float(cost.fee) <= 0.0
    var b := UI.button("Turn back" if boss else "Quit this run, %s" % UI.money(cost.fee), false, 19)
    b.disabled = not run.can_quit()
    b.set_meta("armed", false)
    b.pressed.connect(func():
        if not b.get_meta("armed"):
            b.set_meta("armed", true)
            b.text = "Tap again: %s to %s" % ["back" if boss else "towed", Game.towns[cost.town].name]
            b.add_theme_font_size_override("font_size", UI.fit_size(b.text, 270.0, 19, 13, "bold"))
            for c in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(c, UI.BAD)
            return
        run.quit_run())
    v.add_child(b)
