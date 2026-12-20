extends SceneTree
# Writes the bolt-on extras (scripts/car_extras.gd) down for the Dev Tool's Car tab, which shows them on its own car: data/extras.json there.
#   godot --headless --path . -s tools/dump_extras.gd -- --out=/tmp/extras.json
# Run it again after changing an extra. Places are in tenths of a millimetre, normals in hundredths, in car space; "c" is a place in "colors" for each vertex.

func _initialize() -> void:
    _go.call_deferred()

func _go() -> void:
    await process_frame
    var out := "extras.json"
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
    var game := root.get_node("Game")
    var extras: GDScript = load("res://scripts/car_extras.gd")
    var from := {}
    for r in JSON.parse_string(FileAccess.get_file_as_string("res://data/regions.json")).regions:
        if r.sells.get("part", "") != "": from[r.sells.part] = r.name
    var all := []
    var tris := 0
    for id in game.CFG.extras:
        var st := SurfaceTool.new()
        st.create_from(extras.mesh(id), 0)
        st.index()
        var a: Array = st.commit_to_arrays()
        var p := []
        var n := []
        var c := []
        var colors := []
        for v in a[Mesh.ARRAY_VERTEX]: p.append_array([roundi(v.x * 1e4), roundi(v.y * 1e4), roundi(v.z * 1e4)])
        for v in a[Mesh.ARRAY_NORMAL]: n.append_array([roundi(v.x * 100.0), roundi(v.y * 100.0), roundi(v.z * 100.0)])
        for v in a[Mesh.ARRAY_COLOR]:
            var hex: String = v.to_html(false)
            if not colors.has(hex): colors.append(hex)
            c.append(colors.find(hex))
        var i: Array = Array(a[Mesh.ARRAY_INDEX])
        tris += i.size() / 3
        all.append({"id": id, "name": game.CFG.extras[id].name, "region": from.get(id, ""), "lid": id in extras.LID, "colors": colors, "p": p, "n": n, "c": c, "i": i})
    var at: Vector3 = extras.LID_AT
    FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"kind": "ccz-extras", "lid_at": [at.x, at.y, at.z], "extras": all}))
    print("%d extras, %d triangles" % [all.size(), tris])
    quit()
