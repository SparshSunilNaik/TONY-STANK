extends Node
## Entry point.


func _ready() -> void:
	var city := CityWorld.new()
	add_child(city)
	var t := Time.get_ticks_msec()
	await city.build()
	print("city built in %d ms, %d colliders" % [Time.get_ticks_msec() - t, city.building_count])
	var atmo := Atmosphere.new()
	add_child(atmo)
	atmo.apply(Game.args.get("sky", "golden"), true)
	var p := Player.new()
	add_child(p)
	p.place(Transform3D(Basis(Vector3.UP, deg_to_rad(70)), CityPlan.home_pad() + Vector3(0, 0.1, 0)))
	var v := SuitVisual.new()
	v.player = p
	p.add_child(v)
	var rig := CameraRig.new()
	add_child(rig)
	rig.bind(p, v)
	var fx := PlayerFX.new()
	add_child(fx)
	fx.setup(p, v)
	atmo.follow = p
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Game.args.has("demo"):
		var d := DemoPilot.new()
		add_child(d)
		d.player = p
		d.rig = rig
		d.run_city()
