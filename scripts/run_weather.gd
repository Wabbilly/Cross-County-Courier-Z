class_name RunWeather
extends Node3D
# What falls or blows through the air of a region: rain, snow, dust (CFG.scenery, "air" of a look). Built in the weather step.
var run: Node
var sc: Node
func setup(r: Node, s: Node) -> void:
    run = r
    sc = s
func tick(_dt: float, _m: Array) -> void: pass
