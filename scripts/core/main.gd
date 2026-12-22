extends Node
## Entry point.


func _ready() -> void:
	add_child(TestRange.new())
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	e.sky.sky_material = ProceduralSkyMaterial.new()
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.glow_enabled = true
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.7, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var p := Player.new()
	add_child(p)
	p.place(Transform3D(Basis.IDENTITY, Vector3(0, 60.1, 0)))
	var v := SuitVisual.new()
	v.player = p
	p.add_child(v)
	var rig := CameraRig.new()
	add_child(rig)
	rig.bind(p, v)
	var fx := PlayerFX.new()
	add_child(fx)
	fx.setup(p, v)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Game.args.has("demo"):
		var d := DemoPilot.new()
		add_child(d)
		d.player = p
		d.rig = rig
		d.run_basic()
