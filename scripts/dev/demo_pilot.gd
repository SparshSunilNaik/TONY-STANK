class_name DemoPilot
extends Node
## Scripted pilot. Flies a fixed routine through the same Command interface the
## keyboard uses, saving screenshots and timing frames as it goes.
## Used for visual review and to verify an exported build:
##   "TONY STANK" -- --demo=tour --out=/some/dir

var session: Session
var player: Player
var rig: CameraRig
var out := ""
var frame_log := {}
var gpu_log := {}
var _bucket := ""
var _skip := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = session.player
	rig = session.rig
	player.external_control = true
	session.weapons.external_control = true
	out = Game.args.get("out", OS.get_user_data_dir() + "/captures")
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _process(dt: float) -> void:
	if _skip > 0:
		_skip -= 1
	elif _bucket != "":
		frame_log[_bucket].append(dt * 1000.0)
		gpu_log[_bucket].append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))


## Starts timing frames under a label. Skips the first few after a change.
func measure(label: String) -> void:
	_bucket = label
	_skip = 20
	if label != "" and not frame_log.has(label):
		frame_log[label] = PackedFloat32Array()
		gpu_log[label] = PackedFloat32Array()


func report() -> void:
	for k: String in frame_log:
		var a: PackedFloat32Array = frame_log[k].duplicate()
		if a.is_empty():
			continue
		a.sort()
		var sum := 0.0
		for v in a:
			sum += v
		print("PERF %-20s frames=%d avg=%.1f fps  median=%.2f ms  p99=%.2f ms  worst=%.2f ms  gpu=%.2f ms" % [
			k, a.size(), 1000.0 * a.size() / sum, a[a.size() / 2], a[int(a.size() * 0.99)], a[-1], _mean(gpu_log[k])])


func _mean(a: PackedFloat32Array) -> float:
	var s := 0.0
	for v in a:
		s += v
	return s / maxf(a.size(), 1.0)


func shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, file])
	_skip = 20


func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func look(yaw_deg: float, pitch_deg: float, time := 0.0) -> void:
	var y0 := player.look_yaw
	var p0 := player.look_pitch
	var y1 := deg_to_rad(yaw_deg)
	var p1 := deg_to_rad(pitch_deg)
	if time <= 0.0:
		player.look_yaw = y1
		player.look_pitch = p1
		return
	var t := 0.0
	while t < time:
		t += get_process_delta_time()
		var k := smoothstep(0.0, 1.0, t / time)
		player.look_yaw = lerp_angle(y0, y1, k)
		player.look_pitch = lerpf(p0, p1, k)
		await get_tree().process_frame


func idle() -> void:
	player.cmd.move = Vector2.ZERO
	player.cmd.vertical = 0.0
	player.cmd.boost = false
	player.cmd.brake = false


## Full loop: pad, takeoff, hover, cruise, bank, overdrive, helmet, combat, landing.
func run_tour() -> void:
	await wait(1.2)
	await shot("01_pad")
	player.cmd.toggle_flight = true
	await wait(0.62)
	await shot("02_takeoff")
	await wait(1.0)
	await shot("03_hover")
	player.cmd.move = Vector2(0, 1)
	look(66, 9, 0.6)
	await wait(1.5)
	await shot("04_cruise")
	look(10, 4, 1.3)
	await wait(0.6)
	await shot("05_bank")
	player.cmd.boost = true
	measure("boost_over_city")
	await wait(1.75)
	await shot("06_overdrive")
	await wait(1.6)
	rig.set_view(CameraRig.View.HELMET)
	await wait(0.6)
	await shot("07_helmet")
	idle()
	player.cmd.brake = true
	await wait(0.3)
	rig.set_view(CameraRig.View.CHASE)
	await wait(0.25)
	await shot("08_brake")
	await wait(1.0)
	idle()
	measure("")
	# Fire over downtown.
	player.global_position = Vector3(120, 230, 560)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	look(62, -8)
	await wait(0.5)
	session.weapons.want_fire = true
	await wait(0.55)
	await shot("09_pulse")
	session.weapons.want_fire = false
	session.weapons.want_charge = true
	await wait(1.05)
	await shot("10_charge")
	session.weapons.want_charge = false
	await wait(0.06)
	await shot("11_lance")
	# Come home and land.
	player.respawn(true)
	player._begin_flight()
	player.global_position = CityPlan.home_pad() + Vector3(0, 30, 0)
	player.reset_physics_interpolation()
	look(66, -20)
	player.cmd.toggle_flight = true
	await wait(0.7)
	await shot("12_landing")
	player.cmd.vertical = -1.0
	await _until(func() -> bool: return player.state == Player.State.GROUNDED, 6.0)
	idle()
	await wait(0.12)
	await shot("13_touchdown")
	print("DEMO landed=%s state=%d" % [player.state == Player.State.GROUNDED, player.state])
	report()
	get_tree().quit()


func run_training() -> void:
	player.cmd.toggle_flight = true
	await wait(1.6)
	var t := session.training
	var w := session.weapons
	var a := t.area
	player.global_position = a + Vector3(0, 10, 120)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	measure("training_combat")
	var shots_taken := 0
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 14000:
		await get_tree().process_frame
		if w.target == null:
			w.cycle_lock()
		if w.target:
			var to: Vector3 = w.target.global_position - player.chest()
			player.look_yaw = lerp_angle(player.look_yaw, atan2(-to.x, -to.z), 0.16)
			player.look_pitch = lerpf(player.look_pitch, asin(clampf(to.normalized().y, -1, 1)), 0.16)
			w.want_fire = true
			player.cmd.move = Vector2(0.7, 0.35 if to.length() > 60 else -0.2)
		else:
			w.want_fire = false
		var el := Time.get_ticks_msec() - started
		if (shots_taken == 0 and el > 1500) or (shots_taken == 1 and t.kills > 0) or (shots_taken == 2 and el > 9000):
			shots_taken += 1
			if shots_taken == 3:
				rig.set_view(CameraRig.View.HELMET)
				await wait(0.5)
			await shot("t%d_combat" % shots_taken)
	print("DEMO kills=%d wave=%d accuracy=%.0f" % [t.kills, t.wave, t.accuracy()])
	report()
	get_tree().quit()


func _until(cond: Callable, limit: float) -> void:
	var t := 0.0
	while t < limit and not cond.call():
		await get_tree().process_frame
		t += get_process_delta_time()


## Every atmosphere from one spot, then the companion formation.
func run_sky() -> void:
	player.global_position = Vector3(120, 230, 560)
	player._begin_flight()
	player.reset_physics_interpolation()
	look(62, -6)
	for id: String in Atmosphere.ORDER:
		session.atmosphere.apply(id, true)
		await wait(0.5)
		measure("sky_" + id)
		await wait(0.9)
		measure("")
		await shot("s_" + id)
	session.atmosphere.apply("golden", true)
	session.toggle_flock()
	player.global_position = Vector3(700, 300, 900)
	look(50, 0)
	player.cmd.move = Vector2(0, 1)
	await wait(3.0)
	await shot("s_flock")
	report()
	get_tree().quit()


## Parks the camera at landmarks and vantage points.
func run_city() -> void:
	await wait(0.8)
	var views := [["02_skyline_high", Vector3(620, 420, 520), 58, -18], ["03_street", Vector3(-1054 + 124 * 8 + 3, 6, 260), 0, 4], ["04_downtown", Vector3(120, 230, 560), 62, -8],
		["05_park", Vector3(-200, 130, -330), 60, -22], ["06_bridge", Vector3(880, 60, -60), -62, -6], ["07_halo", Vector3(110, 240, -420), 10, -4],
		["08_clouds", Vector3(-300, 760, 900), 20, -12], ["09_pier", Vector3(-1000, 60, 420), 48, -6], ["10_top", Vector3(-200, 900, 1100), 0, -45],
		["11_roofs", Vector3(420, 60, 700), 40, -14], ["12_river", Vector3(1150, 20, 700), 40, 2]]
	for v: Array in views:
		player.global_position = v[1]
		player.velocity = Vector3.ZERO
		player._begin_flight()
		player.reset_physics_interpolation()
		look(v[2], v[3])
		await wait(0.3)
		measure(v[0])
		await wait(0.5)
		measure("")
		await shot(v[0])
	report()
	get_tree().quit()
