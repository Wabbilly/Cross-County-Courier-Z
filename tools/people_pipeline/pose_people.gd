extends SceneTree
# Poses each lead (knees up, one arm raised) and renders two views of each, to check the skin bends in Godot:
#   godot --path . -s tools/people_pipeline/pose_people.gd -- /tmp/pose_people.png   (needs a display; xvfb-run works)
func _init() -> void:
	var world := Node3D.new(); root.add_child(world)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("5a6068")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color.WHITE; env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new(); we.environment = env; world.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.9, 0.7, 0); world.add_child(sun)
	var cam := Camera3D.new(); world.add_child(cam); cam.make_current()
	var shots: Array[Image] = []
	for who in ["greaser", "seventies"]:
		var m: Node3D = load("res://assets/people/%s.glb" % who).instantiate(); world.add_child(m)
		for n in ["Hands_Gloved", "Sunglasses", "Handgun_Holstered"]:
			var x = m.find_child(n, true, false)
			if x: x.visible = false
		var sk: Skeleton3D = m.find_child("Skeleton3D", true, false)
		if sk == null:
			for c in m.get_children(): if c is Skeleton3D: sk = c
		var rot := func(b: String, axis: Vector3, deg: float):
			var i := sk.find_bone(b); sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(axis, deg_to_rad(deg)))
		await process_frame
		for yaw in [0.9, -2.2]:
			cam.position = Vector3(sin(yaw) * 2.6, 1.3, cos(yaw) * 2.6); cam.look_at(Vector3(0, 0.75, 0))
			for b in ["LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftUpperArm", "LeftLowerArm", "Chest"]:
				var i := sk.find_bone(b); sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion())
			# bend the bones about their own X axes; signs found by trying
			rot.call("LeftUpperLeg", Vector3.RIGHT, 80); rot.call("RightUpperLeg", Vector3.RIGHT, 35)
			rot.call("LeftLowerLeg", Vector3.RIGHT, -85); rot.call("RightLowerLeg", Vector3.RIGHT, -40)
			rot.call("LeftUpperArm", Vector3.RIGHT, 70); rot.call("LeftLowerArm", Vector3.RIGHT, 70); rot.call("Chest", Vector3.RIGHT, 12)
			for i in range(4): await process_frame
			await RenderingServer.frame_post_draw
			shots.append(root.get_texture().get_image())
		m.queue_free(); await process_frame
	var w := shots[0].get_width(); var h := shots[0].get_height()
	var sheet := Image.create(w * 2, h * 2, false, shots[0].get_format())
	for i in range(4): sheet.blit_rect(shots[i], Rect2i(0, 0, w, h), Vector2i((i % 2) * w, (i / 2) * h))
	var args := OS.get_cmdline_user_args()
	sheet.save_png(args[0] if args.size() > 0 else "/tmp/pose_people.png"); quit()
