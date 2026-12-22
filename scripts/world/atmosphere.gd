class_name Atmosphere
extends Node3D
## Sky, sun, fog and weather presets, plus the quality-dependent parts of the
## environment.

const PRESETS := {
	"golden": {"title": "Golden hour", "sun": Vector2(11.0, 238.0), "sun_color": Color(1.0, 0.66, 0.36), "energy": 3.6, "zenith": Color(0.08, 0.27, 0.60), "horizon": Color(0.96, 0.72, 0.50),
		"haze": Color(0.88, 0.62, 0.46), "lit": Color(1.0, 0.70, 0.48), "dark": Color(0.40, 0.32, 0.40), "cover": 0.50, "stars": 0.0, "night": 0.22, "fog": Color(0.72, 0.62, 0.60), "density": 0.00011, "ambient": 0.72, "wet": 0.0, "rain": 0.0, "exposure": 1.0},
	"sunrise": {"title": "Sunrise", "sun": Vector2(8.0, 78.0), "sun_color": Color(1.0, 0.70, 0.52), "energy": 2.0, "zenith": Color(0.24, 0.36, 0.60), "horizon": Color(0.98, 0.70, 0.62),
		"haze": Color(0.86, 0.64, 0.64), "lit": Color(1.0, 0.78, 0.70), "dark": Color(0.48, 0.42, 0.54), "cover": 0.42, "stars": 0.05, "night": 0.25, "fog": Color(0.86, 0.68, 0.66), "density": 0.00042, "ambient": 1.0, "wet": 0.0, "rain": 0.0, "exposure": 1.0},
	"day": {"title": "Clear day", "sun": Vector2(48.0, 215.0), "sun_color": Color(1.0, 0.95, 0.86), "energy": 2.7, "zenith": Color(0.14, 0.34, 0.68), "horizon": Color(0.66, 0.79, 0.90),
		"haze": Color(0.70, 0.79, 0.86), "lit": Color(1.0, 1.0, 1.0), "dark": Color(0.62, 0.68, 0.76), "cover": 0.42, "stars": 0.0, "night": 0.0, "fog": Color(0.68, 0.78, 0.87), "density": 0.00016, "ambient": 1.0, "wet": 0.0, "rain": 0.0, "exposure": 0.92},
	"blue": {"title": "Blue hour", "sun": Vector2(5.0, 246.0), "sun_color": Color(0.62, 0.60, 0.88), "energy": 0.55, "zenith": Color(0.045, 0.085, 0.25), "horizon": Color(0.42, 0.36, 0.52),
		"haze": Color(0.30, 0.30, 0.48), "lit": Color(0.55, 0.44, 0.56), "dark": Color(0.13, 0.15, 0.28), "cover": 0.45, "stars": 0.35, "night": 0.78, "fog": Color(0.22, 0.25, 0.42), "density": 0.00034, "ambient": 1.0, "wet": 0.0, "rain": 0.0, "exposure": 1.25},
	"midnight": {"title": "Midnight", "sun": Vector2(42.0, 160.0), "sun_color": Color(0.52, 0.64, 0.96), "energy": 0.30, "zenith": Color(0.008, 0.013, 0.035), "horizon": Color(0.060, 0.062, 0.105),
		"haze": Color(0.080, 0.070, 0.095), "lit": Color(0.10, 0.11, 0.16), "dark": Color(0.028, 0.032, 0.055), "cover": 0.40, "stars": 1.0, "night": 1.0, "fog": Color(0.050, 0.052, 0.085), "density": 0.00026, "ambient": 1.5, "wet": 0.0, "rain": 0.0, "exposure": 1.35},
	"rain": {"title": "Rain", "sun": Vector2(38.0, 225.0), "sun_color": Color(0.70, 0.76, 0.84), "energy": 0.55, "zenith": Color(0.22, 0.26, 0.32), "horizon": Color(0.42, 0.46, 0.50),
		"haze": Color(0.40, 0.44, 0.48), "lit": Color(0.50, 0.54, 0.59), "dark": Color(0.22, 0.25, 0.30), "cover": 0.86, "stars": 0.0, "night": 0.62, "fog": Color(0.36, 0.40, 0.45), "density": 0.00095, "ambient": 1.0, "wet": 1.0, "rain": 0.7, "exposure": 1.1},
	"storm": {"title": "Thunderstorm", "sun": Vector2(40.0, 225.0), "sun_color": Color(0.46, 0.54, 0.70), "energy": 0.26, "zenith": Color(0.065, 0.080, 0.115), "horizon": Color(0.17, 0.20, 0.25),
		"haze": Color(0.16, 0.185, 0.23), "lit": Color(0.24, 0.28, 0.34), "dark": Color(0.065, 0.075, 0.105), "cover": 0.95, "stars": 0.0, "night": 0.92, "fog": Color(0.14, 0.165, 0.21), "density": 0.00105, "ambient": 1.25, "wet": 1.0, "rain": 1.0, "exposure": 1.25},
	"fog": {"title": "Sea fog", "sun": Vector2(22.0, 235.0), "sun_color": Color(0.95, 0.86, 0.76), "energy": 0.75, "zenith": Color(0.46, 0.52, 0.60), "horizon": Color(0.74, 0.74, 0.75),
		"haze": Color(0.72, 0.72, 0.74), "lit": Color(0.86, 0.85, 0.85), "dark": Color(0.60, 0.62, 0.66), "cover": 0.6, "stars": 0.0, "night": 0.45, "fog": Color(0.70, 0.71, 0.74), "density": 0.0011, "ambient": 1.0, "wet": 0.35, "rain": 0.0, "exposure": 1.0},
}
const ORDER := ["golden", "sunrise", "day", "blue", "midnight", "rain", "storm", "fog"]

signal thunder(delay: float)

var env := Environment.new()
var sun := DirectionalLight3D.new()
var sky_mat := ShaderMaterial.new()
var current := ""
var follow: Node3D
var _rain: GPUParticles3D
var _flash := 0.0
var _next_flash := 6.0
var _flash_mat_dirty := false


func _ready() -> void:
	sky_mat.shader = Lean.shader(preload("res://shaders/sky.gdshader"))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	if Lean.on:   # stands in for the warm bounce light Forward+ finds between towers
		env.ambient_light_sky_contribution = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.35
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.shadow_enabled = true
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.6
	sun.light_angular_distance = 0.6
	add_child(sun)
	_make_rain()
	apply_quality()
	Settings.changed.connect(apply_quality)


func apply_quality() -> void:
	var q := int(Settings.get_value("shadow_quality"))
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][q], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][q])
	sun.directional_shadow_mode = [DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][q]
	sun.directional_shadow_max_distance = [320.0, 650.0, 950.0][q]
	if Lean.on:   # every split draws its casters again
		sun.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS][q]
		sun.directional_shadow_max_distance = [220.0, 320.0, 480.0][q]
	sun.directional_shadow_split_1 = 0.022
	sun.directional_shadow_split_2 = 0.10
	sun.directional_shadow_split_3 = 0.36
	var level := int(Settings.get_value("quality"))
	env.ssao_enabled = level >= 2
	env.glow_enabled = not Lean.on or level >= 2   # bloom costs about 5 ms on the CPU
	env.ssao_radius = 2.2
	env.ssao_intensity = 1.6
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 150.0, 400.0)
	_rain.amount_ratio = clampf(float(Settings.get_value("effects_density")), 0.2, 1.0)


func apply(id: String, instant := false) -> void:
	if not PRESETS.has(id):
		id = "golden"
	var to: Dictionary = PRESETS[id]
	var from: Dictionary = PRESETS.get(current, to)
	current = id
	if instant:
		_set_mix(to, to, 1.0)
	else:
		var tw := create_tween()
		tw.tween_method(func(k: float) -> void: _set_mix(from, to, k), 0.0, 1.0, 1.6)
	_rain.emitting = to.rain > 0.0
	_rain.visible = to.rain > 0.0
	_next_flash = 3.0


func _set_mix(a: Dictionary, b: Dictionary, k: float) -> void:
	var m := func(key: String) -> Variant: return lerp(a[key], b[key], k)
	var ang: Vector2 = Vector2(lerpf(a.sun.x, b.sun.x, k), rad_to_deg(lerp_angle(deg_to_rad(a.sun.y), deg_to_rad(b.sun.y), k)))
	sun.rotation_degrees = Vector3(-ang.x, ang.y, 0)
	sun.light_color = m.call("sun_color")
	sun.light_energy = m.call("energy")
	var glow_amt := clampf(sun.light_energy * 0.45, 0.02, 1.0) * (1.0 - 0.9 * float(m.call("rain")))
	for p: Array in [["zenith", "zenith"], ["horizon", "horizon"], ["haze", "haze"], ["cloud_lit", "lit"], ["cloud_dark", "dark"], ["cloud_cover", "cover"], ["stars", "stars"]]:
		sky_mat.set_shader_parameter(p[0], m.call(p[1]))
	sky_mat.set_shader_parameter("sun_tint", sun.light_color)
	sky_mat.set_shader_parameter("sun_glow", glow_amt)
	env.fog_light_color = m.call("fog")
	env.ambient_light_color = m.call("haze")
	sky_mat.set_shader_parameter("ground", m.call("fog"))
	env.fog_density = m.call("density")
	env.fog_sun_scatter = 0.18 * glow_amt
	env.ambient_light_energy = m.call("ambient")
	env.tonemap_exposure = m.call("exposure")
	RenderingServer.global_shader_parameter_set("city_night", m.call("night"))
	RenderingServer.global_shader_parameter_set("city_wet", m.call("wet"))
	var clouds := get_parent().find_child("Clouds", true, false) as GeometryInstance3D
	if clouds:
		var cm := clouds.material_override as ShaderMaterial
		cm.set_shader_parameter("lit", (m.call("lit") as Color).lerp(m.call("sun_color"), 0.25))
		cm.set_shader_parameter("dark", m.call("dark"))
		cm.set_shader_parameter("opacity", 0.42 + 0.35 * float(m.call("rain")))


func _make_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.amount = 5200
	_rain.lifetime = 0.8
	_rain.visibility_aabb = AABB(Vector3(-50, -50, -50), Vector3(100, 100, 100))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(20, 11, 20)
	pm.direction = Vector3(0.1, -1, 0.05)
	pm.spread = 2.0
	pm.initial_velocity_min = 34.0
	pm.initial_velocity_max = 42.0
	pm.particle_flag_align_y = true
	_rain.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.011, 0.7)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.78, 0.86, 0.95, 0.34)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 1.5
	m.distance_fade_max_distance = 6.0
	q.material = m
	_rain.draw_pass_1 = q
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.emitting = false
	_rain.visible = false
	add_child(_rain)


func _process(dt: float) -> void:
	if _rain.visible and follow:
		var v := Vector3.ZERO
		if follow is Player:
			v = (follow as Player).velocity
		_rain.global_position = follow.global_position + Vector3(0, 9, 0) + v * 0.42
	if current == "storm":
		_next_flash -= dt
		if _next_flash <= 0.0:
			_next_flash = randf_range(7.0, 16.0)
			_flash = 1.0
			thunder.emit(randf_range(0.4, 2.2))
	if _flash > 0.0:
		# One soft swell, no strobing.
		_flash = maxf(_flash - dt * 1.9, 0.0)
		var f := _flash * _flash * 0.8 * float(Settings.get_value("motion_effects"))
		env.ambient_light_energy = PRESETS[current].ambient + f * 2.2
		_flash_mat_dirty = true
	elif _flash_mat_dirty:
		_flash_mat_dirty = false
		env.ambient_light_energy = PRESETS[current].ambient
