extends Node
## Developer tool: captures the menu pages.


func _ready() -> void:
	var out: String = Game.args.get("out", "captures")
	Game.args["demo"] = "menu"
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	await get_tree().create_timer(1.6).timeout
	await _shot(out + "/m1_menu.png")
	m.menu._rookery()
	await get_tree().create_timer(1.6).timeout
	await _shot(out + "/m2_rookery.png")
	m.menu.back()
	m.menu._settings("Graphics")
	await get_tree().create_timer(0.4).timeout
	await _shot(out + "/m3_settings.png")
	get_tree().quit()


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
