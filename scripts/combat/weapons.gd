class_name Weapons
extends Node3D
## Palm pulse, charged lance, target lock and aim assist for the player.

signal fired(side: String)
signal lance_fired(power: float)
signal hit_confirmed(killed: bool)
signal lock_changed(target: Drone)

const LANCE_TIME := 1.0
const LANCE_COOLDOWN := 0.9
const LOCK_RANGE := 700.0

var player: Player
var visual: SuitVisual
var fx: PlayerFX
var bolts: Bolts
var charge := 0.0          # 0..1
var lance_cooldown := 0.0
var target: Drone
var shots := 0
var hits := 0
var want_fire := false     # set by input, tests or the demo pilot
var want_charge := false
var external_control := false

var _next := 0.0
var _side := "r"


func setup(p: Player, v: SuitVisual, f: PlayerFX, b: Bolts) -> void:
	player = p
	visual = v
	fx = f
	bolts = b


func _physics_process(dt: float) -> void:
	if player == null:
		return
	if not external_control:
		var live := player.controls_enabled
		want_fire = live and Input.is_action_pressed("fire")
		want_charge = live and Input.is_action_pressed("charge")
		if live and Input.is_action_just_pressed("lock_target"):
			cycle_lock()
	_next = maxf(_next - dt, 0.0)
	lance_cooldown = maxf(lance_cooldown - dt, 0.0)
	if target and (not is_instance_valid(target) or target.dead or target.global_position.distance_to(player.global_position) > LOCK_RANGE * 1.15):
		_set_lock(null)
	var aim := aim_point()
	if visual:
		visual.aim_dir = (aim - player.chest()).normalized()

	if want_charge and lance_cooldown <= 0.0:
		charge = minf(charge + dt / LANCE_TIME, 1.0)
		if visual:
			visual.aim_hold.r = 0.35
	elif charge > 0.0:
		if charge > 0.3:
			_lance(charge, aim)
		charge = 0.0
	if visual:
		visual.charge_glow = charge
	if want_fire and _next <= 0.0 and charge <= 0.0 and player.state != Player.State.RECOVER:
		_pulse(aim)


## Where the reticle points, bent toward a target near the centre.
func aim_point() -> Vector3:
	var origin := player.chest()
	var dir := player.aim_direction()
	var t := target if target and is_instance_valid(target) else null
	var best := deg_to_rad(9.0 if t else 3.2)
	if t and dir.angle_to((t.global_position - origin).normalized()) > best:
		t = null
	if t == null:
		for d: Node in get_tree().get_nodes_in_group("drones"):
			var dr := d as Drone
			if dr.dead:
				continue
			var a := dir.angle_to((dr.global_position - origin).normalized())
			if a < best and origin.distance_to(dr.global_position) < 450.0:
				best = a
				t = dr
	if t:
		var flight := origin.distance_to(t.global_position) / Bolts.PLAYER_SPEED
		return t.global_position + t.velocity * flight
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 900.0, Player.LAYER_WORLD | Player.LAYER_DRONES)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.position if r else origin + dir * 900.0


func cycle_lock() -> void:
	var dir := player.aim_direction()
	var best: Drone = null
	var score := INF
	for d: Node in get_tree().get_nodes_in_group("drones"):
		var dr := d as Drone
		if dr.dead or dr == target:
			continue
		var to := dr.global_position - player.chest()
		if to.length() > LOCK_RANGE:
			continue
		var s := dir.angle_to(to.normalized()) * 300.0 + to.length() * 0.25
		if s < score:
			score = s
			best = dr
	_set_lock(best)


func _set_lock(d: Drone) -> void:
	target = d
	lock_changed.emit(d)


func _muzzle(side: String) -> Vector3:
	return visual.palm(side) if visual else player.chest()


func _pulse(aim: Vector3) -> void:
	if not player.spend(1.6):
		return
	_next = player.spec.pulse_interval
	_side = "l" if _side == "r" else "r"
	shots += 1
	if visual:
		visual.fire(_side)
	var from := _muzzle(_side)
	var dir := (aim - from).normalized()
	bolts.shoot(from, dir * Bolts.PLAYER_SPEED + player.velocity * 0.25, player.spec.pulse_damage, true,
		visual.energy_color if visual else Color.ORANGE, func(killed: bool) -> void:
			hits += 1
			_on_hit(killed))
	fired.emit(_side)


func _lance(power: float, aim: Vector3) -> void:
	if not player.spend(18.0 * power):
		return
	lance_cooldown = LANCE_COOLDOWN
	shots += 1
	if visual:
		visual.fire("r", 2.2)
	var from := _muzzle("r")
	var dir := (aim - from).normalized()
	var reach := 900.0
	var space := get_world_3d().direct_space_state
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * reach, Player.LAYER_WORLD))
	var end := from + dir * reach
	var normal := -dir
	if wall:
		end = wall.position
		normal = wall.normal
	# Thick beam: everything within a couple of metres of the line is hit.
	var any := false
	for d: Node in get_tree().get_nodes_in_group("drones"):
		var dr := d as Drone
		if dr.dead:
			continue
		var near := Geometry3D.get_closest_point_to_segment(dr.global_position, from, end)
		if near.distance_to(dr.global_position) < 2.8:
			any = true
			_on_hit(dr.hurt(player.spec.lance_damage * power, near, dir))
	if any:
		hits += 1
	bolts.beam(from, end, visual.energy_color if visual else Color.ORANGE, power)
	if wall and fx:
		fx.burst(end, normal, 1.6 * power, Color(1.0, 0.8, 0.6))
		fx.dust(end, 0.8 * power)
	if player.is_airborne():
		player.velocity -= dir * 7.0 * power
	lance_fired.emit(power)


func _on_hit(killed: bool) -> void:
	hit_confirmed.emit(killed)
