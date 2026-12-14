# Checks the exported leads in Godot: godot --headless --path . --script tools/people_pipeline/check_people.gd
# Every bone named in people_export.json is in the skeleton at the rest position the export recorded, every mesh is skinned to it,
# and the gear meshes are there to switch on and off.
extends SceneTree

func _init() -> void:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/people/people_export.json"))
	var bad := 0
	for who in info.keys():
		var scene: PackedScene = load("res://assets/people/%s.glb" % who)
		if scene == null:
			print("FAIL %s: could not load" % who); bad += 1; continue
		var root := scene.instantiate()
		var skel: Skeleton3D = _find(root, func(n): return n is Skeleton3D)
		if skel == null:
			print("FAIL %s: no Skeleton3D" % who); bad += 1; continue
		var exp: Dictionary = info[who]
		var worst := 0.0
		for bname in exp.bones:
			var i := skel.find_bone(bname)
			if i < 0:
				print("FAIL %s: bone %s missing" % [who, bname]); bad += 1; continue
			var p: Vector3 = skel.get_bone_global_rest(i).origin
			var e: Array = exp.boneRest[bname]
			worst = max(worst, p.distance_to(Vector3(e[0], e[1], e[2])))
		if worst > 0.002:
			print("FAIL %s: a bone sits %.4f m from where the export put it" % [who, worst]); bad += 1
		var tris := 0
		for mname in exp.meshes.keys():
			var mi: MeshInstance3D = _find(root, func(n): return n is MeshInstance3D and n.name == mname)
			if mi == null:
				print("FAIL %s: mesh %s missing" % [who, mname]); bad += 1; continue
			if mi.skin == null or mi.get_node_or_null(mi.skeleton) != skel:
				print("FAIL %s: mesh %s is not skinned to the skeleton" % [who, mname]); bad += 1
			for s in mi.mesh.get_surface_count():
				tris += mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX].size() / 3
		print("%s: %d bones, worst bone offset %.4f m, meshes %s, %d triangles" % [who, skel.get_bone_count(), worst, ", ".join(exp.meshes.keys()), tris])
		root.free()
	print("OK" if bad == 0 else "%d problems" % bad)
	quit(1 if bad else 0)

func _find(n: Node, f: Callable) -> Node:
	if f.call(n):
		return n
	for c in n.get_children():
		var r := _find(c, f)
		if r:
			return r
	return null
