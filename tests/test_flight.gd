extends "res://tests/harness.gd"
## Movement: every flight state, collisions, landing and recovery.

var p: Player


func suite() -> void:
	add_child(TestRange.new())
	p = Player.new()
	p.external_control = true
	add_child(p)
	var pad := Transform3D(Basis.IDENTITY, Vector3(0, 60.05, 0))
	p.place(pad)
	await ticks(30)
	check("starts grounded on the roof", p.state == Player.State.GROUNDED and p.is_on_floor())

	p.cmd.move = Vector2(0, 1)
	await secs(1.0)
	check("walks forward", p.global_position.z < -3.0 and p.global_position.z > -8.0, p.global_position.z)
	p.cmd.move = Vector2(0, -1)
	p.cmd.boost = true
	await secs(1.0)
	check("runs faster than it walks", p.global_position.z > 3.0, p.global_position.z)
	reset(pad)

	p.cmd.toggle_flight = true
	var t := await until(func() -> bool: return p.state == Player.State.HOVER, 4.0)
	check("takes off within 2 s", t < 2.0, t)
	await secs(1.0)
	var y0 := p.global_position.y
	check("clears the roof", y0 > 63.0, y0)
	await secs(3.0)
	check("hover holds altitude and position", absf(p.global_position.y - y0) < 0.3 and p.speed() < 0.2, p.speed())

	p.cmd.vertical = 1.0
	await secs(1.5)
	check("ascends", p.global_position.y > y0 + 12.0, p.global_position.y - y0)
	p.cmd.vertical = -1.0
	await secs(1.0)
	p.cmd.vertical = 0.0
	check("descends", p.velocity.y < -5.0, p.velocity.y)
	await secs(1.5)
	p.cmd.move = Vector2(1, 0)
	await secs(0.8)
	check("strafes right", p.velocity.x > 12.0 and absf(p.velocity.z) < 1.0, p.velocity.x)
	p.cmd.move = Vector2.ZERO

	place_air(Vector3(0, 300, 1500))
	p.cmd.move = Vector2(0, 1)
	t = await until(func() -> bool: return p.speed() > p.spec.cruise_speed * 0.9, 5.0)
	check("reaches cruise in under 2 s", t < 2.0, t)
	check("state is CRUISE", p.state == Player.State.CRUISE)
	p.look_yaw = PI / 2
	t = await until(func() -> bool: return p.velocity.normalized().x < -0.97, 4.0)
	check("a 90 degree turn at cruise keeps its speed", t < 1.2 and p.speed() > 40.0, [t, p.speed()])
	p.look_yaw = 0.0
	p.cmd.boost = true
	var boomed := [false]
	p.overdrive_started.connect(func() -> void: boomed[0] = true, CONNECT_ONE_SHOT)
	await secs(1.0)
	check("boost state and speed", p.state == Player.State.BOOST and p.speed() > 80.0, p.speed())
	await secs(4.0)
	check("overdrive reaches top speed", p.speed() > p.spec.overdrive_speed * 0.95 and boomed[0], p.speed())
	p.cmd.boost = false
	p.cmd.move = Vector2.ZERO
	p.cmd.brake = true
	var z0 := p.global_position.z
	await ticks(3)
	check("state is BRAKE", p.state == Player.State.BRAKE)
	t = await until(func() -> bool: return p.speed() < 1.0, 6.0)
	check("emergency brake from top speed in under 2.5 s", t < 2.5, [t, z0 - p.global_position.z])
	p.cmd.brake = false

	place_air(Vector3(0, 700, 1500))
	p.cmd.move = Vector2(0, 1)
	await secs(3.0)
	var level := p.speed()
	p.look_pitch = -1.0
	await secs(3.0)
	check("dives run faster than level flight", p.speed() > level + 10.0, [level, p.speed()])

	place_air(Vector3(0, 100, 300))
	p.cmd.move = Vector2(0, 1)
	p.cmd.boost = true
	p.look_yaw = 0.0
	p.global_position.x = 80.0
	var hit := [0.0]
	p.impacted.connect(func(s: float, _pt: Vector3, _n: Vector3) -> void: hit[0] = maxf(hit[0], s))
	var furthest := 0.0
	for i in 120 * 8:
		await ticks(1)
		furthest = minf(furthest, p.global_position.z)
		if hit[0] > 0.0:
			break
	check("a 3 m wall stops overdrive flight, no tunnelling", furthest > -598.6 and hit[0] > 100.0, [furthest, hit[0]])
	check("crash enters RECOVER", p.state == Player.State.RECOVER)
	idle()
	t = await until(func() -> bool: return p.state == Player.State.HOVER, 3.0)
	check("recovers to a hover by itself", t < 1.5, t)

	place_air(Vector3(5, 95, 5))
	p.cmd.toggle_flight = true
	await ticks(2)
	check("landing approach starts", p.state == Player.State.LANDING)
	t = await until(func() -> bool: return p.state == Player.State.GROUNDED, 8.0)
	check("lands on the rooftop", t < 6.0 and absf(p.global_position.y - 60.0) < 0.2, [t, p.last_impact])
	check("assisted touchdown is gentle", p.last_impact < 8.0, p.last_impact)
	p.cmd.move = Vector2(0, 1)
	await secs(0.5)
	check("walks again after landing", p.state == Player.State.GROUNDED and p.velocity.z < -3.0)

	place_air(Vector3(5, 95, 5))
	p.cmd.toggle_flight = true
	p.cmd.vertical = -1.0
	await until(func() -> bool: return p.state == Player.State.GROUNDED, 8.0)
	check("holding descend gives a hard landing", p.last_impact > 14.0, p.last_impact)

	place_air(Vector3(0, 30, 400))
	p.cmd.toggle_flight = true
	await ticks(3)
	check("refuses to land on water", p.state != Player.State.LANDING)
	p.cmd.vertical = -1.0
	await secs(4.0)
	check("cannot be forced onto water", p.state != Player.State.GROUNDED and p.global_position.y > 0.4, p.global_position.y)

	place_air(Vector3(0, 100, -596))
	p.cmd.toggle_flight = true
	p.cmd.move = Vector2(0, 1)
	await secs(2.0)
	check("does not land on a wall", absf(p.global_position.z) < 599.0)

	reset(pad)
	p.global_position = Vector3(0, -60, 0)
	await secs(0.3)
	check("falling out of the world recovers", p.global_position.y > 55.0, p.global_position.y)
	place_air(Vector3(900, 40, 0))
	p.cmd.respawn = true
	await ticks(5)
	check("manual recovery returns to safety", p.global_position.distance_to(pad.origin) < 5.0)

	reset(pad)
	p.cmd.move = Vector2(0, 1)
	p.cmd.boost = true
	await secs(3.5)
	check("running off a roof turns into flight", p.is_airborne(), p.global_position.y)


func idle() -> void:
	p.cmd.move = Vector2.ZERO
	p.cmd.vertical = 0.0
	p.cmd.boost = false
	p.cmd.brake = false


func reset(x: Transform3D) -> void:
	idle()
	p.place(x)
	await ticks(5)


func place_air(pos: Vector3) -> void:
	idle()
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.look_yaw = 0.0
	p.look_pitch = 0.0
	p._begin_flight()
	await ticks(2)
