class_name Wingman
extends Player
## A companion suit flying formation. It is a real Player driven by a small
## autopilot, so it banks, boosts, collides and lands with the same physics.

var leader: Player
var slot := Vector3.ZERO
var visual: SuitVisual


func _ready() -> void:
	super()
	external_control = true
	collision_layer = 0
	visual = SuitVisual.new()
	visual.player = self
	add_child(visual)


func _physics_process(dt: float) -> void:
	if leader and is_instance_valid(leader):
		_steer(dt)
	super(dt)


func _steer(dt: float) -> void:
	var yaw := leader.look_yaw if leader.speed() < 14.0 else atan2(-leader.velocity.x, -leader.velocity.z)
	var spread := 1.0 + leader.speed() * 0.008
	var goal := leader.global_position + Basis(Vector3.UP, yaw) * (slot * spread) + leader.velocity * 0.22
	if not leader.is_airborne():
		goal.y = leader.global_position.y + 5.0 + absf(slot.x) * 0.3
	var to := goal - global_position
	var dist := to.length()
	cmd.toggle_flight = state == State.GROUNDED
	cmd.brake = false
	cmd.vertical = 0.0
	if dist > 420.0:
		global_position = goal - to.normalized() * 160.0   # catch up out of sight
		velocity = leader.velocity
		reset_physics_interpolation()
	var want := to.normalized()
	var fast := leader.speed() > 24.0 or dist > 45.0
	if fast:
		var dir := (leader.velocity + to * 1.5).normalized()
		look_yaw = lerp_angle(look_yaw, atan2(-dir.x, -dir.z), 1.0 - exp(-7.0 * dt))
		look_pitch = lerpf(look_pitch, asin(clampf(dir.y, -1, 1)), 1.0 - exp(-7.0 * dt))
		cmd.move = Vector2(0, 1)
		cmd.boost = leader.speed() + dist * 0.9 > spec.cruise_speed * 1.12
		# Trim toward the leader's speed so the formation holds together.
		var ahead := to.dot(leader.velocity.normalized())
		var pace := leader.speed() + ahead * 1.3
		if speed() > pace + 3.0:
			velocity = velocity.lerp(velocity.normalized() * maxf(pace, 5.0), 1.0 - exp(-3.5 * dt))
	else:
		look_yaw = lerp_angle(look_yaw, leader.look_yaw, 1.0 - exp(-4.0 * dt))
		look_pitch = 0.0
		var local := Basis(Vector3.UP, look_yaw).inverse() * want * clampf(dist / 9.0, 0.0, 1.0)
		cmd.boost = false
		cmd.move = Vector2(local.x, -local.z)
		cmd.vertical = local.y
