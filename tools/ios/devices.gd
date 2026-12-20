extends SceneTree
# Reads the list of phones Apple's devicectl writes as JSON and prints one line per iPhone, for phone.sh (macOS has no JSON reader of its own in the shell):
#   DEVICE|udid|name|model|iOS version|developer mode|paired|connection
# godot --headless --script tools/ios/devices.gd -- devices.json

func _init() -> void:
    var args := OS.get_cmdline_user_args()
    var data = JSON.parse_string(FileAccess.get_file_as_string(args[0])) if args.size() > 0 else null
    var got = data.get("result", {}) if data is Dictionary else {}
    var list: Array = got.get("devices", [got]) if got is Dictionary else []      # "list devices" gives a list, "device info details" one phone
    var lines := []
    for d in list:
        var hw: Dictionary = d.get("hardwareProperties", {})
        var dev: Dictionary = d.get("deviceProperties", {})
        var con: Dictionary = d.get("connectionProperties", {})
        if not (String(hw.get("deviceType", "")) == "iPhone" or String(hw.get("productType", "")).begins_with("iPhone")): continue
        var fields := [hw.get("udid", d.get("identifier", "")), dev.get("name", "iPhone"), hw.get("marketingName", hw.get("productType", "?")), dev.get("osVersionNumber", "?"), dev.get("developerModeStatus", "unknown"), con.get("pairingState", "unknown"), con.get("transportType", "none")]
        lines.append([0 if con.get("transportType", "") == "wired" else (1 if con.has("transportType") else 2), "DEVICE|" + "|".join(fields.map(func(f): return String(str(f)).replace("|", " ")))])
    lines.sort_custom(func(a, b): return a[0] < b[0])      # the one on the cable first
    for l in lines: print(l[1])
    quit()
