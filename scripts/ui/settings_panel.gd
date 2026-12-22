class_name SettingsPanel
extends PanelContainer
## Tabbed settings used by both the main menu and the pause menu.

signal closed

var _body: VBoxContainer
var _tabs: HBoxContainer
var _tab := "Flight"
var _listening := ""
var _listen_button: Button


func _init(start := "Flight") -> void:
	_tab = start


func _ready() -> void:
	theme = UIKit.theme()
	custom_minimum_size = Vector2(760, 620)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	v.add_child(_tabs)
	for t: String in ["Flight", "Camera", "Graphics", "Audio", "Controls"]:
		var b := Button.new()
		b.text = t
		b.toggle_mode = true
		b.add_theme_font_override("font", UIKit.semi)
		b.pressed.connect(func() -> void:
			Sfx.play("ui_move", 0.6)
			_show(t))
		_tabs.add_child(b)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 9)
	sc.add_child(_body)
	var back := Button.new()
	back.text = "Done"
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.custom_minimum_size.x = 130
	back.pressed.connect(func() -> void:
		Sfx.play("ui_ok", 0.6)
		closed.emit())
	v.add_child(back)
	_show(_tab)
	(_tabs.get_child(0) as Button).grab_focus()


func _show(t: String) -> void:
	_tab = t
	_listening = ""
	for b: Button in _tabs.get_children():
		b.set_pressed_no_signal(b.text == t)
	for c in _body.get_children():
		c.queue_free()
	match t:
		"Flight":
			_choice("Flight assistance", "flight_assist", ["Casual", "Advanced: more momentum"])
			_toggle("Landing assist", "landing_assist")
			_slider("Mouse sensitivity", "mouse_sensitivity", 0.2, 3.0)
			_toggle("Invert vertical look", "invert_y")
			_choice("Training difficulty", "difficulty", ["Relaxed", "Standard", "Sharp"])
			_button("Show the flight tutorial again", func() -> void:
				Settings.set_value("tutorial_done", false)
				Game.say("The tutorial will run on your next flight"))
		"Camera":
			_slider("Camera distance", "camera_distance", 0.7, 1.8)
			_slider("Camera shake", "camera_shake", 0.0, 1.0)
			_slider("Motion effects", "motion_effects", 0.0, 1.0)
		"Graphics":
			var q := _choice("Quality preset", "quality", ["Low", "Medium", "High"], func(i: int) -> void:
				Settings.apply_preset(i)
				_show("Graphics"))
			q.tooltip_text = "Sets the options below"
			_toggle("Fullscreen", "fullscreen", func(on: bool) -> void: Game.set_window_option("fullscreen", on))
			_choice("Window size", "window_size", ["Small", "Medium", "Large"], func(i: int) -> void: Game.set_window_option("window_size", i))
			_slider("Render scale", "render_scale", 0.35 if Lean.on else 0.5, 1.0)
			_choice("Shadows", "shadow_quality", ["Low", "Medium", "High"])
			_choice("Anti-aliasing", "anti_aliasing", ["Off", "FXAA", "MSAA 2x", "TAA"])
			_slider("Effects density", "effects_density", 0.2, 1.0)
			_slider("Draw distance", "draw_distance", 0.4, 1.5)
			_toggle("Vertical sync", "vsync")
			_toggle("Show frame rate", "show_fps")
			if Lean.on:
				_body.add_child(UIKit.label("This build draws on the processor. If it feels slow, choose Low, then lower Render scale or use a smaller window.", 16, UIKit.DIM))
		"Audio":
			_slider("Master", "vol_master", 0.0, 1.0)
			_slider("Effects", "vol_effects", 0.0, 1.0)
			_slider("Ambience", "vol_ambience", 0.0, 1.0)
			_slider("Music", "vol_music", 0.0, 1.0)
			_toggle("Mute everything", "mute")
		"Controls":
			_body.add_child(UIKit.label("Select a binding, then press the new key or mouse button. Move the mouse to look and aim.", 16, UIKit.DIM))
			for a: String in Settings.ACTIONS:
				_binding(a)
			_button("Restore default controls", func() -> void:
				Settings.reset_bindings()
				_show("Controls"))


func _row(text: String, c: Control) -> void:
	var h := HBoxContainer.new()
	var l := UIKit.label(text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	c.custom_minimum_size.x = maxf(c.custom_minimum_size.x, 300)
	h.add_child(c)
	_body.add_child(h)


func _slider(text: String, key: String, lo: float, hi: float) -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = Settings.get_value(key)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var n := UIKit.label("%d%%" % roundi(s.value * 100), 17, UIKit.DIM)
	n.custom_minimum_size.x = 56
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(v: float) -> void:
		n.text = "%d%%" % roundi(v * 100)
		Settings.set_value(key, v))
	box.add_child(s)
	box.add_child(n)
	_row(text, box)


func _toggle(text: String, key: String, action := Callable()) -> void:
	var b := CheckButton.new()
	b.button_pressed = Settings.get_value(key)
	b.text = "On" if b.button_pressed else "Off"
	b.toggled.connect(func(on: bool) -> void:
		b.text = "On" if on else "Off"
		if action.is_valid():
			action.call(on)
		else:
			Settings.set_value(key, on))
	_row(text, b)


func _choice(text: String, key: String, options: Array, action := Callable()) -> OptionButton:
	var o := OptionButton.new()
	for x: String in options:
		o.add_item(x)
	o.select(clampi(int(Settings.get_value(key)), 0, options.size() - 1))
	o.item_selected.connect(func(i: int) -> void:
		if action.is_valid():
			action.call(i)
		else:
			Settings.set_value(key, i))
	_row(text, o)
	return o


func _button(text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(action)
	_body.add_child(b)


func _binding(a: String) -> void:
	var b := Button.new()
	b.text = Settings.key_label(a)
	b.pressed.connect(func() -> void:
		_listening = a
		_listen_button = b
		b.text = "Press a key…"
		b.release_focus())
	_row(Settings.ACTIONS[a][0], b)


func _input(e: InputEvent) -> void:
	if _listening == "":
		return
	var code: Variant = null
	if e is InputEventKey and e.pressed and not e.echo:
		code = (e as InputEventKey).physical_keycode
	elif e is InputEventMouseButton and e.pressed:
		code = "m%d" % (e as InputEventMouseButton).button_index
	if code == null:
		return
	get_viewport().set_input_as_handled()
	var a := _listening
	_listening = ""
	if not (code is int and code == KEY_ESCAPE and a != "pause"):
		Settings.rebind(a, int(code) if code is int else code)
	_show("Controls")
