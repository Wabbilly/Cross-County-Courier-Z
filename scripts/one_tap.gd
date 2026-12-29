class_name OneTap
extends Node
# Two quick taps at the same place are one, on every page that is not the road. The yellow button always stands at the same place, so that a thumb can walk through a depot.
# But a thumb that tapped twice without meaning to met what the first tap had put there: a part to buy, the start of the run, or the button that erases the save.
# Time is counted in pictures here, and none counts for more than a thirtieth of a second: a tap made while the next page was still loading was meant for the old one.
# Numbers: CFG.one_tap.

static var now := 0.0      # seconds since the game began, without the stops

var last := {}      # the mouse (0; on a phone Godot makes one out of the finger, and the buttons go by it) or the finger (1 and up) -> [when, where] its last tap ended
var down := {}      # where the one that is down began
var gone := {}      # the ones that were taken away and are still down

func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS      # (the pause menu too)

func _process(dt: float) -> void: now += minf(dt, 1.0 / 30.0)

func _input(ev: InputEvent) -> void:
    var mouse: bool = ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT
    if not mouse and not ev is InputEventScreenTouch: return
    var it: int = 0 if mouse else 1 + ev.index
    var C: Dictionary = Game.CFG.one_tap
    if ev.pressed:
        gone.erase(it)
        if last.has(it) and now - float(last[it][0]) < float(C.secs) and ev.position.distance_to(last[it][1]) < float(C.near) and not _on_the_road():
            gone[it] = true
            get_viewport().set_input_as_handled()
        else: down[it] = ev.position
    elif gone.erase(it): get_viewport().set_input_as_handled()
    elif down.has(it):
        if ev.position.distance_to(down[it]) < float(C.near) / 3.0: last[it] = [now, ev.position]
        else: last.erase(it)      # that was no tap, he pulled at something
        down.erase(it)

func _on_the_road() -> bool:      # every tap counts there. Not behind the pause menu, and not once the run is over
    var main := get_parent()
    return main.screen == "run" and is_instance_valid(main.current) and String(main.current.get("over")) == "" and not get_tree().paused
