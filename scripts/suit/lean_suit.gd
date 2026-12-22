class_name LeanSuit
extends Skeleton3D
## Draws a suit for software rendering in three calls instead of about forty.
## The plate groups are baked into skinned meshes, one bone per joint, and the
## bones copy the joint nodes that SuitVisual already animates.

static var _baked := {}

var _nodes: Array[Node3D] = []
var _root: Node3D


func setup(id: String, meshes: Dictionary, joints: Dictionary, root: Node3D) -> void:
	_root = root
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var skin := Skin.new()
	for j: String in joints:
		skin.add_bind(add_bone(j), Transform3D.IDENTITY)
		_nodes.append(joints[j])
	if not _baked.has(id):
		var torso := []
		var limbs := []
		var blobs := []
		var ball := SphereMesh.new()   # plain ellipsoids inside the plates cast the shadow
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 8
		ball.rings = 3
		for i in _nodes.size():
			var m: Mesh = meshes[joints.keys()[i]]
			(torso if SuitVisual.is_torso(joints.keys()[i]) else limbs).append([m, i, Transform3D.IDENTITY])
			var box := m.get_aabb()
			blobs.append([ball, i, Transform3D(Basis.from_scale(box.size * 0.86), box.get_center())])
		_baked[id] = [_bake(torso), _bake(limbs), _bake(blobs)]
	for i in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = _baked[id][i]
		mi.skin = skin
		mi.layers = [SuitVisual.LAYER_HIDDEN_FP, SuitVisual.LAYER_BODY, SuitVisual.LAYER_BODY][i]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if i == 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-2, -1.5, -2), Vector3(4, 5, 4))
		add_child(mi)
		mi.skeleton = NodePath("..")


func use_material(m: Material) -> void:
	for c in get_children():
		(c as MeshInstance3D).material_override = m


## Call once the joints are posed.
func follow() -> void:
	var inv := _root.global_transform.affine_inverse()
	for i in _nodes.size():
		set_bone_pose(i, inv * _nodes[i].global_transform)


static func _bake(parts: Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var ix := PackedInt32Array()
	for p: Array in parts:
		var a := (p[0] as Mesh).surface_get_arrays(0)
		var x: Transform3D = p[2]
		var at := v.size()
		var count := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		v.append_array(x * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		n.append_array(a[Mesh.ARRAY_NORMAL])
		for k in count:
			c.append((a[Mesh.ARRAY_COLOR] as PackedColorArray)[k] if a[Mesh.ARRAY_COLOR] != null else Color.WHITE)
			uv.append((a[Mesh.ARRAY_TEX_UV] as PackedVector2Array)[k] if a[Mesh.ARRAY_TEX_UV] != null else Vector2.ZERO)
			uv2.append((a[Mesh.ARRAY_TEX_UV2] as PackedVector2Array)[k] if a[Mesh.ARRAY_TEX_UV2] != null else Vector2.ZERO)
			bones.append_array([p[1], 0, 0, 0])
			weights.append_array([1.0, 0.0, 0.0, 0.0])
		# Wind every face to match its normals so back faces can be skipped.
		var src: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, src.size(), 3):
			var q := [at + src[t], at + src[t + 1], at + src[t + 2]]
			var face := (v[q[2]] - v[q[0]]).cross(v[q[1]] - v[q[0]])
			if face.dot(n[q[0]] + n[q[1]] + n[q[2]]) < 0.0:
				q = [q[0], q[2], q[1]]
			ix.append_array(q)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	arr[Mesh.ARRAY_INDEX] = ix
	# Lighter versions for wingmen and perched suits; Godot picks by size on screen.
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(60.0, 25.0, [])
	return im.get_mesh()
