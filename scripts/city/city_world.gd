class_name CityWorld
extends Node3D
## Assembles the city: runs block generation on a worker thread, then builds
## meshes, instanced street life and static collision on the main thread.

signal progress(fraction: float)
signal ready_to_fly

var facade := ShaderMaterial.new()
var _chunks: Array[CityChunk] = []
var _shapes: Array[Shape3D] = []     # keeps server-side shapes alive
var _far_nodes: Array[Array] = []    # [GeometryInstance3D, base range]
var _wheel: Node3D
var _fliers: Array[Dictionary] = []
var _clock := 0.0
var building_count := 0
var _task := -1
var _generated := 0
var _leaving := false
var _cars: LeanTraffic

# Lean mode view distances in metres, before the draw distance setting.
const LEAN_NEAR := 420.0
const LEAN_PROPS := 260.0
const LEAN_TREES := 190.0
const LEAN_LAMPS := 450.0


func build() -> void:
	facade.shader = Lean.shader(preload("res://shaders/facade.gdshader"))
	var blocks := CityPlan.blocks()
	for b in blocks:
		var c := CityChunk.new()
		c.block = b
		_chunks.append(c)
	_task = WorkerThreadPool.add_task(_generate_chunks)
	while not WorkerThreadPool.is_task_completed(_task):
		progress.emit(0.6 * _generated / blocks.size())
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_terrain()
	var trees: Array[Transform3D] = []
	var beacons: Array[Vector3] = []
	var steam: Array[Vector3] = []
	var walls: Array = []
	for i in _chunks.size():
		var c := _chunks[i]
		_add_chunk(c)
		if Lean.on:
			walls.append_array(c.boxes)
		beacons.append_array(c.beacons)
		steam.append_array(c.steam)
		if i % 24 == 0:
			progress.emit(0.6 + 0.35 * i / _chunks.size())
			await get_tree().process_frame
	_bridge()
	_pier()
	_street_furniture()
	_traffic()
	_beacons(beacons)
	_steam(steam)
	_clouds()
	_distant_skyline()
	_aircraft()
	if Lean.on:
		_occluders(walls)
		_split_blocks()
	_chunks.clear()
	apply_settings()
	Settings.changed.connect(apply_settings)
	progress.emit(1.0)
	ready_to_fly.emit()


## One worker, never several. Godot 4.8 caches each untyped GDScript operator the
## first time it runs, and marks the cache ready before it is filled: a second
## thread arriving in between calls a null function and the game crashes. It hit
## about one launch in a hundred. One thread takes under a second.
func _generate_chunks() -> void:
	for c in _chunks:
		if _leaving:
			return
		c.generate(c.block)
		_generated += 1


## Quitting or leaving mid-load must not pull the arrays out from under the worker.
func _exit_tree() -> void:
	_leaving = true
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func apply_settings() -> void:
	var k := float(Settings.get_value("draw_distance"))
	for e in _far_nodes:
		(e[0] as GeometryInstance3D).visibility_range_end = e[1] * k
		if e.size() > 2:
			(e[0] as GeometryInstance3D).visibility_range_begin = e[2] * k


func _process(dt: float) -> void:
	_clock += dt
	RenderingServer.global_shader_parameter_set("traffic_clock", _clock)
	if _cars:
		_cars.update(_clock)
	if _wheel:
		_wheel.rotate_object_local(Vector3.BACK, dt * 0.05)
	for f in _fliers:
		var n: Node3D = f.node
		f.a += f.speed / f.radius * dt
		var p: Vector3 = f.centre + Vector3(cos(f.a), 0, sin(f.a)) * f.radius
		n.position = p
		n.rotation = Vector3(0, -f.a - PI, f.roll) if f.speed > 0 else Vector3(0, -f.a, -f.roll)
		if f.has("rotor"):
			(f.rotor as Node3D).rotate_y(dt * 32.0)


# --- Assembly helpers ------------------------------------------------------

func _add_chunk(c: CityChunk) -> void:
	if c.mesh.v.size() > 0 and (c.landmark or not Lean.on):
		_mesh(c.mesh.to_mesh(), facade)
	if c.props.v.size() > 0:
		var p := _mesh(c.props.to_mesh(), facade)
		_near(p, LEAN_PROPS if Lean.on and not c.landmark else 750.0)
		if Lean.on:
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not c.trees.is_empty():
		var mm := _multi(_tree_mesh(), c.trees)
		_near(mm, LEAN_TREES if Lean.on else 1100.0)
	_static_boxes(c.boxes, Player.LAYER_WORLD)
	building_count += c.boxes.size()


func _mesh(m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mi)
	return mi


## Draws `g` only within `dist` metres (0 = no limit), and beyond `from`.
func _near(g: GeometryInstance3D, dist: float, from := 0.0) -> void:
	g.visibility_range_end = dist
	g.visibility_range_begin = from
	g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	_far_nodes.append([g, dist, from])


func _static_boxes(boxes: Array, layer: int) -> void:
	if boxes.is_empty():
		return
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	add_child(body)
	for b: Array in boxes:
		var s := BoxShape3D.new()
		s.size = (b[1] as Vector3).max(Vector3.ONE * 0.05)
		_shapes.append(s)
		PhysicsServer3D.body_add_shape(body.get_rid(), s.get_rid(), b[0])


## Lean mode: what costs time is setting up triangles that face the camera, so
## blocks stay separate and hidden ones are skipped whole. The main volumes are
## always drawn; ledges, slabs and bulkheads only nearby.
func _split_blocks() -> void:
	var groves := {}
	for c in _chunks:
		if not c.trees.is_empty():
			groves.get_or_add(c.block / 2, []).append_array(c.trees)
		if c.landmark or c.mesh.v.is_empty():
			continue
		_mesh(c.mesh.part(true), facade)
		var detail := _mesh(c.mesh.part(false), facade)
		detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_near(detail, LEAN_NEAR)
	for g: Array in groves.values():   # simple crowns, hidden inside the full trees up close
		var at: Array[Transform3D] = []
		at.assign(g)
		var hint := _multi(_tree_hint(), at)
		hint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_near(hint, 1300.0)


## Lean mode: large collision boxes double as occluders, so blocks hidden behind
## nearer towers are never submitted. The test runs on worker threads.
func _occluders(boxes: Array) -> void:
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	var cube := BoxMesh.new().get_mesh_arrays()
	for b: Array in boxes:
		var size := b[1] as Vector3
		if size.y < 9.0 or minf(size.x, size.z) < 9.0:
			continue
		var x := (b[0] as Transform3D).scaled_local((size * 0.94).min(size - Vector3.ONE))   # stay inside the walls
		var at := v.size()
		v.append_array(x * (cube[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		for k: int in cube[Mesh.ARRAY_INDEX]:
			ix.append(at + k)
	var shape := ArrayOccluder3D.new()
	shape.set_arrays(v, ix)
	var node := OccluderInstance3D.new()
	node.name = "Occluders"
	node.occluder = shape
	add_child(node)


func _multi(m: Mesh, xforms: Array[Transform3D], mat: Material = null, custom: PackedColorArray = [], colors: PackedColorArray = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = not custom.is_empty()
	mm.use_colors = not colors.is_empty()
	mm.mesh = m
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if mm.use_custom_data:
			mm.set_instance_custom_data(i, custom[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	if mat:
		n.material_override = mat
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	return n


## Simple coloured parts: [centre, size, id, top scale, faces to keep] boxes
## with the id in UV.x.
static func _kit(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Array in parts:
		var c: Vector3 = p[0]
		var h: Vector3 = p[1] * 0.5
		var top: float = p[3] if p.size() > 3 else 1.0
		var keep: String = p[4] if p.size() > 4 else ""
		for f: Array in [[Vector3.RIGHT, Vector3.BACK], [Vector3.LEFT, Vector3.FORWARD], [Vector3.UP, Vector3.LEFT],
				[Vector3.DOWN, Vector3.RIGHT], [Vector3.BACK, Vector3.LEFT], [Vector3.FORWARD, Vector3.RIGHT]]:
			var n: Vector3 = f[0]
			match keep:   # leave out faces nobody sees
				"top": if n == Vector3.DOWN: continue
				"face": if n != Vector3.BACK: continue
				"back": if n != Vector3.FORWARD: continue
				"side": if absf(n[(p[1] as Vector3).max_axis_index()]) > 0.5: continue
			var u: Vector3 = f[1]
			var w := n.cross(u)
			var q: Array[Vector3] = []
			for s: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
				var v := (n + u * s.x + w * s.y) * h
				if v.y > 0.0:
					v.x *= top
					v.z *= top
				q.append(c + v)
			for i: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(n)
				st.set_uv(Vector2(p[2], 0))
				st.add_vertex(q[i])
	if Lean.on:
		st.index()
	return st.commit()


# --- Ground and water ------------------------------------------------------

func _terrain() -> void:
	var gm := ShaderMaterial.new()
	gm.shader = Lean.shader(preload("res://shaders/ground.gdshader"))
	gm.set_shader_parameter("pitch", CityPlan.PITCH)
	gm.set_shader_parameter("road", CityPlan.ROAD)
	gm.set_shader_parameter("origin", CityPlan.ORIGIN)
	var slabs := []
	for r: Rect2 in [Rect2(-1092, -1290, 1092 + CityPlan.LAND_EAST, 2580), Rect2(CityPlan.RIVER_EAST, -1040, 830, 2080)]:
		var c := r.get_center()
		var b := BoxMesh.new()
		b.size = Vector3(r.size.x, 8, r.size.y)
		_mesh(b, gm).position = Vector3(c.x, -4, c.y)
		slabs.append([Transform3D(Basis.IDENTITY, Vector3(c.x, -4, c.y)), b.size])
	_static_boxes(slabs, Player.LAYER_WORLD)
	var wm := ShaderMaterial.new()
	wm.shader = Lean.shader(preload("res://shaders/water.gdshader"))
	var plane := PlaneMesh.new()
	plane.size = Vector2(40000, 40000)
	var w := _mesh(plane, wm)
	w.position.y = CityPlan.WATER_Y
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_static_boxes([[Transform3D(Basis.IDENTITY, Vector3(0, CityPlan.WATER_Y - 5, 0)), Vector3(12000, 10, 12000)]], Player.LAYER_WATER)


## Suspension bridge carrying one street across the river.
func _bridge() -> void:
	var m := CityMesh.new()
	var solid := []
	var z := CityPlan.ORIGIN.y + 7 * CityPlan.PITCH.y
	var x0 := CityPlan.LAND_EAST - 30.0
	var x1 := CityPlan.RIVER_EAST + 40.0
	var deck_y := 15.0
	var steel := Color(0.30, 0.42, 0.40)
	var road := Color(0.10, 0.10, 0.11)
	var deck := func(a: Vector3, b: Vector3) -> void:
		var len := a.distance_to(b)
		var mid := (a + b) * 0.5
		var t := Transform3D(Basis(Vector3.BACK, atan2(b.y - a.y, b.x - a.x)), mid)
		for part: Array in [[Vector3.ZERO, Vector3(len, 1.2, 20), road], [Vector3(0, -1.6, 9.4), Vector3(len, 2.6, 0.7), steel], [Vector3(0, -1.6, -9.4), Vector3(len, 2.6, 0.7), steel],
				[Vector3(0, 1.1, 9.8), Vector3(len, 0.14, 0.14), steel], [Vector3(0, 1.1, -9.8), Vector3(len, 0.14, 0.14), steel], [Vector3(0, 0.62, 0), Vector3(len, 0.04, 0.3), Color(0.6, 0.4, 0.06)]]:
			var n := CityMesh.new()
			n.box(Vector3.ZERO, part[1], CityMesh.PLAIN, part[2])
			var o := m.v.size()
			for i in n.v.size():
				m.v.append(t * (n.v[i] + (part[0] as Vector3)))
				m.n.append(t.basis * n.n[i])
			m.c.append_array(n.c)
			m.uv.append_array(n.uv)
			m.uv2.append_array(n.uv2)
			for i in n.idx:
				m.idx.append(i + o)
		solid.append([t, Vector3(len + 0.4, 1.2, 20)])
	deck.call(Vector3(x0 - 130, -0.4, z), Vector3(x0, deck_y, z))
	deck.call(Vector3(x0, deck_y, z), Vector3(x1, deck_y, z))
	deck.call(Vector3(x1, deck_y, z), Vector3(x1 + 130, -0.4, z))
	var t0 := lerpf(x0, x1, 0.22)
	var t1 := lerpf(x0, x1, 0.78)
	var top := 104.0
	for tx: float in [t0, t1]:
		for e: float in [-1.0, 1.0]:
			m.prism(CityMesh.rect(tx, z + e * 11.5, 7, 4.4), -6, top, CityMesh.PLAIN, Color(0.52, 0.47, 0.40), 0.0, 0.72, 0.0, Color(0.5, 0.45, 0.4), true, Vector2(tx, z + e * 11.5))
			solid.append([Transform3D(Basis.IDENTITY, Vector3(tx, top * 0.5, z + e * 11.5)), Vector3(6, top, 4)])
		for y: float in [deck_y + 30, deck_y + 58, top - 4]:
			m.box(Vector3(tx, y, z), Vector3(4.6, 4.0, 22), CityMesh.PLAIN, Color(0.52, 0.47, 0.40))
			solid.append([Transform3D(Basis.IDENTITY, Vector3(tx, y, z)), Vector3(4.6, 4, 22)])
	for e: float in [-1.0, 1.0]:
		var cz := z + e * 10.2
		var cable := func(x: float) -> float:
			if x < t0:
				return lerpf(deck_y + 1.0, top, pow((x - x0) / (t0 - x0), 1.35))
			if x > t1:
				return lerpf(deck_y + 1.0, top, pow((x1 - x) / (x1 - t1), 1.35))
			var k := (x - t0) / (t1 - t0) * 2.0 - 1.0
			return lerpf(deck_y + 5.0, top, k * k)
		var steps := 28 if Lean.on else 56
		for i in steps:
			var a := lerpf(x0, x1, float(i) / steps)
			var b := lerpf(x0, x1, float(i + 1) / steps)
			m.beam(Vector3(a, cable.call(a), cz), Vector3(b, cable.call(b), cz), 0.75, steel, CityMesh.PLAIN)
			m.beam(Vector3(a, deck_y, cz), Vector3(a, cable.call(a), cz), 0.16, steel, CityMesh.PLAIN)
			if i % 2 == 0 or Lean.on:
				m.box(Vector3(a, cable.call(a) + 0.7, cz), Vector3(0.5, 0.5, 0.5), CityMesh.LIGHT, Color(1.0, 0.86, 0.62))
	_mesh(m.to_mesh(), facade)
	_static_boxes(solid, Player.LAYER_WORLD)


## West pier with an observation wheel.
func _pier() -> void:
	var m := CityMesh.new()
	var c := Vector3(-1190, 0, 250)
	m.box(c + Vector3(0, -0.6, 0), Vector3(200, 1.2, 46), CityMesh.PLAIN, Color(0.34, 0.27, 0.20))
	for i in 9:
		for e: float in [-1.0, 1.0]:
			m.box(c + Vector3(-92 + i * 23, -4, e * 20), Vector3(1.2, 7, 1.2), CityMesh.PLAIN, Color(0.2, 0.16, 0.12))
	for i in 5:
		m.box(c + Vector3(20 + i * 15, 2.4, -14), Vector3(11, 4.8, 9), CityMesh.SHOP, [Color(0.6, 0.24, 0.18), Color(0.2, 0.42, 0.44), Color(0.72, 0.55, 0.22)][i % 3], float(i))
	var hub := c + Vector3(-52, 39, 0)
	for e: float in [-1.0, 1.0]:
		for f: float in [-1.0, 1.0]:
			m.beam(hub + Vector3(0, 0, e * 5), Vector3(hub.x + f * 17, 0, hub.z + e * 11), 1.3, Color(0.75, 0.73, 0.70), CityMesh.PLAIN)
	_mesh(m.to_mesh(), facade)
	_static_boxes([[Transform3D(Basis.IDENTITY, c + Vector3(0, -0.6, 0)), Vector3(200, 1.2, 46)],
		[Transform3D(Basis.IDENTITY, c + Vector3(50, 2.4, -14)), Vector3(72, 4.8, 9)]], Player.LAYER_WORLD)
	var w := CityMesh.new()
	var n := 32
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var p := Vector3(cos(a), sin(a), 0) * 33.0
		var q := Vector3(cos(b), sin(b), 0) * 33.0
		for e: float in [-2.2, 2.2]:
			w.beam(p + Vector3(0, 0, e), q + Vector3(0, 0, e), 0.55, Color(0.8, 0.8, 0.78), CityMesh.PLAIN)
		w.beam(p * 0.965, q * 0.965, 0.35, Color(1.0, 0.45 + 0.4 * (i % 2), 0.35), CityMesh.LIGHT)
		w.beam(Vector3.ZERO, p, 0.14, Color(0.8, 0.8, 0.78), CityMesh.PLAIN)
		if i % 2 == 0:
			w.box(p * 1.06, Vector3(2.6, 2.6, 3.4), CityMesh.CURTAIN, Color(0.3, 0.45, 0.5), float(i))
	_wheel = Node3D.new()
	_wheel.position = hub
	add_child(_wheel)
	var mi := MeshInstance3D.new()
	mi.mesh = w.to_mesh()
	mi.material_override = facade
	_wheel.add_child(mi)


# --- Street life -----------------------------------------------------------

static var _tree_cache: ArrayMesh
static var _hint_cache: ArrayMesh
static func _tree_mesh() -> ArrayMesh:
	if _tree_cache:
		return _tree_cache
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var add := func(centre: Vector3, r: Vector3, rows: int, segs: int, col: Color, bump: float) -> void:
		var pt := func(i: int, j: int) -> Vector3:
			var a := TAU * (i % segs) / segs
			var b := PI * j / rows
			var d := Vector3(sin(b) * cos(a), cos(b), sin(b) * sin(a))
			var k := 1.0 + bump * (sin(d.x * 7.0 + 1.0) * cos(d.y * 6.0) + sin(d.z * 8.0 + 2.0) * 0.6)
			return centre + d * r * k
		for j in rows:
			for i in segs:
				var q: Array[Vector3] = [pt.call(i, j), pt.call(i + 1, j), pt.call(i + 1, j + 1), pt.call(i, j + 1)]
				for k: int in [0, 1, 2, 0, 2, 3]:
					var n := ((q[k] - centre) / r).normalized()
					st.set_normal(n)
					st.set_color(col * lerpf(0.55, 1.15, n.y * 0.5 + 0.5))
					st.add_vertex(q[k])
	if Lean.on:
		add.call(Vector3(0, 1.4, 0), Vector3(0.26, 1.7, 0.26), 2, 3, Color(0.17, 0.12, 0.08), 0.0)
		add.call(Vector3(0, 4.4, 0), Vector3(2.4, 2.3, 2.4), 4, 6, Color(0.13, 0.20, 0.06), 0.16)
	else:
		add.call(Vector3(0, 1.4, 0), Vector3(0.22, 1.7, 0.22), 3, 6, Color(0.17, 0.12, 0.08), 0.0)
		add.call(Vector3(0, 4.6, 0), Vector3(2.3, 2.2, 2.3), 6, 9, Color(0.13, 0.20, 0.06), 0.13)
		add.call(Vector3(1.1, 3.7, 0.6), Vector3(1.4, 1.2, 1.4), 5, 7, Color(0.11, 0.18, 0.05), 0.13)
		add.call(Vector3(-0.9, 3.9, -0.8), Vector3(1.5, 1.3, 1.4), 5, 7, Color(0.12, 0.19, 0.06), 0.13)
	var mat := ShaderMaterial.new()
	mat.shader = Lean.shader(preload("res://shaders/foliage.gdshader"))
	st.set_material(mat)
	if Lean.on:
		st.index()
	_tree_cache = st.commit()
	return _tree_cache


## Distant tree for lean mode: a four-sided crown, eight triangles.
static func _tree_hint() -> ArrayMesh:
	if _hint_cache:
		return _hint_cache
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color(0.13, 0.20, 0.06)
	for p: Array in [[Vector3(0, 6.6, 0), 1.10], [Vector3(0, 1.6, 0), 0.6]]:
		st.set_normal((p[0] as Vector3 - Vector3(0, 4.2, 0)).normalized())
		st.set_color(col * (p[1] as float))
		st.add_vertex(p[0])
	for i in 4:
		var d := Vector3(cos(i * PI / 2), 0, sin(i * PI / 2))
		st.set_normal(d)
		st.set_color(col * 0.85)
		st.add_vertex(Vector3(0, 4.2, 0) + d * 2.2)
	for i in 4:
		var a := 2 + i
		var b := 2 + (i + 1) % 4
		for k: int in [0, a, b, 1, b, a]:
			st.add_index(k)
	st.set_material(_tree_mesh().surface_get_material(0))
	_hint_cache = st.commit()
	return _hint_cache


func _street_furniture() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = Lean.shader(preload("res://shaders/signal.gdshader"))
	var lamp := _kit([[Vector3(0, 3.8, 0), Vector3(0.16, 7.6, 0.16), 0], [Vector3(1.1, 7.6, 0), Vector3(2.4, 0.12, 0.12), 0], [Vector3(2.1, 7.48, 0), Vector3(0.75, 0.14, 0.32), 1]])
	var light := _kit([[Vector3(0, 2.8, 0), Vector3(0.18, 5.6, 0.18), 0], [Vector3(2.3, 5.6, 0), Vector3(4.8, 0.14, 0.14), 0], [Vector3(4.2, 5.2, 0), Vector3(0.42, 1.25, 0.36), 0],
		[Vector3(4.2, 5.58, 0.2), Vector3(0.27, 0.27, 0.06), 2], [Vector3(4.2, 5.2, 0.2), Vector3(0.27, 0.27, 0.06), 3], [Vector3(4.2, 4.82, 0.2), Vector3(0.27, 0.27, 0.06), 4]])
	if Lean.on:
		lamp = _kit([[Vector3(0, 3.8, 0), Vector3(0.18, 7.6, 0.18), 0, 1.0, "side"], [Vector3(1.1, 7.6, 0), Vector3(2.4, 0.14, 0.14), 0, 1.0, "side"], [Vector3(2.1, 7.48, 0), Vector3(0.75, 0.14, 0.32), 1]])
		light = _kit([[Vector3(0, 2.8, 0), Vector3(0.2, 5.6, 0.2), 0, 1.0, "side"], [Vector3(2.3, 5.6, 0), Vector3(4.8, 0.16, 0.16), 0, 1.0, "side"], [Vector3(4.2, 5.2, 0), Vector3(0.42, 1.25, 0.36), 0, 1.0, "side"],
			[Vector3(4.2, 5.58, 0.2), Vector3(0.27, 0.27, 0.06), 2, 1.0, "face"], [Vector3(4.2, 5.2, 0.2), Vector3(0.27, 0.27, 0.06), 3, 1.0, "face"], [Vector3(4.2, 4.82, 0.2), Vector3(0.27, 0.27, 0.06), 4, 1.0, "face"]])
	var P := CityPlan.PITCH
	# Grouped by 4x4 blocks so distant groups cull as a unit. Lean mode draws
	# fewer, so its groups are smaller.
	var span := 2 if Lean.on else 4
	for gx in CityPlan.COLS / span:
		for gz in CityPlan.ROWS / span:
			var lamps: Array[Transform3D] = []
			var signals: Array[Transform3D] = []
			var custom := PackedColorArray()
			for bx in span:
				for bz in span:
					var b := Vector2i(gx * span + bx, gz * span + bz)
					var o := CityPlan.ORIGIN + Vector2(b) * P
					if CityPlan.kind(b) == CityPlan.Kind.PARK:
						continue
					for i in range(1, 4):
						lamps.append(Transform3D(Basis(Vector3.UP, PI), Vector3(o.x + CityPlan.ROAD.x + 0.7, 0.1, o.y + i * 39.0)))
						lamps.append(Transform3D(Basis.IDENTITY, Vector3(o.x + P.x - CityPlan.ROAD.x - 0.7, 0.1, o.y + i * 39.0)))
						lamps.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(o.x + i * 31.0, 0.1, o.y + CityPlan.ROAD.y + 0.7)))
					signals.append(Transform3D(Basis(Vector3.UP, PI), Vector3(o.x + CityPlan.ROAD.x + 0.6, 0.1, o.y + CityPlan.ROAD.y + 0.8)))
					custom.append(Color(0.0, 0, 0))
					signals.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(o.x + CityPlan.ROAD.x + 0.9, 0.1, o.y + CityPlan.ROAD.y + 0.6)))
					custom.append(Color(0.5, 0, 0))
			if lamps.is_empty():
				continue
			for n: MultiMeshInstance3D in [_multi(lamp, lamps, mat), _multi(light, signals, mat, custom)]:
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_near(n, LEAN_LAMPS if Lean.on else 900.0)


func _traffic() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = Lean.shader(preload("res://shaders/traffic.gdshader"))
	var car := _kit([[Vector3(0, 0.62, 0), Vector3(1.85, 0.62, 4.5), 0], [Vector3(0, 1.16, 0.25), Vector3(1.66, 0.56, 2.4), 1, 0.80], [Vector3(0, 1.46, 0.25), Vector3(1.30, 0.06, 1.85), 0],
		[Vector3(0.62, 0.70, -2.26), Vector3(0.42, 0.18, 0.05), 2], [Vector3(-0.62, 0.70, -2.26), Vector3(0.42, 0.18, 0.05), 2],
		[Vector3(0.64, 0.74, 2.26), Vector3(0.42, 0.16, 0.05), 3], [Vector3(-0.64, 0.74, 2.26), Vector3(0.42, 0.16, 0.05), 3],
		[Vector3(0, 0.32, -1.4), Vector3(1.88, 0.62, 0.66), 4], [Vector3(0, 0.32, 1.4), Vector3(1.88, 0.62, 0.66), 4]])
	if Lean.on:
		_cars = LeanTraffic.new()
		car = _kit([[Vector3(0, 0.60, 0), Vector3(1.85, 0.80, 4.5), 0, 1.0, "top"], [Vector3(0, 1.22, 0.25), Vector3(1.60, 0.50, 2.3), 1, 0.80, "top"],
			[Vector3(0, 0.70, -2.26), Vector3(1.60, 0.18, 0.05), 2, 1.0, "back"], [Vector3(0, 0.74, 2.26), Vector3(1.60, 0.16, 0.05), 3, 1.0, "face"]])
	var rng := RandomNumberGenerator.new()
	rng.seed = CityPlan.SEED
	var paints := [Color(0.75, 0.75, 0.76), Color(0.04, 0.04, 0.05), Color(0.30, 0.31, 0.33), Color(0.95, 0.62, 0.05), Color(0.95, 0.62, 0.05), Color(0.12, 0.18, 0.34), Color(0.40, 0.06, 0.05), Color(0.55, 0.52, 0.46)]
	var P := CityPlan.PITCH
	var O := CityPlan.ORIGIN
	var park := CityPlan.PARK_RECT
	var run := func(avenue: bool, line: int, from: int, to: int) -> void:
		var pitch: float = P.y if avenue else P.x
		var road_len := (to - from) * pitch
		var xf: Array[Transform3D] = []
		var cu := PackedColorArray()
		var co := PackedColorArray()
		for dir: float in [1.0, -1.0]:
			for lane: float in ([2.6, 6.9] if avenue else [2.6]):
				for b in to - from:
					for k in rng.randi_range(0, 3 if avenue else 2):
						var slot := 26.0 + k * (pitch - 60.0) / 3.0 + rng.randf_range(0, 14)
						var yaw := 0.0 if dir > 0 else PI
						if not avenue:
							yaw -= PI / 2
						var basis := Basis(Vector3.UP, yaw)
						var right := basis.x * lane
						var start: Vector3
						if avenue:
							start = Vector3(O.x + line * P.x, 0, O.y + (to if dir > 0 else from) * P.y)
						else:
							start = Vector3(O.x + (from if dir > 0 else to) * P.x, 0, O.y + line * P.y)
						xf.append(Transform3D(basis, start + right))
						cu.append(Color(pitch, road_len, 0.0 if avenue else 0.5, b * pitch + slot))
						co.append(paints[rng.randi() % paints.size()])
		if _cars:
			_cars.add(xf, cu, co)
			return
		if xf.is_empty():
			return
		var n := _multi(car, xf, mat, cu, co)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mid := Vector3(O.x + (line * P.x if avenue else (from + to) * 0.5 * P.x), 0, O.y + ((from + to) * 0.5 * P.y if avenue else line * P.y))
		var ext := Vector3(20, 4, road_len) if avenue else Vector3(road_len, 4, 20)
		n.custom_aabb = AABB(mid - ext * 0.5, ext)
	for i in range(1, CityPlan.COLS):
		if i > park.position.x and i < park.end.x:
			run.call(true, i, 0, park.position.y)
			run.call(true, i, park.end.y, CityPlan.ROWS)
		else:
			run.call(true, i, 0, CityPlan.ROWS)
	for i in range(1, CityPlan.ROWS):
		if i > park.position.y and i < park.end.y:
			run.call(false, i, 0, park.position.x)
			run.call(false, i, park.end.x, CityPlan.COLS)
		elif i == 7:
			run.call(false, i, 0, CityPlan.COLS - 2)  # stops short of the bridge ramp
		else:
			run.call(false, i, 0, CityPlan.COLS)
	if _cars:
		_cars.build(car, mat, self)


func _beacons(at: Array[Vector3]) -> void:
	var q := QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = Lean.shader(preload("res://shaders/beacon.gdshader"))
	var xf: Array[Transform3D] = []
	var cu := PackedColorArray()
	for i in at.size():
		xf.append(Transform3D(Basis.IDENTITY, at[i]))
		cu.append(Color(fmod(i * 0.37, 1.0), 0, 0))
	var n := _multi(q, xf, mat, cu)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.extra_cull_margin = 30.0


func _steam(at: Array[Vector3]) -> void:
	for i in mini(at.size(), 14 if Lean.on else 40):
		var g := GPUParticles3D.new()
		g.amount = 14
		g.lifetime = 4.5
		g.preprocess = 4.0
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0.35, 1, 0.1)
		pm.spread = 9.0
		pm.initial_velocity_min = 1.6
		pm.initial_velocity_max = 2.8
		pm.gravity = Vector3(0.5, 0.2, 0.15)
		pm.scale_min = 0.8
		pm.scale_max = 1.8
		var c := Gradient.new()
		c.set_color(0, Color(1, 1, 1, 0.0))
		c.add_point(0.2, Color(1, 1, 1, 0.8))
		c.set_color(c.get_point_count() - 1, Color(1, 1, 1, 0))
		var ct := GradientTexture1D.new()
		ct.gradient = c
		pm.color_ramp = ct
		g.process_material = pm
		g.draw_pass_1 = PlayerFX.soft_quad(3.4, Color(0.9, 0.84, 0.80, 0.20), 0.0)
		g.position = at[i]
		g.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(16, 24, 16))
		add_child(g)
		_near(g, 520.0)


func _clouds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = CityPlan.SEED + 5
	var xf: Array[Transform3D] = []
	var cu := PackedColorArray()
	for i in 46:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 3400.0
		var c := Vector3(cos(a) * r, rng.randf_range(600, 900), sin(a) * r)
		for k in rng.randi_range(5, 10):
			var s := rng.randf_range(110, 260)
			var p := c + Vector3(rng.randf_range(-190, 190), rng.randf_range(-24, 30), rng.randf_range(-120, 120))
			xf.append(Transform3D(Basis.from_scale(Vector3.ONE * s), p))
			cu.append(Color(rng.randf(), 0, 0))
	var mat := ShaderMaterial.new()
	mat.shader = Lean.shader(preload("res://shaders/cloud.gdshader"))
	var n := _multi(QuadMesh.new(), xf, mat, cu)
	n.name = "Clouds"
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.extra_cull_margin = 300.0


func _distant_skyline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = CityPlan.SEED + 9
	# Lean mode splits the ring into sectors so the view only pays for what it faces.
	var sectors: Array[CityMesh] = []
	for i in 10 if Lean.on else 1:
		sectors.append(CityMesh.new())
	for i in 640:
		var a := rng.randf() * TAU
		if absf(angle_difference(a, PI)) < 0.75:
			continue  # open bay to the west
		var r := rng.randf_range(3300, 5600)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var h := 26.0 + 190.0 * pow(rng.randf(), 3.0) * (0.5 + 0.5 * sin(a * 5.0 + 1.0)) + 22.0 * rng.randf()
		var s := rng.randf_range(34, 90)
		var m := sectors[int(a / TAU * sectors.size()) % sectors.size()]
		m.box(Vector3(p.x, h * 0.5 - 2, p.z), Vector3(s, h, s * rng.randf_range(0.6, 1.4)), [CityMesh.PUNCHED, CityMesh.CURTAIN, CityMesh.PIERS][i % 3], CityChunk.WALLS[i % 7], rng.randf() * 50.0, rng.randf() * 3.0)
	for i in 60:  # shoreline under the far towers
		var a := TAU * i / 60.0
		if absf(angle_difference(a, PI)) < 0.8:
			continue
		var m := sectors[int(a / TAU * sectors.size()) % sectors.size()]
		m.box(Vector3(cos(a) * 4500, -2.0, sin(a) * 4500), Vector3(2700, 3.0, 520), CityMesh.PLAIN, Color(0.12, 0.13, 0.11), 0.0, -0.0 + a)
	for m in sectors:
		if not m.v.is_empty():
			_mesh(m.to_mesh(), facade).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _aircraft() -> void:
	# Airliners, two helicopters, and a slow advertising blimp.
	for i in 3:
		var m := CityMesh.new()
		var white := Color(0.85, 0.85, 0.86)
		m.beam(Vector3(0, 0, -19), Vector3(0, 0, 17), 3.8, white, CityMesh.PLAIN)
		m.beam(Vector3(0, 0, -24), Vector3(0, 0, -19), 2.4, white, CityMesh.PLAIN)
		m.beam(Vector3(-18, 0.6, 6), Vector3(0, -0.6, -4), 1.6, white, CityMesh.PLAIN)
		m.beam(Vector3(18, 0.6, 6), Vector3(0, -0.6, -4), 1.6, white, CityMesh.PLAIN)
		m.beam(Vector3(0, 1, 15), Vector3(0, 8, 20), 1.4, [Color(0.1, 0.2, 0.5), Color(0.6, 0.2, 0.1), Color(0.1, 0.4, 0.35)][i], CityMesh.PLAIN)
		m.box(Vector3(-18, 0.8, 6), Vector3(0.7, 0.7, 0.7), CityMesh.LIGHT, Color(1, 0.1, 0.1))
		m.box(Vector3(18, 0.8, 6), Vector3(0.7, 0.7, 0.7), CityMesh.LIGHT, Color(0.1, 1, 0.2))
		_flier(m, Vector3(i * 500 - 400, 1050 + i * 120, 0), 3200 + i * 500, 105.0, 0.10)
	for i in 2:
		var h := CityMesh.new()
		var col: Color = [Color(0.10, 0.12, 0.16), Color(0.62, 0.22, 0.10)][i]
		h.box(Vector3(0, 0, 0), Vector3(2.2, 2.3, 4.6), CityMesh.PLAIN, col)
		h.box(Vector3(0, 0.1, -2.0), Vector3(1.9, 1.6, 1.8), CityMesh.CURTAIN, Color(0.2, 0.25, 0.3))
		h.beam(Vector3(0, 0.5, 2), Vector3(0, 0.9, 8), 0.5, col, CityMesh.PLAIN)
		h.beam(Vector3(0, 0.9, 7.6), Vector3(0, 2.6, 8.4), 0.4, col, CityMesh.PLAIN)
		for e: float in [-1.0, 1.0]:
			h.beam(Vector3(e, -1.7, -2), Vector3(e, -1.7, 2), 0.14, Color(0.2, 0.2, 0.2), CityMesh.PLAIN)
		h.box(Vector3(0, -1.2, -1.5), Vector3(0.4, 0.3, 0.4), CityMesh.LIGHT, Color(1, 0.95, 0.85))
		var f := _flier(h, Vector3([-150.0, 420.0][i], [235.0, 300.0][i], [350.0, -420.0][i]), [430.0, 600.0][i], [27.0, -34.0][i], 0.12)
		var rotor := MeshInstance3D.new()
		var rm := CityMesh.new()
		rm.beam(Vector3(-5.6, 0, 0), Vector3(5.6, 0, 0), 0.2, Color(0.1, 0.1, 0.1), CityMesh.PLAIN)
		rm.beam(Vector3(0, 0, -5.6), Vector3(0, 0, 5.6), 0.2, Color(0.1, 0.1, 0.1), CityMesh.PLAIN)
		rotor.mesh = rm.to_mesh()
		rotor.material_override = facade
		rotor.position.y = 1.6
		(f.node as Node3D).add_child(rotor)
		f["rotor"] = rotor
	var bl := CityMesh.new()
	var rows := 14
	for j in rows:
		var t0 := float(j) / rows
		var t1 := float(j + 1) / rows
		var r0 := 9.5 * pow(sin(PI * clampf(t0, 0.004, 0.996)), 0.62)
		var r1 := 9.5 * pow(sin(PI * clampf(t1, 0.004, 0.996)), 0.62)
		for i in 20:
			var a := TAU * i / 20.0
			var b := TAU * (i + 1) / 20.0
			var z0 := lerpf(-30, 30, t0)
			var z1 := lerpf(-30, 30, t1)
			var p := func(an: float, r: float, z: float) -> Vector3: return Vector3(cos(an) * r, sin(an) * r, z)
			var stripe := i in [0, 1, 9, 10] or j > 11
			bl.quad(p.call(b, r0, z0), p.call(a, r0, z0), p.call(a, r1, z1), p.call(b, r1, z1), Vector3(cos(a + 0.15), sin(a + 0.15), 0),
				Color(0.09, 0.17, 0.42) if stripe else Color(0.80, 0.77, 0.70), CityMesh.PLAIN, 1, 1, 0)
			var o := bl.v.size() - 4
			bl.idx.append_array([o, o + 1, o + 2, o, o + 2, o + 3])
	bl.box(Vector3(0, -10.4, -4), Vector3(3, 2.6, 9), CityMesh.RIBBON, Color(0.3, 0.3, 0.32), 1.0)
	for i in 4:
		var d := Vector3(cos(i * PI / 2 + PI / 4), sin(i * PI / 2 + PI / 4), 0)
		bl.beam(d * 4 + Vector3(0, 0, 21), d * 11 + Vector3(0, 0, 27), 2.2, Color(0.80, 0.38, 0.17), CityMesh.PLAIN)
	_flier(bl, Vector3(-80, 330, -60), 620, 9.0, 0.0)


func _flier(m: CityMesh, centre: Vector3, radius: float, spd: float, roll: float) -> Dictionary:
	var n := _mesh(m.to_mesh(), facade)
	var f := {"node": n, "centre": centre, "radius": radius, "speed": spd, "roll": roll, "a": randf() * TAU}
	_fliers.append(f)
	return f
