class_name ReadAhead
extends Node
# Reads what the first run of a session needs before it starts (P3, Dec 22). Nothing here is extra: a run would read the same files itself, all at once,
# while the player waits.
#   - the big pictures of the ground and the sky, and which blockade stands at which exit: while the launch image is still up
#   - the raiders, the boss and the zombies: while the menus are up, one file at a time, and only while no finger is on the screen
# A run that starts before it is through reads the rest itself.
# Numbers: CFG.warm.ahead. Sounds do the same in scripts/sfx.gd.

static var todo: Array = []      # what is left, as things to call
static var begun := false
static var kept: Array = []       # what was read stays, or it would be thrown away again before the run asks for it

var wait := 0.0

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    wait = float(Game.CFG.warm.ahead.first)
    if not begun:
        begun = true
        for id in Game.CFG.warm.ahead.pics: RunLand.pic(id)
        RunBlocks.picks()
        todo = steps()

# Asks for a file that is read in a thread of its own. Without a screen (the trip test) it waits until it is there: Godot's stand-in for a renderer keeps its list of meshes without
# a lock, and two threads that add to it at the same time break the memory. A test then died now and then, each time somewhere else (found Dec 30; 2,100 files read at once: 1 to 17
# errors, one after the other: none). A real renderer has the lock: 4,200 files without an error.
static func in_a_thread(path: String) -> void:
    ResourceLoader.load_threaded_request(path)
    if DisplayServer.get_name() != "headless": return
    while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: OS.delay_usec(100)

static func steps() -> Array:
    var out: Array = []
    for path in RunWarm.paths(): out.append(func(): kept.append(load(path)))
    out.append(func(): ZombieCrowd.load_kit())
    return out

func _input(ev: InputEvent) -> void:
    if ev is InputEventScreenTouch or ev is InputEventScreenDrag or ev is InputEventMouse or ev is InputEventKey: wait = float(Game.CFG.warm.ahead.quiet)

func _process(dt: float) -> void:
    if todo.is_empty() or get_parent().screen == "run":      # (a run has read everything by now)
        if get_parent().screen == "run": todo.clear()
        return set_process(false)
    wait -= dt
    if wait > 0.0: return
    wait = float(Game.CFG.warm.ahead.every)
    todo.pop_front().call()
