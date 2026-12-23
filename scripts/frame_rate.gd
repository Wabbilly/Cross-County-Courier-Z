class_name FrameRate
extends RefCounted
# How many pictures a second the game asks the phone for: 60, or 120 where it is switched on (P4, Dec 22).
# Godot looks at display/window/ios/allow_high_refresh_rate once, when the app starts, and there is no way to change it later. So the wish is written into
# FILE, which project.godot names as its settings override (application/config/project_settings_override), and counts from the next start on.
# With Low Power Mode on, or on a phone without a 120 screen, the phone itself stays at 60 whatever is asked.

const FILE := "user://display.cfg"
const SETTING := "display/window/ios/allow_high_refresh_rate"

static func high_now() -> bool: return bool(ProjectSettings.get_setting(SETTING, false))      # what this start of the app asks for
static func high_next() -> bool:      # what the next one will ask for
    var f := ConfigFile.new()
    if f.load(FILE) != OK: return false
    return bool(f.get_value("display", "window/ios/allow_high_refresh_rate", false))

static func ask(high: bool) -> void:
    if not high:
        if FileAccess.file_exists(FILE): DirAccess.remove_absolute(FILE)
        return
    var f := ConfigFile.new()
    f.set_value("display", "window/ios/allow_high_refresh_rate", true)
    f.save(FILE)

# What the screen can show now: 120, or 60 (also in Low Power Mode, and wherever the engine cannot tell).
static func screen() -> float:
    var hz := DisplayServer.screen_get_refresh_rate()
    return hz if hz > 0.0 else 60.0
