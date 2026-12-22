class_name Session
extends Node3D
## One play session: city, player, cameras, HUD, and optional training.

signal finished

var mode := Game.Mode.FREE_FLIGHT
var city: CityWorld
var atmosphere: Atmosphere
var player: Player
var visual: SuitVisual
var rig: CameraRig
var fx: PlayerFX
var bolts: Bolts
var weapons: Weapons
var hud: HUD
var training: Training
var tutorial: Tutorial
var flock: Array[Wingman] = []
var ui := CanvasLayer.new()

var _overlay: Control
var _slow := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	ui.layer = 5
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui)


func build(on_progress: Callable) -> void:
	city = CityWorld.new()
	add_child(city)
	city.progress.connect(on_progress)
	await city.build()
	atmosphere = Atmosphere.new()
	add_child(atmosphere)
	atmosphere.apply(Game.args.get("sky", Settings.get_value("atmosphere")), true)
	atmosphere.thunder.connect(func(delay: float) -> void:
		await get_tree().create_timer(delay).timeout
		Sfx.play("thunder", randf_range(0.5, 1.0), randf_range(0.8, 1.05)))
	player = Player.new()
	add_child(player)
	player.unlimited_energy = mode == Game.Mode.FREE_FLIGHT
	visual = SuitVisual.new()
	visual.player = player
	player.add_child(visual)
	rig = CameraRig.new()
	add_child(rig)
	rig.bind(player, visual)
	fx = PlayerFX.new()
	fx.density = float(Settings.get_value("effects_density"))
	add_child(fx)
	fx.setup(player, visual)
	bolts = Bolts.new()
	bolts.fx = fx
	bolts.player = player
	add_child(bolts)
	weapons = Weapons.new()
	add_child(weapons)
	weapons.setup(player, visual, fx, bolts)
	set_suit(Settings.get_value("suit"))
	player.place(Transform3D(Basis(Vector3.UP, deg_to_rad(66)), CityPlan.home_pad() + Vector3(0, 0.1, 0)))
	visual.heading = player.look_yaw
	atmosphere.follow = player
	hud = HUD.new()
	hud.player = player
	hud.visual = visual
	hud.weapons = weapons
	hud.rig = rig
	ui.add_child(hud)
	hud.process_mode = Node.PROCESS_MODE_PAUSABLE
	Sfx.bind(player, visual, weapons, bolts)
	Settings.changed.connect(_on_settings)
	_on_settings()
	if mode == Game.Mode.TRAINING:
		_start_training()
	elif not bool(Settings.get_value("tutorial_done")) and not Game.args.has("demo"):
		tutorial = Tutorial.new()
		tutorial.player = player
		tutorial.hud = hud
		add_child(tutorial)
	var ahead := player.global_position + player.look_basis() * Vector3(0, 1.5, -6)
	fx.prewarm(ahead)
	bolts.beam(ahead, ahead + Vector3(1, 0, 0), Color.BLACK, 0.1)
	bolts.shoot(ahead, Vector3.UP * 30.0, 0.0, false, Color.BLACK)
	for f: Dictionary in visual.flames.values():
		(f.node as Node3D).visible = true
	hud.prewarm = 6
	for i in 8:
		await get_tree().process_frame
	if Lean.on:
		await _warm_shaders()
	bolts.clear()
	Sfx.play("startup", 0.8)
	visual.set_flame_levels(0.0, 0.0)


## A software renderer compiles each shader the first time it is drawn, which
## can take half a second. Draw one of everything behind the loading fade.
func _warm_shaders() -> void:
	var sky := atmosphere.current
	var cam := Camera3D.new()
	cam.far = 16000.0
	add_child(cam)
	# Surfaces lit by a thruster or a pulse use a second version of each shader.
	var lamp := OmniLight3D.new()
	lamp.omni_range = 120.0
	lamp.light_energy = 0.1
	cam.add_child(lamp)
	var drone: Drone = null
	if mode == Game.Mode.TRAINING:
		drone = Drone.new()
		drone.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(drone)
	for id: String in ["storm", sky]:
		atmosphere.apply(id, true)
		for v: Array in [[player.global_position + Vector3(0, 2, 6), 0.0], [Vector3(-59, 14, 260), 0.0], [Vector3(-200, 60, -330), 1.0], [Vector3(700, 300, 700), 1.1], [Vector3(1150, 12, 700), 0.7]]:
			cam.global_transform = Transform3D(Basis(Vector3.UP, v[1]), v[0])
			cam.make_current()
			fx.prewarm(cam.global_transform * Vector3(0, 0, -8))
			if drone:
				drone.global_position = cam.global_transform * Vector3(2, 0, -9)
			for lit: bool in [true, false]:
				lamp.visible = lit
				for i in 2:
					await get_tree().process_frame
	rig.camera.make_current()
	cam.queue_free()
	if drone:
		drone.queue_free()
	rig.set_view(CameraRig.View.HELMET)
	for i in 3:
		await get_tree().process_frame
	rig.set_view(CameraRig.View.CHASE)
	fx.settle()
	await get_tree().process_frame


func _start_training() -> void:
	training = Training.new()
	training.difficulty = int(Settings.get_value("difficulty"))
	add_child(training)
	training.setup(player, weapons, bolts, fx)
	hud.training = training
	training.wave_started.connect(func(n: int, c: int) -> void: hud.show_banner("Wave %d: %d drones" % [n, c]))
	training.wave_cleared.connect(func(n: int, t: float) -> void: hud.show_banner("Wave %d clear in %d s" % [n, roundi(t)]))
	training.drone_down.connect(func(at: Vector3) -> void:
		Sfx.play_at("explode", at, 1.6, randf_range(0.9, 1.1))
		if at.distance_to(player.global_position) < 35.0:
			rig.shake(0.25))


func _on_settings() -> void:
	fx.density = float(Settings.get_value("effects_density"))
	visual.effects = fx.density
	if training:
		training.difficulty = int(Settings.get_value("difficulty"))


func set_suit(id: String) -> void:
	var s := SuitCatalog.spec(id)
	player.set_spec(s)
	visual.equip(id)


func toggle_flock() -> void:
	if not flock.is_empty():
		for w in flock:
			fx.ring(w.global_position, Vector3.UP, 3.0, 0.4, w.visual.energy_color, 0.6)
			w.queue_free()
		flock.clear()
		Game.say("Flock dismissed")
		return
	var i := 0
	for id: String in SuitCatalog.ORDER:
		if id == player.spec.id:
			continue
		var w := Wingman.new()
		w.leader = player
		w.slot = [Vector3(5.5, 0.8, 5.5), Vector3(-5.5, 0.8, 5.5), Vector3(0, 3.4, 9.5)][i]
		add_child(w)
		w.set_spec(SuitCatalog.spec(id))
		w.visual.equip(id)
		if Lean.on:   # three suits' worth of thruster lights cost more than they show
			for l: OmniLight3D in w.visual.find_children("*", "OmniLight3D", true, false):
				l.omni_range = 0.01
		w.global_position = player.global_position + Basis(Vector3.UP, player.look_yaw) * (w.slot * 4.0 + Vector3(0, 8, 24))
		w.look_yaw = player.look_yaw
		w.visual.heading = w.look_yaw
		w._begin_flight()
		w.reset_physics_interpolation()
		flock.append(w)
		i += 1
	Game.say("Flock inbound")
	Sfx.play("startup", 0.6, 1.1)


# --- Menus over the game ---------------------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	if _overlay or player == null:
		return
	if e.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		pause()
	elif e.is_action_pressed("suits"):
		get_viewport().set_input_as_handled()
		open_suits()
	elif e.is_action_pressed("flock"):
		toggle_flock()
	elif e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and player and _overlay == null and not Game.args.has("demo") and not Game.headless:
		pause()


func pause() -> void:
	get_tree().paused = true
	Game._cap()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var m := PauseMenu.new()
	m.session = self
	_show_overlay(m)


func resume() -> void:
	_clear_overlay()
	get_tree().paused = false
	Game._cap()
	Engine.time_scale = 1.0
	player.controls_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Suit call: the world drops to slow motion while you choose.
func open_suits() -> void:
	Engine.time_scale = 0.06
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var p := SuitPage.new()
	p.picked.connect(func(id: String) -> void:
		set_suit(id)
		fx.ring(player.global_position + Vector3.UP, Vector3.UP, 3.2, 0.05, visual.energy_color, 1.0))
	p.closed.connect(resume)
	_show_overlay(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	p.position.x = 70
	p.grow_vertical = Control.GROW_DIRECTION_BOTH


func _show_overlay(c: Control) -> void:
	_clear_overlay()
	_overlay = c
	c.process_mode = Node.PROCESS_MODE_ALWAYS
	ui.add_child(c)


func _clear_overlay() -> void:
	if _overlay:
		_overlay.queue_free()
		_overlay = null


func restart() -> void:
	resume()
	if training:
		training.restart()
	player.respawn(true)
	player.look_yaw = deg_to_rad(66)


func leave() -> void:
	_clear_overlay()
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.unbind()
	finished.emit()


func _process(_dt: float) -> void:
	Sfx.rain_level = Atmosphere.PRESETS[atmosphere.current].rain if atmosphere and atmosphere.current != "" else 0.0


func _exit_tree() -> void:
	Engine.time_scale = 1.0
