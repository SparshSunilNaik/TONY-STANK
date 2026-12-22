extends Node
## Entry point: moves between the hangar menu and play sessions behind a fade.

var hangar: Hangar
var menu: MainMenu
var session: Session
var _layer := CanvasLayer.new()
var _fade := ColorRect.new()
var _note: Label
var _busy := false


func _ready() -> void:
	_layer.layer = 20
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	_fade.color = Color(0.012, 0.018, 0.04, 1)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_fade)
	_note = UIKit.label("", 22, UIKit.DIM, UIKit.semi)
	_note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_note.position.y -= 90
	_note.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_fade.add_child(_note)
	if Game.args.get("demo") == "bench":
		var b := Bench.new()
		b.main = self
		add_child(b)
	var direct: String = Game.args.get("mode", "")
	if direct != "":
		start(Game.Mode.TRAINING if direct == "training" else Game.Mode.FREE_FLIGHT)
	else:
		show_menu()


func show_menu() -> void:
	_busy = true
	await _fade_to(1.0)
	if session:
		session.queue_free()
		session = null
		await get_tree().process_frame
	Game.set_mode(Game.Mode.MENU)
	hangar = Hangar.new()
	add_child(hangar)
	var cl := CanvasLayer.new()
	hangar.add_child(cl)
	menu = MainMenu.new()
	menu.hangar = hangar
	menu.start.connect(start)
	cl.add_child(menu)
	_busy = false
	await _fade_to(0.0)


func start(mode: Game.Mode) -> void:
	if _busy:
		return
	_busy = true
	await _fade_to(1.0)
	if hangar:
		hangar.queue_free()
		hangar = null
		await get_tree().process_frame
	session = Session.new()
	session.mode = mode
	session.finished.connect(show_menu)
	add_child(session)
	await session.build(func(f: float) -> void: _note.text = "Waking the city  %d%%" % roundi(f * 100))
	_note.text = ""
	Game.set_mode(mode)
	if not Game.args.has("demo") and not Game.headless:
		if get_window().has_focus():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:   # the player switched away while loading: do not take their mouse
			session.pause()
	_busy = false
	if Game.args.has("demo") and Game.args.demo != "bench":
		var d := DemoPilot.new()
		d.session = session
		add_child(d)
		d.call("run_" + str(Game.args.demo))
	await _fade_to(0.0)


func _fade_to(a: float) -> void:
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP if a > 0.5 else Control.MOUSE_FILTER_IGNORE
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_fade, "modulate:a", a, 0.30 if a > 0.5 else 0.55)
	await tw.finished
