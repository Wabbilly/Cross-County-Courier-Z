@tool
extends EditorScenePostImport
# Runs when Godot imports an enemy model. Gives every mesh a viewing distance, so the whole vehicle turns into its one-mesh far
# version (Far, Far_Wrecked) beyond FAR_AT metres from the camera, without any game code.

const FAR_AT := 42.0
const FAR_BOSS := 60.0      # for anything with a trailer: its cab and trailer each have their own far version
const SLACK := 1.5      # so it does not flicker between the two at the edge

var far := FAR_AT

func _post_import(scene: Node) -> Object:
    if scene.find_child("Far", true, false) != null:
        if scene.find_child("Trailer", true, false) != null: far = FAR_BOSS
        _walk(scene)
    return scene

func _walk(n: Node) -> void:
    if n is GeometryInstance3D:
        if String(n.name).begins_with("Far"):
            n.visibility_range_begin = far
            n.visibility_range_begin_margin = SLACK
        else:
            n.visibility_range_end = far
            n.visibility_range_end_margin = SLACK
    for c in n.get_children():
        _walk(c)
