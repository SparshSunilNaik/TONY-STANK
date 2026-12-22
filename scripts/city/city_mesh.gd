class_name CityMesh
extends RefCounted
## Accumulates city geometry into raw arrays. Holds no engine objects, so
## chunks can be generated off the main thread.

enum { PLAIN = 0, PUNCHED = 1, CURTAIN = 2, RIBBON = 3, PIERS = 4, BRICK = 5, SHOP = 6, LIGHT = 13, METAL = 14 }

## Window cell size in metres (width, floor height) per facade style.
const CELL := {PLAIN: Vector2(4, 4), PUNCHED: Vector2(3.2, 3.6), CURTAIN: Vector2(2.0, 3.9), RIBBON: Vector2(3.6, 3.8),
	PIERS: Vector2(2.7, 3.7), BRICK: Vector2(2.9, 3.2), SHOP: Vector2(4.2, 5.0), LIGHT: Vector2(4, 4), METAL: Vector2(4, 4)}

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var idx := PackedInt32Array()
var bulk := PackedInt32Array()    # lean mode: [first index, end] pairs of the main volumes


func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, nm: Vector3, col: Color, style: int, uw: float, vh: float, seed: float) -> void:
	var o := v.size()
	v.append_array([a, b, cc, d])
	var k := Color(col.r, col.g, col.b, style / 16.0)
	for i in 4:
		n.append(nm)
		c.append(k)
		uv2.append(Vector2(seed, 0))
	uv.append_array([Vector2(0, 0), Vector2(uw, 0), Vector2(uw, vh), Vector2(0, vh)])
	idx.append_array([o, o + 2, o + 1, o, o + 3, o + 2])


## Extrudes a polygon (counter-clockwise seen from above, +Z down the page).
func prism(poly: PackedVector2Array, y0: float, y1: float, style: int, col: Color, seed: float, top_scale := 1.0,
		twist := 0.0, cap_col := Color(0.20, 0.20, 0.21), cap := true, centre := Vector2.ZERO) -> PackedVector2Array:
	var cell: Vector2 = CELL[style]
	var top := PackedVector2Array()
	for p in poly:
		top.append((p - centre).rotated(twist) * top_scale + centre)
	var floors := maxf(1.0, roundf((y1 - y0) / cell.y))
	var m := poly.size()
	var first := idx.size()
	for i in m:
		var j := (i + 1) % m
		var a := Vector3(poly[i].x, y0, poly[i].y)
		var b := Vector3(poly[j].x, y0, poly[j].y)
		var d := Vector3(top[i].x, y1, top[i].y)
		var e := Vector3(top[j].x, y1, top[j].y)
		var nm := (b - a).cross(d - a).normalized()
		quad(a, b, e, d, nm, col, style, maxf(1.0, roundf(a.distance_to(b) / cell.x)), floors, seed + i * 0.37)
	if cap:
		var o := v.size()
		var k := Color(cap_col.r, cap_col.g, cap_col.b, 0.0)
		for p in top:
			v.append(Vector3(p.x, y1, p.y))
			n.append(Vector3.UP)
			c.append(k)
			uv.append(p)
			uv2.append(Vector2(seed, 0))
		for i in range(1, m - 1):
			idx.append_array([o, o + i + 1, o + i])
	if Lean.on and y1 - y0 > 4.0 and _span(poly) > 7.0:
		bulk.append_array([first, idx.size()])
	return top


static func _span(poly: PackedVector2Array) -> float:
	var r := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		r = r.expand(p)
	return minf(r.size.x, r.size.y)


func box(centre: Vector3, size: Vector3, style: int, col: Color, seed := 0.0, yaw := 0.0) -> void:
	var p := rect(centre.x, centre.z, size.x, size.z, yaw)
	prism(p, centre.y - size.y * 0.5, centre.y + size.y * 0.5, style, col, seed, 1.0, 0.0, col)


## Box between two points, for cables, girders and rails.
func beam(a: Vector3, b: Vector3, w: float, col: Color, style := METAL) -> void:
	var f := (b - a).normalized()
	var s := f.cross(Vector3.UP if absf(f.y) < 0.95 else Vector3.RIGHT).normalized() * w * 0.5
	var u := s.cross(f).normalized() * w * 0.5
	var cs := [s + u, -s + u, -s - u, s - u]
	for i in 4:
		var p: Vector3 = cs[i]
		var q: Vector3 = cs[(i + 1) % 4]
		var nm := ((p + q) * 0.5).normalized()
		if Lean.on:   # one winding, chosen to face outward
			if (q - p).cross(b - a).dot(nm) > 0.0:
				quad(a + p, a + q, b + q, b + p, nm, col, style, 1, 1, 0)
			else:
				quad(a + q, a + p, b + p, b + q, nm, col, style, 1, 1, 0)
			continue
		quad(a + p, a + q, b + q, b + p, nm, col, style, 1, 1, 0)
		# Emit both windings: beams are thin and this keeps them simple.
		var o := v.size() - 4
		idx.append_array([o, o + 1, o + 2, o, o + 2, o + 3])


static func rect(x: float, z: float, w: float, d: float, yaw := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in [Vector2(-w, -d), Vector2(-w, d), Vector2(w, d), Vector2(w, -d)]:
		out.append((p * 0.5).rotated(yaw) + Vector2(x, z))
	return out


static func chamfer(x: float, z: float, w: float, d: float, cut: float) -> PackedVector2Array:
	var a := w * 0.5
	var b := d * 0.5
	return PackedVector2Array([Vector2(x - a, z - b + cut), Vector2(x - a, z + b - cut), Vector2(x - a + cut, z + b), Vector2(x + a - cut, z + b),
		Vector2(x + a, z + b - cut), Vector2(x + a, z - b + cut), Vector2(x + a - cut, z - b), Vector2(x - a + cut, z - b)])


static func ngon(x: float, z: float, r: float, sides: int, phase := 0.0) -> PackedVector2Array:
	sides = Lean.sides(sides)
	var out := PackedVector2Array()
	for i in sides:
		var a := -TAU * i / sides + phase
		out.append(Vector2(x + cos(a) * r, z + sin(a) * r))
	return out


## Lean mode: just the main volumes, or everything else.
func part(main: bool) -> ArrayMesh:
	var out := CityMesh.new()
	var spans := bulk
	if not main:   # the gaps between the main volumes
		spans = PackedInt32Array([0])
		spans.append_array(bulk)
		spans.append(idx.size())
	for i in range(0, spans.size(), 2):
		var span := idx.slice(spans[i], spans[i + 1])
		if span.is_empty():
			continue
		var lo := span[0]
		var hi := lo
		for k in span:
			lo = mini(lo, k)
			hi = maxi(hi, k)
		var shift := out.v.size() - lo
		out.v.append_array(v.slice(lo, hi + 1))
		out.n.append_array(n.slice(lo, hi + 1))
		out.c.append_array(c.slice(lo, hi + 1))
		out.uv.append_array(uv.slice(lo, hi + 1))
		out.uv2.append_array(uv2.slice(lo, hi + 1))
		for k in span:
			out.idx.append(k + shift)
	return out.to_mesh()


func to_mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	if v.is_empty():
		return m
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
