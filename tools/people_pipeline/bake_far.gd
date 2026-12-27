extends SceneTree
# The fourth and coarsest level of the zombies, for a whole pack of them far down the road and for their shadows (scripts/zombie_crowd.gd): made from the third,
# 550 triangles down to 180. A zombie 50 metres off is some 40 pixels high on an iPhone, and there may be a hundred of them.
#   godot --headless --path . -s tools/people_pipeline/bake_far.gd
# Run it after bake_zombies.gd. Pictures: tools/playtest/zombies.tscn.

const TRIANGLES := 180

func _initialize() -> void:
    for who in ["small", "big"]:
        var from: ArrayMesh = load("res://assets/zombies/zombie_%s_2.res" % who)
        var a := from.surface_get_arrays(0)
        var st := SurfaceTool.new()
        st.create_from_arrays(a)
        var idx := st.generate_lod(0.1, TRIANGLES * 3)
        var at := {}      # old corner -> new corner: only the ones still in use stay
        var kept := PackedInt32Array()
        for i in idx:
            if not at.has(i):
                at[i] = kept.size()
                kept.append(i)
        var out := []
        out.resize(Mesh.ARRAY_MAX)
        out[Mesh.ARRAY_VERTEX] = PackedVector3Array(Array(kept).map(func(i): return a[Mesh.ARRAY_VERTEX][i]))
        out[Mesh.ARRAY_NORMAL] = PackedVector3Array(Array(kept).map(func(i): return a[Mesh.ARRAY_NORMAL][i]))
        out[Mesh.ARRAY_COLOR] = PackedColorArray(Array(kept).map(func(i): return a[Mesh.ARRAY_COLOR][i]))
        out[Mesh.ARRAY_TEX_UV] = PackedVector2Array(Array(kept).map(func(i): return a[Mesh.ARRAY_TEX_UV][i]))
        var cus := PackedFloat32Array()
        for i in kept: for k in range(4): cus.append(a[Mesh.ARRAY_CUSTOM0][i * 4 + k])
        out[Mesh.ARRAY_CUSTOM0] = cus
        out[Mesh.ARRAY_INDEX] = PackedInt32Array(Array(idx).map(func(i): return at[i]))
        var m := ArrayMesh.new()
        m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
        ResourceSaver.save(m, "res://assets/zombies/zombie_%s_3.res" % who, ResourceSaver.FLAG_COMPRESS)
        print("baked %s: %d triangles, %d corners (from %d and %d)" % [who, idx.size() / 3, kept.size(), a[Mesh.ARRAY_INDEX].size() / 3, a[Mesh.ARRAY_VERTEX].size()])
    quit()
