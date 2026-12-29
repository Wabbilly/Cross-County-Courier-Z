extends SceneTree
# Opens the game as a player does, intro and all, and lets player.gd play it. Started by first_run.sh. (The player is read once the game's own scripts are there: he uses them.)

func _initialize() -> void:
    change_scene_to_file.call_deferred(ProjectSettings.get_setting("application/run/main_scene"))
    _come.call_deferred()

func _come() -> void:
    var player: GDScript = load("res://tools/playtest/first_run/player.gd")
    if player == null or not player.can_instantiate(): return quit(1)
    root.add_child(player.new())
