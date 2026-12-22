extends "res://tests/harness.gd"
## The software-rendering path must change how things are drawn, never what is
## there: same buildings, same collisions, same silhouettes, same traffic.


func suite() -> void:
	var was := Lean.on
	check("software renderers are recognised", Lean.is_software("llvmpipe (LLVM 23.1.7, 256 bits)") and Lean.is_software("Microsoft Basic Render Driver")
		and not Lean.is_software("Apple M4") and not Lean.is_software("NVIDIA GeForce RTX 4050 Laptop GPU") and not Lean.is_software("Intel(R) UHD Graphics"))
	_city()
	_armor()
	await _bones()
	_traffic()
	_presets()
	Lean.on = was


func _city() -> void:
	var same := true
	var split := true
	var saved := [0, 0]
	for b in CityPlan.blocks():
		if (b.x + b.y) % 3 != 0:
			continue
		var c: Array[CityChunk] = []
		for on: bool in [false, true]:
			Lean.on = on
			c.append(CityChunk.new())
			c[-1].generate(b)
		same = same and c[0].boxes == c[1].boxes and c[0].trees == c[1].trees and c[0].beacons == c[1].beacons and c[0].steam == c[1].steam
		var parts := _tris(c[1].mesh.part(true)) + _tris(c[1].mesh.part(false))
		split = split and parts == c[1].mesh.idx.size() / 3
		saved[0] += c[0].mesh.idx.size() + c[0].props.idx.size()
		saved[1] += c[1].mesh.idx.size() + c[1].props.idx.size()
	check("collisions, trees and beacons are identical", same)
	check("near and far meshes add up to the whole block", split)
	check("blocks are lighter", saved[1] < saved[0], saved)


static func _tris(m: ArrayMesh) -> int:
	return 0 if m.get_surface_count() == 0 else m.surface_get_array_index_len(0) / 3


func _armor() -> void:
	for id: String in SuitCatalog.ORDER:
		var worst := 0.0
		var tris := [0, 0]
		var colours: Array[Dictionary] = [{}, {}]
		var full := {}
		for on: bool in [false, true]:
			Lean.on = on
			var m := SuitBuilder.build(id)
			for part: String in m:
				var a := (m[part] as Mesh).surface_get_arrays(0)
				tris[int(on)] += (m[part] as Mesh).get_faces().size() / 3
				for c: Color in a[Mesh.ARRAY_COLOR]:
					colours[int(on)][c.to_rgba32()] = true
				var box := (m[part] as Mesh).get_aabb()
				if on:
					worst = maxf(worst, maxf((box.position - full[part].position).length(), (box.end - full[part].end).length()))
				else:
					full[part] = box
		check("%s keeps its silhouette within 2.5 cm and all its colours" % id, worst < 0.025 and colours[0].keys().all(func(k: int) -> bool: return colours[1].has(k)), [worst, colours[0].size(), colours[1].size()])
		check("%s is under a third of the triangles" % id, tris[1] * 3 < tris[0], tris)


func _bones() -> void:
	Lean.on = true
	SuitVisual._cache.clear()
	var v := SuitVisual.new()
	v.display_pose = "brake"
	add_child(v)
	await secs(0.5)
	v.set_process(false)
	v._lean.follow()
	var off := 0.0
	for j: String in v.joints:
		var bone := v._lean.global_transform * v._lean.get_bone_global_pose(v._lean.find_bone(j))
		off = maxf(off, bone.origin.distance_to((v.joints[j] as Node3D).global_position))
	check("one bone per joint, following the pose", v._lean.get_bone_count() == v.joints.size() and off < 0.001, off)
	check("helmet view can still hide head and torso", (v._lean.get_child(0) as MeshInstance3D).layers == SuitVisual.LAYER_HIDDEN_FP and (v._lean.get_child(1) as MeshInstance3D).layers == SuitVisual.LAYER_BODY)
	v.queue_free()
	SuitVisual._cache.clear()


func _traffic() -> void:
	var t := LeanTraffic.new()
	var xf: Array[Transform3D] = [Transform3D(Basis.IDENTITY, Vector3(10, 0, 50)), Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0, 0))]
	t.add(xf, PackedColorArray([Color(156, 1560, 0, 20), Color(124, 1240, 0.5, 0)]), PackedColorArray([Color.RED, Color.BLUE]))
	check("cars start where the shader puts them", t.position_of(0, 0.0).is_equal_approx(Vector2(10, 30)), t.position_of(0, 0.0))
	check("each green phase moves a car one block", is_equal_approx(t.position_of(0, 0.0).y - t.position_of(0, 20.0).y, 156.0), t.position_of(0, 20.0))
	var jump := 0.0
	for i in 400:
		jump = maxf(jump, t.position_of(1, i * 0.05).distance_to(t.position_of(1, (i + 1) * 0.05)))
	check("cars never jump", jump < 1.6, jump)


func _presets() -> void:
	Lean.on = true
	check("first launch starts on Low", Game._pick_preset() == 0)
	Settings.apply_preset(0)
	var low := float(Settings.get_value("render_scale"))
	Settings.apply_preset(2)
	check("presets trade resolution for speed", low < 0.7 and float(Settings.get_value("render_scale")) == 1.0, low)
