class_name RunPause
extends CanvasLayer
# The pause menu of a run. run.gd adds it and calls open(); run._resume() takes it away again.

func open(run: Node3D) -> void:
    Sfx.play("click")
    Sfx.stop_engine()
    get_tree().paused = true
    process_mode = Node.PROCESS_MODE_ALWAYS
    layer = 5
    var shade := ColorRect.new()
    shade.color = Color(0, 0, 0, 0.6)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(shade)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.add_child(center)
    var p := UI.panel(UI.PAN, 16, 16)
    p.custom_minimum_size = Vector2(300, 0)
    center.add_child(p)
    var v := UI.vbox(10)
    p.add_child(v)
    v.add_child(UI.label("Paused", 24))
    var go := UI.button("Back to the road", true, 18)
    go.custom_minimum_size = Vector2(0, 54)
    go.pressed.connect(run._resume)
    v.add_child(go)
    var snd := UI.button("", false, 15)
    var label := func(): snd.text = "Sound: on" if Sfx.on() else "Sound: off"
    label.call()
    snd.pressed.connect(func():
        Sfx.set_on(not Sfx.on())
        label.call())
    v.add_child(snd)
