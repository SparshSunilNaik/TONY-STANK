class_name SuitBuilder
extends RefCounted
## Original armor designs, named after birds of prey and night birds. Every
## suit shares one skeleton but swaps proportions, plating and equipment.
##   KESTREL  - balanced. Swept crest, single V visor, kite-shaped core, winglets
##   BASTION  - heavy. Barrel chest, slab pauldrons, back turbines, no wings
##   SWIFT    - light. Slim limbs, long scythe wings, exposed joints
##   NIGHTJAR - stealth. Faceted matte plates, hooded helm, dim violet light

const JOINTS := {  # name: [parent, rest offset]
	"hips": ["", Vector3(0, 1.0, 0)],
	"spine": ["hips", Vector3(0, 0.12, 0)],
	"chest": ["spine", Vector3(0, 0.15, 0)],
	"head": ["chest", Vector3(0, 0.335, 0.005)],
	"arm": ["chest", Vector3(0.235, 0.225, 0.0)],
	"elbow": ["arm", Vector3(0.0, -0.30, 0)],
	"hand": ["elbow", Vector3(0, -0.285, 0)],
	"thigh": ["hips", Vector3(0.105, -0.045, 0)],
	"knee": ["thigh", Vector3(0, -0.435, 0)],
	"foot": ["knee", Vector3(0, -0.43, 0)],
	"wing": ["chest", Vector3(0.10, 0.13, 0.15)],
}
const SIDED := ["arm", "elbow", "hand", "thigh", "knee", "foot", "wing"]


static func design(id: String) -> Dictionary:
	match id:
		"bastion": return {
			"main": [Color(0.20, 0.22, 0.15), 0.75, 0.42, 0.0], "alt": [Color(0.78, 0.50, 0.08), 0.65, 0.36, 0.0],
			"trim": [Color(0.42, 0.42, 0.40), 0.95, 0.30, 0.0], "dark": [Color(0.045, 0.047, 0.05), 0.6, 0.5, 0.0],
			"glow": [Color(0.25, 1.0, 0.42), 0.0, 0.3, 1.9], "energy": Color(0.35, 1.0, 0.5),
			"bulk": 1.24, "limb": 1.30, "head": 0.98, "scale": 1.12, "wing": 0.0, "edge": 3.6}
		"swift": return {
			"main": [Color(0.80, 0.82, 0.82), 0.45, 0.26, 0.0], "alt": [Color(0.02, 0.36, 0.34), 0.75, 0.24, 0.0],
			"trim": [Color(0.95, 0.36, 0.22), 0.5, 0.3, 0.0], "dark": [Color(0.05, 0.055, 0.065), 0.6, 0.42, 0.0],
			"glow": [Color(0.12, 0.85, 0.90), 0.0, 0.3, 2.0], "energy": Color(0.25, 0.92, 0.95),
			"bulk": 0.90, "limb": 0.86, "head": 0.96, "scale": 0.97, "wing": 1.55, "edge": 2.3}
		"nightjar": return {
			"main": [Color(0.030, 0.032, 0.042), 0.35, 0.62, 0.0], "alt": [Color(0.075, 0.07, 0.10), 0.5, 0.48, 0.0],
			"trim": [Color(0.16, 0.12, 0.24), 0.8, 0.36, 0.0], "dark": [Color(0.015, 0.015, 0.02), 0.3, 0.7, 0.0],
			"glow": [Color(0.50, 0.22, 1.0), 0.0, 0.3, 1.8], "energy": Color(0.55, 0.32, 1.0),
			"bulk": 0.96, "limb": 0.94, "head": 1.0, "scale": 1.0, "wing": 1.15, "edge": 2.9}
	return {
		"main": [Color(0.018, 0.085, 0.36), 0.82, 0.25, 0.0], "alt": [Color(0.80, 0.76, 0.67), 0.35, 0.30, 0.0],
		"trim": [Color(0.86, 0.40, 0.17), 0.95, 0.24, 0.0], "dark": [Color(0.05, 0.053, 0.065), 0.7, 0.42, 0.0],
		"glow": [Color(1.0, 0.50, 0.13), 0.0, 0.3, 2.3], "energy": Color(1.0, 0.56, 0.22),
		"bulk": 1.0, "limb": 1.0, "head": 1.0, "scale": 1.0, "wing": 1.0, "edge": 2.6}


## Returns joint name -> ArrayMesh. Sided joints get _r and _l entries.
static func build(id: String) -> Dictionary:
	var d := design(id)
	d["id"] = id
	var out := {}
	var parts := {"hips": _hips, "spine": _spine, "chest": _chest, "head": _head, "arm": _arm, "elbow": _forearm,
		"hand": _hand, "thigh": _thigh, "knee": _shin, "foot": _foot, "wing": _wing}
	for j: String in parts:
		if j == "wing" and d.wing == 0.0:
			continue
		for side: String in (["_r", "_l"] if j in SIDED else [""]):
			var b := PlateBuilder.new()
			b.mirror = side == "_l"
			(parts[j] as Callable).call(b, d)
			out[j + side] = b.commit()
	return out


static func _scaled(profile: Array, k: float) -> Array:
	var o := []
	for r: Array in profile:
		o.append([r[0], r[1] * k, r[2] * k, r[3] * k, r[4] * k, r[5]])
	return o


static func _hips(b: PlateBuilder, d: Dictionary) -> void:
	var k: float = d.bulk
	var p := _scaled([[-0.13, 0, 0.0, 0.075, 0.075, 2.6], [-0.05, 0, 0.0, 0.135, 0.108, 2.8],
		[0.04, 0, 0.0, 0.150, 0.110, 2.8], [0.13, 0, 0.0, 0.122, 0.092, 2.5]], k)
	b.loft(p, d.dark)
	b.plate(p, -34, 34, 0.02, 0.80, 0.014, d.main, -0.5, -0.02, -0.10)
	b.plate(p, 42, 128, 0.42, 0.93, 0.018, d.main, 0.1)
	b.plate(p, -128, -42, 0.42, 0.93, 0.018, d.main, 0.1)
	b.plate(p, 136, 224, 0.20, 0.90, 0.014, d.main, -0.2)
	b.plate(p, -40, 40, 0.80, 0.97, 0.020, d.trim, 0.0, -0.10, -0.10, 0.004)
	if d.id == "bastion":
		for s: float in [-1.0, 1.0]:
			b.block(Vector3(0.20 * s, -0.04, 0), Vector3(0.05, 0.19, 0.17), d.alt, 4.0, Vector3(0, 0, 9 * s))


static func _spine(b: PlateBuilder, d: Dictionary) -> void:
	var k: float = d.bulk
	var p := _scaled([[-0.05, 0, 0, 0.112, 0.086, 2.5], [0.04, 0, 0, 0.114, 0.088, 2.5],
		[0.13, 0, 0, 0.134, 0.098, 2.5], [0.20, 0, 0, 0.150, 0.105, 2.5]], k)
	b.loft(p, d.dark)
	for i in 3:
		var t := 0.12 + i * 0.27
		b.plate(p, -46, -3, t, t + 0.23, 0.012, d.alt if i == 2 else d.main, 0.0, 0.0, 0.0, 0.005, 5, 3)
		b.plate(p, 3, 46, t, t + 0.23, 0.012, d.alt if i == 2 else d.main, 0.0, 0.0, 0.0, 0.005, 5, 3)
		b.plate(p, 56, 116, t + 0.05, t + 0.25, 0.010, d.main, 0.0, 0.0, 0.0, 0.005, 5, 3)
		b.plate(p, -116, -56, t + 0.05, t + 0.25, 0.010, d.main, 0.0, 0.0, 0.0, 0.005, 5, 3)
		b.block(Vector3(0, -0.01 + i * 0.07, 0.10 * k), Vector3(0.05, 0.055, 0.03), d.trim, 4.0)


static func _chest(b: PlateBuilder, d: Dictionary) -> void:
	var k: float = d.bulk
	var e: float = d.edge
	var p := _scaled([[-0.02, 0, 0, 0.142, 0.100, e], [0.08, 0, -0.008, 0.186, 0.128, e],
		[0.17, 0, -0.012, 0.212, 0.142, e], [0.25, 0, 0.0, 0.196, 0.124, e], [0.315, 0, 0.012, 0.105, 0.085, 2.2]], k)
	b.loft(p, d.dark, 28, 12)
	# Breast plates meet in a chevron around the core.
	b.plate(p, 7, 78, 0.34, 0.86, 0.020, d.main, 0.12, 0.0, 0.03, 0.008, 9, 7)
	b.plate(p, -78, -7, 0.34, 0.86, 0.020, d.main, 0.12, 0.0, 0.03, 0.008, 9, 7)
	b.plate(p, 14, 84, 0.10, 0.36, 0.013, d.alt, -0.12, 0.05, 0.0, 0.006, 7, 4)
	b.plate(p, -84, -14, 0.10, 0.36, 0.013, d.alt, -0.12, 0.05, 0.0, 0.006, 7, 4)
	b.plate(p, 16, 60, 0.66, 0.80, 0.027, d.alt, 0.1, 0.0, 0.0, 0.005, 6, 3)
	b.plate(p, -60, -16, 0.66, 0.80, 0.027, d.alt, 0.1, 0.0, 0.0, 0.005, 6, 3)
	b.plate(p, -58, 58, 0.87, 0.97, 0.018, d.trim, 0.1, -0.04, -0.04, 0.005, 10, 3)
	# Kite core: long diamond, not a disc.
	var cz := -0.158 * k
	var core := func(w: float, h: float, z: float) -> PackedVector3Array:
		return PackedVector3Array([Vector3(0, 0.145 + h, z + 0.012), Vector3(w, 0.165, z), Vector3(0, 0.145 - h * 1.5, z + 0.022), Vector3(-w, 0.165, z)])
	b.blade(core.call(0.052, 0.072, cz), Vector3(0, 0, 0.016), d.trim, 0.5)
	b.blade(core.call(0.034, 0.050, cz - 0.014), Vector3(0, 0, 0.010), d.glow, 0.5)
	# Back: spine ridge and thruster pack.
	b.plate(p, 100, 170, 0.18, 0.90, 0.016, d.main, 0.2, 0.0, 0.0, 0.007, 7, 6)
	b.plate(p, -170, -100, 0.18, 0.90, 0.016, d.main, 0.2, 0.0, 0.0, 0.007, 7, 6)
	var bz := 0.150 * k
	b.block(Vector3(0, 0.15, bz + 0.01), Vector3(0.17 * k, 0.24, 0.085), d.main, 4.0, Vector3(-6, 0, 0), 1.0, 0.72)
	b.block(Vector3(0, 0.17, bz + 0.055), Vector3(0.05, 0.20, 0.03), d.alt, 4.0, Vector3(-6, 0, 0), 1.0, 0.5)
	var heavy: bool = d.id == "bastion"
	for s: float in [-1.0, 1.0]:
		var r := 0.058 if heavy else 0.030
		b.tube(Vector3(0.062 * s * k * (1.5 if heavy else 1.0), 0.07, bz + 0.02), Vector3(0.012 * s, -0.10, 0.035), r * 0.8, r, d.trim, 18, 0.78, d.glow)
		if heavy:
			b.tube(Vector3(0.105 * s, 0.36, bz + 0.04), Vector3(0, -0.30, 0), 0.070, 0.074, d.main, 20)
			b.tube(Vector3(0.105 * s, 0.355, bz + 0.04), Vector3(0, 0.035, 0), 0.060, 0.050, d.alt, 20, 0.7, d.dark)
		if d.id == "nightjar":  # raised cowl
			b.block(Vector3(0.105 * s, 0.315, 0.05), Vector3(0.03, 0.13, 0.15), d.main, 3.0, Vector3(18, 0, -26 * s), 0.6)
	if heavy:
		b.block(Vector3(0, 0.33, 0.035), Vector3(0.27, 0.09, 0.19), d.main, 4.0, Vector3(6, 0, 0), 0.8)


static func _head(b: PlateBuilder, d: Dictionary) -> void:
	var k: float = d.head
	var neck := [[-0.05, 0, 0.0, 0.062, 0.064, 2.2], [0.05, 0, 0.0, 0.058, 0.062, 2.2]]
	b.loft(neck, d.dark, 16, 3)
	var p := _scaled([[0.015, 0, -0.018, 0.058, 0.080, 2.4], [0.06, 0, -0.014, 0.078, 0.104, 2.4],
		[0.13, 0, 0.0, 0.090, 0.112, 2.2], [0.20, 0, 0.008, 0.084, 0.104, 2.1], [0.25, 0, 0.016, 0.054, 0.070, 2.0],
		[0.272, 0, 0.02, 0.012, 0.018, 2.0]], k)
	b.loft(p, d.dark, 26, 12)
	var id: String = d.id
	# Skull cap in two halves with a gap for the crest.
	for s: float in [-1.0, 1.0]:
		var lo := 4.0 if s > 0 else -172.0
		var hi := 172.0 if s > 0 else -4.0
		b.plate(p, lo, hi, 0.60, 0.97, 0.010, d.main, 0.0, 0.0, 0.0, 0.005, 14, 5)
		b.plate(p, 96.0 if s > 0 else -174.0, 174.0 if s > 0 else -96.0, 0.12, 0.60, 0.010, d.main, 0.0, 0.0, 0.0, 0.005, 8, 4)
		# Cheek guards sweep down into the beak.
		b.plate(p, 26.0 if s > 0 else -94.0, 94.0 if s > 0 else -26.0, 0.06, 0.38, 0.012, d.alt, 0.0, 0.0, 0.0, 0.005, 7, 4)
		if id != "nightjar":
			b.tube(Vector3(0.088 * k * s, 0.125, 0.018), Vector3(0.022 * s, 0, 0), 0.034, 0.026, d.trim, 18, 0.7, d.main)
	# One continuous V visor.
	if id == "bastion":
		b.plate(p, -62, 62, 0.44, 0.52, 0.013, d.glow, 0.0, 0.0, 0.0, 0.003, 14, 2)
		b.plate(p, -72, 72, 0.53, 0.68, 0.024, d.alt, 0.0, 0.0, 0.0, 0.006, 14, 3)
		b.block(Vector3(0, 0.055, -0.115), Vector3(0.075, 0.075, 0.05), d.main, 4.0, Vector3(12, 0, 0), 1.0, 0.7)
	else:
		b.plate(p, -70, 70, 0.47, 0.56, 0.008, d.glow, 0.0, -0.10, -0.075, 0.003, 18, 2)
		b.plate(p, -74, 74, 0.575, 0.68, 0.017, d.main, 0.1, -0.085, 0.02, 0.005, 16, 3)
	if id == "kestrel" or id == "swift":
		b.blade(PackedVector3Array([Vector3(0, 0.105, -0.134), Vector3(0, 0.062, -0.150), Vector3(0, 0.012, -0.098), Vector3(0, 0.03, -0.07), Vector3(0, 0.10, -0.09)]),
			Vector3(0.024, 0, 0), d.alt, 0.35)
	var fin := 1.0
	if id == "swift":
		fin = 1.35
	if id == "kestrel" or id == "swift":
		b.blade(PackedVector3Array([Vector3(0, 0.215, -0.105), Vector3(0, 0.285, -0.02), Vector3(0, 0.300, 0.10 * fin),
			Vector3(0, 0.275, 0.205 * fin), Vector3(0, 0.215, 0.13), Vector3(0, 0.14, 0.125)]), Vector3(0.011, 0, 0), d.trim, 0.3)
	if id == "nightjar":  # hood
		b.plate(p, -112, 112, 0.66, 0.99, 0.024, d.alt, 0.0, -0.05, 0.0, 0.006, 18, 5)
		b.blade(PackedVector3Array([Vector3(0, 0.26, -0.04), Vector3(0, 0.265, 0.08), Vector3(0, 0.20, 0.19), Vector3(0, 0.08, 0.13)]), Vector3(0.05, 0, 0), d.main, 0.1)


static func _arm(b: PlateBuilder, d: Dictionary) -> void:
	var k: float = d.limb
	var id: String = d.id
	var p := _scaled([[-0.29, 0, 0, 0.040, 0.042, 2.2], [-0.20, 0, 0, 0.051, 0.055, 2.3],
		[-0.10, 0, 0, 0.056, 0.060, 2.3], [0.03, 0, 0, 0.052, 0.056, 2.2]], k)
	b.loft(p, d.dark, 18, 6)
	b.plate(p, 12, 168, 0.16, 0.66, 0.012, d.main, 0.0, -0.06, 0.0, 0.006, 9, 5)
	b.plate(p, -150, -30, 0.22, 0.60, 0.009, d.alt, 0.0, 0.0, 0.0, 0.005, 7, 4)
	# Pauldron: overlapping dome plates.
	var g := {"bastion": 1.42, "swift": 0.86, "nightjar": 1.0}.get(id, 1.08) as float
	var dome := [[-0.11, 0.028, 0, 0.082, 0.100, 2.4], [-0.02, 0.018, 0, 0.098, 0.112, 2.4],
		[0.055, 0.0, 0, 0.080, 0.092, 2.2], [0.095, -0.014, 0, 0.030, 0.036, 2.0]]
	dome = _scaled(dome, g)
	b.plate(dome, -25, 205, 0.0, 0.40, 0.004, d.trim, 0.0, -0.0, 0.0, 0.006, 14, 3)
	b.plate(dome, -32, 212, 0.20, 0.72, 0.014, d.main, 0.0, 0.0, 0.0, 0.008, 16, 5)
	b.plate(dome, -40, 220, 0.62, 1.0, 0.024, d.alt if id != "nightjar" else d.main, 0.0, 0.0, 0.0, 0.008, 16, 5)
	if id == "bastion":
		b.block(Vector3(0.05, 0.13, 0), Vector3(0.17, 0.06, 0.24), d.main, 5.0, Vector3(0, 0, -16))
	b.tube(Vector3(-0.045 * k, -0.30, 0), Vector3(0.09 * k, 0, 0), 0.036 * k, 0.036 * k, d.trim, 18)


static func _forearm(b: PlateBuilder, d: Dictionary) -> void:
	var k: float = d.limb
	var p := _scaled([[-0.275, 0, 0, 0.034, 0.038, 2.4], [-0.20, 0, 0, 0.046, 0.052, 2.5],
		[-0.10, 0, 0.002, 0.056, 0.064, 2.5], [-0.02, 0, 0, 0.046, 0.050, 2.3]], k)
	b.loft(p, d.dark, 18, 6)
	b.plate(p, 14, 166, 0.10, 0.92, 0.016, d.main, 0.12, -0.05, 0.05, 0.007, 9, 7)
	b.plate(p, -166, -14, 0.10, 0.80, 0.012, d.main, 0.12, 0.0, 0.0, 0.007, 9, 6)
	b.plate(p, 58, 122, 0.22, 0.86, 0.026, d.alt, 0.35, -0.06, 0.06, 0.006, 6, 6)
	b.plate(p, -180, 180, 0.0, 0.13, 0.014, d.trim, 0.0, 0.0, 0.0, 0.005, 20, 2)
	if d.id == "bastion":
		b.block(Vector3(0.085, -0.13, 0), Vector3(0.055, 0.22, 0.10), d.alt, 4.0, Vector3(0, 0, 4), 0.8)
	if d.id == "nightjar" or d.id == "swift":
		b.blade(PackedVector3Array([Vector3(0.07, -0.23, 0.0), Vector3(0.075, -0.05, 0.0), Vector3(0.115, 0.05, 0.02), Vector3(0.09, -0.12, 0.0)]), Vector3(0, 0, 0.012), d.trim)


## The right palm faces backward (+Z) at rest; the emitter sits in it.
static func _hand(b: PlateBuilder, d: Dictionary) -> void:
	var k: float = lerpf(1.0, d.limb, 0.6)
	b.block(Vector3(0, -0.055, 0) * k, Vector3(0.082, 0.10, 0.040) * k, d.dark, 4.0)
	b.block(Vector3(0, -0.052, -0.021) * k, Vector3(0.076, 0.088, 0.018) * k, d.main, 4.0)
	b.tube(Vector3(0, -0.055, 0.016) * k, Vector3(0, 0, 0.012), 0.032 * k, 0.029 * k, d.trim, 18, 0.80, d.glow)
	for i in 4:
		var x := (-0.030 + i * 0.020) * k
		var l := [0.036, 0.042, 0.040, 0.032][i] as float
		b.block(Vector3(x, -0.105 * k - l * 0.5, 0.002), Vector3(0.0175 * k, l, 0.021 * k), d.main, 3.5, Vector3(6, 0, 0))
		b.block(Vector3(x, -0.107 * k - l * 1.42, 0.010), Vector3(0.0155 * k, l * 0.85, 0.018 * k), d.dark, 3.5, Vector3(-16, 0, 0))
	b.block(Vector3(-0.050, -0.062, 0.010) * k, Vector3(0.022, 0.058, 0.024) * k, d.main, 3.5, Vector3(-12, 0, -30))


static func _thigh(b: PlateBuilder, d: Dictionary) -> void:
	var k: float = d.limb
	var p := _scaled([[-0.42, 0, 0, 0.055, 0.060, 2.4], [-0.30, 0, -0.002, 0.066, 0.074, 2.4],
		[-0.15, 0.004, -0.004, 0.082, 0.092, 2.4], [0.02, 0.0, 0, 0.078, 0.086, 2.3]], k)
	b.loft(p, d.dark, 20, 8)
	b.plate(p, -58, 74, 0.18, 0.90, 0.015, d.main, -0.1, -0.05, 0.05, 0.008, 11, 7)
	b.plate(p, 82, 172, 0.24, 0.84, 0.013, d.main, 0.0, 0.0, 0.0, 0.007, 7, 6)
	b.plate(p, -170, -68, 0.30, 0.70, 0.009, d.dark, 0.0, 0.0, 0.0, 0.006, 7, 5)
	b.plate(p, 40, 92, 0.34, 0.88, 0.025, d.alt, 0.25, -0.05, 0.05, 0.006, 6, 6)
	b.plate(p, -52, 62, 0.08, 0.17, 0.016, d.trim, 0.0, -0.03, -0.03, 0.004, 10, 2)


static func _shin(b: PlateBuilder, d: Dictionary) -> void:
	var k: float = d.limb
	var p := _scaled([[-0.40, 0, 0.004, 0.050, 0.056, 2.4], [-0.30, 0, 0.008, 0.062, 0.070, 2.4],
		[-0.15, 0, 0.018, 0.076, 0.090, 2.4], [-0.04, 0, 0.006, 0.062, 0.070, 2.4], [0.03, 0, 0, 0.050, 0.056, 2.2]], k)
	b.loft(p, d.dark, 20, 9)
	b.plate(p, -64, 64, 0.05, 0.80, 0.018, d.main, -0.05, -0.02, 0.07, 0.008, 11, 8)
	b.plate(p, 74, 168, 0.10, 0.74, 0.017, d.main, 0.0, 0.0, 0.04, 0.008, 8, 7)
	b.plate(p, -168, -74, 0.10, 0.74, 0.017, d.main, 0.0, 0.0, 0.04, 0.008, 8, 7)
	b.plate(p, -20, 20, 0.12, 0.76, 0.028, d.alt, -0.5, 0.0, 0.06, 0.006, 6, 7)
	# Knee cap.
	b.block(Vector3(0, 0.0, -0.066 * k), Vector3(0.092, 0.125, 0.052) * k, d.main, 3.0, Vector3(-8, 0, 0), 0.8, 0.62)
	b.block(Vector3(0, 0.004, -0.092 * k), Vector3(0.044, 0.080, 0.022) * k, d.trim, 3.0, Vector3(-8, 0, 0), 0.8, 0.5)
	b.tube(Vector3(-0.060 * k, 0, 0), Vector3(0.12 * k, 0, 0), 0.044 * k, 0.044 * k, d.trim, 18)
	# Calf thruster.
	b.tube(Vector3(0, -0.17, 0.098 * k), Vector3(0, -0.085, 0.022), 0.026 * k, 0.034 * k, d.trim, 18, 0.78, d.glow)
	if d.id == "bastion":
		b.block(Vector3(0.085, -0.17, 0.0), Vector3(0.05, 0.26, 0.13), d.main, 4.0, Vector3(0, 0, -3), 0.8)


static func _foot(b: PlateBuilder, d: Dictionary) -> void:
	var k: float = lerpf(1.0, d.limb, 0.8)
	b.block(Vector3(0, -0.005, 0.0), Vector3(0.105, 0.11, 0.125) * k, d.dark, 3.0)
	b.block(Vector3(0, -0.058, -0.045 * k), Vector3(0.112 * k, 0.056, 0.285 * k), d.trim, 3.2)
	b.block(Vector3(0, -0.030, -0.085 * k), Vector3(0.104 * k, 0.070, 0.185 * k), d.main, 3.0, Vector3(-13, 0, 0), 0.72)
	b.block(Vector3(0, -0.022, -0.105 * k), Vector3(0.042 * k, 0.076, 0.120 * k), d.alt, 3.0, Vector3(-13, 0, 0), 0.72)
	b.block(Vector3(0, 0.0, 0.062 * k), Vector3(0.090 * k, 0.105, 0.055 * k), d.main, 3.0, Vector3(8, 0, 0), 0.8)
	b.tube(Vector3(0, -0.068, -0.03), Vector3(0, -0.019, 0), 0.040 * k, 0.040 * k, d.trim, 18, 0.82, d.glow)


## Winglet, built pointing down and back; it swings outward as speed rises.
static func _wing(b: PlateBuilder, d: Dictionary) -> void:
	var w: float = d.wing
	b.tube(Vector3(-0.01, 0, 0), Vector3(0.05, 0, 0), 0.028, 0.024, d.trim, 16)
	for i in 3:
		var l := (0.46 - i * 0.10) * w
		var z := 0.012 + i * 0.034
		var y := -i * 0.018
		b.blade(PackedVector3Array([Vector3(0.012, y + 0.02, z - 0.030), Vector3(0.05, y - l * 0.45, z - 0.036),
			Vector3(0.045, y - l, z + 0.03 + i * 0.012), Vector3(0.016, y - l * 0.72, z + 0.038), Vector3(0.006, y - 0.02, z + 0.026)]),
			Vector3(0.0065, 0, 0), [d.main, d.alt, d.trim][i], 0.25)
