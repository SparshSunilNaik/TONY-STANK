extends "res://tests/harness.gd"
## The whole loop: menu, both modes, pause, suits, cameras, settings, restart.


func suite() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait_for(func() -> bool: return main.menu != null)
	check("main menu launches", main.hangar != null and main.menu.is_inside_tree())
	for id: String in SuitCatalog.ORDER:
		main.hangar.show_suit(id)
	main.menu._rookery()
	await ticks(3)
	main.menu.back()
	for tab: String in ["Flight", "Camera", "Graphics", "Audio", "Controls"]:
		main.menu._settings(tab)
		await ticks(2)
		main.menu.back()
	main.menu._credits()
	await ticks(2)
	main.menu.back()
	check("every menu page opens and closes", main.menu._home.visible)

	main.start(Game.Mode.FREE_FLIGHT)
	await _wait_for(func() -> bool: return main.session != null and main.session.hud != null and not main._busy)
	var s: Session = main.session
	check("free flight launches with no enemies", s.training == null and get_tree().get_nodes_in_group("drones").is_empty() and s.player.unlimited_energy)
	check("first flight shows the tutorial", s.tutorial != null and s.hud.prompt.contains("take off"), s.hud.prompt)

	# Real input events through the input map, not direct commands.
	_key("takeoff_land", true)
	await ticks(4)
	_key("takeoff_land", false)
	await secs(1.8)
	check("F takes off through the input map", s.player.is_airborne(), s.player.state)
	_key("move_forward", true)
	_key("boost", true)
	await secs(1.2)
	check("W and Shift boost", s.player.state == Player.State.BOOST, s.player.speed())
	_key("move_forward", false)
	_key("boost", false)
	_key("brake", true)
	await secs(1.6)
	_key("brake", false)
	check("X brakes to a stop", s.player.speed() < 2.0, s.player.speed())
	var yaw := s.player.look_yaw
	s.player.add_look(Vector2(0.3, 0.0))
	check("look input turns the view", absf(angle_difference(yaw, s.player.look_yaw)) > 0.25)

	s.rig.set_view(CameraRig.View.CHASE)
	s.rig.cycle_view()
	var helmet := s.rig.view == CameraRig.View.HELMET and s.rig.camera.cull_mask == CameraRig.HELMET_CULL
	s.rig.cycle_view()
	var cine := s.rig.view == CameraRig.View.CINEMATIC
	s.rig.cycle_view()
	check("camera cycles chase, helmet, cinematic", helmet and cine and s.rig.view == CameraRig.View.CHASE)

	var seen := {}
	for id: String in SuitCatalog.ORDER:
		s.set_suit(id)
		seen["%s/%s/%s" % [s.player.spec.overdrive_speed, s.player.spec.agility, s.visual.joints.size()]] = true
	check("four suits, each with its own handling", seen.size() == 4)
	s.toggle_flock()
	await secs(1.5)
	check("flock joins the formation", s.flock.size() == 3 and s.flock[0].is_airborne(), s.flock[0].global_position.distance_to(s.player.global_position))
	s.toggle_flock()

	for a: String in Atmosphere.ORDER:
		s.atmosphere.apply(a, true)
		await ticks(2)
	check("all atmospheres apply", s.atmosphere.current == "fog")

	s.pause()
	var p0 := s.player.global_position
	s.player.velocity = Vector3(50, 0, 0)
	await ticks(20)
	check("pause freezes the world", get_tree().paused and s.player.global_position == p0)
	s._overlay._open("Audio")
	await ticks(2)
	s.resume()
	await ticks(20)
	check("resume continues", not get_tree().paused and s.player.global_position != p0)
	s.open_suits()
	await ticks(2)
	check("suit call slows time", Engine.time_scale < 0.2)
	s.resume()
	s.restart()
	await ticks(10)
	check("restart returns to the pad", s.player.global_position.distance_to(CityPlan.home_pad()) < 1.0 and s.player.state == Player.State.GROUNDED)
	s.leave()
	await _wait_for(func() -> bool: return main.session == null and main.hangar != null and not main._busy)
	check("returns to the main menu", main.hangar != null)

	main.start(Game.Mode.TRAINING)
	await _wait_for(func() -> bool: return main.session != null and main.session.training != null and not main._busy)
	await secs(2.0)
	check("training launches and spawns drones", main.session.training.alive.size() > 0, main.session.training.alive.size())
	check("training uses limited energy", not main.session.player.unlimited_energy)

	Settings.set_value("mouse_sensitivity", 1.7)
	Settings.rebind("boost", KEY_B)
	Settings.values = {}
	Settings.bindings = {}
	Settings.load_from_disk()
	check("settings persist to disk", is_equal_approx(Settings.get_value("mouse_sensitivity"), 1.7))
	check("rebinding persists", Settings.primary("boost") == KEY_B)
	Settings.rebind("brake", KEY_B)
	check("conflicting bindings swap", Settings.primary("brake") == KEY_B and Settings.primary("boost") == KEY_X)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))


func _key(action: String, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = Settings.primary(action)
	e.pressed = down
	Input.parse_input_event(e)


func _wait_for(cond: Callable) -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 20000:
		if cond.call():
			return
		await get_tree().process_frame
	check("timed out waiting", false)
