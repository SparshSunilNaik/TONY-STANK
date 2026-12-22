class_name Drone
extends CharacterBody3D
## Tri-rotor training drone. Patrols around an anchor, engages when the player
## comes close, keeps its distance, and steers around buildings.

signal destroyed(drone: Drone)
signal shot(at: Vector3)

enum Mode { PATROL, ENGAGE }

const DETECT := 240.0

var player: Player
var bolts: Bolts
var fx: PlayerFX
var anchor := Vector3.ZERO
var health := 42.0
var max_health := 42.0
var heavy := false
var skill := 1             # 0 relaxed, 1 standard, 2 sharp
var dead := false
var mode := Mode.PATROL

var _phase := randf() * TAU
var _orbit := 1.0 if randf() > 0.5 else -1.0
var _fire := randf_range(1.0, 3.0)
var _avoid := Vector3.ZERO
var _avoid_t := 0.0
var _flash := 0.0
var _body: MeshInstance3D
var _rotors: Array[Node3D] = []
var _mat: ShaderMaterial
var _fall := 0.0
static var _meshes := {}


func _ready() -> void:
	add_to_group("drones")
	collision_layer = Player.LAYER_DRONES
	collision_mask = Player.LAYER_WORLD | Player.LAYER_WATER
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	if heavy:
		max_health = 120.0
	health = max_health
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 2.1 if heavy else 1.35   # a little generous, so hits feel fair
	cs.shape = s
	add_child(cs)
	_build()


func _build() -> void:
	if _meshes.is_empty():
		var shell := [Color(0.75, 0.73, 0.68), 0.3, 0.35, 0.0]
		var dark := [Color(0.06, 0.06, 0.07), 0.6, 0.4, 0.0]
		var eye := [Color(1.0, 0.10, 0.16), 0.0, 0.3, 3.0]
		var b := PlateBuilder.new()
		b.block(Vector3.ZERO, Vector3(0.75, 0.36, 1.05), dark, 3.0)
		b.block(Vector3(0, 0.16, 0.05), Vector3(0.62, 0.20, 0.90), shell, 3.0, Vector3.ZERO, 0.6)
		b.tube(Vector3(0, -0.02, -0.46), Vector3(0, 0, -0.16), 0.17, 0.15, dark, 16, 0.75, eye)
		b.tube(Vector3(0, -0.20, -0.1), Vector3(0, -0.06, -0.42), 0.06, 0.05, dark, 10)
		for i in 3:
			var a := deg_to_rad(90.0 + i * 120.0)
			var d := Vector3(cos(a), 0, sin(a))
			b.tube(d * 0.3, d * 0.62, 0.075, 0.055, shell, 10)
			b.tube(d * 1.12 + Vector3(0, -0.10, 0), Vector3(0, 0.22, 0), 0.44, 0.44, dark, 22, 0.86, dark)
			b.block(d * 1.6, Vector3(0.10, 0.12, 0.10), eye, 3.0)
		_meshes.body = b.commit()
		var r := PlateBuilder.new()
		for i in 3:
			var q := TAU * i / 3.0
			r.block(Vector3(cos(q), 0, sin(q)) * 0.18, Vector3(0.34, 0.02, 0.06), shell, 4.0, Vector3(0, -rad_to_deg(q), 0))
		_meshes.rotor = r.commit()
	_mat = ShaderMaterial.new()
	_mat.shader = Lean.shader(preload("res://shaders/armor.gdshader"))
	_body = MeshInstance3D.new()
	_body.mesh = _meshes.body
	_body.material_override = _mat
	_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_body.scale = Vector3.ONE * (1.55 if heavy else 1.0)
	add_child(_body)
	for i in 3:
		var a := deg_to_rad(90.0 + i * 120.0)
		var m := MeshInstance3D.new()
		m.mesh = _meshes.rotor
		m.material_override = _mat
		m.position = Vector3(cos(a), 0.05, sin(a)) * Vector3(1.12, 1, 1.12)
		_body.add_child(m)
		_rotors.append(m)


func _process(dt: float) -> void:
	for r in _rotors:
		r.rotate_y(dt * 26.0)
	_flash = maxf(_flash - dt * 5.0, 0.0)
	_mat.set_shader_parameter("glow", 1.0 + _flash * 6.0)


func _physics_process(dt: float) -> void:
	if dead:
		_fall += dt
		velocity.y -= 16.0 * dt
		_body.rotate_x(dt * 7.0)
		_body.rotate_z(dt * 5.0)
		if move_and_slide() or _fall > 1.1:
			_explode()
		return
	_phase += dt
	var to := player.chest() - global_position if player else Vector3.INF
	var dist := to.length()
	if player and (dist < DETECT * lerpf(0.45, 1.0, clampf(player.spec.loudness, 0.0, 1.0)) or health < max_health):
		mode = Mode.ENGAGE
	if dist > DETECT * 2.2:
		mode = Mode.PATROL
	var want: Vector3
	var top := 13.0
	if mode == Mode.ENGAGE:
		top = [22.0, 30.0, 40.0][skill]
		var keep := 58.0 if heavy else 44.0
		var dir := to / maxf(dist, 0.1)
		var tangent := dir.cross(Vector3.UP).normalized() * _orbit
		want = dir * clampf((dist - keep) / 22.0, -1.0, 1.0) + tangent * 0.75 + Vector3.UP * (clampf((to.y + 5.0) / 16.0, -1.0, 1.0) * 0.7 + sin(_phase * 1.3) * 0.25)
		_fire -= dt
		if _fire <= 0.0 and dist < 190.0:
			_fire = randf_range(0.8, 1.25) * [3.0, 1.9, 1.2][skill]
			_shoot(dist)
	else:
		var goal := anchor + Vector3(cos(_phase * 0.35 * _orbit), sin(_phase * 0.6) * 0.18, sin(_phase * 0.35 * _orbit)) * 34.0
		want = ((goal - global_position) / 12.0).limit_length(1.0)
	want = want.limit_length(1.0) * top
	_avoid_t -= dt
	if _avoid_t <= 0.0:
		_avoid_t = 0.12
		_look_ahead()
	velocity = velocity.lerp(want + _avoid * top, 1.0 - exp(-2.4 * dt))
	if move_and_slide():
		_orbit = -_orbit
	var face := to if mode == Mode.ENGAGE else velocity
	if Vector2(face.x, face.z).length() > 0.5:
		var yaw := atan2(-face.x, -face.z)
		_body.rotation.y = lerp_angle(_body.rotation.y, yaw, 1.0 - exp(-6.0 * dt))
	var lv := Basis(Vector3.UP, _body.rotation.y).inverse() * velocity
	_body.rotation.x = lerpf(_body.rotation.x, clampf(lv.z * 0.018, -0.5, 0.5), 1.0 - exp(-5.0 * dt))
	_body.rotation.z = lerpf(_body.rotation.z, clampf(-lv.x * 0.018, -0.5, 0.5), 1.0 - exp(-5.0 * dt))


func _look_ahead() -> void:
	_avoid = Vector3.ZERO
	if velocity.length() < 2.0:
		return
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + velocity.normalized() * (12.0 + velocity.length() * 0.8), Player.LAYER_WORLD | Player.LAYER_WATER)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r:
		_avoid = ((r.normal as Vector3) + Vector3.UP * 0.9).normalized() * 1.2


func _shoot(dist: float) -> void:
	var space := get_world_3d().direct_space_state
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, player.chest(), Player.LAYER_WORLD)):
		return
	var lead: Vector3 = player.chest() + player.velocity * (dist / Bolts.DRONE_SPEED) * [0.0, 0.55, 0.85][skill]
	var spread: float = [7.0, 4.0, 2.2][skill] * dist / 60.0
	lead += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spread * 0.5
	var from: Vector3 = global_position + (lead - global_position).normalized() * 2.4
	bolts.shoot(from, (lead - from).normalized() * Bolts.DRONE_SPEED, 9.0 if heavy else 5.0, false, Color(1.0, 0.16, 0.22))
	shot.emit(from)


## Returns true when this hit destroys the drone.
func hurt(amount: float, at: Vector3, dir: Vector3) -> bool:
	if dead:
		return false
	health -= amount
	_flash = 1.0
	velocity += dir * minf(amount * 0.35, 14.0)
	mode = Mode.ENGAGE
	if health > 0.0:
		return false
	dead = true
	remove_from_group("drones")
	velocity += dir * 9.0 + Vector3.UP * 4.0
	if fx:
		fx.burst(at, -dir, 1.0, Color(1.0, 0.7, 0.4))
	destroyed.emit(self)
	return true


func _explode() -> void:
	if fx:
		fx.burst(global_position, Vector3.UP, 2.0, Color(1.0, 0.62, 0.3))
		fx.dust(global_position, 1.1)
		fx.ring(global_position, Vector3.UP, 7.0, 0.5, Color(1.0, 0.7, 0.45), 0.9)
	if bolts:
		bolts.flash(global_position, Color(1.0, 0.65, 0.35), 13.0)
	queue_free()
