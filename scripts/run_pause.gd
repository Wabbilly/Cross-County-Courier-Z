class_name RunPause
extends CanvasLayer
# The pause menu of a run: back to the road, what is on board, and the sound. run.gd adds it and calls open(); run._resume() takes it away.

func open(run: Node3D) -> void:
    if not is_inside_tree():      # the window lost focus while the run was still being set up: it could not be added yet
        run.add_child.call_deferred(self)
        await tree_entered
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
    head.add_child(UI.middle(UI.grow(UI.shaded(UI.line("Pulled over", 25, UI.INK, "heavy")))))
    var left := "%d miles to %s" % [int(ceil(maxf(0.0, run.miles - run.prog))), Game.towns[run.run.to].name]
    var l := UI.shaded(UI.line(left, 18, UI.MUT, "body", HORIZONTAL_ALIGNMENT_RIGHT))
    l.custom_minimum_size.x = minf(200.0, UI.text_width(left, 18) + 4.0)
    head.add_child(UI.middle(l))
    v.add_child(head)
    for j in Game.state.cargo:      # what is riding along
        var plate := UI.skinned("plate")
        var pf: SkinBox = plate.get_theme_stylebox("panel")
        pf.content_margin_top = 7
        pf.content_margin_bottom = 7
        var row := UI.hbox(8)
        var words := UI.vbox(-3)
        words.add_child(UI.stamped(UI.line(String(j.name), 20, UI.DARK, "heavy")))
        words.add_child(UI.stamped(UI.line("to %s by %s, %s" % [Game.towns[j.dest].name, UI.day(float(j.due)), UI.money(j.pay)], 17, UI.DARK)))
        row.add_child(UI.grow(words))
        var cond := UI.stamped(UI.line("%d%%" % int(ceil(float(j.cond))), 24, UI.DARK if float(j.cond) >= 50.0 else UI.DARK_BAD, "heavy", HORIZONTAL_ALIGNMENT_RIGHT))
        cond.custom_minimum_size.x = 56
        row.add_child(UI.middle(cond))
        plate.add_child(row)
        v.add_child(plate)
    var snd := UI.button("", false, 19)
    var label := func(): snd.text = "Sound: on" if Sfx.on() else "Sound: off"
    label.call()
    snd.pressed.connect(func():
        Sfx.set_on(not Sfx.on())
        label.call())
    v.add_child(snd)
    var go := UI.go_button("Back to the road")
    go.pressed.connect(run._resume)
    v.add_child(go)
