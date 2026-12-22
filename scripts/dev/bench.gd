class_name Bench
extends Node
## Times the whole game, scene by scene, with a scripted pilot:
##   "TONY STANK.exe" -- --demo=bench --out=C:/some/folder [--only=street,storm]
##   --seconds=8 per scene, --soak=900 keeps cycling the flight scenes instead.
## Frame times are wall clock. Writes bench.json next to the screenshots.

const SCENES := ["menu", "hover", "street", "overdrive", "dense", "ring", "storm", "night", "flock", "helmet", "combat"]

var main: Node
var results := {}
var samples := PackedFloat32Array()
var _last := 0
var _on := false
var _out := ""
var _secs := 8.0
var _steer := Callable()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_out = Game.args.get("out", OS.get_user_data_dir() + "/captures")
	_secs = float(Game.args.get("seconds", "8"))
	DirAccess.make_dir_recursive_absolute(_out)
	print("BENCH ", Game.renderer_info())
	_run()


func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	if _on and _last > 0:
		samples.append((now - _last) / 1000.0)
	if _last > 0 and now - _last > 90000:   # hitches, usually a shader compiling
		print("HITCH %d ms at %.1f s mode %d%s" % [(now - _last) / 1000, now / 1e6, Game.mode, "" if _on else " (between samples)"])
	_last = now
	if _steer.is_valid():
		_steer.call()


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _measure(label: String, settle := 1.2, secs := _secs) -> void:
	await _wait(settle)
	samples.clear()
	_on = true
	await _wait(secs)
	_on = false
	var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var a := samples.duplicate()
	a.sort()
	var sum := 0.0
	for v in a:
		sum += v
	var r := {"fps": snappedf(1000.0 * a.size() / sum, 0.1), "median": a[a.size() / 2], "p95": a[int(a.size() * 0.95)], "p99": a[int(a.size() * 0.99)],
		"worst": a[-1], "frames": a.size(), "ktris": tris / 1000, "mb": OS.get_static_memory_usage() >> 20}
	results[label] = r
	print("PERF %-10s avg=%.1f fps median=%.1f p95=%.1f p99=%.1f worst=%.1f ms frames=%d tris=%dk" % [label, r.fps, r.median, r.p95, r.p99, r.worst, r.frames, r.ktris])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, label])


func _enter(mode: Game.Mode) -> Session:
	_steer = Callable()
	while main._busy:
		await get_tree().process_frame
	if main.session:
		await main.show_menu()
	await main.start(mode)
	var s: Session = main.session
	s.player.external_control = true
	s.weapons.external_control = true
	return s


func _place(s: Session, at: Vector3, yaw: float, pitch := 0.0) -> void:
	_steer = Callable()
	var p := s.player
	s.rig.set_view(CameraRig.View.CHASE)
	p.cmd.boost = false
	p.cmd.brake = false
	p.cmd.move = Vector2.ZERO
	p.global_position = at
	p.velocity = Vector3.ZERO
	p._begin_flight()
	p.look_yaw = deg_to_rad(yaw)
	p.look_pitch = deg_to_rad(pitch)
	p.reset_physics_interpolation()


func scene(s: Session, id: String) -> void:
	var p := s.player
	var sky: String = {"storm": "storm", "night": "midnight"}.get(id, "golden")
	if s.atmosphere.current != sky:
		s.atmosphere.apply(sky, true)
	var t0 := Time.get_ticks_msec()
	match id:
		"hover":
			_place(s, CityPlan.home_pad() + Vector3(0, 4, 0), 66, -6)
			_steer = func() -> void: p.look_yaw = deg_to_rad(66.0 + (Time.get_ticks_msec() - t0) * 0.012)
		"street":   # down an avenue between the kerbs, turning back at the end
			_place(s, Vector3(CityPlan.ORIGIN.x + CityPlan.PITCH.x * 8, 16, 900), 0)
			p.cmd.move = Vector2(0, 1)
			_steer = func() -> void:
				if p.global_position.z < -900.0:
					p.look_yaw = PI
				elif p.global_position.z > 950.0:
					p.look_yaw = 0.0
				p.global_position.y = lerpf(p.global_position.y, 16.0, 0.1)
		"overdrive", "storm", "night", "helmet":   # full boost in a wide circle over the towers
			_place(s, Vector3(490, 300, 0), 0)
			if id == "helmet":
				s.rig.set_view(CameraRig.View.HELMET)
			p.cmd.move = Vector2(0, 1)
			p.cmd.boost = true
			_steer = func() -> void:
				_circle(p)
				p.look_pitch = clampf((290.0 - p.global_position.y) * 0.004, -0.25, 0.25)
		"dense":
			_place(s, Vector3(120, 230, 560), 62, -12)
			_steer = func() -> void: p.look_yaw = deg_to_rad(62.0 + (Time.get_ticks_msec() - t0) * 0.02)
		"ring":   # through the Halo and back
			var c := CityPlan.block_centre(Vector2i(8, 4))
			_place(s, Vector3(c.x, 224, c.y + 260), 0)
			p.cmd.move = Vector2(0, 1)
			_steer = func() -> void:
				if p.global_position.z < c.y - 260.0:
					p.look_yaw = PI
				elif p.global_position.z > c.y + 260.0:
					p.look_yaw = 0.0
				p.global_position.x = lerpf(p.global_position.x, c.x, 0.1)
				p.global_position.y = lerpf(p.global_position.y, 224.0, 0.1)
		"flock":
			_place(s, Vector3(490, 300, 0), 0)
			if s.flock.is_empty():
				s.toggle_flock()
			p.cmd.move = Vector2(0, 1)
			_steer = _circle.bind(p)
		"combat":
			await _until(func() -> bool: return s.training.area != Vector3.ZERO, 6.0)
			_place(s, s.training.area + Vector3(0, 10, 120), 0)
			_steer = _fight.bind(s)


## Keeps `p` circling the middle of the island, so the city stays in view.
func _circle(p: Player) -> void:
	var out := Vector2(p.global_position.x + 60.0, p.global_position.z)
	var dir := Vector2(out.y, -out.x).normalized() - out.normalized() * (out.length() - 550.0) / 250.0
	p.look_yaw = lerp_angle(p.look_yaw, atan2(-dir.x, -dir.y), 0.2)


func _fight(s: Session) -> void:
	var p := s.player
	var w := s.weapons
	if w.target == null:
		w.cycle_lock()
	w.want_fire = w.target != null
	if w.target:
		var to: Vector3 = w.target.global_position - p.chest()
		p.look_yaw = lerp_angle(p.look_yaw, atan2(-to.x, -to.z), 0.16)
		p.look_pitch = lerpf(p.look_pitch, asin(clampf(to.normalized().y, -1, 1)), 0.16)
		p.cmd.move = Vector2(0.7, 0.35 if to.length() > 60 else -0.2)


func _until(cond: Callable, limit: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec() - t0 < limit * 1000.0:
		await get_tree().process_frame


func _run() -> void:
	var only: PackedStringArray = str(Game.args.get("only", ",".join(SCENES))).split(",")
	while main._busy or main.hangar == null:   # the menu opens first
		await get_tree().process_frame
	if Game.args.has("soak"):
		await _soak(float(Game.args.soak))
	else:
		if "menu" in only:
			await _measure("menu")
		var s: Session = null
		for id: String in SCENES:
			if id == "menu" or not id in only:
				continue
			if s == null or id == "combat":
				s = await _enter(Game.Mode.TRAINING if id == "combat" else Game.Mode.FREE_FLIGHT)
			await scene(s, id)
			await _measure(id, 2.0)
			if id == "flock":
				s.toggle_flock()
		if s and s.training:
			print("BENCH kills=%d wave=%d" % [s.training.kills, s.training.wave])
	_steer = Callable()
	var f := FileAccess.open(_out + "/bench.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"info": Game.renderer_info(), "results": results}, " "))
	f.close()
	get_tree().quit()


## Cycles every scene, both modes and the menu, printing one line a minute.
func _soak(total: float) -> void:
	var t0 := Time.get_ticks_msec()
	var lap := 0
	while Time.get_ticks_msec() - t0 < total * 1000.0:
		lap += 1
		var s: Session = null
		for id: String in SCENES:
			if id == "menu":
				continue
			if s == null or id == "combat":
				s = await _enter(Game.Mode.TRAINING if id == "combat" else Game.Mode.FREE_FLIGHT)
			await scene(s, id)
			await _measure("lap%02d_%s" % [lap, id], 1.0, 14.0)
			if id == "flock":
				s.toggle_flock()
		_steer = Callable()
		print("SOAK t=%d s lap=%d static=%d MB objects=%d nodes=%d orphans=%d" % [(Time.get_ticks_msec() - t0) / 1000, lap, OS.get_static_memory_usage() >> 20,
			Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
