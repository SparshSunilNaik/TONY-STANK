class_name Player
extends CharacterBody3D
## The armored pilot. Owns the movement state machine, collision response,
## landing and recovery. Visuals, camera, weapons and audio only read from it.

enum State { GROUNDED, TAKEOFF, HOVER, CRUISE, BOOST, BRAKE, LANDING, RECOVER }

signal state_changed(from: State, to: State)
signal took_off
signal landed(impact: float)
signal impacted(strength: float, point: Vector3, normal: Vector3)
signal overdrive_started
signal damaged(amount: float)
signal respawned

const LAYER_WORLD := 1
const LAYER_PLAYER := 2
const LAYER_DRONES := 4
const LAYER_WATER := 8

const RUN_SPEED := 12.5
const WALK_SPEED := 5.2
const CEILING := 1500.0
const LAND_RANGE := 90.0
const IGNITION := 0.32

## Everything the pilot can ask for. Tests and the demo pilot fill this in
## directly; normal play reads the input map.
class Command:
	var move := Vector2.ZERO   # x right, y forward
	var vertical := 0.0
	var boost := false
	var brake := false
	var toggle_flight := false
	var respawn := false

var spec := SuitSpec.new()
var model := FlightModel.new()
var state := State.GROUNDED
var state_time := 0.0
var cmd := Command.new()
var external_control := false
var controls_enabled := true

var look_yaw := 0.0
var look_pitch := 0.0
var overdrive := 0.0           # 0..1, builds while boost is held
var energy := 100.0
var armor := 100.0
var unlimited_energy := true
var world_radius := 2600.0
var wish := Vector3.ZERO
var forward_amount := 0.0
var ground_distance := INF     # clearance under the boots
var ground_valid := false      # is what is under us a legal landing surface
var ground_point := Vector3.ZERO
var last_impact := 0.0
var accel_smoothed := Vector3.ZERO
var home := Transform3D.IDENTITY

var _safe := Transform3D.IDENTITY
var _safe_timer := 0.0
var _air_time := 0.0
var _boost_time := 0.0
var _prev_vel := Vector3.ZERO
var _since_hit := 10.0
var _stuck_time := 0.0


func _ready() -> void:
	collision_layer = LAYER_PLAYER
	collision_mask = LAYER_WORLD | LAYER_WATER
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.95
	cs.shape = cap
	cs.position.y = 0.975
	add_child(cs)
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(47.0)
	safe_margin = 0.02
	max_slides = 5
	set_spec(spec)


func set_spec(s: SuitSpec) -> void:
	spec = s
	model.spec = s
	armor = s.armor
	energy = s.energy


func place(xform: Transform3D) -> void:
	home = xform
	_safe = xform
	_teleport(xform)


func is_airborne() -> bool:
	return state != State.GROUNDED


func speed() -> float:
	return velocity.length()


func look_basis() -> Basis:
	return Basis.from_euler(Vector3(look_pitch, look_yaw, 0.0))


func aim_direction() -> Vector3:
	return -look_basis().z


func chest() -> Vector3:
	return global_position + Vector3(0, 1.35, 0)


func add_look(delta: Vector2) -> void:
	look_yaw = wrapf(look_yaw - delta.x, -PI, PI)
	look_pitch = clampf(look_pitch - delta.y, -1.45, 1.45)


func _physics_process(dt: float) -> void:
	if not external_control:
		_read_input()
	state_time += dt
	_since_hit += dt
	_probe_ground()

	if cmd.respawn:
		cmd.respawn = false
		respawn()
		return

	_update_wish()
	_prev_vel = velocity
	match state:
		State.GROUNDED: _ground_step(dt)
		State.TAKEOFF: _takeoff_step(dt)
		State.LANDING: _landing_step(dt)
		State.RECOVER: _recover_step(dt)
		_: _flight_step(dt)
	cmd.toggle_flight = false

	_apply_world_limits(dt)
	var before := velocity
	move_and_slide()
	_resolve_contacts(before)
	_update_energy(dt)
	_track_safety(dt)
	accel_smoothed = accel_smoothed.lerp((velocity - _prev_vel) / dt, 1.0 - exp(-8.0 * dt))


func _read_input() -> void:
	if not controls_enabled:
		cmd.move = Vector2.ZERO
		cmd.vertical = 0.0
		cmd.boost = false
		cmd.brake = false
		return
	cmd.move = Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	cmd.vertical = Input.get_axis("descend", "ascend")
	cmd.boost = Input.is_action_pressed("boost")
	cmd.brake = Input.is_action_pressed("brake")
	if Input.is_action_just_pressed("takeoff_land"):
		cmd.toggle_flight = true
	if Input.is_action_just_pressed("respawn"):
		cmd.respawn = true


func _update_wish() -> void:
	var b := look_basis()
	var fwd := -b.z
	if state == State.GROUNDED or state == State.TAKEOFF:
		fwd = Vector3(-sin(look_yaw), 0, -cos(look_yaw))
	# Backing up should not climb just because the camera looks down.
	if cmd.move.y < 0.0:
		fwd = Vector3(-sin(look_yaw), 0, -cos(look_yaw))
	wish = (fwd * cmd.move.y + b.x * cmd.move.x).limit_length(1.0)
	if state != State.GROUNDED:
		wish = (wish + Vector3.UP * cmd.vertical).limit_length(1.0)
	forward_amount = maxf(cmd.move.y, 0.0)


func _set_state(s: State) -> void:
	if s == state:
		return
	var from := state
	state = s
	state_time = 0.0
	state_changed.emit(from, s)


# --- Per-state movement ----------------------------------------------------

func _ground_step(dt: float) -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	overdrive = 0.0
	_boost_time = 0.0
	var target := wish * (RUN_SPEED if cmd.boost else WALK_SPEED)
	var flat := Vector3(velocity.x, 0, velocity.z)
	var rate := 60.0 if is_on_floor() else 14.0
	if flat.length() > RUN_SPEED + 1.0:
		rate = 34.0  # sliding out a fast touchdown
	flat = flat.move_toward(target, rate * dt)
	velocity.x = flat.x
	velocity.z = flat.z
	if is_on_floor():
		_air_time = 0.0
		velocity.y = -0.5
	else:
		_air_time += dt
		velocity.y -= 22.0 * dt
		# Walked off an edge: the suit catches itself.
		if _air_time > 0.55 and ground_distance > 3.0:
			_begin_flight()
			return
	if cmd.toggle_flight or cmd.vertical > 0.5:
		_set_state(State.TAKEOFF)
		velocity.y = 0.0


func _takeoff_step(dt: float) -> void:
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(wish * spec.hover_speed * 0.6, 30.0 * dt)
	if state_time < IGNITION:
		velocity = Vector3(flat.x * 0.9, -0.2, flat.z * 0.9)
		return
	if motion_mode != CharacterBody3D.MOTION_MODE_FLOATING:
		motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
		took_off.emit()
	var t := (state_time - IGNITION) / 0.75
	var rise := 15.0 * sin(clampf(t, 0.0, 1.0) * PI * 0.72 + 0.35)
	velocity = Vector3(flat.x, rise, flat.z)
	if t >= 1.0 or (t > 0.35 and (cmd.boost or cmd.move.y > 0.5)):
		_set_state(State.HOVER)


func _begin_flight() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_set_state(State.HOVER)


func _flight_step(dt: float) -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var advanced := int(Settings.get_value("flight_assist")) == 1
	if cmd.toggle_flight:
		_try_land()
		if state == State.LANDING:
			return

	var boosting := cmd.boost and wish.length_squared() > 0.05 and not cmd.brake
	if boosting and not unlimited_energy and energy < 1.0:
		boosting = false
	if boosting:
		_boost_time += dt
	else:
		_boost_time = 0.0
	var was := overdrive
	if boosting and _boost_time > 1.1 and forward_amount > 0.5:
		overdrive = move_toward(overdrive, 1.0, dt / 1.3)
	else:
		overdrive = move_toward(overdrive, 0.0, dt / 0.6)
	if was < 0.35 and overdrive >= 0.35 and boosting:
		overdrive_started.emit()

	if cmd.brake:
		velocity = model.brake(velocity, dt)
		# Braking over the ground still lets you climb or sink gently.
		velocity.y += cmd.vertical * 30.0 * dt
	else:
		velocity = model.step(velocity, wish, forward_amount, boosting, overdrive, advanced, dt)

	var s := velocity.length()
	if cmd.brake and s > 3.0:
		_set_state(State.BRAKE)
	elif boosting:
		_set_state(State.BOOST)
	elif s > spec.hover_speed * 1.35:
		_set_state(State.CRUISE)
	elif state != State.HOVER and s < spec.hover_speed * 1.15:
		_set_state(State.HOVER)

	_soft_floor(dt)


## Keeps relaxed low-level flight from scraping along the street or the river,
## without stopping a deliberate descent.
func _soft_floor(dt: float) -> void:
	if cmd.vertical < -0.1 and ground_valid:
		if ground_distance < 14.0 and bool(Settings.get_value("landing_assist")):
			velocity.y = maxf(velocity.y, -(3.0 + ground_distance * 1.7))
		return
	var ahead := maxf(2.2, -velocity.y * 0.35)
	if ground_distance < ahead and velocity.y < 2.0 and look_pitch > -0.9:
		var push := 1.0 - ground_distance / ahead
		velocity.y = lerpf(velocity.y, 3.0 * push, 1.0 - exp(-10.0 * push * dt))


func _try_land() -> void:
	if not ground_valid:
		Game.say("No landing surface below" if ground_distance > LAND_RANGE else "Cannot land there")
		return
	if velocity.length() > 95.0:
		Game.say("Too fast to land. Brake first")
		return
	_set_state(State.LANDING)


func _landing_step(dt: float) -> void:
	overdrive = move_toward(overdrive, 0.0, dt * 2.0)
	# Any clear request to fly cancels the approach.
	if cmd.toggle_flight or cmd.vertical > 0.3 or cmd.boost or state_time > 9.0:
		_begin_flight()
		return
	if not ground_valid:
		Game.say("Landing aborted")
		_begin_flight()
		return
	var flat := Vector3(velocity.x, 0, velocity.z)
	var steer := Vector3(wish.x, 0, wish.z) * 9.0
	flat = flat.lerp(steer, 1.0 - exp(-3.4 * dt)).move_toward(steer, 9.0 * dt)
	# Drop fast, then flare. Pressing descend skips the flare for a hard landing.
	var hard := cmd.vertical < -0.3
	var sink := -clampf(ground_distance * 1.9 + 2.2, 2.2, 34.0)
	if hard:
		sink = -30.0
	velocity = Vector3(flat.x, lerpf(velocity.y, sink, 1.0 - exp(-6.5 * dt)), flat.z)


func _recover_step(dt: float) -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	overdrive = 0.0
	velocity = velocity * exp(-2.4 * dt)
	velocity.y += clampf(state_time - 0.35, 0.0, 0.5) * 8.0 * dt
	if state_time > 0.75:
		_begin_flight()


# --- Collisions ------------------------------------------------------------

func _resolve_contacts(before: Vector3) -> void:
	if state == State.GROUNDED:
		return
	if state == State.TAKEOFF and state_time < IGNITION + 0.1:
		return
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		var hit := -before.dot(n)
		if hit < 0.05:
			continue
		var body := c.get_collider() as CollisionObject3D
		var water := body != null and (body.collision_layer & LAYER_WATER) != 0
		if n.y > 0.72 and not water:
			var flat := Vector2(before.x, before.z).length()
			var wants_down := state == State.LANDING or cmd.vertical < -0.1 or hit > 6.0
			if hit < 42.0 and flat < 45.0 and wants_down:
				_touch_down(hit)
				return
		if hit > 20.0:
			_crash(hit, c.get_position(), n, before)
			return
		if hit > 5.0 and _since_hit > 0.25:
			_since_hit = 0.0
			impacted.emit(hit, c.get_position(), n)


func _touch_down(hit: float) -> void:
	last_impact = hit
	velocity.y = 0.0
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	_air_time = 0.0
	_set_state(State.GROUNDED)
	landed.emit(hit)


func _crash(hit: float, point: Vector3, n: Vector3, before: Vector3) -> void:
	last_impact = hit
	_since_hit = 0.0
	var slide := before.slide(n)
	velocity = slide * 0.35 + n * minf(5.0 + hit * 0.09, 18.0)
	take_damage(clampf((hit - 20.0) * 0.12, 1.0, 14.0))
	impacted.emit(hit, point, n)
	_set_state(State.RECOVER)


func _probe_ground() -> void:
	var from := global_position + Vector3(0, 0.6, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 700.0, LAYER_WORLD | LAYER_WATER)
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		ground_distance = INF
		ground_valid = false
		return
	ground_distance = maxf(from.y - (r.position as Vector3).y - 0.6, 0.0)
	ground_point = r.position
	var body := r.collider as CollisionObject3D
	var water := body != null and (body.collision_layer & LAYER_WATER) != 0
	ground_valid = not water and (r.normal as Vector3).y > 0.72 and ground_distance <= LAND_RANGE


# --- Limits, energy, safety ------------------------------------------------

func _apply_world_limits(dt: float) -> void:
	var flat := Vector3(global_position.x, 0, global_position.z)
	var over := flat.length() - world_radius
	if over > 0.0:
		velocity -= flat.normalized() * minf(over * 1.4, 260.0) * dt
		if over > 250.0:
			look_yaw = lerp_angle(look_yaw, atan2(flat.x, flat.z), 1.0 - exp(-1.5 * dt))
	if global_position.y > CEILING:
		velocity.y -= (global_position.y - CEILING) * 1.2 * dt
	if global_position.y < -25.0:
		respawn()


func _update_energy(dt: float) -> void:
	if unlimited_energy:
		energy = spec.energy
		return
	if state == State.BOOST:
		energy = maxf(energy - (5.0 + 5.0 * overdrive) * dt, 0.0)
	else:
		energy = minf(energy + 16.0 * dt, spec.energy)


func spend(amount: float) -> bool:
	if unlimited_energy:
		return true
	if energy < amount:
		return false
	energy -= amount
	return true


func take_damage(amount: float) -> void:
	if unlimited_energy:
		amount *= 0.25  # exploring should not be punished
	armor = maxf(armor - amount, 0.0)
	damaged.emit(amount)
	if armor <= 0.0:
		Game.say("Armor offline. Recalling to the pad")
		respawn()


func _track_safety(dt: float) -> void:
	if _since_hit > 5.0:
		armor = minf(armor + 7.0 * dt, spec.armor)
	_safe_timer += dt
	if state == State.GROUNDED and is_on_floor() and _safe_timer > 0.5:
		_safe_timer = 0.0
		_safe = Transform3D(Basis(Vector3.UP, look_yaw), global_position + Vector3(0, 0.1, 0))
	# Wedged somewhere: thrusting hard yet not moving.
	if state != State.GROUNDED and wish.length() > 0.5 and get_position_delta().length() < 0.002:
		_stuck_time += dt
		if _stuck_time > 3.0:
			Game.say("Recovering")
			respawn()
	else:
		_stuck_time = 0.0


func respawn(to_home := false) -> void:
	armor = spec.armor
	energy = spec.energy
	_teleport(home if to_home else _safe)
	respawned.emit()


func _teleport(x: Transform3D) -> void:
	velocity = Vector3.ZERO
	overdrive = 0.0
	_boost_time = 0.0
	_stuck_time = 0.0
	_air_time = 0.0
	global_position = x.origin
	look_yaw = x.basis.get_euler().y
	look_pitch = 0.0
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	_set_state(State.GROUNDED)
	reset_physics_interpolation()
