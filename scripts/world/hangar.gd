class_name Hangar
extends Node3D
## The Rookery: the home hangar shown behind the main menu. Four perches, one
## under the lights, and an open door onto the dusk.

var suits := {}
var camera := Camera3D.new()
var focus_suit := "kestrel"
var close_up := false
var _t := 0.0
var _table: Node3D
var _look := Vector3(0, 1.2, 0)


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = Lean.shader(preload("res://shaders/sky.gdshader"))
	var p: Dictionary = Atmosphere.PRESETS.blue
	for k: Array in [["zenith", "zenith"], ["horizon", "horizon"], ["haze", "haze"], ["cloud_lit", "lit"], ["cloud_dark", "dark"], ["ground", "fog"]]:
		sm.set_shader_parameter(k[0], p[k[1]])
	sm.set_shader_parameter("sun_glow", 0.4)
	sm.set_shader_parameter("stars", 0.4)
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.20, 0.25, 0.42)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	env.glow_enabled = not Lean.on or int(Settings.get_value("quality")) >= 2
	env.glow_intensity = 0.7
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.10, 0.12, 0.22)
	env.fog_density = 0.012
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_room()
	var x := 0
	for id: String in SuitCatalog.ORDER:
		var s := SuitVisual.new()
		add_child(s)
		s.equip(id)
		s.display_pose = "idle"
		suits[id] = s
		x += 1
	camera.fov = 38
	camera.near = 0.05
	add_child(camera)
	camera.make_current()
	show_suit(Settings.get_value("suit"), true)


## Puts one suit on the stage and returns the others to their perches.
func show_suit(id: String, _instant := false) -> void:
	focus_suit = id if suits.has(id) else "kestrel"
	var i := 0
	for s: String in SuitCatalog.ORDER:
		var n: SuitVisual = suits[s]
		if s == focus_suit:
			n.position = Vector3(0, 0.30, 0)
			n.rotation.y = PI - 0.42
		else:
			n.position = Vector3([-4.6, 0.0, 4.6][i], 0.34, -6.1)
			n.rotation.y = PI + [-0.35, 0.0, 0.35][i]
			i += 1


func _room() -> void:
	var m := CityMesh.new()
	var wall := Color(0.13, 0.15, 0.19)
	var rib := Color(0.24, 0.26, 0.30)
	m.box(Vector3(0, -0.1, 0), Vector3(26, 0.2, 22), CityMesh.PLAIN, Color(0.10, 0.11, 0.135))
	m.box(Vector3(0, 7.2, 0), Vector3(26, 0.3, 22), CityMesh.PLAIN, wall * 0.6)
	m.box(Vector3(0, 3.5, -8.2), Vector3(26, 7.4, 0.4), CityMesh.PLAIN, wall)
	m.box(Vector3(-9.5, 3.5, -2), Vector3(0.4, 7.4, 13), CityMesh.PLAIN, wall)
	for i in 5:   # roof trusses
		m.box(Vector3(0, 6.7, -7 + i * 3.4), Vector3(26, 0.35, 0.3), CityMesh.METAL, rib)
		m.box(Vector3(-9.2, 3.5, -7 + i * 3.4), Vector3(0.3, 7.0, 0.35), CityMesh.METAL, rib)
	for i in 6:
		m.box(Vector3(-11 + i * 4.4, 3.5, -7.9), Vector3(0.35, 7.0, 0.3), CityMesh.METAL, rib)
	m.box(Vector3(9.4, 6.0, -2), Vector3(0.6, 0.5, 13), CityMesh.LIGHT, Color(1.0, 0.55, 0.26))
	# Stage.
	m.prism(CityMesh.ngon(0, 0, 1.9, 48), 0, 0.22, CityMesh.METAL, Color(0.20, 0.22, 0.26), 0.0, 0.95, 0.0, Color(0.09, 0.10, 0.12))
	m.prism(CityMesh.ngon(0, 0, 1.55, 48), 0.2, 0.27, CityMesh.LIGHT, Color(1.0, 0.55, 0.24), 0.0, 1.0, 0.0, Color(0.09, 0.10, 0.12))
	m.prism(CityMesh.ngon(0, 0, 1.48, 48), 0.2, 0.30, CityMesh.METAL, Color(0.20, 0.22, 0.26), 0.0, 1.0, 0.0, Color(0.10, 0.11, 0.13))
	for x: float in [-4.6, 0.0, 4.6]:   # perches
		m.box(Vector3(x, 0.16, -6.2), Vector3(2.2, 0.32, 2.2), CityMesh.METAL, Color(0.17, 0.19, 0.23))
		m.box(Vector3(x, 0.33, -5.2), Vector3(2.0, 0.05, 0.06), CityMesh.LIGHT, Color(0.4, 0.6, 1.0))
		for e: float in [-1.0, 1.0]:
			m.box(Vector3(x + e * 1.25, 1.9, -7.0), Vector3(0.22, 3.8, 0.5), CityMesh.METAL, rib)
			m.box(Vector3(x + e * 1.11, 1.9, -6.74), Vector3(0.04, 3.2, 0.05), CityMesh.LIGHT, Color(0.4, 0.6, 1.0))
		m.box(Vector3(x, 3.75, -7.0), Vector3(2.7, 0.25, 0.6), CityMesh.METAL, rib)
	for e: float in [-1.0, 1.0]:   # service arms over the stage
		m.beam(Vector3(e * 2.6, 6.8, -1.2), Vector3(e * 2.4, 4.2, -1.1), 0.22, rib)
		m.beam(Vector3(e * 2.4, 4.2, -1.1), Vector3(e * 1.35, 2.95, -0.7), 0.16, Color(0.62, 0.36, 0.20))
		m.box(Vector3(e * 2.4, 4.2, -1.1), Vector3(0.36, 0.36, 0.36), CityMesh.METAL, rib)
	# Benches, crates, and a test reactor column.
	m.box(Vector3(-7.6, 0.5, 0.8), Vector3(1.6, 1.0, 4.6), CityMesh.METAL, Color(0.22, 0.24, 0.28))
	m.box(Vector3(-7.6, 1.04, 0.8), Vector3(1.75, 0.08, 4.8), CityMesh.PLAIN, Color(0.07, 0.08, 0.09))
	for i in 5:
		m.box(Vector3(-7.7 + (i % 2) * 0.4, 1.2, -0.9 + i * 0.8), Vector3(0.35, 0.22 + 0.1 * (i % 3), 0.3), CityMesh.METAL, [Color(0.5, 0.3, 0.18), Color(0.12, 0.2, 0.42), Color(0.5, 0.5, 0.5)][i % 3])
	m.prism(CityMesh.ngon(-6.7, -5.4, 0.75, 20), 0, 0.8, CityMesh.METAL, rib, 0.0, 0.85, 0.0, rib, true, Vector2(-6.7, -5.4))
	m.prism(CityMesh.ngon(-6.7, -5.4, 0.34, 20), 0.8, 3.0, CityMesh.LIGHT, Color(1.0, 0.5, 0.2), 0.0)
	m.prism(CityMesh.ngon(-6.7, -5.4, 0.62, 20), 3.0, 3.7, CityMesh.METAL, rib, 0.0, 1.15, 0.0, rib, true, Vector2(-6.7, -5.4))
	for i in 3:
		m.box(Vector3(6.6 + (i % 2) * 0.9, 0.4 + (i / 2) * 0.8, -5.8 + (i % 2) * 0.5), Vector3(0.95, 0.8, 0.95), CityMesh.PLAIN, Color(0.20, 0.23, 0.30), 0.0, i * 0.2)
	# Launch strip out of the open side.
	for i in 6:
		for e: float in [-1.0, 1.0]:
			m.box(Vector3(3.4 + i * 1.25, 0.012, 2.4 + e * 1.4), Vector3(0.7, 0.02, 0.09), CityMesh.LIGHT, Color(1.0, 0.55, 0.24))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 70:   # the city through the door
		var a := rng.randf_range(-0.5, 0.75)
		var r := rng.randf_range(90, 320)
		var hh := rng.randf_range(20, 95)
		m.box(Vector3(cos(a) * r, hh * 0.5 - 60, -sin(a) * r), Vector3(16, hh, 16), [CityMesh.PUNCHED, CityMesh.CURTAIN, CityMesh.PIERS][i % 3], CityChunk.WALLS[i % 7], rng.randf() * 40.0)
	RenderingServer.global_shader_parameter_set("city_night", 0.8)
	RenderingServer.global_shader_parameter_set("city_wet", 0.25)
	var mi := MeshInstance3D.new()
	mi.mesh = m.to_mesh()
	var mat := ShaderMaterial.new()
	mat.shader = Lean.shader(preload("res://shaders/facade.gdshader"))
	mi.material_override = mat
	add_child(mi)

	_spot(Vector3(2.6, 6.0, 3.4), Vector3(0, 1.1, 0), Color(1.0, 0.86, 0.70), 15.0, 24)
	_spot(Vector3(-3.6, 5.4, -3.0), Vector3(0, 1.4, 0), Color(0.42, 0.60, 1.0), 19.0, 30)
	_spot(Vector3(-3.4, 2.6, 3.6), Vector3(0, 1.2, 0), Color(0.60, 0.70, 1.0), 3.0, 34)
	for x: float in [-4.6, 0.0, 4.6]:
		_spot(Vector3(x, 5.6, -3.9), Vector3(x, 1.2, -6.1), Color(0.75, 0.84, 1.0), 6.5, 26)
	var o := OmniLight3D.new()
	o.position = Vector3(-6.0, 2.0, -4.6)
	o.light_color = Color(1.0, 0.5, 0.2)
	o.light_energy = 2.4
	o.omni_range = 7.0
	add_child(o)
	_panel(Vector3(-6.62, 2.0, 0.8), Vector2(2.4, 1.3), 0, PI / 2)
	_panel(Vector3(-6.7, 1.95, 2.9), Vector2(1.2, 1.2), 1, PI / 2)
	_panel(Vector3(-2.7, 1.9, -1.7), Vector2(1.5, 1.0), 2, 0.55)
	_panel(Vector3(2.8, 2.1, -1.9), Vector2(1.1, 1.1), 1, -0.5)


func _spot(at: Vector3, target: Vector3, c: Color, energy: float, angle: float) -> void:
	var s := SpotLight3D.new()
	add_child(s)
	s.look_at_from_position(at, target)
	s.light_color = c
	s.light_energy = energy
	s.spot_angle = angle
	s.spot_range = 13.0
	# Every shadowed light draws the room again, so lean mode keeps the key light only.
	s.shadow_enabled = not Lean.on or energy == 15.0


func _panel(at: Vector3, size: Vector2, kind: int, yaw: float) -> void:
	var q := QuadMesh.new()
	q.size = size
	var mat := ShaderMaterial.new()
	mat.shader = Lean.shader(preload("res://shaders/holo.gdshader"))
	mat.set_shader_parameter("kind", kind)
	mat.set_shader_parameter("tint", Color(0.45, 0.68, 1.0) if kind == 2 else Color(1.0, 0.58, 0.28))
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.position = at
	mi.rotation.y = yaw
	add_child(mi)


func _process(dt: float) -> void:
	_t += dt
	var pos := Vector3(-0.35 + sin(_t * 0.11) * 0.35, 1.32 + sin(_t * 0.17) * 0.06, 5.1)
	var look := Vector3(-1.0, 1.28, 0)
	if close_up:
		var a := _t * 0.22
		pos = Vector3(sin(a) * 0.9, 1.35, 4.35)
		look = Vector3(-0.72, 1.17, 0)
		(suits[focus_suit] as SuitVisual).rotation.y += dt * 0.35
	camera.position = camera.position.lerp(pos, 1.0 - exp(-2.6 * dt)) if camera.position != Vector3.ZERO else pos
	_look = _look.lerp(look, 1.0 - exp(-2.6 * dt))
	camera.look_at(_look)
