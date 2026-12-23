class_name Buzz
extends RefCounted
# The phone's buzzer (P1, Dec 22). Every buzz goes through here, and never on the thread that draws the game.
# Why: Godot lets an iPhone's haptic engine switch itself off whenever nothing has buzzed for a while (setAutoShutdownEnabled in its
# apple_embedded.mm), and the next buzz waits until it is awake again. That stopped the picture for 67 ms at the first boost of a test ride.
# Here the wait happens beside the game: the buzz itself comes a blink late after a quiet stretch, the picture does not stop.
# How strong and when: CFG.feel (buzz_from), scripts/car_feel.gd.

static var job := -1              # the buzz that is being sent off, in the engine's pool of threads
static var asked := 0             # tests and the phone test's log: buzzes asked for, left out because one was still on its way,
static var left_out := 0
static var took: Array = []       # and how long each took to be sent off, milliseconds (the log empties it)
static var stand_in := Callable()      # a test's own buzzer: func(ms, strength). It also makes a computer buzz

static func on() -> bool: return (OS.has_feature("mobile") or stand_in.is_valid()) and bool(Game.state.get("settings", {}).get("vibrate", true))

# ms long, strength 0..1
static func go(ms: int, strength: float) -> void:
    if not on(): return
    asked += 1
    if job >= 0:
        if not WorkerThreadPool.is_task_completed(job):      # still waking up for the one before: two at once would only queue up
            left_out += 1
            return
        done()
    job = WorkerThreadPool.add_task(_send.bind(ms, strength), false, "buzz")

static func _send(ms: int, strength: float) -> void:
    var t := Time.get_ticks_usec()
    if stand_in.is_valid(): stand_in.call(ms, strength)
    else: Input.vibrate_handheld(ms, strength)
    _took.call_deferred((Time.get_ticks_usec() - t) / 1000.0)

static func _took(ms: float) -> void:
    took.append(ms)
    if took.size() > 20: took.pop_front()

static func done() -> void:      # waits for the last one (the pool wants every job collected)
    if job >= 0: WorkerThreadPool.wait_for_task_completion(job)
    job = -1
