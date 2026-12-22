class_name CameraRig
extends Node3D
## Third-person chase, helmet view, and a cinematic orbit. Reads the player's
## interpolated transform so it stays smooth at any frame rate.

enum View { CHASE, HELMET, CINEMATIC }

signal view_changed(view: View)

const PIVOT := Vector3(0, 1.45, 0)
const HELMET_CULL := 0xFFFFF & ~2

var player: Player
var visual: SuitVisual
var camera := Camera3D.new()
var view := View.CHASE
var trauma := 0.0
var mouse_enabled := true

var _dist := 4.2
var _arm := 4.2          # after collision
var _lag := Vector3.ZERO
var _roll := 0.0
var _fov := 72.0
var _side := 0.5
var _time := 0.0
var _probe := SphereShape3D.new()
var _cine_pos := Vector3.ZERO
var _cine_age := 99.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 10  # after the suit has posed itself
	top_level = true
	_probe.radius = 0.28
	camera.near = 0.06
	camera.far = 16000.0
	camera.fov = _fov
	add_child(camera)
	camera.make_current()
	# Soft key on the suit only, so it never sinks into a silhouette at night.
	var fill := OmniLight3D.new()
	fill.light_cull_mask = SuitVisual.LAYER_BODY | SuitVisual.LAYER_HIDDEN_FP
	fill.light_color = Color(0.86, 0.90, 1.0)
	fill.light_energy = 0.9
	fill.light_specular = 0.8
	fill.omni_range = 16.0
	fill.position = Vector3(-1.6, 1.8, 0.4)
	camera.add_child(fill)


func bind(p: Player, v: SuitVisual) -> void:
	player = p
	visual = v
	p.landed.connect(func(hit: float) -> void: shake(clampf(hit / 45.0, 0.0, 0.7)))
	p.impacted.connect(func(hit: float, _p: Vector3, _n: Vector3) -> void: shake(clampf(hit / 60.0, 0.1, 0.9)))
	p.overdrive_started.connect(func() -> void: shake(0.4))


func shake(amount: float) -> void:
	trauma = minf(trauma + amount * float(Settings.get_value("camera_shake")), 1.0)


func cycle_view() -> void:
	set_view(((view + 1) % 3) as View)


func set_view(v: View) -> void:
	view = v
	_cine_age = 99.0
	camera.cull_mask = HELMET_CULL if v == View.HELMET else 0xFFFFF
	view_changed.emit(v)


func _unhandled_input(e: InputEvent) -> void:
	if player == null or not player.controls_enabled:
		return
	if e is InputEventMouseMotion and mouse_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k := 0.0022 * float(Settings.get_value("mouse_sensitivity"))
		var d: Vector2 = (e as InputEventMouseMotion).screen_relative * k
		if Settings.get_value("invert_y"):
			d.y = -d.y
		player.add_look(d)
	elif e.is_action_pressed("camera"):
		cycle_view()


func _process(dt: float) -> void:
	if player == null:
		return
	_time += dt
	_gamepad_look(dt)
	trauma = maxf(trauma - dt * 1.5, 0.0)
	var origin := player.get_global_transform_interpolated().origin
	var spd := player.speed()
	var fx := float(Settings.get_value("motion_effects"))
	var boost := smoothstep(60.0, 190.0, spd)

	var want_fov := 72.0 + (5.0 * smoothstep(15.0, 50.0, spd) + 15.0 * boost) * lerpf(0.35, 1.0, fx)
	if view == View.HELMET:
		want_fov += 8.0
	_fov = lerpf(_fov, want_fov, 1.0 - exp(-3.6 * dt))
	_roll = lerpf(_roll, visual.bank * (0.34 if view == View.CHASE else 0.45) * lerpf(0.2, 1.0, fx) * visual.prone, 1.0 - exp(-6.0 * dt))

	var look := player.look_basis()
	var shake_rot := Vector3.ZERO
	if trauma > 0.001:
		var a := trauma * trauma * 0.045
		shake_rot = Vector3(sin(_time * 47.0) * a, sin(_time * 39.0 + 1.7) * a, sin(_time * 53.0 + 4.0) * a * 1.4)
	# Fine airframe buzz at top speed.
	shake_rot += Vector3(sin(_time * 71.0), cos(_time * 63.0), 0) * 0.0011 * player.overdrive * float(Settings.get_value("camera_shake"))

	match view:
		View.HELMET: _helmet(origin, look, shake_rot)
		View.CINEMATIC: _cinematic(origin, dt, spd)
		_: _chase(origin, look, shake_rot, spd, boost, fx, dt)
	camera.fov = _fov
	camera.reset_physics_interpolation()


func _gamepad_look(dt: float) -> void:
	if not player.controls_enabled:
		return
	var s := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if s.length() > 0.14:
		s = s * s.length() * 2.7 * dt * float(Settings.get_value("mouse_sensitivity"))
		if Settings.get_value("invert_y"):
			s.y = -s.y
		player.add_look(s)


func _chase(origin: Vector3, look: Basis, shake_rot: Vector3, spd: float, boost: float, fx: float, dt: float) -> void:
	var scale_d := float(Settings.get_value("camera_distance"))
	var want := (3.7 + 0.5 * smoothstep(12.0, 48.0, spd) + 0.9 * boost * lerpf(0.4, 1.0, fx)) * scale_d
	_dist = lerpf(_dist, want, 1.0 - exp(-2.6 * dt))
	# The suit slides within frame as it accelerates, then settles.
	var want_lag := (-player.accel_smoothed * 0.0105 * fx).limit_length(1.15)
	_lag = _lag.lerp(want_lag, 1.0 - exp(-5.0 * dt))
	var aiming := maxf(visual.aim_weight.r, visual.aim_weight.l)
	_side = lerpf(_side, lerpf(0.62, 0.0, visual.prone) + aiming * 0.35, 1.0 - exp(-4.0 * dt))

	var pivot := origin + PIVOT + Vector3(0, 0.25 * visual.prone, 0)
	var back := look.z * _dist + look.y * (0.28 + 0.50 * visual.prone) + look.x * _side
	var clear := _sweep(pivot, back)
	var reach := back.length() * clear
	# Snap in, ease out: never clip, never jump back.
	_arm = reach if reach < _arm else lerpf(_arm, reach, 1.0 - exp(-4.0 * dt))
	var pos := pivot + back.normalized() * _arm + _lag * clampf(_arm / 3.0, 0.0, 1.0) * (1.0 if clear > 0.99 else 0.0)
	global_transform = Transform3D(look * Basis.from_euler(shake_rot + Vector3(0, 0, _roll)), pos)
	visual.set_fade(1.0 - smoothstep(0.7, 1.5, _arm))


func _sweep(from: Vector3, motion: Vector3) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = Transform3D(Basis.IDENTITY, from)
	q.motion = motion
	q.collision_mask = Player.LAYER_WORLD | Player.LAYER_WATER
	return get_world_3d().direct_space_state.cast_motion(q)[0]


func _helmet(origin: Vector3, look: Basis, shake_rot: Vector3) -> void:
	# Steadied: follows the body's pivot, not the animated neck.
	var upright := origin + Vector3(0, 1.72, 0)
	var flying := origin + Vector3(0, 1.0, 0) - look.z * 0.72 + look.y * 0.12
	var pos := upright.lerp(flying, visual.prone)
	if visual.hero_time > 0.0:
		pos.y -= 0.7 * smoothstep(0.0, 0.5, visual.hero_time)
	global_transform = Transform3D(look * Basis.from_euler(shake_rot * 0.7 + Vector3(0, 0, _roll)), pos)
	visual.set_fade(0.0)


## Fixed fly-by positions that re-plant ahead of the player.
func _cinematic(origin: Vector3, dt: float, spd: float) -> void:
	visual.set_fade(0.0)
	_cine_age += dt
	var target := origin + PIVOT
	var too_far := _cine_pos.distance_to(target) > 26.0 + spd * 1.3
	if _cine_age > 7.0 or too_far:
		_cine_age = 0.0
		var b := Basis(Vector3.UP, visual.heading)
		var side := 1.0 if randf() > 0.5 else -1.0
		var lead := player.velocity * 0.85 if spd > 14.0 else Vector3.ZERO
		var off := b * Vector3(side * randf_range(2.6, 5.5 + spd * 0.04), randf_range(-0.6, 2.4), -2.5)
		_cine_pos = target + (lead + off) * _sweep(target, lead + off)
	if spd < 14.0:
		_cine_pos = target + (_cine_pos - target).rotated(Vector3.UP, dt * 0.16)
	_fov = lerpf(_fov, clampf(rad_to_deg(2.0 * atan(3.2 / maxf(_cine_pos.distance_to(target), 1.0))), 22.0, 75.0), 1.0 - exp(-4.0 * dt))
	if _cine_pos.distance_to(target) > 0.5:
		look_at_from_position(_cine_pos, target)
