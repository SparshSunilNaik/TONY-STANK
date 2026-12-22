class_name HUD
extends Control
## Flight display. Chase view gets a light readout; the helmet view adds a
## heading tape, speed and altitude ladders, horizon and landing cues.
## Every number is read from the player on the frame it is drawn.

const INK := Color(0.97, 0.95, 0.91)
const SHADE := Color(0.01, 0.02, 0.05, 0.62)
const WARN := Color(1.0, 0.36, 0.28)
const COMPASS := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
const STATE_NAMES := ["GROUND", "TAKEOFF", "HOVER", "CRUISE", "BOOST", "BRAKE", "LANDING", "RECOVERING"]

var player: Player
var visual: SuitVisual
var weapons: Weapons
var rig: CameraRig
var training: Training
var prompt := ""
var banner := ""
var banner_time := 0.0

var prewarm := 0
var _toast := ""
var _toast_time := 0.0
var _hit := 0.0
var _hit_kill := false
var _hurt := 0.0
var _helmet := 0.0
var _speed := 0.0
var _streaks: ColorRect


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_streaks = ColorRect.new()
	_streaks.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_streaks.mouse_filter = MOUSE_FILTER_IGNORE
	_streaks.show_behind_parent = true
	var m := ShaderMaterial.new()
	m.shader = Lean.shader(preload("res://shaders/streaks.gdshader"))
	_streaks.material = m
	add_child(_streaks)
	Game.toast.connect(func(t: String, s: float) -> void:
		_toast = t
		_toast_time = s)
	weapons.hit_confirmed.connect(func(k: bool) -> void:
		_hit = 1.0
		_hit_kill = k)
	player.damaged.connect(func(_a: float) -> void: _hurt = 1.0)


func show_banner(text: String, seconds := 2.6) -> void:
	banner = text
	banner_time = seconds


func _process(dt: float) -> void:
	_toast_time = maxf(_toast_time - dt, 0.0)
	banner_time = maxf(banner_time - dt, 0.0)
	_hit = maxf(_hit - dt * 4.5, 0.0)
	_hurt = maxf(_hurt - dt * 1.8, 0.0)
	_speed = lerpf(_speed, player.speed(), 1.0 - exp(-14.0 * dt))
	_helmet = lerpf(_helmet, 1.0 if rig.view == CameraRig.View.HELMET else 0.0, 1.0 - exp(-9.0 * dt))
	var m := _streaks.material as ShaderMaterial
	var amt := smoothstep(85.0, 190.0, _speed) * float(Settings.get_value("motion_effects"))
	_streaks.visible = amt > 0.02 or prewarm > 0
	prewarm = maxi(prewarm - 1, 0)
	m.set_shader_parameter("amount", amt)
	queue_redraw()


func _draw() -> void:
	if rig.view == CameraRig.View.CINEMATIC:
		_draw_messages()
		return
	var c := size * 0.5
	if _helmet > 0.02:
		_draw_helmet(c)
	_draw_markers()
	_draw_reticle(c)
	if _helmet < 0.98:
		_draw_chase(1.0 - _helmet)
	_draw_landing()
	if training:
		_draw_training()
	_draw_messages()
	if _hurt > 0.0:
		for i in 5:
			draw_rect(Rect2(Vector2.ONE * i * 9, size - Vector2.ONE * i * 18), Color(WARN, _hurt * 0.22 * (1.0 - i / 5.0)), false, 9.0)
	if bool(Settings.get_value("show_fps")):
		_text(Vector2(size.x - 24, 34), "%d fps%s" % [Engine.get_frames_per_second(), "   3D at %d × %d" % [Game.internal_size().x, Game.internal_size().y] if Lean.on else ""], 17, Color(INK, 0.8), HORIZONTAL_ALIGNMENT_RIGHT)


func _text(at: Vector2, s: String, px: int, col := INK, align := HORIZONTAL_ALIGNMENT_LEFT, font: Font = UIKit.semi) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		at.x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		at.x -= w
	draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(4, px / 5), Color(SHADE, SHADE.a * col.a))
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _stroke(a: Vector2, b: Vector2, col: Color, w := 2.0) -> void:
	draw_line(a, b, Color(SHADE, SHADE.a * col.a * 0.7), w + 2.5, true)
	draw_line(a, b, col, w, true)


func _bar(r: Rect2, k: float, col: Color) -> void:
	draw_rect(r.grow(2), Color(SHADE, SHADE.a * col.a))
	draw_rect(r, Color(1, 1, 1, 0.14 * col.a))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0, 1), r.size.y)), col)


func _accent() -> Color:
	return visual.energy_color.lerp(Color.WHITE, 0.22)


func altitude() -> float:
	return maxf(player.global_position.y, 0.0)


func heading_degrees() -> float:
	return fposmod(-rad_to_deg(player.look_yaw), 360.0)


# --- Chase view ------------------------------------------------------------

func _draw_chase(a: float) -> void:
	var y := size.y - 58.0
	_text(Vector2(56, y), "%d" % roundi(_speed * 3.6), 58, Color(INK, a), HORIZONTAL_ALIGNMENT_LEFT, UIKit.bold)
	var w := UIKit.bold.get_string_size("%d" % roundi(_speed * 3.6), HORIZONTAL_ALIGNMENT_LEFT, -1, 58).x
	_text(Vector2(64 + w, y), "km/h", 20, Color(INK, a * 0.85))
	_text(Vector2(58, y + 28), "%d m   %s" % [roundi(altitude()), STATE_NAMES[player.state]], 20, Color(_accent(), a))
	var bx := size.x - 56.0 - 230.0
	_bar(Rect2(bx, y - 14, 230, 7), player.energy / player.spec.energy, Color(_accent(), a))
	_text(Vector2(bx, y - 22), "Reactor", 16, Color(INK, a * 0.9))
	_bar(Rect2(bx, y + 21, 230, 7), player.armor / player.spec.armor, Color(INK if player.armor > player.spec.armor * 0.3 else WARN, a))
	_text(Vector2(bx, y + 13), "Armor", 16, Color(INK, a * 0.9))


# --- Helmet view -----------------------------------------------------------

func _draw_helmet(c: Vector2) -> void:
	var a := _helmet
	var acc := Color(_accent(), a)
	var ink := Color(INK, a)
	var W := size.x
	var H := size.y
	# Visor frame: brow and cheek shapes of the helmet itself.
	var frame := Color(0.012, 0.016, 0.03, a * 0.96)
	draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, H * 0.075), Vector2(W * 0.74, H * 0.026), Vector2(c.x, H * 0.052), Vector2(W * 0.26, H * 0.026), Vector2(0, H * 0.075)]), frame)
	for s: float in [0.0, 1.0]:
		var fx := func(x: float) -> float: return lerpf(x, W - x, s)
		draw_colored_polygon(PackedVector2Array([Vector2(fx.call(0), H), Vector2(fx.call(0), H * 0.72), Vector2(fx.call(W * 0.030), H * 0.83), Vector2(fx.call(W * 0.15), H * 0.955), Vector2(fx.call(W * 0.30), H)]), frame)
		draw_polyline(PackedVector2Array([Vector2(fx.call(0), H * 0.72), Vector2(fx.call(W * 0.030), H * 0.83), Vector2(fx.call(W * 0.15), H * 0.955), Vector2(fx.call(W * 0.30), H)]), Color(acc, a * 0.35), 2.0, true)

	# Heading tape.
	var hd := heading_degrees()
	var ty := H * 0.105
	for i in range(-9, 10):
		var deg := roundi(hd / 5.0) * 5 + i * 5
		var x := c.x + (deg - hd) * 7.2
		var fade := a * (1.0 - absf(x - c.x) / 340.0)
		if fade <= 0.0:
			continue
		var d := posmod(deg, 360)
		var major := d % 15 == 0
		_stroke(Vector2(x, ty), Vector2(x, ty + (12 if major else 6)), Color(INK, fade), 1.6)
		if COMPASS.has(d):
			_text(Vector2(x, ty - 7), COMPASS[d], 20, Color(_accent(), fade), HORIZONTAL_ALIGNMENT_CENTER)
		elif d % 30 == 0:
			_text(Vector2(x, ty - 7), "%03d" % d, 15, Color(INK, fade * 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	draw_colored_polygon(PackedVector2Array([Vector2(c.x, ty + 16), Vector2(c.x - 7, ty + 27), Vector2(c.x + 7, ty + 27)]), acc)
	_text(Vector2(c.x, ty + 48), "%03d" % (roundi(hd) % 360), 20, ink, HORIZONTAL_ALIGNMENT_CENTER)

	# Horizon and pitch bars, rolling with the suit.
	var roll := -rig._roll
	var px_per_rad := H / deg_to_rad(rig.camera.fov)
	for p: int in [-60, -30, 0, 30, 60]:
		var off := (player.look_pitch - deg_to_rad(p)) * px_per_rad
		if absf(off) > H * 0.30:
			continue
		var dirv := Vector2.RIGHT.rotated(roll)
		var mid := c + Vector2(0, off).rotated(roll)
		var half := 190.0 if p == 0 else 90.0
		for s: float in [-1.0, 1.0]:
			_stroke(mid + dirv * s * 105.0, mid + dirv * s * (105.0 + half * 0.55), Color(INK, a * (0.55 if p == 0 else 0.35)), 1.5)
		if p != 0:
			_text(mid + dirv * 170.0 + Vector2(0, 5), "%+d" % p, 14, Color(INK, a * 0.5))

	# Speed and altitude ladders.
	_ladder(W * 0.155, _speed * 3.6, 50.0, 1.35, a, false, "km/h", acc)
	_ladder(W * 0.845, altitude(), 20.0, 3.2, a, true, "m", acc)
	_text(Vector2(W * 0.155, H * 0.745), STATE_NAMES[player.state], 22, acc, HORIZONTAL_ALIGNMENT_CENTER)
	if player.state == Player.State.BOOST:
		_bar(Rect2(W * 0.155 - 55, H * 0.745 + 12, 110, 5), player.overdrive, acc)
	if player.ground_distance < 400.0:
		_text(Vector2(W * 0.845, H * 0.745), "%d m clear" % roundi(player.ground_distance), 19, ink, HORIZONTAL_ALIGNMENT_CENTER)

	# Reactor and armor, inside the lower corners.
	_bar(Rect2(W * 0.335, H * 0.952, W * 0.135, 7), player.energy / player.spec.energy, acc)
	_text(Vector2(W * 0.335, H * 0.942), "Reactor  %d%%" % roundi(100.0 * player.energy / player.spec.energy), 17, ink)
	var ak := player.armor / player.spec.armor
	_bar(Rect2(W * 0.53, H * 0.952, W * 0.135, 7), ak, Color(INK if ak > 0.3 else WARN, a))
	_text(Vector2(W * 0.53, H * 0.942), "Armor  %d%%" % roundi(100.0 * ak), 17, ink)


func _ladder(x: float, value: float, step: float, ppu: float, a: float, right: bool, unit: String, acc: Color) -> void:
	var cy := size.y * 0.5
	var span := size.y * 0.19
	var sgn := 1.0 if right else -1.0
	var base := floorf(value / step) * step
	for i in range(-5, 7):
		var v := base + i * step
		var y := cy - (v - value) * ppu
		var fade := a * (1.0 - absf(y - cy) / span)
		if v < 0.0 or fade <= 0.0:
			continue
		_stroke(Vector2(x + sgn * 48, y), Vector2(x + sgn * 62, y), Color(INK, fade), 1.6)
		if absf(y - cy) > 24.0:
			_text(Vector2(x + sgn * 70, y + 5), "%d" % v, 15, Color(INK, fade * 0.85), HORIZONTAL_ALIGNMENT_LEFT if right else HORIZONTAL_ALIGNMENT_RIGHT)
	_text(Vector2(x, cy + 13), "%d" % roundi(value), 38, Color(INK, a), HORIZONTAL_ALIGNMENT_CENTER, UIKit.bold)
	_text(Vector2(x, cy + 35), unit, 16, acc, HORIZONTAL_ALIGNMENT_CENTER)


# --- Shared overlays -------------------------------------------------------

func _draw_reticle(c: Vector2) -> void:
	var acc := _accent()
	var ch := weapons.charge
	var gap := 7.0 + 9.0 * ch
	draw_circle(c, 3.4, SHADE)
	draw_circle(c, 2.1, INK)
	for s: float in [-1.0, 1.0]:
		_stroke(c + Vector2(s * gap, 0), c + Vector2(s * (gap + 9), 5), Color(INK, 0.85), 1.8)
	if ch > 0.02:
		draw_arc(c, 25, -PI / 2, -PI / 2 + TAU * ch, 40, SHADE, 6.0, true)
		draw_arc(c, 25, -PI / 2, -PI / 2 + TAU * ch, 40, acc if ch < 1.0 else INK, 3.0, true)
	elif weapons.lance_cooldown > 0.0:
		draw_arc(c, 25, -PI / 2, -PI / 2 + TAU * (1.0 - weapons.lance_cooldown / Weapons.LANCE_COOLDOWN), 40, Color(INK, 0.35), 2.0, true)
	if _hit > 0.0:
		var hc := Color(WARN if _hit_kill else INK, _hit)
		var r := 13.0 + (1.0 - _hit) * 8.0
		for q in 4:
			var d := Vector2.from_angle(PI / 4 + q * PI / 2)
			_stroke(c + d * r, c + d * (r + 9), hc, 2.4)


func _draw_markers() -> void:
	var cam := rig.camera
	for n: Node in get_tree().get_nodes_in_group("drones"):
		var d := n as Drone
		if d.dead:
			continue
		var at := d.get_global_transform_interpolated().origin
		var dist := at.distance_to(player.global_position)
		var locked := d == weapons.target
		var on_screen := not cam.is_position_behind(at)
		var p := cam.unproject_position(at) if on_screen else Vector2.ZERO
		var area := Rect2(Vector2(50, 60), size - Vector2(100, 130))
		if on_screen and area.has_point(p):
			var r := clampf(1300.0 / maxf(dist, 1.0), 11.0, 60.0)
			var col := WARN if locked else Color(1.0, 0.62, 0.50, 0.9)
			for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				_stroke(p + s * r, p + s * r - Vector2(s.x * r * 0.45, 0), col, 2.6 if locked else 1.6)
				_stroke(p + s * r, p + s * r - Vector2(0, s.y * r * 0.45), col, 2.6 if locked else 1.6)
			_text(p + Vector2(0, r + 20), "%d m" % roundi(dist), 16, col, HORIZONTAL_ALIGNMENT_CENTER)
			if d.health < d.max_health:
				_bar(Rect2(p.x - 24, p.y - r - 12, 48, 4), d.health / d.max_health, col)
		else:
			# Edge arrow toward off-screen drones.
			var local := cam.global_transform.basis.inverse() * (at - cam.global_position)
			var dir := Vector2(local.x, -local.y).normalized()
			if dir == Vector2.ZERO:
				dir = Vector2.DOWN
			var e := size * 0.5 + dir * Vector2(size.x * 0.40, size.y * 0.36)
			var s := dir.orthogonal()
			draw_colored_polygon(PackedVector2Array([e + dir * 13, e - dir * 5 + s * 8, e - dir * 5 - s * 8]), WARN if locked else Color(1.0, 0.62, 0.50, 0.75))


func _draw_landing() -> void:
	if not player.is_airborne() or player.ground_distance > 70.0:
		return
	var landing := player.state == Player.State.LANDING
	if not landing and (player.speed() > 45.0 or player.velocity.y > 6.0):
		return
	if rig.camera.is_position_behind(player.ground_point):
		return
	var ok := player.ground_valid
	var col := Color(_accent() if ok else WARN, 0.9 if landing else 0.5)
	var pts := PackedVector2Array()
	var r := 1.4 + (0.9 * clampf(player.ground_distance / 20.0, 0.0, 1.0) if landing else 0.0)
	for i in 33:
		var a := TAU * i / 32.0
		var w := player.ground_point + Vector3(cos(a) * r, 0.08, sin(a) * r)
		if rig.camera.is_position_behind(w):
			return
		pts.append(rig.camera.unproject_position(w))
	draw_polyline(pts, Color(SHADE, col.a * 0.5), 5.0, true)
	draw_polyline(pts, col, 2.2, true)


func _draw_training() -> void:
	var t := training
	_text(Vector2(size.x - 56, 64), "Wave %d" % maxi(t.wave, 1), 28, INK, HORIZONTAL_ALIGNMENT_RIGHT, UIKit.bold)
	_text(Vector2(size.x - 56, 92), "%d left   %d down" % [t.alive.size(), t.kills], 19, _accent(), HORIZONTAL_ALIGNMENT_RIGHT)
	_text(Vector2(size.x - 56, 117), "%d%% accuracy" % roundi(t.accuracy()), 17, Color(INK, 0.85), HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_messages() -> void:
	var c := size * 0.5
	if banner_time > 0.0:
		var a := clampf(banner_time * 2.0, 0.0, 1.0)
		_text(Vector2(c.x, size.y * 0.25), banner, 40, Color(INK, a), HORIZONTAL_ALIGNMENT_CENTER, UIKit.bold)
	if _toast_time > 0.0:
		_text(Vector2(c.x, size.y * 0.71), _toast, 22, Color(INK, clampf(_toast_time * 2.5, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER)
	if prompt != "":
		var w := UIKit.semi.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		draw_style_box(UIKit._box(Color(0.02, 0.03, 0.06, 0.62), 0, 0), Rect2(c.x - w * 0.5 - 24, size.y * 0.80 - 32, w + 48, 48))
		_text(Vector2(c.x, size.y * 0.80), prompt, 24, INK, HORIZONTAL_ALIGNMENT_CENTER)
