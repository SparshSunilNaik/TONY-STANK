extends Node
## Autoload. Session-wide state, command-line options, and display settings.

enum Mode { MENU, FREE_FLIGHT, TRAINING }

signal toast(text: String, seconds: float)

const WINDOW_SIZES := [0.65, 0.82, 1.0]   # fraction of the usable screen

var mode := Mode.MENU
var args := {}
var headless := DisplayServer.get_name() == "headless"


func _enter_tree() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Lean.detect(args.has("cpu"))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if int(Settings.get_value("quality")) < 0:
		Settings.apply_preset(_pick_preset())
	_apply_window()
	apply_graphics()
	Settings.changed.connect(apply_graphics)
	if Lean.on:
		print("RENDERER ", renderer_info())


## Apple Silicon and discrete GPUs start on Medium, everything else on Low.
func _pick_preset() -> int:
	if Lean.on:
		return 0
	var gpu := RenderingServer.get_video_adapter_name().to_lower()
	if gpu.contains("apple m") or gpu.contains("rtx") or gpu.contains("radeon rx"):
		return 1
	return 0


func say(text: String, seconds := 2.5) -> void:
	toast.emit(text, seconds)


func _apply_window() -> void:
	if headless or args.has("demo"):
		return
	var w := get_window()
	var full: bool = Settings.get_value("fullscreen")
	var is_full := w.mode == Window.MODE_FULLSCREEN
	if full != is_full:
		w.mode = Window.MODE_FULLSCREEN if full else Window.MODE_WINDOWED
	if not full:
		var area := DisplayServer.screen_get_usable_rect(w.current_screen)
		var k: float = WINDOW_SIZES[int(Settings.get_value("window_size"))]
		var h := area.size.y * k * 0.94
		var size := Vector2i(int(minf(h * 16.0 / 9.0, area.size.x * k)), int(h))
		size.y = mini(size.y, int(size.x * 10.0 / 16.0))
		if w.size != size:
			w.size = size
			w.position = area.position + (area.size - size) / 2


func set_window_option(key: String, value: Variant) -> void:
	Settings.set_value(key, value)
	_apply_window()


func apply_graphics() -> void:
	if headless:
		return
	var vp := get_viewport()
	var s := float(Settings.get_value("render_scale"))
	vp.scaling_3d_scale = s
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if s >= 0.99 or Lean.on else Viewport.SCALING_3D_MODE_FSR
	var aa := int(Settings.get_value("anti_aliasing"))
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.msaa_3d = Viewport.MSAA_2X if aa == 2 else Viewport.MSAA_DISABLED
	vp.use_taa = aa == 3
	vp.use_occlusion_culling = Lean.on
	var unlocked := args.has("unlocked")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(Settings.get_value("vsync")) and not unlocked else DisplayServer.VSYNC_DISABLED)
	_cap()


## Size the 3D scene is really drawn at before it is scaled to the window.
func internal_size() -> Vector2i:
	return Vector2i(Vector2(DisplayServer.window_get_size()) * get_viewport().scaling_3d_scale)


func renderer_info() -> Dictionary:
	return {"adapter": RenderingServer.get_video_adapter_name(), "api": RenderingServer.get_video_adapter_api_version(), "method": RenderingServer.get_current_rendering_method(),
		"software": Lean.is_software(RenderingServer.get_video_adapter_name()), "lean": Lean.on, "window": DisplayServer.window_get_size(), "internal": internal_size()}


## The menu and unfocused windows should not heat the machine.
func _cap() -> void:
	if args.has("unlocked"):
		Engine.max_fps = 0
	elif not get_window().has_focus() and not args.has("demo"):
		Engine.max_fps = 20
	else:
		Engine.max_fps = 60 if mode == Mode.MENU or get_tree().paused else (60 if Lean.on else 120)


func set_mode(m: Mode) -> void:
	mode = m
	_cap()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:   # Windows keeps a captured mouse confined otherwise
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_PAUSED, NOTIFICATION_UNPAUSED] and is_inside_tree() and not headless:
		_cap()
