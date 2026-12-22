extends Node3D
## Developer tool: renders the app icon from the KESTREL helmet.


func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1024, 1024)
	vp.msaa_3d = Viewport.MSAA_8X
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.45, 0.55, 0.85)
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = e
	vp.add_child(we)
	for l: Array in [[Vector3(-25, 215, 0), Color(1.0, 0.86, 0.7), 3.2], [Vector3(-10, 70, 0), Color(1.0, 0.5, 0.22), 3.0], [Vector3(-20, -40, 0), Color(0.4, 0.6, 1.0), 2.0]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_color = l[1]
		d.light_energy = l[2]
		vp.add_child(d)
	var s := SuitVisual.new()
	vp.add_child(s)
	s.equip("kestrel")
	s.display_pose = "idle"
	s.rotation.y = PI - 0.62
	var cam := Camera3D.new()
	cam.fov = 17
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.72, 2.5), Vector3(0.0, 1.655, 0))
	for i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var suit := vp.get_texture().get_image()
	suit.convert(Image.FORMAT_RGBA8)
	var img := Image.create(1024, 1024, false, Image.FORMAT_RGBA8)
	for y in 1024:
		for x in 1024:
			var q := (Vector2(x, y) - Vector2(512, 512)).abs() - Vector2(412 - 185, 412 - 185)
			var dist := q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - 185.0
			var a := clampf(0.5 - dist, 0.0, 1.0)
			if a <= 0.0:
				continue
			var t := clampf((y - 100) / 824.0, 0.0, 1.0)
			var bg := Color(0.05, 0.10, 0.27).lerp(Color(0.96, 0.52, 0.24), pow(t, 1.7))
			var sun := clampf(1.0 - Vector2(x - 512, y - 560).length() / 330.0, 0.0, 1.0)
			bg = bg.lerp(Color(1.0, 0.80, 0.52), smoothstep(0.0, 0.10, sun) * 0.85)
			var c := suit.get_pixel(x, y)
			bg = bg.lerp(Color(c.r, c.g, c.b), c.a)
			img.set_pixel(x, y, Color(bg.r, bg.g, bg.b, a))
	img.save_png("res://assets/icon.png")
	get_tree().quit()
