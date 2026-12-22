extends "res://tests/harness.gd"
## Pulse, lance, energy, target lock, drones and training waves.

var p: Player
var w: Weapons
var b: Bolts


func suite() -> void:
	add_child(TestRange.new())
	p = Player.new()
	p.external_control = true
	add_child(p)
	p.place(Transform3D(Basis.IDENTITY, Vector3(0, 60.05, 0)))
	var v := SuitVisual.new()
	v.player = p
	p.add_child(v)
	b = Bolts.new()
	b.player = p
	add_child(b)
	w = Weapons.new()
	w.external_control = true
	add_child(w)
	w.setup(p, v, null, b)
	await ticks(10)

	w.want_fire = true
	await secs(0.5)
	w.want_fire = false
	check("pulse fires at its cadence", w.shots >= 3 and w.shots <= 5, w.shots)
	check("bolts are in flight", b.active_count() > 0, b.active_count())
	await secs(2.5)
	check("bolts expire or hit", b.active_count() == 0)

	var d := _drone(Vector3(0, 62, -60))
	await ticks(3)
	d.set_physics_process(false)
	var hp := d.health
	w.want_fire = true
	await secs(0.45)
	w.want_fire = false
	await secs(0.4)
	check("hits register and damage the drone", d.health < hp and w.hits > 0, [hp, d.health])
	d.queue_free()
	await ticks(3)
	d = _drone(Vector3(30, 90, -60))
	await ticks(3)
	var downs := [0]
	d.destroyed.connect(func(_x: Drone) -> void: downs[0] += 1)
	d.set_physics_process(true)
	d.hurt(1000.0, d.global_position, Vector3.FORWARD)
	d.hurt(1000.0, d.global_position, Vector3.FORWARD)
	check("destruction fires exactly once", downs[0] == 1 and d.dead)
	await secs(2.0)
	check("wreck is cleaned up", not is_instance_valid(d))

	var e := _drone(Vector3(1.0, 62, -150))
	await ticks(3)
	e.set_physics_process(false)
	w.want_charge = true
	await secs(1.1)
	check("lance charges fully", w.charge >= 1.0, w.charge)
	w.want_charge = false
	await ticks(3)
	check("lance destroys a light drone in one shot", e.dead and w.lance_cooldown > 0.0)

	p.unlimited_energy = false
	p.energy = 1.0
	var n := w.shots
	w.want_fire = true
	await ticks(4)
	w.want_fire = false
	check("an empty reactor cannot fire", w.shots == n, p.energy)
	await secs(1.0)
	check("energy regenerates", p.energy > 12.0, p.energy)

	var near := _drone(Vector3(4, 62, -80))
	var far := _drone(Vector3(-200, 70, 200))
	await ticks(3)
	w.cycle_lock()
	check("lock prefers what you look at", w.target == near)
	near.hurt(1000.0, near.global_position, Vector3.UP)
	await ticks(3)
	check("lock drops when the target dies", w.target == null)
	far.queue_free()

	# A live drone must notice, close in, and land shots on a hovering player.
	p.respawn()
	p._begin_flight()
	p.global_position = Vector3(0, 100, 0)
	var hunter := _drone(Vector3(0, 110, -150))
	hunter.skill = 2
	var hurt := [0.0]
	p.damaged.connect(func(a: float) -> void: hurt[0] += a)
	await secs(12.0)
	check("drone engages", hunter.mode == Drone.Mode.ENGAGE and hunter.global_position.distance_to(p.global_position) < 110.0, hunter.global_position.distance_to(p.global_position))
	check("drone shots can hit", hurt[0] > 0.0, hurt[0])
	hunter.queue_free()

	var t := Training.new()
	t.areas = [Vector3(0, 120, -200)]
	t.intermission = 0.3
	add_child(t)
	t.setup(p, w, b, null)
	await secs(1.2)
	check("wave one spawns", t.wave == 1 and t.alive.size() == 4, t.alive.size())
	for x in t.alive.duplicate():
		x.hurt(1000.0, x.global_position, Vector3.UP)
	check("kills are counted", t.kills == 4 and t.alive.is_empty())
	await secs(0.5)
	check("next wave follows and is larger", t.wave == 2 and t.alive.size() == 5, t.alive.size())
	t.restart()
	await ticks(3)
	check("training restarts cleanly", t.wave == 0 and t.kills == 0 and get_tree().get_nodes_in_group("drones").is_empty())


func _drone(at: Vector3) -> Drone:
	var d := Drone.new()
	d.player = p
	d.bolts = b
	d.anchor = at
	d.position = at
	add_child(d)
	return d
