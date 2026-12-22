extends Node3D
## Developer tool: renders suits and poses to PNGs for visual review.
## godot --path . res://scripts/dev/suit_sheet.tscn -- --out=/dir


func _ready() -> void:
	var out: String = Game.args.get("out", "captures")
	DirAccess.make_dir_recursive_absolute(out)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.22, 0.32, 0.5)
	sm.sky_horizon_color = Color(0.95, 0.66, 0.42)
	sm.ground_bottom_color = Color(0.12, 0.11, 0.12)
	sm.ground_horizon_color = Color(0.5, 0.36, 0.28)
	sky.sky_material = sm
	e.sky = sky
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.glow_enabled = true
	e.ssao_enabled = true
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, 38, 0)
	sun.light_color = Color(1.0, 0.86, 0.7)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30
	add_child(cam)
	get_viewport().msaa_3d = Viewport.MSAA_4X

	# Sheet 1: every suit, front and back.
	var x := -3.3
	var made: Array[SuitVisual] = []
	for id: String in ["kestrel", "bastion", "swift", "nightjar"]:
		for turn: float in [28.0, 205.0]:
			var s := SuitVisual.new()
			s.suit_id = ""
			add_child(s)
			s.equip(id)
			s.display_pose = "idle"
			s.position.x = x
			s.rotation_degrees.y = 180 + turn
			x += 0.95
			made.append(s)
	await _shot(cam, Vector3(0, 1.25, 8.6), Vector3(0, 0.98, 0), out + "/suits.png")
	cam.fov = 24
	await _shot(cam, Vector3(-3.0, 1.75, 2.6), Vector3(-3.3, 1.45, 0), out + "/kestrel_close.png")
	for s in made:
		s.queue_free()

	# Sheet 2: flagship in each pose.
	cam.fov = 34
	x = -4.4
	for p: String in ["idle", "crouch", "hover", "rise", "cruise", "boost", "brake", "approach", "tumble"]:
		var s := SuitVisual.new()
		add_child(s)
		s.equip("kestrel")
		s.display_pose = p
		s.position = Vector3(x, 0, 0)
		s.rotation_degrees = Vector3(0, 180 + 50, 0)
		if p in ["cruise", "boost"]:
			s.rotation_degrees = Vector3(-60, 180 + 60, 0)
			s.position.y = 0.6
		if p != "idle":
			s.set_flame_levels(0.8, 0.8)
		x += 1.1
	await _shot(cam, Vector3(0, 1.4, 9.0), Vector3(0, 0.95, 0), out + "/poses.png")
	get_tree().quit()


func _shot(cam: Camera3D, pos: Vector3, target: Vector3, path: String) -> void:
	cam.look_at_from_position(pos, target)
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
