extends "res://tools/playtest/probe_run.gd"
# The probe run without its picture: the camera and the gauges stand still, so careers go quicker. The rules are the same.
func _camera(_k: float) -> void: pass
func _hud(_dt: float) -> void: pass
func _ready() -> void:
    super()
    hud_ctl.visible = false
    hud.mid.visible = false
