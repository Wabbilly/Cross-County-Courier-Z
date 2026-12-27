extends SceneTree
# Writes down what Godot sets differently on a phone (every project setting with a ".mobile" version), so that a computer can be started with the same.
#   godot --headless --path . -s tools/playtest/phone_settings.gd -- --out=<user folder>/display.cfg      (the game's settings override, see scripts/frame_rate.gd)
# Used by phone_view.sh. Until Dec 26 it was left out there, and nobody saw that a phone drew the car's shadow with teeth like a saw.

func _init() -> void:
    var out := ""
    for a in OS.get_cmdline_user_args(): if a.begins_with("--out="): out = a.trim_prefix("--out=")
    var f := ConfigFile.new()
    for p in ProjectSettings.get_property_list():
        var key := String(p.name)
        if not key.ends_with(".mobile"): continue
        var plain := key.trim_suffix(".mobile")
        var here = ProjectSettings.get_setting(key)
        if here == ProjectSettings.get_setting(plain): continue
        f.set_value(plain.get_slice("/", 0), plain.trim_prefix(plain.get_slice("/", 0) + "/"), here)
        print("ON A PHONE ", plain, " = ", here, " (a computer: ", ProjectSettings.get_setting(plain), ")")
    quit(0 if out == "" or f.save(out) == OK else 1)
