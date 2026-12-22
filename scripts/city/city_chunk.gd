class_name CityChunk
extends RefCounted
## Generates one city block: buildings, roof equipment, landmarks, trees and
## collision boxes. Runs on a worker thread; CityWorld turns it into nodes.

var block := Vector2i.ZERO
var landmark := false            # park and named towers keep full detail at any distance
var mesh := CityMesh.new()      # buildings, always drawn
var props := CityMesh.new()     # roof clutter and street furniture, near only
var boxes: Array[Array] = []    # [Transform3D, size]
var trees: Array[Transform3D] = []
var steam: Array[Vector3] = []
var beacons: Array[Vector3] = []
var rng := RandomNumberGenerator.new()

const WALLS := [Color(0.52, 0.46, 0.39), Color(0.60, 0.57, 0.52), Color(0.42, 0.36, 0.31), Color(0.66, 0.60, 0.50),
	Color(0.36, 0.37, 0.39), Color(0.55, 0.50, 0.47), Color(0.70, 0.67, 0.62)]
const BRICKS := [Color(0.36, 0.17, 0.12), Color(0.43, 0.24, 0.17), Color(0.30, 0.16, 0.13), Color(0.50, 0.38, 0.28), Color(0.40, 0.31, 0.26)]
const GLASS := [Color(0.20, 0.32, 0.40), Color(0.16, 0.26, 0.30), Color(0.30, 0.36, 0.40), Color(0.34, 0.30, 0.26), Color(0.14, 0.30, 0.32), Color(0.22, 0.24, 0.34)]


func generate(b: Vector2i) -> void:
	block = b
	rng.seed = hash([CityPlan.SEED, b.x, b.y])
	var c := CityPlan.block_centre(b)
	var size := CityPlan.PITCH - CityPlan.ROAD * 2.0
	var k := CityPlan.kind(b)
	landmark = k != CityPlan.Kind.NORMAL
	if k == CityPlan.Kind.PARK:
		_park(c)
		return
	# Sidewalk slab.
	mesh.prism(CityMesh.chamfer(c.x, c.y, size.x, size.y, 3.0), -0.5, 0.16, CityMesh.PLAIN, Color(0.36, 0.35, 0.34), 0.0, 1.0, 0.0, Color(0.36, 0.35, 0.34))
	for i in 4:  # street trees
		if rng.randf() < 0.7:
			var side := -1.0 if i % 2 == 0 else 1.0
			_tree(Vector3(c.x + side * (size.x * 0.5 - 1.8), 0.1, c.y + rng.randf_range(-0.42, 0.42) * size.y), rng.randf_range(0.6, 0.9))
	var lot := size - Vector2.ONE * CityPlan.WALK * 2.0
	match k:
		CityPlan.Kind.HOME: _home(c)
		CityPlan.Kind.SPIRE: _spire(c)
		CityPlan.Kind.HALO: _halo(c)
		CityPlan.Kind.TWINS: _twins(c)
		CityPlan.Kind.CLOCK: _clock(c)
		CityPlan.Kind.STADIUM: _stadium(c)
		CityPlan.Kind.CRANE: _construction(c)
		CityPlan.Kind.PLAZA: _plaza(c, lot)
		_: _lots(Rect2(c - lot * 0.5, lot))


# --- Ordinary blocks -------------------------------------------------------

func _lots(r: Rect2) -> void:
	var h := CityPlan.skyline(r.get_center())
	var parcels: Array[Rect2] = []
	_split(r, 58.0 if h > 110.0 else (42.0 if h > 55.0 else 30.0), parcels)
	for p in parcels:
		var hh := h * rng.randf_range(0.42, 1.25)
		if rng.randf() < 0.10:
			hh *= 1.45
		if rng.randf() < 0.05 and h < 120.0:
			_pocket_park(p)
			continue
		_building(p.grow(-rng.randf_range(0.0, 1.6)), maxf(hh, 11.0), h)


func _split(r: Rect2, target: float, out: Array[Rect2]) -> void:
	var longest := maxf(r.size.x, r.size.y)
	if longest < target * 1.35 or (longest < target * 1.8 and rng.randf() < 0.35):
		out.append(r)
		return
	var t := rng.randf_range(0.38, 0.62)
	if r.size.x > r.size.y:
		var w := r.size.x * t
		_split(Rect2(r.position, Vector2(w, r.size.y)), target, out)
		_split(Rect2(r.position + Vector2(w, 0), Vector2(r.size.x - w, r.size.y)), target, out)
	else:
		var d := r.size.y * t
		_split(Rect2(r.position, Vector2(r.size.x, d)), target, out)
		_split(Rect2(r.position + Vector2(0, d), Vector2(r.size.x, r.size.y - d)), target, out)


func _building(r: Rect2, h: float, district: float) -> void:
	var seed := rng.randf() * 100.0
	var c := r.get_center()
	var w := r.size.x
	var d := r.size.y
	var small := minf(w, d)
	var tall := h > 70.0
	if not tall and district < 75.0:
		_walkup(c, w, d, h, seed)
		return
	# Podium with shopfronts.
	var style: int = [CityMesh.PUNCHED, CityMesh.CURTAIN, CityMesh.CURTAIN, CityMesh.RIBBON, CityMesh.PIERS, CityMesh.PIERS][rng.randi() % 6]
	var col: Color = (GLASS if style == CityMesh.CURTAIN else WALLS)[rng.randi() % (6 if style == CityMesh.CURTAIN else 7)]
	col = col.lerp(Color(0.5, 0.45, 0.4), rng.randf() * 0.15) * rng.randf_range(0.85, 1.1)
	mesh.prism(CityMesh.rect(c.x, c.y, w, d), 0.1, 5.2, CityMesh.SHOP, col * 0.7, seed)
	var shape := rng.randf()
	var y := 5.2
	if not tall:
		var top := _tier(CityMesh.rect(c.x, c.y, w, d), Vector2(w, d), c, y, h, style, col, seed)
		_roof(c, Vector2(w, d), top, seed, col)
	elif shape < 0.40:
		# Setback tower.
		var size := Vector2(w, d)
		var steps := rng.randi_range(2, 4)
		for i in steps:
			var y1 := lerpf(y, h, [0.45, 0.6, 0.65, 1.0][i + 4 - steps] if i < steps - 1 else 1.0)
			_tier(CityMesh.rect(c.x, c.y, size.x, size.y), size, c, y, y1, style, col, seed + i)
			_parapet(c, size, y1, col)
			y = y1
			if i < steps - 1:
				size *= rng.randf_range(0.66, 0.84)
		if rng.randf() < 0.4:
			_crown(c, size, h, col, style, seed)
		else:
			_roof(c, size, h, seed, col)
	elif shape < 0.62:
		var size2 := Vector2(w, d) * rng.randf_range(0.82, 0.96)
		_tier(CityMesh.chamfer(c.x, c.y, size2.x, size2.y, small * rng.randf_range(0.12, 0.24)), size2 * 0.95, c, y, h, style, col, seed)
		_roof(c, size2 * 0.75, h, seed, col)
	elif shape < 0.74 and small > 26.0:
		var rad := small * 0.47
		mesh.prism(CityMesh.ngon(c.x, c.y, rad, 22), y, h, style, col, seed)
		_solid(Vector3(c.x, h * 0.5, c.y), Vector3(rad * 1.5, h, rad * 1.5))
		_solid(Vector3(c.x, h * 0.5, c.y), Vector3(rad * 1.5, h, rad * 1.5), PI / 4)
		_roof(c, Vector2.ONE * rad * 1.2, h, seed, col)
	elif shape < 0.88:
		# Two offset slabs of different height.
		var along := w > d
		var s1 := Vector2(w * (0.55 if along else 0.94), d * (0.94 if along else 0.55))
		var off := Vector2(w * 0.21 if along else 0.0, 0.0 if along else d * 0.21)
		_tier(CityMesh.rect(c.x - off.x, c.y - off.y, s1.x, s1.y), s1, c - off, y, h, style, col, seed)
		_roof(c - off, s1, h, seed, col)
		var h2 := h * rng.randf_range(0.55, 0.82)
		_tier(CityMesh.rect(c.x + off.x, c.y + off.y, s1.x * 0.8, s1.y * 0.8), s1 * 0.8, c + off, y, h2, style, col * 0.88, seed + 3.0)
		_roof(c + off, s1 * 0.7, h2, seed, col)
	else:
		# Tapered shaft.
		var ts := rng.randf_range(0.55, 0.8)
		mesh.prism(CityMesh.rect(c.x, c.y, w * 0.94, d * 0.94), y, h, style, col, seed, ts, 0.0, Color(0.2, 0.2, 0.21), true, c)
		for i in 4:
			var t := (i + 0.5) / 4.0
			var k := lerpf(0.94, 0.94 * ts, t)
			_solid(Vector3(c.x, lerpf(y, h, t), c.y), Vector3(w * k, (h - y) / 4.0, d * k))
		_roof(c, Vector2(w, d) * ts * 0.9, h, seed, col)
	if h > 150.0:
		beacons.append(Vector3(c.x, h + 3.0, c.y))


func _tier(poly: PackedVector2Array, size: Vector2, c: Vector2, y0: float, y1: float, style: int, col: Color, seed: float) -> float:
	mesh.prism(poly, y0, y1, style, col, seed)
	_solid(Vector3(c.x, (y0 + y1) * 0.5, c.y), Vector3(size.x, y1 - y0, size.y))
	return y1


func _walkup(c: Vector2, w: float, d: float, h: float, seed: float) -> void:
	var brick := rng.randf() < 0.75
	var col: Color = BRICKS[rng.randi() % 5] if brick else WALLS[rng.randi() % 7]
	h = roundf(h / 3.2) * 3.2
	var style := CityMesh.BRICK if brick else CityMesh.PUNCHED
	if rng.randf() < 0.35 and minf(w, d) > 22.0:
		# Courtyard: a low wing and a taller bar.
		_tier(CityMesh.rect(c.x - w * 0.22, c.y, w * 0.54, d), Vector2(w * 0.54, d), Vector2(c.x - w * 0.22, c.y), 0.1, h, style, col, seed)
		_roof(Vector2(c.x - w * 0.22, c.y), Vector2(w * 0.54, d), h, seed, col)
		var h2 := maxf(h * 0.6, 7.0)
		_tier(CityMesh.rect(c.x + w * 0.26, c.y - d * 0.2, w * 0.42, d * 0.55), Vector2(w * 0.42, d * 0.55), Vector2(c.x + w * 0.26, c.y - d * 0.2), 0.1, h2, style, col * 1.08, seed)
		_parapet(Vector2(c.x + w * 0.26, c.y - d * 0.2), Vector2(w * 0.42, d * 0.55), h2, col)
	else:
		mesh.prism(CityMesh.rect(c.x, c.y, w, d), 0.1, 4.2, CityMesh.SHOP, col * 0.8, seed)
		_tier(CityMesh.rect(c.x, c.y, w, d), Vector2(w, d), c, 4.2, h, style, col, seed)
		_solid(Vector3(c.x, 2.1, c.y), Vector3(w, 4.2, d))
		mesh.box(Vector3(c.x, h - 0.5, c.y), Vector3(w + 0.9, 0.7, d + 0.9), CityMesh.PLAIN, col * 0.75)
		_roof(c, Vector2(w, d), h, seed, col)


# --- Roofs -----------------------------------------------------------------

func _parapet(c: Vector2, s: Vector2, y: float, col: Color) -> void:
	var k := col * 0.8
	for e: float in [-1.0, 1.0]:
		props.box(Vector3(c.x + e * (s.x * 0.5 - 0.2), y + 0.3, c.y), Vector3(0.4, 0.6, s.y), CityMesh.PLAIN, k)
		props.box(Vector3(c.x, y + 0.3, c.y + e * (s.y * 0.5 - 0.2)), Vector3(s.x, 0.6, 0.4), CityMesh.PLAIN, k)


func _roof(c: Vector2, s: Vector2, y: float, seed: float, col: Color) -> void:
	_parapet(c, s, y, col)
	var small := minf(s.x, s.y)
	if small < 9.0:
		return
	# Stair and lift bulkhead in one corner keeps the middle clear for landing.
	var q := Vector2(1.0 if rng.randf() < 0.5 else -1.0, 1.0 if rng.randf() < 0.5 else -1.0)
	var bs := Vector3(small * 0.24, rng.randf_range(2.6, 4.5), small * 0.2)
	var bp := Vector3(c.x + q.x * (s.x * 0.5 - bs.x * 0.75), y + bs.y * 0.5, c.y + q.y * (s.y * 0.5 - bs.z * 0.8))
	mesh.box(bp, bs, CityMesh.PLAIN, col * 0.85)
	_solid(bp, bs)
	var kit := rng.randf()
	if y < 130.0 and kit < 0.42:
		_water_tower(Vector3(c.x - q.x * s.x * 0.29, y, c.y + q.y * s.y * 0.26))
	elif kit < 0.62 and small > 20.0:
		# Helipad.
		props.prism(CityMesh.ngon(c.x, c.y, small * 0.27, 24), y, y + 0.12, CityMesh.PLAIN, Color(0.28, 0.29, 0.30), 0.0, 1.0, 0.0, Color(0.17, 0.18, 0.20))
		props.prism(CityMesh.ngon(c.x, c.y, small * 0.22, 24), y, y + 0.14, CityMesh.PLAIN, Color(0.7, 0.55, 0.2), 0.0, 1.0, 0.0, Color(0.68, 0.52, 0.18))
		props.prism(CityMesh.ngon(c.x, c.y, small * 0.20, 24), y, y + 0.16, CityMesh.PLAIN, Color(0.17, 0.18, 0.20), 0.0, 1.0, 0.0, Color(0.17, 0.18, 0.20))
		for e: float in [-1.0, 1.0]:
			props.box(Vector3(c.x + e * small * 0.07, y + 0.12, c.y), Vector3(small * 0.03, 0.12, small * 0.2), CityMesh.PLAIN, Color(0.75, 0.75, 0.72))
		props.box(Vector3(c.x, y + 0.12, c.y), Vector3(small * 0.12, 0.12, small * 0.03), CityMesh.PLAIN, Color(0.75, 0.75, 0.72))
	for i in rng.randi_range(1, 4):  # air handlers with fans
		var hs := Vector3(rng.randf_range(1.8, 4.2), rng.randf_range(1.2, 2.2), rng.randf_range(1.6, 3.0))
		var hp := Vector3(c.x + q.x * rng.randf_range(-0.05, 0.36) * s.x, y + hs.y * 0.5 + 0.2, c.y - q.y * rng.randf_range(0.26, 0.38) * s.y)
		props.box(hp, hs, CityMesh.METAL, Color(0.42, 0.43, 0.44))
		props.prism(CityMesh.ngon(hp.x, hp.z, minf(hs.x, hs.z) * 0.36, 10), hp.y + hs.y * 0.5, hp.y + hs.y * 0.5 + 0.25, CityMesh.PLAIN, Color(0.12, 0.12, 0.13), 0.0, 1.0, 0.0, Color(0.08, 0.08, 0.09))
		_solid(hp, hs)
		if i == 0 and rng.randf() < 0.22:
			steam.append(hp + Vector3(0, hs.y * 0.5, 0))
	if rng.randf() < 0.35:
		var ah := rng.randf_range(5.0, 11.0) + y * 0.05
		var ap := Vector3(bp.x, y + bs.y, bp.z)
		props.beam(ap, ap + Vector3(0, ah, 0), 0.16, Color(0.5, 0.5, 0.5))
		for i in 3:
			props.beam(ap + Vector3(-0.9 + i * 0.2, ah * (0.5 + i * 0.17), 0), ap + Vector3(0.9 - i * 0.2, ah * (0.5 + i * 0.17), 0), 0.09, Color(0.5, 0.5, 0.5))


func _water_tower(p: Vector3) -> void:
	var r := rng.randf_range(1.5, 2.2)
	var hgt := r * 1.9
	var legs := 3.2
	var wood := Color(0.30, 0.20, 0.13) * rng.randf_range(0.8, 1.2)
	for i in 4:
		var a := TAU * i / 4.0 + 0.78
		var o := Vector3(cos(a), 0, sin(a)) * r * 0.75
		props.beam(p + o, p + o + Vector3(0, legs, 0), 0.22, Color(0.2, 0.2, 0.2))
		var o2 := Vector3(cos(a + PI / 2), 0, sin(a + PI / 2)) * r * 0.75
		props.beam(p + o + Vector3(0, 0.3, 0), p + o2 + Vector3(0, legs - 0.2, 0), 0.09, Color(0.2, 0.2, 0.2))
	props.prism(CityMesh.ngon(p.x, p.z, r, 14), p.y + legs, p.y + legs + hgt, CityMesh.PLAIN, wood, 0.0, 0.95, 0.0, wood, true, Vector2(p.x, p.z))
	props.prism(CityMesh.ngon(p.x, p.z, r * 1.08, 14), p.y + legs + hgt, p.y + legs + hgt + r * 0.8, CityMesh.PLAIN, wood * 0.7, 0.0, 0.05, 0.0, wood, true, Vector2(p.x, p.z))
	for t: float in [0.2, 0.5, 0.8]:
		props.prism(CityMesh.ngon(p.x, p.z, r * 1.015, 14), p.y + legs + hgt * t, p.y + legs + hgt * t + 0.1, CityMesh.METAL, Color(0.25, 0.25, 0.25), 0.0)
	_solid(p + Vector3(0, legs * 0.5 + hgt * 0.6, 0), Vector3(r * 1.7, legs + hgt * 1.2, r * 1.7))


func _crown(c: Vector2, s: Vector2, y: float, col: Color, style: int, seed: float) -> void:
	var steps := 4
	var yy := y
	for i in steps:
		var k := 1.0 - (i + 1) * 0.19
		var hh := s.x * 0.16
		_tier(CityMesh.rect(c.x, c.y, s.x * k, s.y * k), s * k, c, yy, yy + hh, CityMesh.PIERS if style != CityMesh.CURTAIN else style, col, seed + i)
		yy += hh
	var sp := s.x * 0.9 + 8.0
	mesh.prism(CityMesh.ngon(c.x, c.y, s.x * 0.09, 8), yy, yy + sp, CityMesh.METAL, Color(0.55, 0.5, 0.42), 0.0, 0.08, 0.0, Color.GRAY, true, c)
	_solid(Vector3(c.x, yy + sp * 0.4, c.y), Vector3(s.x * 0.12, sp * 0.8, s.x * 0.12))
	mesh.prism(CityMesh.rect(c.x, c.y, s.x * 0.84, s.y * 0.84), y + 0.02, y + 0.5, CityMesh.LIGHT, Color(1.0, 0.75, 0.45), 0.0)


func _tree(p: Vector3, s: float) -> void:
	trees.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.85, 1.25), s)), p))


func _pocket_park(r: Rect2) -> void:
	var c := r.get_center()
	mesh.prism(CityMesh.rect(c.x, c.y, r.size.x - 2, r.size.y - 2), 0.1, 0.35, CityMesh.PLAIN, Color(0.4, 0.38, 0.35), 0.0, 1.0, 0.0, Color(0.13, 0.19, 0.07))
	for i in 9:
		_tree(Vector3(c.x + rng.randf_range(-0.4, 0.4) * r.size.x, 0.3, c.y + rng.randf_range(-0.4, 0.4) * r.size.y), rng.randf_range(0.7, 1.2))


# --- Landmarks -------------------------------------------------------------

func _solid(c: Vector3, s: Vector3, yaw := 0.0) -> void:
	boxes.append([Transform3D(Basis(Vector3.UP, yaw), c), s])


## The Aerie: home tower with a cantilevered launch deck and a glass hangar.
func _home(c: Vector2) -> void:
	var dark := Color(0.13, 0.17, 0.22)
	var pad := CityPlan.home_pad()
	mesh.prism(CityMesh.rect(c.x, c.y, 78, 110), 0.1, 14, CityMesh.SHOP, Color(0.3, 0.3, 0.32), 3.0)
	_solid(Vector3(c.x, 7, c.y), Vector3(78, 14, 110))
	var body := CityMesh.chamfer(c.x + 6, c.y, 50, 72, 9)
	mesh.prism(body, 14, pad.y - 1.0, CityMesh.CURTAIN, dark, 11.0)
	_solid(Vector3(c.x + 6, pad.y * 0.5, c.y), Vector3(50, pad.y - 2.0, 72))
	for z: float in [-1.0, 1.0]:
		mesh.box(Vector3(c.x + 6, pad.y * 0.5, c.y + z * 25), Vector3(51.5, pad.y, 1.4), CityMesh.METAL, Color(0.62, 0.42, 0.28))
	# Deck.
	var deck := CityMesh.chamfer(c.x - 4, c.y, 84, 84, 16)
	mesh.prism(deck, pad.y - 2.4, pad.y, CityMesh.PLAIN, Color(0.24, 0.25, 0.28), 0.0, 1.0, 0.0, Color(0.21, 0.22, 0.25))
	_solid(Vector3(c.x - 4, pad.y - 1.2, c.y), Vector3(84, 2.4, 60))
	_solid(Vector3(c.x - 4, pad.y - 1.2, c.y), Vector3(60, 2.4, 84))
	mesh.prism(CityMesh.chamfer(c.x - 4, c.y, 84.6, 84.6, 16.2), pad.y - 0.9, pad.y - 0.6, CityMesh.LIGHT, Color(1.0, 0.60, 0.28), 0.0)
	# Launch markings: concentric rings and a chevron pointing out over the city.
	for i in 3:
		var rr := [9.0, 6.2, 3.0][i] as float
		mesh.prism(CityMesh.ngon(pad.x, pad.z, rr, 36), pad.y, pad.y + 0.03 + i * 0.012, CityMesh.LIGHT if i < 2 else CityMesh.PLAIN, Color(0.9, 0.48, 0.2), 0.0, 1.0, 0.0, Color(0.17, 0.18, 0.21))
		mesh.prism(CityMesh.ngon(pad.x, pad.z, rr - 0.35, 36), pad.y, pad.y + 0.036 + i * 0.012, CityMesh.PLAIN, Color(0.17, 0.18, 0.21), 0.0, 1.0, 0.0, Color(0.15, 0.16, 0.19))
	for i in 3:
		for e: float in [-1.0, 1.0]:
			mesh.box(Vector3(pad.x - 12.0 - i * 1.7, pad.y + 0.03, pad.z + e * 2.0), Vector3(0.6, 0.05, 4.6), CityMesh.LIGHT, Color(0.9, 0.48, 0.2), 0.0, e * 0.5)
	# Hangar.
	mesh.prism(CityMesh.chamfer(c.x + 22, c.y, 26, 56, 5), pad.y, pad.y + 11, CityMesh.CURTAIN, dark, 5.0, 0.92, 0.0, Color(0.2, 0.2, 0.22), true, Vector2(c.x + 22, c.y))
	_solid(Vector3(c.x + 22, pad.y + 5.5, c.y), Vector3(25, 11, 54))
	mesh.box(Vector3(c.x + 8.8, pad.y + 3.2, c.y), Vector3(0.6, 6.4, 13), CityMesh.LIGHT, Color(0.95, 0.72, 0.48))
	for z: float in [-1.0, 1.0]:
		mesh.prism(CityMesh.rect(c.x + 28, c.y + z * 18, 3.2, 14), pad.y + 11, pad.y + 40, CityMesh.METAL, Color(0.62, 0.42, 0.28), 0.0, 0.25, 0.0, Color.GRAY, true, Vector2(c.x + 30, c.y + z * 12))
		_solid(Vector3(c.x + 28, pad.y + 22, c.y + z * 16), Vector3(3, 24, 9))
	beacons.append(Vector3(c.x + 30, pad.y + 41, c.y + 12))


## Meridian Spire: a twisting hexagonal shaft, the tallest point in the city.
func _spire(c: Vector2) -> void:
	mesh.prism(CityMesh.ngon(c.x, c.y, 41, 6), 0.1, 12, CityMesh.SHOP, Color(0.35, 0.33, 0.3), 1.0)
	_solid(Vector3(c.x, 6, c.y), Vector3(68, 12, 68))
	var n := 26
	var top := 400.0
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var r0 := lerpf(33.0, 11.0, pow(t0, 1.25))
		var r1 := lerpf(33.0, 11.0, pow(t1, 1.25))
		var y0 := lerpf(12, top, t0)
		var y1 := lerpf(12, top, t1)
		mesh.prism(CityMesh.ngon(c.x, c.y, r0, 6, t0 * 2.4), y0, y1, CityMesh.CURTAIN, Color(0.36, 0.40, 0.44), 7.0 + i * 0.01, r1 / r0, 2.4 / n, Color(0.3, 0.3, 0.3), i == n - 1, c)
		_solid(Vector3(c.x, (y0 + y1) * 0.5, c.y), Vector3(r0 * 1.72, y1 - y0, r0 * 1.4), -t0 * 2.4)
		if i % 6 == 5:
			mesh.prism(CityMesh.ngon(c.x, c.y, r1 * 1.05, 6, t1 * 2.4), y1 - 0.6, y1 + 0.6, CityMesh.LIGHT, Color(1.0, 0.82, 0.6), 0.0)
	mesh.prism(CityMesh.ngon(c.x, c.y, 2.6, 8), top, top + 74, CityMesh.METAL, Color(0.7, 0.68, 0.62), 0.0, 0.1, 0.0, Color.GRAY, true, c)
	_solid(Vector3(c.x, top + 34, c.y), Vector3(3, 68, 3))
	beacons.append(Vector3(c.x, top + 75, c.y))


## Halo Tower: twin fins carrying a ring wide enough to fly through.
func _halo(c: Vector2) -> void:
	var col := Color(0.62, 0.60, 0.56)
	mesh.prism(CityMesh.chamfer(c.x, c.y, 80, 60, 10), 0.1, 16, CityMesh.SHOP, col * 0.7, 2.0)
	_solid(Vector3(c.x, 8, c.y), Vector3(80, 16, 58))
	mesh.prism(CityMesh.rect(c.x, c.y, 54, 28), 16, 190, CityMesh.PIERS, col, 9.0, 0.86, 0.0, Color(0.2, 0.2, 0.2), true, c)
	_solid(Vector3(c.x, 103, c.y), Vector3(51, 174, 26))
	var ring_r := 34.0
	var cy := 190.0 + ring_r + 1.0
	var seg := 40
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := Vector3(c.x + cos(a0) * ring_r, cy + sin(a0) * ring_r, c.y)
		var p1 := Vector3(c.x + cos(a1) * ring_r, cy + sin(a1) * ring_r, c.y)
		mesh.beam(p0, p1, 6.0, col, CityMesh.PLAIN)
		var i0 := Vector3(c.x + cos(a0) * (ring_r - 3.2), cy + sin(a0) * (ring_r - 3.2), c.y)
		var i1 := Vector3(c.x + cos(a1) * (ring_r - 3.2), cy + sin(a1) * (ring_r - 3.2), c.y)
		mesh.beam(i0, i1, 0.8, Color(1.0, 0.70, 0.40), CityMesh.LIGHT)
		var mid := (p0 + p1) * 0.5
		boxes.append([Transform3D(Basis(Vector3(0, 0, 1), (a0 + a1) * 0.5 + PI / 2), mid), Vector3(p0.distance_to(p1) + 0.6, 6, 6)])
	beacons.append(Vector3(c.x, cy + ring_r + 4, c.y))


## Two towers joined by bridges; the gap between them is flyable.
func _twins(c: Vector2) -> void:
	var col := Color(0.18, 0.30, 0.34)
	for e: float in [-1.0, 1.0]:
		var z := c.y + e * 34
		mesh.prism(CityMesh.chamfer(c.x, z, 48, 34, 6), 0.1, 268, CityMesh.CURTAIN, col, 13.0 + e)
		_solid(Vector3(c.x, 134, z), Vector3(48, 268, 34))
		mesh.prism(CityMesh.rect(c.x, z, 30, 20), 268, 282, CityMesh.RIBBON, Color(0.4, 0.4, 0.4), 2.0)
		_solid(Vector3(c.x, 275, z), Vector3(30, 14, 20))
		beacons.append(Vector3(c.x, 285, z))
	for y: float in [96.0, 214.0]:
		mesh.box(Vector3(c.x, y, c.y), Vector3(13, 9, 36), CityMesh.RIBBON, Color(0.6, 0.6, 0.6), 4.0)
		mesh.box(Vector3(c.x, y - 5.0, c.y), Vector3(11, 0.6, 36), CityMesh.LIGHT, Color(0.6, 0.85, 1.0))
		_solid(Vector3(c.x, y, c.y), Vector3(13, 9.6, 36))


func _clock(c: Vector2) -> void:
	var col := Color(0.50, 0.34, 0.24)
	_walkup(Vector2(c.x + 16, c.y), 48, 118, 32, 4.0)
	var t := Vector2(c.x - 24, c.y)
	_tier(CityMesh.rect(t.x, t.y, 24, 24), Vector2(24, 24), t, 0.1, 104, CityMesh.PIERS, col, 5.0)
	mesh.box(Vector3(t.x, 105, t.y), Vector3(27, 2.4, 27), CityMesh.PLAIN, col * 1.2)
	_tier(CityMesh.rect(t.x, t.y, 22, 22), Vector2(22, 22), t, 106, 126, CityMesh.PLAIN, col, 5.0)
	mesh.box(Vector3(t.x, 127, t.y), Vector3(26, 2.0, 26), CityMesh.PLAIN, col * 1.2)
	mesh.prism(CityMesh.rect(t.x, t.y, 24, 24), 128, 160, CityMesh.METAL, Color(0.20, 0.38, 0.32), 0.0, 0.04, 0.0, col, true, t)
	for i in 4:
		_solid(Vector3(t.x, 128 + i * 8 + 4, t.y), Vector3(21 - i * 5.6, 8, 21 - i * 5.6))
	for i in 4:  # clock faces reading a quarter past four
		var b := Basis(Vector3.UP, i * PI / 2)
		var o := Vector3(t.x, 116, t.y) + b * Vector3(0, 0, 11.1)
		var seg := 28
		for j in seg:
			var a0 := TAU * j / seg
			var a1 := TAU * (j + 1) / seg
			var p0 := o + b * Vector3(cos(a0), sin(a0), 0) * 7.6
			var p1 := o + b * Vector3(cos(a1), sin(a1), 0) * 7.6
			mesh.quad(o, p0, p1, o, b * Vector3(0, 0, 1), Color(1.0, 0.90, 0.70), CityMesh.LIGHT, 1, 1, 0)
			var k := mesh.v.size() - 4
			mesh.idx.append_array([k, k + 1, k + 2])
			mesh.beam(p0, p1, 0.7, Color(0.15, 0.12, 0.1), CityMesh.PLAIN)
		mesh.beam(o + b * Vector3(0, 0, 0.25), o + b * Vector3(6.2, 0, 0.25), 0.55, Color(0.05, 0.05, 0.05), CityMesh.PLAIN)
		mesh.beam(o + b * Vector3(0, 0, 0.3), o + b * Vector3(3.4, -2.6, 0.3), 0.75, Color(0.05, 0.05, 0.05), CityMesh.PLAIN)


func _stadium(c: Vector2) -> void:
	var seg := 44
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var ring := func(a: float, k: float, y: float) -> Vector3: return Vector3(c.x + cos(a) * 45.0 * k, y, c.y + sin(a) * 64.0 * k)
		var o0: Vector3 = ring.call(a0, 1.0, 0.1)
		var o1: Vector3 = ring.call(a1, 1.0, 0.1)
		var t0: Vector3 = ring.call(a0, 1.04, 30.0)
		var t1: Vector3 = ring.call(a1, 1.04, 30.0)
		var i0: Vector3 = ring.call(a0, 0.60, 2.0)
		var i1: Vector3 = ring.call(a1, 0.60, 2.0)
		var out := Vector3(cos(a0), 0, sin(a0))
		mesh.quad(o1, o0, t0, t1, out, Color(0.7, 0.68, 0.64), CityMesh.PIERS, 2, 6, 1.0)
		mesh.quad(i0, i1, t1, t0, (-out + Vector3.UP).normalized(), [Color(0.16, 0.24, 0.42), Color(0.22, 0.30, 0.50)][i % 2], CityMesh.PLAIN, 1, 1, 0)
		mesh.beam(t0, t1, 1.2, Color(1.0, 0.9, 0.75), CityMesh.LIGHT)
		var mid := (o0 + o1) * 0.5
		var tangent := atan2(o1.x - o0.x, o1.z - o0.z)
		_solid(Vector3(mid.x, 15, mid.z), Vector3(3, 30, o0.distance_to(o1) + 1), tangent)
	mesh.prism(CityMesh.rect(c.x, c.y, 34, 58), 0.1, 0.4, CityMesh.PLAIN, Color(0.1, 0.25, 0.08), 0.0, 1.0, 0.0, Color(0.10, 0.27, 0.08))
	for e: float in [-1.0, 0.0, 1.0]:
		mesh.box(Vector3(c.x, 0.42, c.y + e * 27), Vector3(32, 0.06, 0.4), CityMesh.PLAIN, Color(0.8, 0.8, 0.78))


## Unfinished tower: open steel floors and a crane.
func _construction(c: Vector2) -> void:
	var steel := Color(0.46, 0.20, 0.12)
	var s := 40.0
	var floors := 24
	var fh := 6.0
	for f in floors + 1:
		var y := f * fh
		if f < floors - 5:
			mesh.box(Vector3(c.x, y + 0.2, c.y), Vector3(s, 0.4, s), CityMesh.PLAIN, Color(0.42, 0.41, 0.39))
			_solid(Vector3(c.x, y + 0.2, c.y), Vector3(s, 0.4, s))
		for e: float in [-0.5, 0.5]:
			mesh.beam(Vector3(c.x - s * 0.5, y, c.y + e * s), Vector3(c.x + s * 0.5, y, c.y + e * s), 0.6, steel)
			mesh.beam(Vector3(c.x + e * s, y, c.y - s * 0.5), Vector3(c.x + e * s, y, c.y + s * 0.5), 0.6, steel)
	for ix in 4:
		for iz in 4:
			var p := Vector3(c.x + (ix / 3.0 - 0.5) * s, 0, c.y + (iz / 3.0 - 0.5) * s)
			var top := floors * fh + rng.randf_range(0, 5)
			mesh.beam(p, p + Vector3(0, top, 0), 0.8, steel)
			_solid(p + Vector3(0, top * 0.5, 0), Vector3(0.9, top, 0.9))
	var m := Vector3(c.x + 27, 0, c.y)
	var yel := Color(0.80, 0.52, 0.08)
	var ch := floors * fh + 42
	for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		mesh.beam(m + Vector3(e.x, 0, e.y), m + Vector3(e.x, ch, e.y), 0.3, yel)
	for i in int(ch / 5.0):
		mesh.beam(m + Vector3(-1, i * 5, -1), m + Vector3(1, i * 5 + 5, 1), 0.16, yel)
		mesh.beam(m + Vector3(1, i * 5, -1), m + Vector3(-1, i * 5 + 5, 1), 0.16, yel)
	_solid(m + Vector3(0, ch * 0.5, 0), Vector3(2.4, ch, 2.4))
	var jib := Vector3(-0.86, 0, 0.5)
	mesh.beam(m + Vector3(0, ch, 0) - jib * 18, m + Vector3(0, ch, 0) + jib * 62, 1.5, yel)
	mesh.beam(m + Vector3(0, ch, 0), m + Vector3(0, ch + 12, 0), 1.0, yel)
	mesh.beam(m + Vector3(0, ch + 12, 0), m + Vector3(0, ch + 0.5, 0) + jib * 50, 0.2, yel)
	mesh.beam(m + Vector3(0, ch, 0) + jib * 44, m + Vector3(0, ch - 46, 0) + jib * 44, 0.14, Color(0.1, 0.1, 0.1))
	mesh.box(m + Vector3(0, ch, 0) - jib * 16, Vector3(4, 4, 4), CityMesh.PLAIN, Color(0.4, 0.4, 0.4))
	boxes.append([Transform3D(Basis(Vector3.UP, atan2(jib.x, jib.z)), m + Vector3(0, ch, 0) + jib * 22), Vector3(1.6, 1.6, 80)])
	beacons.append(m + Vector3(0, ch + 13, 0))


func _plaza(c: Vector2, lot: Vector2) -> void:
	mesh.prism(CityMesh.ngon(c.x, c.y, 13, 32), 0.1, 0.9, CityMesh.PLAIN, Color(0.5, 0.48, 0.44), 0.0, 1.0, 0.0, Color(0.03, 0.10, 0.12))
	mesh.prism(CityMesh.ngon(c.x, c.y, 2.4, 6), 0.9, 26, CityMesh.METAL, Color(0.70, 0.45, 0.28), 0.0, 0.1, 1.6, Color.GRAY, true, c)
	_solid(Vector3(c.x, 13, c.y), Vector3(2.6, 26, 2.6))
	for i in 34:
		var a := TAU * i / 34.0
		_tree(Vector3(c.x + cos(a) * lot.x * 0.42, 0.1, c.y + sin(a) * lot.y * 0.42), rng.randf_range(0.8, 1.2))


func _park(c: Vector2) -> void:
	var grass := Color(0.13, 0.20, 0.07) * rng.randf_range(0.9, 1.15)
	var p := CityPlan.PITCH
	var r := CityPlan.PARK_RECT
	var lo := CityPlan.block_centre(r.position) - p * 0.5 + CityPlan.ROAD
	var hi := CityPlan.block_centre(r.position + r.size - Vector2i.ONE) + p * 0.5 - CityPlan.ROAD
	var a := (c - p * 0.5).max(lo)
	var b := (c + p * 0.5).min(hi)
	var m := (a + b) * 0.5
	mesh.prism(CityMesh.rect(m.x, m.y, b.x - a.x, b.y - a.y), -0.5, 0.22, CityMesh.PLAIN, grass, 0.0, 1.0, 0.0, grass)
	var pc := (lo + hi) * 0.5
	var lake := func(q: Vector2) -> float: return ((q - pc) / Vector2(92, 128)).length()
	for i in 95:
		var q := Vector2(rng.randf_range(a.x + 3, b.x - 3), rng.randf_range(a.y + 3, b.y - 3))
		if lake.call(q) > 1.12 and absf(q.x - pc.x) > 5.0 and absf(q.y - pc.y) > 5.0:
			_tree(Vector3(q.x, 0.2, q.y), rng.randf_range(0.9, 1.7))
	if block == r.position + Vector2i.ONE:
		var pts := PackedVector2Array()
		var bank := PackedVector2Array()
		for i in 40:
			var an := -TAU * i / 40.0
			var k := 1.0 + 0.10 * sin(an * 3.0) + 0.06 * sin(an * 5.0 + 1.0)
			pts.append(pc + Vector2(cos(an) * 84 * k, sin(an) * 118 * k))
			bank.append(pc + Vector2(cos(an) * 88 * k, sin(an) * 122 * k))
		mesh.prism(bank, 0.0, 0.26, CityMesh.PLAIN, Color(0.42, 0.37, 0.28), 0.0, 1.0, 0.0, Color(0.42, 0.37, 0.28))
		mesh.prism(pts, 0.0, 0.30, CityMesh.CURTAIN, Color(0.03, 0.09, 0.10), 0.0, 1.0, 0.0, Color(0.025, 0.07, 0.085))
		# Glass conservatory on an island.
		mesh.prism(CityMesh.ngon(pc.x, pc.y, 25, 28), 0.2, 1.2, CityMesh.PLAIN, Color(0.5, 0.48, 0.44), 0.0, 1.0, 0.0, grass)
		var rr := 20.0
		for i in 6:
			var t0 := i / 6.0 * PI * 0.5
			var t1 := (i + 1) / 6.0 * PI * 0.5
			mesh.prism(CityMesh.ngon(pc.x, pc.y, maxf(rr * cos(t0), 0.3), 28), 1.2 + rr * sin(t0), 1.2 + rr * sin(t1), CityMesh.CURTAIN, Color(0.45, 0.55, 0.50), 3.0,
				maxf(rr * cos(t1), 0.3) / maxf(rr * cos(t0), 0.3), 0.0, Color.GRAY, i == 5, pc)
			_solid(Vector3(pc.x, 1.2 + rr * (sin(t0) + sin(t1)) * 0.5, pc.y), Vector3.ONE * rr * cos(t0) * 1.45 * Vector3(1, 0, 1) + Vector3(0, rr * (sin(t1) - sin(t0)), 0))
