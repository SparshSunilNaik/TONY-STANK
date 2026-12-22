class_name SuitVisual
extends Node3D
## Assembles a suit and animates it procedurally. Poses are joint rotations in
## degrees for the right side; the left side mirrors them. Each frame a target
## pose is mixed from the flight state and every joint eases toward it.

const POSES := {
	"idle": {"spine": Vector3(0, 0, 0), "chest": Vector3(2, 0, 0), "head": Vector3(0, 0, 0), "arm": Vector3(-3, 0, 11), "elbow": Vector3(14, 0, 0),
		"hand": Vector3(4, -62, 0), "thigh": Vector3(2, -8, 5), "knee": Vector3(-4, 0, 0), "foot": Vector3(2, 0, -5), "wing": Vector3(0, 0, 6)},
	"crouch": {"hips": Vector3(-14, 0, 0), "spine": Vector3(-14, 0, 0), "chest": Vector3(-10, 0, 0), "head": Vector3(26, 0, 0), "arm": Vector3(-30, 0, 22), "elbow": Vector3(22, 0, 0),
		"hand": Vector3(50, 0, 0), "thigh": Vector3(62, -10, 8), "knee": Vector3(-82, 0, 0), "foot": Vector3(32, 0, -4), "wing": Vector3(0, 0, 30)},
	"hover": {"spine": Vector3(-3, 0, 0), "chest": Vector3(-3, 0, 0), "head": Vector3(6, 0, 0), "arm": Vector3(-10, 0, 30), "elbow": Vector3(24, 0, 0),
		"hand": Vector3(58, 0, -18), "thigh": Vector3(10, -6, 7), "knee": Vector3(-22, 0, 0), "foot": Vector3(6, 0, -4), "wing": Vector3(10, 0, 42)},
	"rise": {"spine": Vector3(2, 0, 0), "chest": Vector3(5, 0, 0), "head": Vector3(12, 0, 0), "arm": Vector3(-14, 0, 17), "elbow": Vector3(8, 0, 0),
		"hand": Vector3(66, 0, -6), "thigh": Vector3(2, -3, 3), "knee": Vector3(-7, 0, 0), "foot": Vector3(-6, 0, 0), "wing": Vector3(8, 0, 34)},
	"cruise": {"spine": Vector3(5, 0, 0), "chest": Vector3(9, 0, 0), "head": Vector3(52, 0, 0), "arm": Vector3(-16, 0, 24), "elbow": Vector3(12, 0, 0),
		"hand": Vector3(16, 0, 0), "thigh": Vector3(-5, -4, 5), "knee": Vector3(-9, 0, 0), "foot": Vector3(-10, 0, 0), "wing": Vector3(6, 0, 62)},
	"boost": {"spine": Vector3(4, 0, 0), "chest": Vector3(6, 0, 0), "head": Vector3(58, 0, 0), "arm": Vector3(-9, 0, 9), "elbow": Vector3(4, 0, 0),
		"hand": Vector3(5, 0, 0), "thigh": Vector3(-4, 0, 1), "knee": Vector3(-3, 0, 0), "foot": Vector3(-8, 0, 0), "wing": Vector3(16, 0, 34)},
	"brake": {"spine": Vector3(8, 0, 0), "chest": Vector3(10, 0, 0), "head": Vector3(-8, 0, 0), "arm": Vector3(52, 0, 34), "elbow": Vector3(16, 0, 0),
		"hand": Vector3(78, 0, 0), "thigh": Vector3(46, -8, 11), "knee": Vector3(-34, 0, 0), "foot": Vector3(18, 0, 0), "wing": Vector3(-8, 0, 96)},
	"approach": {"spine": Vector3(-4, 0, 0), "chest": Vector3(-2, 0, 0), "head": Vector3(-14, 0, 0), "arm": Vector3(-4, 0, 44), "elbow": Vector3(26, 0, 0),
		"hand": Vector3(64, 0, -24), "thigh": Vector3(26, -8, 9), "knee": Vector3(-44, 0, 0), "foot": Vector3(14, 0, -4), "wing": Vector3(0, 0, 80)},
	"tumble": {"spine": Vector3(-16, 8, 0), "chest": Vector3(-10, 10, 0), "head": Vector3(-12, 0, 8), "arm": Vector3(36, 0, 58), "elbow": Vector3(52, 0, 0),
		"hand": Vector3(10, 0, 0), "thigh": Vector3(34, 0, 14), "knee": Vector3(-56, 0, 0), "foot": Vector3(-20, 0, 0), "wing": Vector3(0, 0, 20)},
}
## Hard touchdown: asymmetric, so both sides are spelled out.
const HERO := {"hips": Vector3(-20, 0, 0), "spine": Vector3(-20, -8, 0), "chest": Vector3(-16, -10, 0), "head": Vector3(38, 8, 0),
	"arm_r": Vector3(38, 0, 6), "elbow_r": Vector3(12, 0, 0), "hand_r": Vector3(62, 0, 0), "arm_l": Vector3(-46, 0, -58), "elbow_l": Vector3(18, 0, 0),
	"hand_l": Vector3(14, 0, 0), "thigh_r": Vector3(34, -6, 10), "knee_r": Vector3(-124, 0, 0), "foot_r": Vector3(-34, 0, 0),
	"thigh_l": Vector3(98, 10, -16), "knee_l": Vector3(-92, 0, 0), "foot_l": Vector3(14, 0, 0), "wing_r": Vector3(0, 0, 88), "wing_l": Vector3(0, 0, -88)}

const LAYER_BODY := 4     # suits have their own layers so the camera can fill-light them
const LAYER_HIDDEN_FP := 2  # head and torso, culled by the helmet camera

var suit_id := ""
var joints := {}
var energy_color := Color.ORANGE
var material: ShaderMaterial
var body: Node3D
var player: Player
var flames := {}            # name -> {node, mat, level}
var effects := 1.0

var walk_phase := 0.0
var hero_time := 0.0
var bank := 0.0
var prone := 0.0
var heading := 0.0
var aim_weight := {"r": 0.0, "l": 0.0}
var aim_hold := {"r": 0.0, "l": 0.0}
var aim_dir := Vector3.FORWARD
var recoil := {"r": 0.0, "l": 0.0}
var charge_glow := 0.0
var thrust := 0.0
var display_pose := ""       # menu and previews: hold a named pose

var _pose := {}
var _time := 0.0
var _core_light: OmniLight3D
var _boot_light: OmniLight3D
var _hand_lights := {}
var _lean: LeanSuit
static var _cache := {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if suit_id == "":
		equip("kestrel")
	if player:
		heading = player.look_yaw
		player.respawned.connect(func() -> void: heading = player.look_yaw)


func equip(id: String) -> void:
	if id == suit_id:
		return
	suit_id = id
	if body:
		body.queue_free()
	joints.clear()
	flames.clear()
	_pose.clear()
	_hand_lights.clear()
	if not _cache.has(id):
		_cache[id] = SuitBuilder.build(id)
	var meshes: Dictionary = _cache[id]
	var d := SuitBuilder.design(id)
	energy_color = d.energy
	material = ShaderMaterial.new()
	material.shader = Lean.shader(preload("res://shaders/armor.gdshader"))
	body = Node3D.new()
	add_child(body)
	body.scale = Vector3.ONE * (d.scale as float)
	for j: String in SuitBuilder.JOINTS:
		if j == "wing" and d.wing == 0.0:
			continue
		var spec: Array = SuitBuilder.JOINTS[j]
		for side: String in (["_r", "_l"] if j in SuitBuilder.SIDED else [""]):
			var n := Node3D.new()
			n.name = j + side
			var off: Vector3 = spec[1]
			if j == "arm" or j == "wing":
				off.x *= lerpf(1.0, d.bulk, 1.0) + maxf(d.limb - 1.0, 0.0) * 0.5
				off.z *= d.bulk
			if j == "thigh":
				off.x *= lerpf(1.0, d.limb, 0.7)
			if side == "_l":
				off.x = -off.x
			n.position = off
			var parent: Node3D = body
			if spec[0] != "":
				parent = joints[spec[0] + (side if spec[0] in SuitBuilder.SIDED else "")]
			parent.add_child(n)
			joints[j + side] = n
			if Lean.on:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = meshes[j + side]
			mi.material_override = material
			mi.layers = LAYER_HIDDEN_FP if is_torso(j) else LAYER_BODY
			n.add_child(mi)
	if Lean.on:
		_lean = LeanSuit.new()
		body.add_child(_lean)
		_lean.setup(id, meshes, joints, body)
		_lean.use_material(material)
	_add_flames(d)
	_core_light = _light(joints["chest"], Vector3(0, 0.15, -0.42 * d.bulk), 1.6)
	_boot_light = _light(body, Vector3(0, -0.35, 0), 9.0)
	for s: String in ["r", "l"]:
		_hand_lights[s] = _light(joints["hand_" + s], Vector3(0, -0.06, 0.25), 11.0)


static func is_torso(joint: String) -> bool:
	return joint.trim_suffix("_r").trim_suffix("_l") in ["head", "chest", "spine", "hips", "wing"]


func _light(parent: Node3D, pos: Vector3, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = energy_color
	l.omni_range = reach
	l.light_energy = 0.0
	l.light_specular = 0.4
	parent.add_child(l)
	return l


func _add_flames(d: Dictionary) -> void:
	var k: float = d.limb
	for s: String in ["r", "l"]:
		var sx := 1.0 if s == "r" else -1.0
		_flame("boot_" + s, joints["foot_" + s], Vector3(0, -0.088, -0.03), Vector3.DOWN, 0.036 * k, 1.0)
		_flame("palm_" + s, joints["hand_" + s], Vector3(0, -0.055, 0.03) * lerpf(1.0, k, 0.6), Vector3.BACK, 0.024 * k, 0.34)
		_flame("calf_" + s, joints["knee_" + s], Vector3(0, -0.255, 0.12 * k), Vector3(0, -1, 0.25), 0.026 * k, 0.55)
		var heavy: bool = d.id == "bastion" if d.has("id") else k > 1.2
		_flame("back_" + s, joints["chest"], Vector3((0.115 if heavy else 0.074) * sx * d.bulk, -0.03, 0.15 * d.bulk + 0.055),
			Vector3(0.1 * sx, -1, 0.35), 0.048 if heavy else 0.025, 0.85 if heavy else 0.6)


func _flame(id: String, parent: Node3D, pos: Vector3, dir: Vector3, radius: float, length: float) -> void:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius * 0.35
	m.height = length
	m.radial_segments = 8 if Lean.on else 14
	m.rings = 3 if Lean.on else 6
	m.cap_top = false
	m.cap_bottom = false
	var mat := ShaderMaterial.new()
	mat.shader = Lean.shader(preload("res://shaders/flame.gdshader"))
	mat.set_shader_parameter("tint", energy_color)
	mat.set_shader_parameter("seed", randf())
	var holder := Node3D.new()
	holder.position = pos
	holder.quaternion = Quaternion(Vector3.DOWN, dir.normalized())
	parent.add_child(holder)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position.y = -length * 0.5
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
	holder.visible = false
	flames[id] = {"node": holder, "mat": mat, "level": 0.0}


## World position of the palm emitter used for shooting.
func palm(side: String) -> Vector3:
	return (joints["hand_" + side] as Node3D).global_transform * Vector3(0, -0.055, 0.05)


func trail_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for s: String in ["r", "l"]:
		out.append((joints["foot_" + s] as Node3D).global_transform * Vector3(0, -0.1, -0.03))
	return out


func fire(side: String, strength := 1.0) -> void:
	recoil[side] = minf(recoil[side] + 0.6 * strength, 1.4)
	aim_hold[side] = 0.9
	aim_weight[side] = maxf(aim_weight[side], 0.75)


func _process(dt: float) -> void:
	_time += dt
	if player:
		_animate_player(dt)
	elif display_pose != "":
		_blend_to(_sided(POSES[display_pose]), 5.0, dt)
		_breathe(1.0)
	_update_lights(dt)
	if _lean:
		_lean.follow()


# --- Animation -------------------------------------------------------------

func _animate_player(dt: float) -> void:
	var s := player.state
	var v := player.velocity
	var spd := v.length()
	var grounded := s == Player.State.GROUNDED
	var look := Basis(Vector3.UP, player.look_yaw)
	var local_v := look.inverse() * v
	hero_time = maxf(hero_time - dt, 0.0)

	# Which way the body points: the camera when slow, the velocity when fast.
	var flat := Vector2(v.x, v.z)
	var want_heading := player.look_yaw
	if grounded:
		if flat.length() > 0.8 and maxf(aim_weight.r, aim_weight.l) < 0.4:
			want_heading = atan2(-v.x, -v.z)
		elif maxf(aim_weight.r, aim_weight.l) < 0.1:
			want_heading = heading
	elif flat.length() > 12.0 and local_v.z < -6.0:
		want_heading = lerp_angle(player.look_yaw, atan2(-v.x, -v.z), smoothstep(12.0, 30.0, flat.length()))
	heading = lerp_angle(heading, want_heading, 1.0 - exp(-10.0 * dt))

	# How far the body lies down into the airflow.
	var fwd_speed := maxf(-local_v.z, 0.0) + absf(v.y) * 0.8 * (1.0 if player.forward_amount > 0.3 else 0.0)
	var want_prone := 0.0
	if s == Player.State.CRUISE or s == Player.State.BOOST or s == Player.State.HOVER:
		want_prone = smoothstep(9.0, 40.0, fwd_speed)
		if player.forward_amount < 0.1:
			want_prone *= 0.55
	prone = lerpf(prone, want_prone, 1.0 - exp(-(4.5 if want_prone > prone else 6.5) * dt))

	var elev := asin(clampf(v.y / maxf(spd, 0.01), -1.0, 1.0)) if spd > 6.0 else 0.0
	var pitch := -(PI * 0.5 - 0.24 - elev) * prone
	if not grounded:
		# Small leans while manoeuvring upright.
		pitch += clampf(local_v.z * 0.011, -0.3, 0.3) * (1.0 - prone)
	if s == Player.State.BRAKE:
		pitch += 0.42 * smoothstep(4.0, 40.0, spd)
	if s == Player.State.RECOVER:
		pitch += sin(player.state_time * 7.0) * 0.55 * (1.0 - clampf(player.state_time / 0.75, 0.0, 1.0))

	# Bank into turns using real lateral acceleration.
	var side_dir := Vector3(-v.z, 0, v.x).normalized()
	var lateral := player.accel_smoothed.dot(side_dir) if spd > 14.0 else 0.0
	var want_bank := clampf(lateral * 0.0125, -1.15, 1.15) * clampf(prone * 1.4, 0.0, 1.0)
	want_bank += clampf(local_v.x * 0.020, -0.42, 0.42) * (1.0 - prone) * (0.0 if grounded else 1.0)
	bank = lerpf(bank, want_bank, 1.0 - exp(-5.5 * dt))

	var b := Basis(Vector3.UP, heading)
	var travel := v.normalized() if spd > 8.0 else -b.z
	b = b * Basis(Vector3.RIGHT, pitch)
	if absf(bank) > 0.001:
		var roll_axis := (-Basis(Vector3.UP, heading).z).lerp(travel, prone).normalized()
		b = Basis(roll_axis, bank) * b
	var pivot := Vector3(0, 1.0, 0)
	transform = Transform3D(b, pivot - b * pivot)

	# Pose mix.
	var target: Dictionary
	var rate := 9.0
	if grounded:
		if hero_time > 0.0:
			target = HERO
			rate = 22.0 if hero_time > 0.75 else 6.0
		else:
			target = _locomotion(flat.length(), dt)
			rate = 14.0
	else:
		match s:
			Player.State.TAKEOFF:
				target = _sided(POSES.crouch if player.state_time < Player.IGNITION * 0.8 else POSES.rise)
				rate = 13.0
			Player.State.BRAKE:
				target = _mix(_sided(POSES.hover), _sided(POSES.brake), smoothstep(3.0, 30.0, spd))
			Player.State.LANDING: target = _sided(POSES.approach)
			Player.State.RECOVER:
				target = _sided(POSES.tumble)
				rate = 14.0
			_:
				var base := _mix(_sided(POSES.hover), _sided(POSES.rise), clampf(v.y / 14.0, 0.0, 1.0))
				var fast := _mix(_sided(POSES.cruise), _sided(POSES.boost), smoothstep(62.0, 105.0, spd))
				target = _mix(base, fast, prone)
				# Limbs trail the turn slightly.
				for k: String in ["thigh_r", "thigh_l", "arm_r", "arm_l"]:
					target[k] = target[k] + Vector3(0, 0, -bank * 9.0)
	_blend_to(target, rate, dt)
	if grounded and hero_time <= 0.0 and flat.length() < 0.5:
		_breathe(1.0)
	elif not grounded and prone < 0.5:
		_breathe(2.2)
	var drop := 0.0
	if grounded and hero_time > 0.0:
		drop = -0.47 * smoothstep(0.0, 0.45, hero_time)
	elif s == Player.State.TAKEOFF:
		drop = -0.17 * sin(clampf(player.state_time / Player.IGNITION, 0.0, 1.0) * PI)
	body.position.y = lerpf(body.position.y, drop, 1.0 - exp(-24.0 * dt))
	_apply_aim(dt)
	_drive_flames(dt)


func start_hero_landing() -> void:
	hero_time = 1.15


func _locomotion(spd: float, dt: float) -> Dictionary:
	var out := _sided(POSES.idle)
	if spd < 0.4:
		walk_phase = 0.0
		return out
	var run := smoothstep(5.5, 11.0, spd)
	walk_phase += dt * lerpf(1.55, 0.98, run) * spd * lerpf(1.0, 0.92, run)
	var amp := lerpf(27.0, 52.0, run)
	for s: String in ["r", "l"]:
		var k := 1.0 if s == "r" else -1.0
		var ph := walk_phase + (0.0 if s == "r" else PI)
		var sw := sin(ph)
		out["thigh_" + s] = Vector3(sw * amp + run * 14.0, 0, 3.0 * k)
		out["knee_" + s] = Vector3(-(8.0 + maxf(cos(ph), 0.0) * lerpf(46.0, 92.0, run)), 0, 0)
		out["foot_" + s] = Vector3(-sw * 12.0 + 4.0, 0, 0)
		out["arm_" + s] = Vector3(-sw * amp * 0.8, 0, 9.0 * k)
		out["elbow_" + s] = Vector3(lerpf(20.0, 82.0, run), 0, 0)
	out["spine"] = Vector3(-run * 9.0 - 2.0, sin(walk_phase) * 7.0, 0)
	out["chest"] = Vector3(-run * 7.0, -sin(walk_phase) * 9.0, 0)
	out["head"] = Vector3(run * 13.0, 0, 0)
	return out


func _breathe(amount: float) -> void:
	var s := sin(_time * 1.7) * amount
	(joints["chest"] as Node3D).rotation.x += deg_to_rad(s * 0.55)
	for k: String in ["arm_r", "arm_l"]:
		(joints[k] as Node3D).rotation.z += deg_to_rad(s * 0.8 * (1.0 if k == "arm_r" else -1.0))


static func _sided(p: Dictionary) -> Dictionary:
	var out := {}
	for j: String in p:
		if j in SuitBuilder.SIDED:
			var r: Vector3 = p[j]
			out[j + "_r"] = r
			out[j + "_l"] = Vector3(r.x, -r.y, -r.z)
		else:
			out[j] = p[j]
	if not out.has("hips"):
		out["hips"] = Vector3.ZERO
	return out


static func _mix(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	if t <= 0.001:
		return a
	var out := {}
	for j: String in a:
		out[j] = (a[j] as Vector3).lerp(b.get(j, a[j]), t)
	return out


func _blend_to(target: Dictionary, rate: float, dt: float) -> void:
	var w := 1.0 - exp(-rate * dt)
	for j: String in target:
		if not joints.has(j):
			continue
		var cur: Vector3 = _pose.get(j, target[j])
		cur = cur.lerp(target[j], w)
		_pose[j] = cur
		(joints[j] as Node3D).rotation_degrees = cur


## Points an arm down the aim line, whatever the body is doing.
func _apply_aim(dt: float) -> void:
	for s: String in ["r", "l"]:
		aim_hold[s] = maxf(aim_hold[s] - dt, 0.0)
		recoil[s] = lerpf(recoil[s], 0.0, 1.0 - exp(-11.0 * dt))
		var want := 1.0 if aim_hold[s] > 0.0 else 0.0
		aim_weight[s] = lerpf(aim_weight[s], want, 1.0 - exp(-(22.0 if want > 0.0 else 7.0) * dt))
		var w: float = aim_weight[s]
		if w < 0.01:
			continue
		var arm: Node3D = joints["arm_" + s]
		var elbow: Node3D = joints["elbow_" + s]
		var hand: Node3D = joints["hand_" + s]
		var parent := (arm.get_parent() as Node3D).global_transform.basis.orthonormalized()
		var down := -aim_dir
		var up := Vector3.UP if absf(aim_dir.y) < 0.95 else -global_transform.basis.z
		var back := -(up - down * up.dot(down)).normalized()   # fingers up: arm-local -Z is world up
		var gb := Basis(down.cross(back), down, back).orthonormalized()
		var kick := Basis(Vector3.RIGHT, deg_to_rad(recoil[s] * 16.0))
		var q := (parent.inverse() * gb * kick).orthonormalized().get_rotation_quaternion()
		arm.quaternion = arm.quaternion.slerp(q, w)
		elbow.quaternion = elbow.quaternion.slerp(Quaternion(Vector3.RIGHT, deg_to_rad(6.0 + recoil[s] * 26.0)), w)
		hand.quaternion = hand.quaternion.slerp(Quaternion(Vector3.RIGHT, deg_to_rad(80.0)), w)


# --- Thrusters and lights --------------------------------------------------

func _drive_flames(dt: float) -> void:
	var s := player.state
	var spd := player.speed()
	var boot := 0.0
	var palm_level := 0.0
	var pack := 0.0
	match s:
		Player.State.GROUNDED: pass
		Player.State.TAKEOFF:
			boot = 0.35 + 1.0 * clampf(player.state_time / 0.5, 0.0, 1.0)
			palm_level = boot * 0.8
			pack = 0.5
		Player.State.HOVER, Player.State.LANDING:
			boot = 0.50 + clampf(player.accel_smoothed.y * 0.02 + player.velocity.y * 0.018, -0.2, 0.7)
			palm_level = 0.55
			pack = 0.12
			if s == Player.State.LANDING:
				boot += 0.35
				palm_level += 0.25
		Player.State.CRUISE:
			boot = 0.75 + 0.25 * player.wish.length()
			palm_level = 0.30
			pack = 0.55
		Player.State.BOOST:
			boot = 1.5 + 0.9 * player.overdrive
			palm_level = 0.55
			pack = 1.2 + 0.6 * player.overdrive
		Player.State.BRAKE:
			boot = 0.9 + 0.5 * smoothstep(10.0, 80.0, spd)
			palm_level = 1.5
			pack = 0.0
		Player.State.RECOVER:
			boot = 0.4 * float(fmod(_time, 0.11) > 0.05)
	thrust = lerpf(thrust, boot, 1.0 - exp(-10.0 * dt))
	for f: String in flames:
		var want := boot
		if f.begins_with("palm"):
			want = palm_level * (1.0 - aim_weight[f.right(1)])
		elif f.begins_with("back"):
			want = pack
		elif f.begins_with("calf"):
			want = boot * 0.6 if prone > 0.3 else boot * 0.25
		_set_flame(f, want, 12.0, dt)


func set_flame_levels(boot: float, palm_level: float) -> void:
	for f: String in flames:
		_set_flame(f, boot if not f.begins_with("palm") else palm_level, 1000.0, 1.0)
	thrust = boot


func _set_flame(f: String, want: float, rate: float, dt: float) -> void:
	var fl: Dictionary = flames[f]
	fl.level = lerpf(fl.level, want, 1.0 - exp(-rate * dt))
	var node: Node3D = fl.node
	node.visible = fl.level > 0.02
	if node.visible:
		var fl_len: float = fl.level * (0.92 + 0.08 * sin(_time * 61.0 + node.get_instance_id() % 7))
		node.scale = Vector3(0.75 + fl.level * 0.35, maxf(fl_len, 0.02), 0.75 + fl.level * 0.35)
		(fl.mat as ShaderMaterial).set_shader_parameter("power", 0.5 + fl.level * 0.75)


func _update_lights(dt: float) -> void:
	if material == null:
		return
	material.set_shader_parameter("glow", 1.0 + 0.10 * sin(_time * 2.3) + charge_glow * 1.2 + thrust * 0.25)
	_core_light.light_energy = 0.22 + charge_glow * 0.8
	_boot_light.light_energy = lerpf(_boot_light.light_energy, thrust * 1.6 * effects, 1.0 - exp(-12.0 * dt))
	_boot_light.visible = _boot_light.light_energy > 0.03
	for s: String in _hand_lights:
		var l: OmniLight3D = _hand_lights[s]
		l.light_energy = recoil[s] * 5.0 * effects + (charge_glow * 3.0 if s == "r" else 0.0)
		l.visible = l.light_energy > 0.05


func set_fade(v: float) -> void:
	material.set_shader_parameter("fade", v)
