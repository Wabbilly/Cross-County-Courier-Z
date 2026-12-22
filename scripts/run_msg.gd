class_name RunMsg
extends Control
# The line under the gauges during a run: a few words with a sign on a dark plate, so it reads over any sky. What to do about it stands in its own
# patch of colour ("SIDESWIPE", BRAKE). Set text to show something, "" to clear it. run._say() is the way in; the sign and the colour come from the
# words (LOOK), so nobody who says something has to know about them.

const H := 30.0
const FS := 18
const DANGER := Color("d0281f")
const TONE := {"danger": DANGER, "warn": Color("f0b41c"), "good": Color("7fd08a"), "info": Color("efe5cb")}
# The first entry whose word is in the message wins: [word, sign, tone].
const LOOK := [
    ["VIEW: ", "eye", "info"], ["HOLDS ", "gate", "danger"], ["LAST EXIT", "exit", "warn"], ["IS OPEN", "gate", "good"], ["DRAG TO AIM", "aim", "info"], ["EASY ON", "trunk", "warn"], ["+$", "coin", "good"], ["-$", "coin", "warn"], ["PAINT", "star", "good"], ["DEPOT", "exit", "good"],
    ["OUT OF GAS", "pump", "danger"], ["LOW FUEL", "pump", "danger"], ["LOW GAS", "pump", "danger"], ["TOO LITTLE GAS", "pump", "danger"], ["TANK FULL", "pump", "good"], ["GAS +", "pump", "good"],
    ["OUT OF AMMO", "shell", "danger"], ["AMMO +", "shell", "good"], ["NITROUS", "bolt", "info"], ["TOW TRUCK", "tow", "info"], ["TURNING BACK", "exit", "info"],
    ["NO MORE", "check", "good"], ["GONE", "check", "good"], ["TIRE FIXED", "check", "good"], ["FELL OFF", "check", "good"], ["HE MISSED", "check", "good"], ["BLOWN OPEN", "check", "good"], ["ARMOR IS COMING OFF", "check", "good"],
    ["OUTLASTED", "check", "good"], ["OUTRAN", "check", "good"], ["HELD OFF", "check", "good"], ["BROKE OFF", "check", "good"], ["GAVE UP", "check", "good"],
    ["YOU WON", "flag", "good"], ["GO!", "flag", "good"], ["ROADSTER", "flag", "warn"],
    ["SWERVE HARD", "hand", "danger"], ["ON THE TRAILER", "trailer", "danger"], ["ROADBLOCK", "barrier", "danger"], ["MINE", "mine", "danger"],
    ["SHOOT", "aim", "warn"], ["GET BEHIND", "aim", "warn"], ["RAMMER", "truck", "danger"], ["TRUCK", "truck", "danger"], ["TECHNICAL", "truck", "danger"], ["FLATBED", "truck", "danger"], ["HAULER", "truck", "danger"], ["TRAILER", "truck", "danger"],
    ["BIKE", "bike", "danger"], ["RIDER", "bike", "danger"], ["TORN OFF", "spanner", "warn"], ["LOST", "cross", "danger"], ["%", "trunk", "warn"]]
# What to do, in its own patch: [word, sign].
const DO := [["CHANGE LANES", "lanes"], ["SWERVE", "swerve"], ["BRAKE", "brake"], ["TAKE THIS EXIT", "exit"], ["RAM", "swerve"], ["SHOOT", "aim"], ["CATCH UP", "warn"]]

var text := "":
    set(v):
        if v == text: return
        text = v
        custom_minimum_size.y = H * maxf(1.0, v.count("\n") + 1.0)
        queue_redraw()

func _init() -> void:
    custom_minimum_size = Vector2(0, H)
    mouse_filter = Control.MOUSE_FILTER_IGNORE

# The sign and the tone of a message: {icon, tone}.
static func look(says: String) -> Dictionary:
    for l in LOOK:
        if says.contains(l[0]): return {"icon": l[1], "tone": l[2]}
    return {"icon": "warn", "tone": "danger"}

func danger() -> bool: return text != "" and look(text).tone == "danger"

func _draw() -> void:
    if text == "": return
    var lines := text.split("\n")
    var it := look(text)
    var tone: Color = TONE[it.tone]
    for i in range(lines.size()):
        var parts := String(lines[i]).trim_prefix("VIEW: ").split(" · ")
        var act := ""      # the last part, when it says what to do
        var act_icon := ""
        if parts.size() > 1 and it.tone in ["danger", "warn"]:
            for d in DO:
                if act == "" and (String(parts[-1]).begins_with(d[0]) or String(parts[-1]).ends_with(" LANE")):
                    act = parts[-1]
                    act_icon = d[1]
        var head: String = parts[0] if act != "" else "  ".join(parts)
        var room := size.x - 24.0 - (32.0 if i == 0 else 12.0) - (UI.text_width(act, FS, "heavy") + 42.0 if act != "" else 0.0)
        var fs := UI.fit_size(head, room, FS, 13, "heavy")
        var w := UI.text_width(head, fs, "heavy") + (40.0 if i == 0 else 20.0)
        var aw := UI.text_width(act, FS, "heavy") + 36.0 if act != "" else 0.0
        var x := (size.x - w - aw) / 2.0
        var y := i * H + 2.0
        draw_style_box(UI.box(Color(0.05, 0.045, 0.04, 0.82), 5, 0), Rect2(x, y, w + aw, H - 4.0))
        if i == 0:
            draw_rect(Rect2(x, y, 3.0, H - 4.0), tone)
            UI.icon(self, it.icon, Vector2(x + 10.0, y + 4.5), 17.0, tone if it.tone != "danger" else Color("ff6a55"))
        draw_string(UI.font("heavy"), Vector2(x + (33.0 if i == 0 else 10.0), y + 19.5), head, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.INK)
        if act != "":
            draw_style_box(UI.box(DANGER, 4, 0), Rect2(x + w, y + 2.0, aw - 3.0, H - 8.0))
            UI.icon(self, act_icon, Vector2(x + w + 7.0, y + 5.0), 16.0, Color.WHITE)
            draw_string(UI.font("heavy"), Vector2(x + w + 27.0, y + 19.5), act, HORIZONTAL_ALIGNMENT_LEFT, -1, FS, Color.WHITE)
