extends Node
# A picture of every first-time hint, and of the three lines the guided start adds on the road, as it looks in the game (phone words), one file each, twice its size, for the Dev Tool's Builds tab:
#   xvfb-run -s "-screen 0 900x200x24" godot --path . --rendering-driver opengl3 --resolution 780x60 res://tools/playtest/hint_cards.tscn -- --out=/tmp/hint_cards

func _ready() -> void:
    var out := "/tmp/hint_cards"
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
    DirAccess.make_dir_recursive_absolute(out)
    SettingsSheet.pretend_phone = true
    for h in Hints.all() + Game.CFG.guide.road:
        var vp := SubViewport.new()
        vp.size = Vector2i(780, 64)
        vp.size_2d_override = Vector2i(390, 32)
        vp.size_2d_override_stretch = true
        vp.transparent_bg = true
        vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
        add_child(vp)
        var line := Hints.Line.new(h)
        line.size = Vector2(390, 28)
        vp.add_child(line)
        await get_tree().process_frame
        await RenderingServer.frame_post_draw
        await RenderingServer.frame_post_draw
        var r := line.face()
        vp.get_texture().get_image().get_region(Rect2i(int(r.position.x) * 2, 0, int(r.size.x) * 2 + 6, 62)).save_png("%s/%s.png" % [out, h.id])
        print("HINT %s | %s | %s" % [h.id, h.icon, line.says])
        vp.queue_free()
    get_tree().quit()
