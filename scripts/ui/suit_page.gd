class_name SuitPage
extends PanelContainer
## THE ROOKERY: armor selection, used in the hangar and as an in-flight overlay.

signal picked(id: String)
signal closed

var _info: VBoxContainer
var current := "kestrel"


func _ready() -> void:
	theme = UIKit.theme()
	custom_minimum_size = Vector2(470, 0)
	current = Settings.get_value("suit")
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	v.add_child(UIKit.label("THE ROOKERY", 34, UIKit.INK, UIKit.bold))
	v.add_child(UIKit.label("Choose your armor", 17, UIKit.DIM))
	for id: String in SuitCatalog.ORDER:
		var s := SuitCatalog.spec(id)
		var b := UIKit.entry("%s   %s" % [s.title, s.role], func() -> void: _pick(id), 24)
		v.add_child(b)
		if id == current:
			b.grab_focus.call_deferred()
	_info = VBoxContainer.new()
	_info.add_theme_constant_override("separation", 6)
	v.add_child(_info)
	v.add_child(UIKit.entry("Done", func() -> void: closed.emit(), 22))
	_describe()


func _pick(id: String) -> void:
	current = id
	Settings.set_value("suit", id)
	Sfx.play("startup", 0.4, 1.3)
	picked.emit(id)
	_describe()


func _describe() -> void:
	for c in _info.get_children():
		c.queue_free()
	var s := SuitCatalog.spec(current)
	var l := UIKit.label(s.blurb, 17, UIKit.DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 400
	_info.add_child(l)
	for r: Array in [["Top speed", s.overdrive_speed / 225.0], ["Acceleration", s.accel / 1.4], ["Agility", s.agility / 1.4], ["Firepower", s.pulse_damage / s.pulse_interval / 105.0], ["Armor", s.armor / 195.0]]:
		var h := HBoxContainer.new()
		var n := UIKit.label(r[0], 16)
		n.custom_minimum_size.x = 130
		h.add_child(n)
		var back := ColorRect.new()
		back.color = Color(1, 1, 1, 0.12)
		back.custom_minimum_size = Vector2(250, 7)
		back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := ColorRect.new()
		fill.color = UIKit.ACCENT
		fill.size = Vector2(250.0 * clampf(r[1], 0.05, 1.0), 7)
		back.add_child(fill)
		h.add_child(back)
		_info.add_child(h)
