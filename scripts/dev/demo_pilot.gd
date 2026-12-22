class_name DemoPilot
extends Node
## Scripted pilot. Flies a fixed routine through the same Command interface the
## keyboard uses, saving screenshots and timing frames as it goes.
## Used for visual review and to verify an exported build:
##   "TONY STANK" -- --demo=tour --out=/some/dir

var player: Player
var rig: CameraRig
var out := ""
var frame_log := {}
var _bucket := ""
var _skip := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	out = Game.args.get("out", OS.get_user_data_dir() + "/captures")
	DirAccess.make_dir_recursive_absolute(out)


func _process(dt: float) -> void:
	if _skip > 0:
		_skip -= 1
	elif _bucket != "":
		frame_log[_bucket].append(dt * 1000.0)


## Starts timing frames under a label. Skips the first few after a change.
func measure(label: String) -> void:
	_bucket = label
	_skip = 20
	if label != "" and not frame_log.has(label):
		frame_log[label] = PackedFloat32Array()


func report() -> void:
	for k: String in frame_log:
		var a: PackedFloat32Array = frame_log[k].duplicate()
		if a.is_empty():
			continue
		a.sort()
		var sum := 0.0
		for v in a:
			sum += v
		print("PERF %-20s frames=%d avg=%.1f fps  median=%.2f ms  p99=%.2f ms  worst=%.2f ms" % [
			k, a.size(), 1000.0 * a.size() / sum, a[a.size() / 2], a[int(a.size() * 0.99)], a[-1]])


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


## Short routine used while the world is still a bare range.
func run_basic() -> void:
	player.external_control = true
	await wait(0.8)
	await shot("01_idle")
	player.cmd.toggle_flight = true
	await wait(0.7)
	await shot("02_takeoff")
	await wait(1.4)
	await shot("03_hover")
	player.cmd.move = Vector2(0, 1)
	await wait(1.6)
	await shot("04_cruise")
	look(-60, 0, 1.0)
	await wait(0.55)
	await shot("05_bank")
	player.cmd.boost = true
	await wait(1.9)
	await shot("06_overdrive")
	await wait(1.0)
	await shot("07_boost")
	idle()
	player.cmd.brake = true
	await wait(0.35)
	await shot("08_brake")
	idle()
	rig.set_view(CameraRig.View.HELMET)
	player.cmd.move = Vector2(0, 1)
	await wait(1.0)
	await shot("09_helmet")
	idle()
	get_tree().quit()


## Parks the camera at landmarks and vantage points.
func run_city() -> void:
	player.external_control = true
	await wait(1.0)
	await shot("01_pad")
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
