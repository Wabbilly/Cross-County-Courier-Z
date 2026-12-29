extends SceneTree
# Turns the .bin models of models.py into the .res meshes the game loads, and writes data/scenery_models.json.
#   godot --headless --path . -s tools/scenery_pipeline/pack_models.gd -- --from=<folder of models.py>
# models_cargo.py's go elsewhere: add  --to=res://assets/cargo/ --index=res://data/cargo_models.json
# --add packs only what is in the folder and leaves every other model as it is (a few new ones, without building all of them again).
func _init() -> void:
    var from := ""
    var dir := "res://assets/scenery/models/"
    var list := "res://data/scenery_models.json"
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--from="): from = a.trim_prefix("--from=")
        if a.begins_with("--to="): dir = a.trim_prefix("--to=")
        if a.begins_with("--index="): list = a.trim_prefix("--index=")
    var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from + "/index.json"))
    var all := index
    if OS.get_cmdline_user_args().has("--add"):
        all = JSON.parse_string(FileAccess.get_file_as_string(list))
        all.merge(index, true)
    DirAccess.make_dir_recursive_absolute(dir)
    for f in DirAccess.get_files_at(dir):      # models that are gone
        if f.ends_with(".res") and not all.has(f.get_basename()) and not all.values().any(func(i): return f.get_basename() in i.get("files", [])): DirAccess.remove_absolute(dir + f)
    var bytes := 0
    var todo := []
    for id in index: for f in index[id].get("files", [id]): todo.append([f, index[id].get("rig", false)])
    for what in todo:
        var id: String = what[0]
        var b := FileAccess.get_file_as_bytes("%s/%s.bin" % [from, id])
        var n := b.decode_u32(0)
        var ni := b.decode_u32(4)
        var at := 8
        var take := func(size: int) -> PackedByteArray:
            var s := b.slice(at, at + size)
            at += size
            return s
        var f := func(count: int, p: int) -> PackedFloat32Array: return b.slice(p, p + count * 4).to_float32_array()
        var v := PackedVector3Array(); v.resize(n)
        var nn := PackedVector3Array(); nn.resize(n)
        var uv := PackedVector2Array(); uv.resize(n)
        var uw := PackedVector2Array(); uw.resize(n)
        var c := PackedColorArray(); c.resize(n)
        var p0: PackedFloat32Array = f.call(n * 3, 8)
        var p1: PackedFloat32Array = f.call(n * 3, 8 + n * 12)
        var p2: PackedFloat32Array = f.call(n * 2, 8 + n * 24)
        var p3: PackedFloat32Array = f.call(n * 2, 8 + n * 32)
        var cat := 8 + n * 40
        for i in range(n):
            v[i] = Vector3(p0[i * 3], p0[i * 3 + 1], p0[i * 3 + 2])
            nn[i] = Vector3(p1[i * 3], p1[i * 3 + 1], p1[i * 3 + 2])
            uv[i] = Vector2(p2[i * 2], p2[i * 2 + 1])
            uw[i] = Vector2(p3[i * 2], p3[i * 2 + 1])
            c[i] = Color8(b[cat + i * 4], b[cat + i * 4 + 1], b[cat + i * 4 + 2], b[cat + i * 4 + 3])
        var ix := b.slice(cat + n * 4, cat + n * 4 + ni * 4).to_int32_array()
        var arr := []
        arr.resize(Mesh.ARRAY_MAX)
        arr[Mesh.ARRAY_VERTEX] = v
        arr[Mesh.ARRAY_NORMAL] = nn
        arr[Mesh.ARRAY_TEX_UV] = uv
        arr[Mesh.ARRAY_TEX_UV2] = uw
        arr[Mesh.ARRAY_COLOR] = c
        arr[Mesh.ARRAY_INDEX] = ix
        if what[1]:      # a trailer's pictures have bumps: which way their right is, at every corner
            var st := SurfaceTool.new()
            st.create_from_arrays(arr)
            st.generate_tangents()
            arr = st.commit_to_arrays()
        var m := ArrayMesh.new()
        m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
        ResourceSaver.save(m, dir + id + ".res", ResourceSaver.FLAG_COMPRESS)
        bytes += FileAccess.get_file_as_bytes(dir + id + ".res").size()
    var out := FileAccess.open(list, FileAccess.WRITE)
    var lines := []
    for id in all: lines.append("  %s: %s" % [JSON.stringify(id), JSON.stringify(all[id])])
    out.store_string("{\n" + ",\n".join(lines) + "\n}\n")
    print("PACKED %d models in %d files, %.1f MB" % [index.size(), todo.size(), bytes / 1048576.0])
    quit()
