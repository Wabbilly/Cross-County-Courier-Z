class_name StayAwake
extends Node
# Godot keeps the screen lit for as long as the game is open. A phone that was put down on the job board never went dark: it lay there and drew the garage until its battery
# was empty. Now the screen stays lit while a run is on, and in the menus for some minutes after the last touch (CFG.awake). After that the phone goes dark as it does anywhere.
# Coming back is the business of scripts/was_away.gd. Only with the game as a player opens it (scripts/main.gd).

var still := 0.0          # seconds since anybody touched it
var lit := true           # what the phone was told last

func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS

func _input(_ev: InputEvent) -> void: still = 0.0

func _process(dt: float) -> void:
    still += dt
    if wanted() == lit: return
    lit = not lit
    DisplayServer.screen_set_keep_on(lit)

func wanted() -> bool:
    var main := get_parent()
    if main.screen == "run" and not get_tree().paused and String(main.current.get("over")) == "": return true      # (nobody has to touch it all the time there)
    if main.has_node("PhoneTest") and main.get_node("PhoneTest").ride != null: return true      # a test ride plays by itself
    return still < float(Game.CFG.awake)
