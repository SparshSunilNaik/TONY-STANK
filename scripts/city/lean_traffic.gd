class_name LeanTraffic
extends RefCounted
## Traffic for software rendering. The cars, their timing and their paint are
## the same as everywhere else, but only those near the camera are submitted.
## A slice of the fleet is re-checked each frame, so the cost is flat.

const REACH := 300.0
const MAX_DRAWN := 220
const SLICE := 90
const STRIDE := 20   # floats per instance: transform, colour, custom data

var fleet := PackedFloat32Array()
var count := 0
var drawn := 0
var node: MultiMeshInstance3D
var _start := PackedVector2Array()
var _dir := PackedVector2Array()
var _next := PackedFloat32Array()
var _kept := 0
var _at := 0


func add(xf: Array[Transform3D], custom: PackedColorArray, paint: PackedColorArray) -> void:
	for i in xf.size():
		var b := xf[i].basis
		var o := xf[i].origin
		var c := paint[i]
		var u := custom[i]
		fleet.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z,
			c.r, c.g, c.b, c.a, u.r, u.g, u.b, u.a])
		_start.append(Vector2(o.x, o.z))
		_dir.append(Vector2(-b.z.x, -b.z.z))
		count += 1


func build(car: Mesh, mat: Material, parent: Node3D) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = car
	mm.instance_count = MAX_DRAWN
	mm.visible_instance_count = 0
	node = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-3000, -2, -3000), Vector3(6000, 10, 6000))
	parent.add_child(node)
	_next.resize(MAX_DRAWN * STRIDE)


## Where the vertex shader puts car `i` at `clock` seconds.
func position_of(i: int, clock: float) -> Vector2:
	var o := i * STRIDE + 16
	var t := clock / 20.0 + fleet[o + 2]
	var k := smoothstep(0.02, 0.47, fposmod(t, 1.0))
	return _start[i] + _dir[i] * fposmod(fleet[o + 3] + (floorf(t) + k) * fleet[o], fleet[o + 1])


func update(clock: float) -> void:
	var cam := node.get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.global_position
	var here := Vector2(at.x, at.z)
	var reach := REACH if at.y < REACH else 0.0
	for n in mini(SLICE, count - _at):
		var i := _at + n
		if _kept < MAX_DRAWN and position_of(i, clock).distance_squared_to(here) < reach * reach:
			for f in STRIDE:
				_next[_kept * STRIDE + f] = fleet[i * STRIDE + f]
			_kept += 1
	_at += SLICE
	if _at >= count:
		node.multimesh.buffer = _next
		node.multimesh.visible_instance_count = _kept
		drawn = _kept
		_kept = 0
		_at = 0
