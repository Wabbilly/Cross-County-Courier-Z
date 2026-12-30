class_name WasAway
extends Node
# Notices that the player has been in another app, or had his phone locked, and tells the whole game.
# An iPhone stops a game altogether while something else is in front. The pause menu in a run and the music wait for Godot to say so (NOTIFICATION_APPLICATION_FOCUS_OUT and
# _IN), but the Godot this game is made with keeps it to itself on an iPhone (godot issue 115936, put right in 4.6.2): by the logs from Billy's phone the app was left ten
# times from Dec 22 to 29, and not one message came. So a run drove on by itself the moment he was back, with no hand at the wheel.
# Here the clock tells: the picture before this one is long ago, though those before it came one after the other. Then the messages are sent from here. If Godot has sent
# its own there is nothing to do. Only with the game as a player opens it (scripts/main.gd): under a test switch time does not go by the clock. Numbers: CFG.away.

var last := -1.0          # when the picture before this one came, seconds
var quick := 0            # so many came one after the other: a long one while a page is loading is nothing to go by
var heard := false        # Godot has said it itself since then
var mine := false         # these are my own words
var back := false         # "out" was said with the picture before this one, now comes "in"
var said := 0             # how often it had to (for the tests)

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    process_priority = -2000      # before the run takes its step

func _notification(what: int) -> void:
    if not mine and what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]: heard = true

# (The phone's own clock stands still while it sleeps, the time of day does not. That one can be set, so whichever has moved on further.)
func _process(_dt: float) -> void: picture(Time.get_ticks_msec() / 1000.0, Time.get_unix_time_from_system())

var last_day := 0.0
func picture(now: float, day: float) -> void:
    var C: Dictionary = Game.CFG.away
    var gap := maxf(now - last, day - last_day) if last >= 0.0 else 0.0
    last = now
    last_day = day
    if back:      # one picture later, as from Godot: the pause menu is open by then
        back = false
        _say(NOTIFICATION_APPLICATION_FOCUS_IN)
    var road: bool = get_parent().get("screen") == "run"
    if gap > float(C.secs[0 if road else 1]) and quick >= int(C.after) and not heard:
        said += 1
        back = true
        _say(NOTIFICATION_APPLICATION_FOCUS_OUT)
    quick = quick + 1 if gap < float(C.quick) else 0
    heard = false

func _say(what: int) -> void:
    mine = true
    get_tree().root.propagate_notification(what)
    mine = false
