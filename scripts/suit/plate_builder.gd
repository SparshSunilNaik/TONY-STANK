class_name PlateBuilder
extends RefCounted
## Builds armor geometry: lofted limb cores plus bevelled plates that follow the
## same surface, slightly raised. Everything lands in one vertex-coloured
## surface so a whole limb segment is a single draw call.
##
## A "profile" is an Array of rings: [y, cx, cz, rx, rz, e], from bottom to top.
## e is the superellipse exponent (2 = round, 4+ = boxy). Angle 0 faces forward
## (-Z) and grows toward +X.

const CREASE := 0.72  # cosine; sharper edges than this stay hard

var mirror := false
var _v := PackedVector3Array()
var _c := PackedColorArray()
var _m := PackedVector2Array()   # metallic, roughness
var _g := PackedVector2Array()   # emission, part tint


static func sample(profile: Array, t: float) -> Array:
	var y0: float = profile[0][0]
	var y1: float = profile[-1][0]
	var y := lerpf(y0, y1, t)
	for i in profile.size() - 1:
		var a: Array = profile[i]
		var b: Array = profile[i + 1]
		if (y >= a[0] and y <= b[0]) or i == profile.size() - 2:
			var k := inverse_lerp(a[0], b[0], y) if b[0] != a[0] else 0.0
			var p: Array = profile[maxi(i - 1, 0)]
			var n: Array = profile[mini(i + 2, profile.size() - 1)]
			var out := [y]
			for j in range(1, 6):
				out.append(cubic_interpolate(a[j], b[j], p[j], n[j], clampf(k, 0.0, 1.0)))
			return out
	return profile[-1]


static func point(profile: Array, ang: float, t: float, lift := 0.0) -> Vector3:
	var r := sample(profile, t)
	var s := sin(ang)
	var c := cos(ang)
	var p: float = 2.0 / r[5]
	var x: float = signf(s) * pow(absf(s), p) * (r[3] + lift)
	var z: float = -signf(c) * pow(absf(c), p) * (r[4] + lift)
	return Vector3(r[1] + x, r[0], r[2] + z)


## Closed limb core.
func loft(profile: Array, mat: Array, segs := 20, rows := 8, cap := true) -> void:
	if Lean.on:
		segs = maxi(8, segs / 2)
		rows = maxi(2, rows / 2)
	var rings: Array[PackedVector3Array] = []
	for j in rows + 1:
		var ring := PackedVector3Array()
		for i in segs:
			ring.append(point(profile, TAU * i / segs, float(j) / rows))
		rings.append(ring)
	for j in rows:
		for i in segs:
			var k := (i + 1) % segs
			_quad(rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i], mat, _axis(profile, (j + 0.5) / rows))
	if cap:
		for e in [0, rows]:
			var mid := _axis(profile, float(e) / rows)
			var inside := _axis(profile, 0.5)
			for i in segs:
				_tri(rings[e][i], rings[e][(i + 1) % segs], mid, mat, inside)


## Raised, bevelled plate. a0/a1 and t0/t1 are the angular and lengthwise
## extents; `taper` pulls the angular extents in toward the t1 end and `vee`
## pushes the centre of the edges lengthwise, giving chevrons.
func plate(profile: Array, a0: float, a1: float, t0: float, t1: float, lift: float, mat: Array,
		taper := 0.0, vee0 := 0.0, vee1 := 0.0, bevel := 0.006, nu := 8, nv := 5) -> void:
	a0 = deg_to_rad(a0)
	a1 = deg_to_rad(a1)
	var length: float = absf(profile[-1][0] - profile[0][0])
	var girth := 0.12
	for r: Array in profile:
		girth = maxf(girth, (r[3] + r[4]) * 0.5)
	var bu := clampf(bevel / (girth * absf(a1 - a0)), 0.0, 0.2)
	var bv := clampf(bevel / maxf(length * absf(t1 - t0), 0.001), 0.0, 0.2)
	if Lean.on:
		nu = maxi(2, roundi(nu * 0.45))
		nv = maxi(1, roundi(nv * 0.45))
	# Lean plates drop the vertical lip and keep the sloped bevel.
	var lip := [] if Lean.on else [0.0]
	var us := [0.0] + lip + [bu]
	for i in range(1, nu):
		us.append(lerpf(bu, 1.0 - bu, float(i) / nu))
	us.append_array([1.0 - bu, 1.0] + ([] if Lean.on else [1.0]))
	var vs := [0.0] + lip + [bv]
	for i in range(1, nv):
		vs.append(lerpf(bv, 1.0 - bv, float(i) / nv))
	vs.append_array([1.0 - bv, 1.0] + ([] if Lean.on else [1.0]))
	var last_u := us.size() - 1
	var last_v := vs.size() - 1
	var grid: Array[PackedVector3Array] = []
	for j in vs.size():
		var row := PackedVector3Array()
		for i in us.size():
			var u: float = us[i]
			var v: float = vs[j]
			var side := absf(u * 2.0 - 1.0)
			var tt := lerpf(t0 + vee0 * (1.0 - side), t1 + vee1 * (1.0 - side), v)
			var mid := (a0 + a1) * 0.5
			var ang := lerpf(a0, a1, u)
			ang = mid + (ang - mid) * (1.0 - taper * v)
			var h := lift
			if i == 0 or j == 0 or i == last_u or j == last_v:
				h = -0.004
			elif not Lean.on and (i == 1 or j == 1 or i == last_u - 1 or j == last_v - 1):
				h = lift - bevel * 0.8
			row.append(point(profile, ang, clampf(tt, 0.0, 1.0), h))
		grid.append(row)
	for j in last_v:
		for i in last_u:
			_quad(grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i], mat,
				_axis(profile, lerpf(t0, t1, 0.5)))


## Rounded box, optionally oriented.
func block(centre: Vector3, size: Vector3, mat: Array, e := 5.0, rot := Vector3.ZERO, shrink_top := 1.0,
		shrink_bottom := 1.0, segs := 16) -> void:
	if Lean.on:
		segs = 8 if maxf(size.x, maxf(size.y, size.z)) > 0.06 else 4
	var h := size.y * 0.5
	var b := minf(h, minf(size.x, size.z) * 0.5) * 0.28
	var bx := size.x * 0.5
	var bz := size.z * 0.5
	var rows := [
		[-h, 0.0, 0.0, bx * shrink_bottom - b, bz * shrink_bottom - b, e],
		[-h + b, 0.0, 0.0, bx * shrink_bottom, bz * shrink_bottom, e],
		[h - b, 0.0, 0.0, bx * shrink_top, bz * shrink_top, e],
		[h, 0.0, 0.0, bx * shrink_top - b, bz * shrink_top - b, e]]
	if Lean.on:
		rows = [rows[1], rows[2]]
		rows[0][0] = -h
		rows[1][0] = h
	var last := rows.size() - 1
	var basis := Basis.from_euler(rot * (PI / 180.0))
	var rings: Array[PackedVector3Array] = []
	for r: Array in rows:
		var ring := PackedVector3Array()
		var p: float = 2.0 / e
		for i in segs:
			var a := TAU * (i + 0.5) / segs
			ring.append(centre + basis * Vector3(
				signf(sin(a)) * pow(absf(sin(a)), p) * r[3], r[0], -signf(cos(a)) * pow(absf(cos(a)), p) * r[4]))
		rings.append(ring)
	for j in last:
		for i in segs:
			var k := (i + 1) % segs
			_quad(rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i], mat, centre)
	for e2: int in [0, last]:
		var c := centre + basis * Vector3(0, rows[e2][0], 0)
		for i in segs:
			_tri(rings[e2][i], rings[e2][(i + 1) % segs], c, mat, centre)


## Cylinder, cone or nozzle along `axis`. r0 at the base, r1 at the tip.
func tube(base: Vector3, axis: Vector3, r0: float, r1: float, mat: Array, segs := 18, hollow := 0.0,
		inner: Array = []) -> void:
	if Lean.on:
		segs = maxi(6, segs / 2)
	var y := axis.normalized()
	var x := y.cross(Vector3(0.31, 0.77, 0.55)).normalized()
	var z := x.cross(y)
	var centre := base + axis * 0.5
	for i in segs:
		var a := TAU * i / segs
		var b := TAU * (i + 1) / segs
		var da := x * cos(a) + z * sin(a)
		var db := x * cos(b) + z * sin(b)
		_quad(base + da * r0, base + db * r0, base + axis + db * r1, base + axis + da * r1, mat, centre)
		_tri(base + da * r0, base + db * r0, base, mat, centre)
		if hollow > 0.0:
			var ri := r1 * hollow
			var floor_c := base + axis * 0.45
			_quad(base + axis + da * r1, base + axis + db * r1, base + axis + db * ri, base + axis + da * ri, mat, base)
			_quad(base + axis + da * ri, base + axis + db * ri, floor_c + db * ri * 0.8, floor_c + da * ri * 0.8,
				mat, base + axis * 0.7, true)
			_tri(floor_c + da * ri * 0.8, floor_c + db * ri * 0.8, floor_c, inner if inner else mat, base)
		else:
			_tri(base + axis + da * r1, base + axis + db * r1, base + axis, mat, centre)


## Flat polygon extruded along `thick`, thinner toward the outline.
func blade(outline: PackedVector3Array, thick: Vector3, mat: Array, edge := 0.25) -> void:
	var c := Vector3.ZERO
	for p in outline:
		c += p
	c /= outline.size()
	var n := outline.size()
	for i in n:
		var a := outline[i]
		var b := outline[(i + 1) % n]
		var ia := a.lerp(c, 0.22)
		var ib := b.lerp(c, 0.22)
		for s: float in [1.0, -1.0]:
			_quad(a + thick * s * edge, b + thick * s * edge, ib + thick * s, ia + thick * s, mat, c)
			_tri(ia + thick * s, ib + thick * s, c + thick * s, mat, c)
		_quad(a - thick * edge, b - thick * edge, b + thick * edge, a + thick * edge, mat, c)


func commit() -> ArrayMesh:
	var n := _v.size()
	var face := PackedVector3Array()
	face.resize(n / 3)
	var at := {}
	for f in n / 3:
		var fn := (_v[f * 3 + 2] - _v[f * 3]).cross(_v[f * 3 + 1] - _v[f * 3])
		face[f] = fn
		for k in 3:
			var key := Vector3i((_v[f * 3 + k] * 20000.0).round())
			if not at.has(key):
				at[key] = PackedInt32Array()
			at[key].append(f)
	var normals := PackedVector3Array()
	normals.resize(n)
	for f in n / 3:
		var fu := face[f].normalized()
		for k in 3:
			var sum := Vector3.ZERO
			for o: int in at[Vector3i((_v[f * 3 + k] * 20000.0).round())]:
				if face[o].normalized().dot(fu) > CREASE:
					sum += face[o]
			normals[f * 3 + k] = sum.normalized() if sum.length_squared() > 0.0 else fu
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_COLOR] = _c
	arr[Mesh.ARRAY_TEX_UV] = _g
	arr[Mesh.ARRAY_TEX_UV2] = _m
	var mesh := ArrayMesh.new()
	if n > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if Lean.on and n > 0:
		var st := SurfaceTool.new()   # shared corners are transformed once
		st.create_from(mesh, 0)
		st.index()
		st.optimize_indices_for_cache()
		return st.commit()
	return mesh


func _axis(profile: Array, t: float) -> Vector3:
	var r := sample(profile, t)
	return Vector3(r[1], r[0], r[2])


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, mat: Array, inside: Vector3, invert := false) -> void:
	_tri(a, b, c, mat, inside, invert)
	_tri(a, c, d, mat, inside, invert)


## Winding is derived from which side faces away from `inside`.
func _tri(a: Vector3, b: Vector3, c: Vector3, mat: Array, inside: Vector3, invert := false) -> void:
	var fn := (c - a).cross(b - a)
	if fn.length_squared() < 1e-16:
		return
	if (fn.dot((a + b + c) / 3.0 - inside) < 0.0) != invert:
		var s := b
		b = c
		c = s
	if mirror:
		a.x = -a.x
		b.x = -b.x
		c.x = -c.x
		var s2 := b
		b = c
		c = s2
	_v.append_array([a, b, c])
	for i in 3:
		_c.append(mat[0])
		_m.append(Vector2(mat[1], mat[2]))
		_g.append(Vector2(mat[3], 0.0))
