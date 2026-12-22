class_name Bolts
extends Node3D
## Pooled energy bolts for both sides. Each step sweeps a ray along the path
## travelled, so fast bolts cannot skip through thin targets.

signal impact(at: Vector3, by_player: bool)

const POOL := 72
const PLAYER_SPEED := 340.0
const DRONE_SPEED := 78.0

class Bolt:
	var node: MeshInstance3D
	var vel := Vector3.ZERO
	var life := 0.0
	var damage := 0.0
	var friendly := true
	var on_hit := Callable()
	var mat: StandardMaterial3D

var fx: PlayerFX
var player: Player
var _pool: Array[Bolt] = []
var _lights: Array[OmniLight3D] = []
var _light_i := 0


func _ready() -> void:
	var m := CapsuleMesh.new()
	m.radius = 0.075
	m.height = 1.9
	m.radial_segments = 8
	m.rings = 2
	for i in POOL:
		var b := Bolt.new()
		b.node = MeshInstance3D.new()
		b.node.mesh = m
		b.mat = StandardMaterial3D.new()
		b.mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		b.mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		b.mat.disable_fog = true
		b.node.material_override = b.mat
		b.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.node.visible = false
		add_child(b.node)
		_pool.append(b)
	for i in 4:
		var l := OmniLight3D.new()
		l.omni_range = 13.0
		l.light_energy = 0.0
		add_child(l)
		_lights.append(l)


func shoot(from: Vector3, vel: Vector3, damage: float, friendly: bool, color: Color, on_hit := Callable()) -> void:
	var b: Bolt = null
	for c in _pool:
		if c.life <= 0.0:
			b = c
			break
	if b == null:
		return
	b.vel = vel
	b.life = 2.2 if friendly else 5.0
	b.damage = damage
	b.friendly = friendly
	b.on_hit = on_hit
	b.mat.albedo_color = Color(color.r * 3.2, color.g * 3.2, color.b * 3.2)
	b.node.scale = Vector3.ONE * (1.0 if friendly else 1.7)
	b.node.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, vel.normalized())).scaled_local(b.node.scale), from)
	b.node.reset_physics_interpolation()
	b.node.visible = true


func active_count() -> int:
	var n := 0
	for b in _pool:
		if b.life > 0.0:
			n += 1
	return n


func _physics_process(dt: float) -> void:
	var space := get_world_3d().direct_space_state
	for b in _pool:
		if b.life <= 0.0:
			continue
		b.life -= dt
		var from := b.node.global_position
		var to := from + b.vel * dt
		var mask := Player.LAYER_WORLD | Player.LAYER_WATER | (Player.LAYER_DRONES if b.friendly else Player.LAYER_PLAYER)
		var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask))
		if r:
			_hit(b, r)
			continue
		b.node.global_position = to
		if b.life <= 0.0:
			b.node.visible = false
	for l in _lights:
		l.light_energy = lerpf(l.light_energy, 0.0, 1.0 - exp(-11.0 * dt))
		l.visible = l.light_energy > 0.05


func _hit(b: Bolt, r: Dictionary) -> void:
	b.life = 0.0
	b.node.visible = false
	var col := b.mat.albedo_color / 3.2
	if r.collider is Drone:
		var killed := (r.collider as Drone).hurt(b.damage, r.position, b.vel.normalized())
		if b.on_hit.is_valid():
			b.on_hit.call(killed)
	elif r.collider is Player:
		(r.collider as Player).take_damage(b.damage)
	flash(r.position + (r.normal as Vector3) * 0.4, col, 5.0)
	if fx:
		fx.burst(r.position, r.normal, 0.45, col)
	impact.emit(r.position, b.friendly)


func flash(at: Vector3, color: Color, energy: float) -> void:
	var l := _lights[_light_i]
	_light_i = (_light_i + 1) % _lights.size()
	l.global_position = at
	l.light_color = color
	l.light_energy = energy
	l.reset_physics_interpolation()


## Short-lived lance beam.
func beam(from: Vector3, to: Vector3, color: Color, power: float) -> void:
	var len := from.distance_to(to)
	for layer: Array in [[0.07, 6.0], [0.24, 1.3]]:
		var m := CylinderMesh.new()
		m.top_radius = layer[0] * power
		m.bottom_radius = layer[0] * power
		m.height = len
		m.radial_segments = 10
		m.rings = 1
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.disable_fog = true
		mat.albedo_color = Color(color.r * layer[1], color.g * layer[1], color.b * layer[1])
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(mi)
		var b := Basis(Quaternion(Vector3.UP, (to - from).normalized()))
		mi.global_transform = Transform3D(b, (from + to) * 0.5)
		var tw := mi.create_tween().set_parallel()
		tw.tween_method(func(k: float) -> void: mi.global_transform = Transform3D(b.scaled_local(Vector3(k, 1, k)), (from + to) * 0.5), 1.0, 0.01, 0.34).set_ease(Tween.EASE_IN)
		tw.tween_property(mat, "albedo_color", Color.BLACK, 0.34)
		tw.chain().tween_callback(mi.queue_free)
	flash(to, color, 11.0 * power)


func clear() -> void:
	for b in _pool:
		b.life = 0.0
		b.node.visible = false
