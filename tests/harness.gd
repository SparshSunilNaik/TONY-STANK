extends Node
## Minimal test harness. Each suite is a scene run headless; it prints one line
## per check and exits non-zero if anything failed.

var passed := 0
var failed := 0


func _ready() -> void:
	Settings.path = "user://test_settings_%s.cfg" % name
	Settings.load_from_disk()
	await suite()
	print("RESULT %s: %d passed, %d failed" % [name, passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func suite() -> void:
	pass


func check(what: String, ok: bool, detail: Variant = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, detail])


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func secs(s: float) -> void:
	await ticks(int(s * Engine.physics_ticks_per_second))


func until(cond: Callable, limit: float) -> float:
	var n := 0
	var top := int(limit * Engine.physics_ticks_per_second)
	while n < top:
		if cond.call():
			break
		await get_tree().physics_frame
		n += 1
	return float(n) / Engine.physics_ticks_per_second
