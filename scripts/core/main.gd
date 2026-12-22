extends Node
## Entry point.


func _ready() -> void:
	var range_scene := TestRange.new()
	add_child(range_scene)
	var p := Player.new()
	add_child(p)
	p.place(Transform3D(Basis.IDENTITY, Vector3(0, 60.1, 0)))
	var cam := Camera3D.new()
	cam.position = Vector3(0, 3, 6)
	p.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.7, 0)
	add_child(sun)
