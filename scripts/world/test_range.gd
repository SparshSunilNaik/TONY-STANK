class_name TestRange
extends Node3D
## Bare flight range used by the automated tests: street, water, one 60 m
## rooftop to fly from, and a thin 180 m wall to hit at full speed.


func _ready() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(6000, 1, 6000), Player.LAYER_WORLD)
	_box(Vector3(0, 30, 0), Vector3(40, 60, 40), Player.LAYER_WORLD)
	_box(Vector3(0, 90, -600), Vector3(400, 180, 3), Player.LAYER_WORLD)
	_box(Vector3(0, 0.25, 400), Vector3(400, 0.5, 400), Player.LAYER_WATER)


func _box(pos: Vector3, size: Vector3, layer: int) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.position = pos
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	b.add_child(cs)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	b.add_child(m)
	add_child(b)
