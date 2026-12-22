class_name Training
extends Node3D
## Endless drone waves with simple scoring. Nothing here runs in Free Flight.

signal wave_started(number: int, count: int)
signal wave_cleared(number: int, seconds: float)
signal drone_down(at: Vector3)

const AREAS := [Vector3(1160, 95, 250), Vector3(-1230, 110, -80), Vector3(90, 290, -40), Vector3(1160, 120, -420), Vector3(-250, 150, -560)]

var player: Player
var bolts: Bolts
var fx: PlayerFX
var weapons: Weapons
var areas: Array = AREAS
var wave := 0
var kills := 0
var alive: Array[Drone] = []
var area := Vector3.ZERO
var wave_time := 0.0
var damage_taken := 0.0
var difficulty := 1
var intermission := 2.5

var _wait := 1.0


func setup(p: Player, w: Weapons, b: Bolts, f: PlayerFX) -> void:
	player = p
	weapons = w
	bolts = b
	fx = f
	p.damaged.connect(func(a: float) -> void: damage_taken += a)


func _physics_process(dt: float) -> void:
	if player == null:
		return
	if alive.is_empty():
		_wait -= dt
		if _wait <= 0.0:
			_start_wave()
	else:
		wave_time += dt


func _start_wave() -> void:
	wave += 1
	wave_time = 0.0
	# Nearest area first so the opening fight is close to home.
	var sorted := areas.duplicate()
	sorted.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(player.global_position) < b.distance_to(player.global_position))
	area = sorted[0 if wave == 1 or sorted.size() == 1 else 1 + (wave % 2) * int(sorted.size() > 2)]
	var count := mini(2 + wave + difficulty, 12)
	for i in count:
		var d := Drone.new()
		d.player = player
		d.bolts = bolts
		d.fx = fx
		d.skill = difficulty
		d.heavy = wave >= 3 and i % 4 == 0
		var a := TAU * i / count
		d.anchor = area + Vector3(cos(a) * 46.0, (i % 3) * 16.0, sin(a) * 46.0)
		d.position = d.anchor
		d.destroyed.connect(_on_destroyed)
		add_child(d)
		alive.append(d)
	wave_started.emit(wave, count)


func _on_destroyed(d: Drone) -> void:
	alive.erase(d)
	kills += 1
	drone_down.emit(d.global_position)
	if alive.is_empty():
		_wait = intermission
		wave_cleared.emit(wave, wave_time)


func accuracy() -> float:
	return 100.0 * weapons.hits / maxf(weapons.shots, 1.0)


func restart() -> void:
	for d in alive:
		if is_instance_valid(d):
			d.queue_free()
	alive.clear()
	bolts.clear()
	wave = 0
	kills = 0
	damage_taken = 0.0
	weapons.shots = 0
	weapons.hits = 0
	_wait = 1.0
