class_name PlayerFX
extends Node3D
## Everything the suit leaves in the air: ribbons, sparks, dust, shock rings,
## water spray. Driven by player signals and state.

const TRAIL_POINTS := 46

var player: Player
var visual: SuitVisual
var density := 1.0

var _trail_mesh := ImmediateMesh.new()
var _trail_mat := ShaderMaterial.new()
var _history: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _trail_strength := 0.0
var _acc := 0.0
var _sparks: GPUParticles3D
var _spray: GPUParticles3D


func setup(p: Player, v: SuitVisual) -> void:
	player = p
	visual = v
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 5
	_trail_mat.shader = Lean.shader(preload("res://shaders/trail.gdshader"))
	var mi := MeshInstance3D.new()
	mi.mesh = _trail_mesh
	mi.material_override = _trail_mat
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16000.0
	add_child(mi)
	_sparks = _emitter(60, 0.45, 0.035, Color(1.0, 0.7, 0.4), 3.0)
	_spray = _emitter(110, 0.8, 0.5, Color(0.75, 0.85, 0.95, 0.35), 0.0)
	var pm := _spray.process_material as ParticleProcessMaterial
	pm.direction = Vector3.UP
	pm.spread = 50.0
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 9.0
	pm.gravity = Vector3(0, -12, 0)
	p.landed.connect(_on_landed)
	p.took_off.connect(func() -> void: ring(p.global_position + Vector3(0, 0.15, 0), Vector3.UP, 5.0, 0.55, Color(1, 0.85, 0.7), 0.5); dust(p.global_position, 0.7))
	p.overdrive_started.connect(_on_overdrive)
	p.impacted.connect(func(hit: float, at: Vector3, n: Vector3) -> void:
		burst(at, n, clampf(hit / 40.0, 0.3, 2.0), Color(1.0, 0.75, 0.45))
		if hit > 20.0:
			dust(at, 1.0))
	p.respawned.connect(func() -> void: _history[0].clear(); _history[1].clear())


func _emitter(count: int, life: float, size: float, color: Color, emission: float) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.amount = maxi(int(count * density), 8)
	g.lifetime = life
	g.emitting = false
	g.local_coords = false
	g.process_material = ParticleProcessMaterial.new()
	g.draw_pass_1 = soft_quad(size, color, emission)
	g.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	add_child(g)
	return g


static func soft_quad(size: float, color: Color, emission: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = color
	m.albedo_texture = blob()
	m.proximity_fade_enabled = size > 0.4
	m.proximity_fade_distance = 0.8
	if emission > 0.0:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(color.r * emission, color.g * emission, color.b * emission, 1.0)
	q.material = m
	return q


static var _blob: GradientTexture2D
static func blob() -> GradientTexture2D:
	if _blob == null:
		_blob = GradientTexture2D.new()
		_blob.width = 64
		_blob.height = 64
		_blob.fill = GradientTexture2D.FILL_RADIAL
		_blob.fill_from = Vector2(0.5, 0.5)
		_blob.fill_to = Vector2(0.5, 0.0)
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.45))
		_blob.gradient = g
	return _blob


func _process(dt: float) -> void:
	if player == null:
		return
	_update_trails(dt)
	var over_water := not player.ground_valid and player.ground_distance < 9.0 and player.speed() > 25.0 and player.global_position.y < 12.0
	_spray.emitting = over_water and density > 0.2
	if over_water:
		_spray.global_position = player.ground_point + player.velocity * 0.02


func _update_trails(dt: float) -> void:
	var want := smoothstep(70.0, 130.0, player.speed()) * (1.0 if player.is_airborne() else 0.0)
	_trail_strength = lerpf(_trail_strength, want, 1.0 - exp(-4.0 * dt))
	_trail_mesh.clear_surfaces()
	if _trail_strength < 0.02:
		_history[0].clear()
		_history[1].clear()
		return
	var pts := visual.trail_points()
	_acc += dt
	var push := _acc > 0.014
	if push:
		_acc = 0.0
	var cam := get_viewport().get_camera_3d().global_position
	_trail_mat.set_shader_parameter("tint", visual.energy_color)
	_trail_mat.set_shader_parameter("strength", _trail_strength * 1.1)
	for i in 2:
		var h := _history[i]
		if push or h.is_empty():
			h.append(pts[i])
			if h.size() > TRAIL_POINTS:
				h.remove_at(0)
		else:
			h[h.size() - 1] = pts[i]
		_history[i] = h
		if h.size() < 3:
			continue
		_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in h.size():
			var k := float(j) / (h.size() - 1)
			var dir := (h[mini(j + 1, h.size() - 1)] - h[maxi(j - 1, 0)]).normalized()
			var side := dir.cross((cam - h[j]).normalized()).normalized() * lerpf(0.26, 0.06, k)
			# Fade the stretch right behind the suit so it does not cover it.
			_trail_mesh.surface_set_color(Color(1, 1, 1, 1.0 - smoothstep(0.93, 1.0, k) * 0.7))
			_trail_mesh.surface_set_uv(Vector2(0, k))
			_trail_mesh.surface_add_vertex(h[j] - side)
			_trail_mesh.surface_set_color(Color(1, 1, 1, 1.0 - smoothstep(0.93, 1.0, k) * 0.7))
			_trail_mesh.surface_set_uv(Vector2(1, k))
			_trail_mesh.surface_add_vertex(h[j] + side)
		_trail_mesh.surface_end()


func _on_landed(hit: float) -> void:
	var at := player.global_position + Vector3(0, 0.12, 0)
	if hit > 13.0:
		visual.start_hero_landing()
		ring(at, Vector3.UP, 9.0, 0.7, Color(1.0, 0.9, 0.78), 0.8)
		dust(at, 1.6)
		burst(at, Vector3.UP, 0.8, Color(1.0, 0.75, 0.45))
	else:
		dust(at, 0.5)


func _on_overdrive() -> void:
	var dir := player.velocity.normalized()
	var at := player.global_position + Vector3(0, 1, 0)
	ring(at, dir, 15.0, 0.85, Color(0.95, 0.97, 1.0), 1.0, player.velocity * 0.82)
	ring(at - dir * 3.0, dir, 9.0, 0.6, visual.energy_color, 0.8, player.velocity * 0.7)


## Expanding vapour ring around `axis`.
func ring(at: Vector3, axis: Vector3, radius: float, life: float, color: Color, strength := 1.0, drift := Vector3.ZERO) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.80
	t.outer_radius = 1.0
	t.rings = 48
	t.ring_segments = 6
	var m := ShaderMaterial.new()
	m.shader = Lean.shader(preload("res://shaders/shock.gdshader"))
	m.set_shader_parameter("tint", color * strength)
	var mi := MeshInstance3D.new()
	mi.mesh = t
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	add_child(mi)
	var b := Basis(Quaternion(Vector3.UP, axis.normalized())) if axis.normalized().dot(Vector3.DOWN) < 0.999 else Basis.IDENTITY
	var step := func(k: float) -> void:
		var e := 1.0 - pow(1.0 - k, 2.4)
		mi.global_transform = Transform3D(b.scaled_local(Vector3.ONE * lerpf(0.4, radius, e)), at + drift * k * life)
		m.set_shader_parameter("age", k)
	step.call(0.0)
	var tw := mi.create_tween()
	tw.tween_method(step, 0.0, 1.0, life)
	tw.tween_callback(mi.queue_free)


func burst(at: Vector3, n: Vector3, size: float, color: Color) -> void:
	var g := _emitter(int(34 * size) + 8, 0.55, 0.09, color, 3.0)
	g.one_shot = true
	g.explosiveness = 0.95
	var pm := g.process_material as ParticleProcessMaterial
	pm.direction = n
	pm.spread = 75.0
	pm.initial_velocity_min = 4.0 * size
	pm.initial_velocity_max = 17.0 * size
	pm.gravity = Vector3(0, -14, 0)
	pm.scale_min = 0.4
	_go(g, at)


func dust(at: Vector3, size: float) -> void:
	var g := _emitter(int(30 * size) + 6, 1.3, 2.0, Color(0.58, 0.50, 0.45, 0.05), 0.0)
	g.one_shot = true
	g.explosiveness = 0.95
	var pm := g.process_material as ParticleProcessMaterial
	pm.direction = Vector3.UP
	pm.spread = 90.0
	pm.flatness = 0.7
	pm.initial_velocity_min = 2.0 * size
	pm.initial_velocity_max = 13.0 * size
	pm.damping_min = 5.0
	pm.damping_max = 8.0
	pm.gravity = Vector3(0, 0.5, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	var c := Gradient.new()
	c.set_color(0, Color(1, 1, 1, 1))
	c.set_color(1, Color(1, 1, 1, 0))
	var ct := GradientTexture1D.new()
	ct.gradient = c
	pm.color_ramp = ct
	_go(g, at)


## Draws every effect once behind the loading fade, so shaders are compiled
## before the first boost rather than during it.
func prewarm(at: Vector3) -> void:
	ring(at, Vector3.UP, 2.0, 0.3, Color.WHITE, 0.1)
	burst(at, Vector3.UP, 0.4, Color.WHITE)
	dust(at, 0.3)
	_spray.global_position = at
	_spray.restart()
	_spray.emitting = false
	_trail_strength = 1.0
	for i in 2:
		for k in 4:
			_history[i].append(at + Vector3(i, 0, k * 0.5))


## Removes whatever `prewarm` left behind, so none of it is seen in flight.
func settle() -> void:
	_trail_strength = 0.0
	_history[0].clear()
	_history[1].clear()
	_trail_mesh.clear_surfaces()
	for c in get_children():
		if c != _sparks and c != _spray and (c is GPUParticles3D or (c is MeshInstance3D and (c as MeshInstance3D).mesh is TorusMesh)):
			c.queue_free()


func _go(g: GPUParticles3D, at: Vector3) -> void:
	g.top_level = true
	g.global_position = at
	g.emitting = true
	g.finished.connect(g.queue_free)
