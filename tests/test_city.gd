extends "res://tests/harness.gd"
## City generation, collision coverage, and flight inside the real map.


func suite() -> void:
	var a := CityChunk.new()
	var b := CityChunk.new()
	a.generate(Vector2i(6, 9))
	b.generate(Vector2i(6, 9))
	check("generation is deterministic", a.mesh.v == b.mesh.v and a.boxes.size() == b.boxes.size())
	check("blocks contain buildings", a.mesh.v.size() > 200 and a.boxes.size() > 5, [a.mesh.v.size(), a.boxes.size()])
	var kinds := {}
	for v in CityPlan.blocks():
		kinds[CityPlan.kind(v)] = true
	check("landmark blocks are all placed", kinds.size() >= 10, kinds.size())

	var city := CityWorld.new()
	add_child(city)
	await city.build()
	await ticks(5)
	var p := Player.new()
	p.external_control = true
	add_child(p)
	p.place(Transform3D(Basis.IDENTITY, CityPlan.home_pad() + Vector3(0, 0.1, 0)))
	await ticks(60)
	check("home pad holds the player", p.state == Player.State.GROUNDED and absf(p.global_position.y - CityPlan.home_pad().y) < 0.3, p.global_position.y)

	# Roofs under a grid of points must be landable almost everywhere.
	var space := p.get_world_3d().direct_space_state
	var hits := 0
	var roofs := 0
	var tried := 0
	for x in range(-900, 900, 47):
		for z in range(-1150, 1150, 53):
			tried += 1
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 900, z), Vector3(x, -50, z), 1)
			var r := space.intersect_ray(q)
			if not r.is_empty():
				hits += 1
				if r.position.y > 8.0 and r.normal.y > 0.9:
					roofs += 1
	check("land has no holes", hits == tried, [hits, tried])
	check("plenty of flat rooftops", roofs > tried * 0.35, float(roofs) / tried)

	# Full-speed runs through downtown from several directions. After a crash the
	# suit must be outside solid geometry and flying again.
	var stuck := 0
	var shape := SphereShape3D.new()
	shape.radius = 0.2
	for i in 10:
		var ang := TAU * i / 10.0
		p.global_position = Vector3(-250, 90, 330) + Vector3(sin(ang), 0, cos(ang)) * 900.0
		p.velocity = Vector3.ZERO
		p.look_yaw = ang
		p.look_pitch = 0.0
		p._begin_flight()
		p.cmd.move = Vector2(0, 1)
		p.cmd.boost = true
		await secs(4.0)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.transform.origin = p.chest()
		q.collision_mask = 1
		if not space.intersect_shape(q, 1).is_empty() or p.global_position.y < -4.0:
			stuck += 1
	check("ten overdrive runs into downtown, never inside a building", stuck == 0, stuck)
	p.cmd.boost = false
	p.cmd.move = Vector2.ZERO
	p.respawn(true)
	await ticks(30)
	check("home recovery works", p.global_position.distance_to(CityPlan.home_pad()) < 1.0)
