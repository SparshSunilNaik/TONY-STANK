extends Node
## Autoload. Player preferences plus the input map. Everything persists to one
## local ConfigFile; there is no online component.

signal changed

const DEFAULT_PATH := "user://settings.cfg"

const DEFAULTS := {
	"mouse_sensitivity": 1.0,
	"invert_y": false,
	"camera_distance": 1.0,
	"flight_assist": 0,        # 0 casual, 1 advanced
	"landing_assist": true,
	"camera_shake": 1.0,
	"motion_effects": 1.0,
	"quality": -1,             # -1 = pick on first launch, 0 low, 1 medium, 2 high
	"render_scale": 0.8,
	"shadow_quality": 2,
	"effects_density": 1.0,
	"draw_distance": 1.0,
	"anti_aliasing": 1,        # 0 off, 1 FXAA, 2 MSAA 2x, 3 TAA
	"fullscreen": false,
	"window_size": 1,
	"vsync": true,
	"show_fps": false,
	"vol_master": 0.85,
	"vol_effects": 0.9,
	"vol_ambience": 0.7,
	"vol_music": 0.5,
	"mute": false,
	"suit": "kestrel",
	"atmosphere": "golden",
	"difficulty": 1,
	"tutorial_done": false,
}

## action -> [label, default events]. Ints are physical keycodes, "mN" is a
## mouse button, "jN" a joypad button, "aN+"/"aN-" a joypad axis direction.
const ACTIONS := {
	"move_forward": ["Forward", [KEY_W, "a1-"]],
	"move_back": ["Back", [KEY_S, "a1+"]],
	"move_left": ["Left", [KEY_A, "a0-"]],
	"move_right": ["Right", [KEY_D, "a0+"]],
	"ascend": ["Ascend", [KEY_SPACE, "j0"]],
	"descend": ["Descend", [KEY_C, KEY_CTRL, "j1"]],
	"takeoff_land": ["Take off / land", [KEY_F, "j3"]],
	"boost": ["Boost / run", [KEY_SHIFT, "a5+"]],
	"brake": ["Brake", [KEY_X, "j9"]],
	"fire": ["Pulse", ["m1", "a4+"]],
	"charge": ["Charged lance", ["m2", KEY_E, "j10"]],
	"lock_target": ["Lock target", [KEY_Q, "j8"]],
	"camera": ["Switch camera", [KEY_V, "j4"]],
	"suits": ["Suit call", [KEY_TAB, "j11"]],
	"flock": ["Call the flock", [KEY_G, "j12"]],
	"respawn": ["Recover", [KEY_R, "j13"]],
	"pause": ["Pause", [KEY_ESCAPE, "j6"]],
}

const PRESETS := {
	0: {"render_scale": 0.6, "shadow_quality": 0, "effects_density": 0.5, "draw_distance": 0.6, "anti_aliasing": 1},
	1: {"render_scale": 0.75, "shadow_quality": 1, "effects_density": 0.8, "draw_distance": 0.85, "anti_aliasing": 1},
	2: {"render_scale": 1.0, "shadow_quality": 2, "effects_density": 1.0, "draw_distance": 1.0, "anti_aliasing": 2},
}

## The same three steps for software rendering, where resolution, bloom and
## shadow layers all come out of one frame budget.
const LEAN_PRESETS := {
	0: {"render_scale": 0.55, "shadow_quality": 0, "effects_density": 0.4, "draw_distance": 0.6, "anti_aliasing": 0},
	1: {"render_scale": 0.75, "shadow_quality": 0, "effects_density": 0.6, "draw_distance": 0.8, "anti_aliasing": 0},
	2: {"render_scale": 1.0, "shadow_quality": 1, "effects_density": 1.0, "draw_distance": 1.0, "anti_aliasing": 0},
}

var path := DEFAULT_PATH
var values := DEFAULTS.duplicate()
var bindings := {}  # action -> int keycode or "mN", overriding the first default


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_from_disk()
	build_input_map()


func get_value(key: String) -> Variant:
	return values.get(key, DEFAULTS.get(key))


func set_value(key: String, value: Variant, save := true) -> void:
	if values.get(key) == value:
		return
	values[key] = value
	if save:
		save_to_disk()
	changed.emit()


func apply_preset(q: int) -> void:
	values["quality"] = q
	var preset: Dictionary = (LEAN_PRESETS if Lean.on else PRESETS)[q]
	for k: String in preset:
		values[k] = preset[k]
	save_to_disk()
	changed.emit()


func load_from_disk() -> void:
	values = DEFAULTS.duplicate()
	bindings = {}
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for k: String in DEFAULTS:
		var v: Variant = cfg.get_value("settings", k, DEFAULTS[k])
		if typeof(v) == typeof(DEFAULTS[k]):
			values[k] = v
	if cfg.has_section("bindings"):
		for a in cfg.get_section_keys("bindings"):
			if ACTIONS.has(a):
				bindings[a] = cfg.get_value("bindings", a)


func save_to_disk() -> void:
	var cfg := ConfigFile.new()
	for k: String in values:
		cfg.set_value("settings", k, values[k])
	for a: String in bindings:
		cfg.set_value("bindings", a, bindings[a])
	cfg.save(path)


func build_input_map() -> void:
	for a: String in ACTIONS:
		if InputMap.has_action(a):
			InputMap.erase_action(a)
		InputMap.add_action(a, 0.25)
		var defs: Array = (ACTIONS[a][1] as Array).duplicate()
		if bindings.has(a):
			defs[0] = bindings[a]
		for d: Variant in defs:
			InputMap.action_add_event(a, _make_event(d))


func rebind(action: String, code: Variant) -> void:
	# If another action already uses this input, swap so nothing is left unbound.
	for other: String in ACTIONS:
		if other != action and typeof(primary(other)) == typeof(code) and primary(other) == code:
			bindings[other] = primary(action)
	bindings[action] = code
	build_input_map()
	save_to_disk()
	changed.emit()


func reset_bindings() -> void:
	bindings = {}
	build_input_map()
	save_to_disk()
	changed.emit()


func primary(action: String) -> Variant:
	return bindings.get(action, ACTIONS[action][1][0])


func key_label(action: String) -> String:
	var c: Variant = primary(action)
	if c is String:
		return {"m1": "Left click", "m2": "Right click", "m3": "Middle click"}.get(c, c)
	return OS.get_keycode_string(c)


static func _make_event(d: Variant) -> InputEvent:
	if d is int:
		var k := InputEventKey.new()
		k.physical_keycode = d
		return k
	var s: String = d
	if s.begins_with("m"):
		var m := InputEventMouseButton.new()
		m.button_index = int(s.substr(1)) as MouseButton
		return m
	if s.begins_with("j"):
		var j := InputEventJoypadButton.new()
		j.button_index = int(s.substr(1)) as JoyButton
		return j
	var ax := InputEventJoypadMotion.new()
	ax.axis = int(s.substr(1, s.length() - 2)) as JoyAxis
	ax.axis_value = 1.0 if s.ends_with("+") else -1.0
	return ax
