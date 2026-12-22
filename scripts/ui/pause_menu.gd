class_name PauseMenu
extends Control
## In-flight pause: resume, restart, atmosphere, settings, leave.

var session: Session
var _list: VBoxContainer
var _panel: SettingsPanel


func _ready() -> void:
	theme = UIKit.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.012, 0.018, 0.04, 0.62)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)
	_list = VBoxContainer.new()
	_list.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	_list.offset_left = 96
	_list.alignment = BoxContainer.ALIGNMENT_CENTER
	_list.add_theme_constant_override("separation", 3)
	add_child(_list)
	_list.add_child(UIKit.label("Paused", 54, UIKit.INK, UIKit.bold))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(UIKit.label("Atmosphere", 20, UIKit.DIM))
	var o := OptionButton.new()
	for id: String in Atmosphere.ORDER:
		o.add_item(Atmosphere.PRESETS[id].title)
	o.select(Atmosphere.ORDER.find(session.atmosphere.current))
	o.item_selected.connect(func(i: int) -> void:
		Settings.set_value("atmosphere", Atmosphere.ORDER[i])
		session.atmosphere.apply(Atmosphere.ORDER[i], true))
	row.add_child(o)
	for e: Array in [["Resume", session.resume], ["Restart", session.restart], ["Respawn", func() -> void:
				session.resume()
				session.player.respawn()],
			["Camera settings", _open.bind("Camera")], ["Graphics settings", _open.bind("Graphics")], ["Audio settings", _open.bind("Audio")], ["Controls", _open.bind("Controls")],
			["Return to main menu", session.leave], ["Quit", func() -> void: get_tree().quit()]]:
		_list.add_child(UIKit.entry(e[0], e[1], 26))
	_list.add_child(row)
	(_list.get_child(1) as Button).grab_focus.call_deferred()


func _open(tab: String) -> void:
	_list.visible = false
	_panel = SettingsPanel.new(tab)
	_panel.closed.connect(_close)
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(PRESET_CENTER)


func _close() -> void:
	_panel.queue_free()
	_panel = null
	_list.visible = true
	(_list.get_child(1) as Button).grab_focus()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _panel:
			_close()
		else:
			session.resume()
