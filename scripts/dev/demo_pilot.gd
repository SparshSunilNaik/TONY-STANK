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
