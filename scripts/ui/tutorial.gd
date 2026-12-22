class_name Tutorial
extends Node
## First-flight prompts. Each line waits for the player to do the thing.

var player: Player
var hud: HUD
var step := 0
var _hold := 0.0


func _process(dt: float) -> void:
	var k := func(a: String) -> String: return Settings.key_label(a)
	var steps := [
		["Press %s to take off" % k.call("takeoff_land"), func() -> bool: return player.state in [Player.State.HOVER, Player.State.CRUISE, Player.State.BOOST]],
		["Hold %s to fly where you look" % k.call("move_forward"), func() -> bool: return player.state == Player.State.CRUISE],
		["Steer with the mouse. %s climbs, %s descends" % [k.call("ascend"), k.call("descend")], func() -> bool: return player.state_time > 2.5 or absf(player.velocity.y) > 10.0],
		["Hold %s with %s to boost. Keep holding for overdrive" % [k.call("boost"), k.call("move_forward")], func() -> bool: return player.overdrive > 0.5],
		["Hold %s to brake hard" % k.call("brake"), func() -> bool: return player.state == Player.State.BRAKE],
		["Hover over a rooftop and press %s to land" % k.call("takeoff_land"), func() -> bool: return player.state == Player.State.GROUNDED],
		["You have it. %s changes the view, %s calls the flock" % [k.call("camera"), k.call("flock")], func() -> bool: return _hold > 5.0],
	]
	if step >= steps.size():
		hud.prompt = ""
		Settings.set_value("tutorial_done", true)
		queue_free()
		return
	hud.prompt = steps[step][0]
	_hold += dt
	if _hold > 1.2 and (steps[step][1] as Callable).call():
		step += 1
		_hold = 0.0
