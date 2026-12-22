class_name UIKit
extends RefCounted
## Shared look for every menu: Chakra Petch, warm ink on night blue, copper accent.

const INK := Color(0.96, 0.94, 0.90)
const DIM := Color(0.74, 0.76, 0.82, 0.85)
const ACCENT := Color(1.0, 0.62, 0.32)
const NIGHT := Color(0.025, 0.035, 0.065)

static var bold: FontFile = preload("res://assets/fonts/ChakraPetch-Bold.ttf")
static var semi: FontFile = preload("res://assets/fonts/ChakraPetch-SemiBold.ttf")
static var medium: FontFile = preload("res://assets/fonts/ChakraPetch-Medium.ttf")
static var _theme: Theme


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = medium
	t.default_font_size = 19
	t.set_color("font_color", "Label", INK)
	for type: String in ["Button", "OptionButton", "CheckButton"]:
		t.set_color("font_color", type, INK)
		t.set_color("font_hover_color", type, ACCENT)
		t.set_color("font_focus_color", type, ACCENT)
		t.set_color("font_pressed_color", type, ACCENT)
		t.set_color("font_hover_pressed_color", type, ACCENT)
		t.set_stylebox("normal", type, _box(Color(1, 1, 1, 0.05), 10, 7))
		t.set_stylebox("hover", type, _box(Color(1, 1, 1, 0.12), 10, 7))
		t.set_stylebox("pressed", type, _box(Color(1.0, 0.62, 0.32, 0.18), 10, 7))
		t.set_stylebox("hover_pressed", type, _box(Color(1.0, 0.62, 0.32, 0.22), 10, 7))
		var f := _box(Color(0, 0, 0, 0), 10, 7)
		f.set_border_width_all(2)
		f.border_color = ACCENT
		t.set_stylebox("focus", type, f)
	t.set_stylebox("panel", "PanelContainer", _box(Color(0.03, 0.042, 0.075, 0.90), 26, 22))
	t.set_stylebox("panel", "PopupMenu", _box(Color(0.05, 0.065, 0.11, 0.98), 10, 8))
	t.set_stylebox("slider", "HSlider", _box(Color(1, 1, 1, 0.16), 0, 3))
	t.set_stylebox("grabber_area", "HSlider", _box(ACCENT, 0, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(ACCENT, 0, 3))
	_theme = t
	return t


static func _box(c: Color, mx: float, my: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(3)
	s.content_margin_left = mx
	s.content_margin_right = mx
	s.content_margin_top = my
	s.content_margin_bottom = my
	return s


static func label(text: String, size := 19, color := INK, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font:
		l.add_theme_font_override("font", font)
	return l


## Large left-aligned menu entry with no box until it has focus.
static func entry(text: String, action: Callable, size := 30) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", semi)
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_stylebox_override("normal", _box(Color(0, 0, 0, 0), 14, 5))
	var hot := _box(Color(1.0, 0.62, 0.32, 0.13), 14, 5)
	hot.border_width_left = 4
	hot.border_color = ACCENT
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("focus", hot)
	b.add_theme_stylebox_override("pressed", hot)
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(func() -> void: Sfx.play("ui_move", 0.6))
	b.pressed.connect(func() -> void:
		Sfx.play("ui_ok", 0.7)
		action.call())
	return b
