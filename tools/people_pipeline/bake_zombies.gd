extends SceneTree
# Turns lod_zombies.py's JSON into what the game loads: six meshes (two bodies, three levels of detail), one picture that holds every
# frame of every clip (a row per frame, three pixels per bone), and data/zombies.json (colours, clips, joints, ragdoll capsules).
# godot --headless --path . -s tools/people_pipeline/bake_zombies.gd -- /tmp/zlods.json
# Vertex layout (scripts/zombie.gdshader reads it): COLOR = tint / 2 and how bloody; CUSTOM0 = bone, second bone, second bone's share, zone;
# UV = piece, wound.

const OUT := "res://assets/zombies/"

func _initialize() -> void:
    var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
    DirAccess.make_dir_recursive_absolute(OUT)
    var rows := []
    var info := {"made": "tools/people_pipeline (README there)", "palette": d.palette, "zones": d.zones, "pieces": d.pieces, "wounds": d.wounds, "bodies": []}
    for b in d.bodies:
        var name := "big" if b.who == "zombieBig" else "small"
        var tris := []
        for lv in range(b.lods.size()):
            var m := _mesh(b.lods[lv])
            tris.append(b.lods[lv].idx.size() / 3)
            ResourceSaver.save(m, "%szombie_%s_%d.res" % [OUT, name, lv], ResourceSaver.FLAG_COMPRESS)
        var clips := {}
        for c in b.clips: clips[c.id] = {"start": int(c.start) + rows.size(), "frames": int(c.frames), "seconds": c.seconds, "loop": c.loop}
        rows.append_array(b.rows)
        info.bodies.append({"name": name, "triangles": tris, "clips": clips, "joints": b.rig.rest, "bodies": b.rig.bodies})
    var img := Image.create(33, rows.size(), false, Image.FORMAT_RGBAF)
    for y in range(rows.size()):
        for x in range(33):
            img.set_pixel(x, y, Color(rows[y][x * 4], rows[y][x * 4 + 1], rows[y][x * 4 + 2], rows[y][x * 4 + 3]))
    ResourceSaver.save(img, OUT + "poses.res", ResourceSaver.FLAG_COMPRESS)
    var f := FileAccess.open("res://data/zombies.json", FileAccess.WRITE)
    f.store_string(JSON.stringify(info, " ", false) + "\n")
    f.close()
    print("baked ", info.bodies.map(func(q): return [q.name, q.triangles]), " and ", rows.size(), " frames")
    quit()

func _mesh(l: Dictionary) -> ArrayMesh:
    var n: int = l.zone.size()
    var pos := PackedVector3Array()
    var nor := PackedVector3Array()
    var col := PackedColorArray()
    var cus := PackedFloat32Array()
    var uv := PackedVector2Array()
    for i in range(n):
        pos.append(Vector3(l.pos[i * 3], l.pos[i * 3 + 1], l.pos[i * 3 + 2]))
        nor.append(Vector3(l.nor[i * 3], l.nor[i * 3 + 1], l.nor[i * 3 + 2]).normalized())
        col.append(Color(l.tint[i * 3] / 2.0, l.tint[i * 3 + 1] / 2.0, l.tint[i * 3 + 2] / 2.0, clampf(l.wstr[i], 0.0, 1.0)))
        cus.append_array([l.b0[i], l.b1[i], l.w1[i], l.zone[i]])
        uv.append(Vector2(l.piece[i], l.wound[i]))
    var idx := PackedInt32Array()
    for i in range(0, l.idx.size(), 3): idx.append_array([int(l.idx[i]), int(l.idx[i + 2]), int(l.idx[i + 1])])      # Godot winds the other way round
    var a := []
    a.resize(Mesh.ARRAY_MAX)
    a[Mesh.ARRAY_VERTEX] = pos
    a[Mesh.ARRAY_NORMAL] = nor
    a[Mesh.ARRAY_COLOR] = col
    a[Mesh.ARRAY_TEX_UV] = uv
    a[Mesh.ARRAY_CUSTOM0] = cus
    a[Mesh.ARRAY_INDEX] = idx
    var m := ArrayMesh.new()
    m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
    return m
