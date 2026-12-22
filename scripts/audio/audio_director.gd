class_name AudioDirector
extends Node
## Autoload "Sfx". Owns the buses, plays one-shots, and blends the flight loops
## from the player's actual state.

const DIR := "res://assets/audio/"
const LOOPS := ["reactor", "thruster", "roar", "wind", "city", "rain", "music", "charge"]

var player: Player
var visual: SuitVisual
var weapons: Weapons
var _streams := {}
var _loops := {}
var _voices: Array[AudioStreamPlayer] = []
var _voices3d: Array[AudioStreamPlayer3D] = []
var _next := 0
var _next3d := 0
var _step_phase := 0.0
var rain_level := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b: String in ["Effects", "Ambience", "Music"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.8
	AudioServer.add_bus_effect(0, lim)
	for f: String in ["reactor", "thruster", "roar", "wind", "city", "rain", "ignition", "boom", "pulse", "charge", "lance", "impact", "clang", "land_soft",
			"land_hard", "explode", "startup", "servo", "step", "ui_move", "ui_ok", "lock", "hit", "thunder", "music"]:
		var s := load(DIR + f + ".wav") as AudioStreamWAV
		if f in LOOPS and f != "charge":
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(s.get_length() * s.mix_rate)
		_streams[f] = s
	for f: String in LOOPS:
		var p := AudioStreamPlayer.new()
		p.stream = _streams[f]
		p.bus = "Music" if f == "music" else ("Ambience" if f in ["wind", "city", "rain"] else "Effects")
		p.volume_db = -80.0
		add_child(p)
		_loops[f] = p
	for i in 12:
		var v := AudioStreamPlayer.new()
		v.bus = "Effects"
		add_child(v)
		_voices.append(v)
	for i in 12:
		var v := AudioStreamPlayer3D.new()
		v.bus = "Effects"
		v.unit_size = 22.0
		v.max_distance = 900.0
		v.attenuation_filter_cutoff_hz = 9000.0
		add_child(v)
		_voices3d.append(v)
	apply_volumes()
	Settings.changed.connect(apply_volumes)


func apply_volumes() -> void:
	for p: Array in [["Master", "vol_master"], ["Effects", "vol_effects"], ["Ambience", "vol_ambience"], ["Music", "vol_music"]]:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(p[0]), linear_to_db(maxf(float(Settings.get_value(p[1])), 0.0001)))
	AudioServer.set_bus_mute(0, bool(Settings.get_value("mute")))


func play(sound: String, gain := 1.0, pitch := 1.0) -> void:
	var v := _voices[_next]
	_next = (_next + 1) % _voices.size()
	v.stream = _streams[sound]
	v.volume_db = linear_to_db(gain)
	v.pitch_scale = pitch
	v.play()


func play_at(sound: String, at: Vector3, gain := 1.0, pitch := 1.0) -> void:
	var v := _voices3d[_next3d]
	_next3d = (_next3d + 1) % _voices3d.size()
	v.stream = _streams[sound]
	v.volume_db = linear_to_db(gain)
	v.pitch_scale = pitch
	v.global_position = at
	v.play()


func bind(p: Player, v: SuitVisual, w: Weapons, b: Bolts) -> void:
	player = p
	visual = v
	weapons = w
	p.state_changed.connect(_on_state)
	p.landed.connect(func(hit: float) -> void: play("land_hard" if hit > 13.0 else "land_soft", clampf(0.45 + hit / 40.0, 0.4, 1.0)))
	p.impacted.connect(func(hit: float, _a: Vector3, _n: Vector3) -> void: play("clang", clampf(hit / 50.0, 0.25, 1.0), randf_range(0.9, 1.1)))
	p.overdrive_started.connect(func() -> void: play("boom", 0.95 * p.spec.loudness))
	p.respawned.connect(func() -> void: play("startup", 0.5, 1.25))
	w.fired.connect(func(_s: String) -> void: play("pulse", 0.55, randf_range(0.94, 1.07)))
	w.lance_fired.connect(func(k: float) -> void: play("lance", 0.6 + 0.4 * k))
	w.hit_confirmed.connect(func(k: bool) -> void: play("hit", 0.7, 0.8 if k else 1.15))
	w.lock_changed.connect(func(d: Drone) -> void: if d: play("lock", 0.6))
	b.impact.connect(func(at: Vector3, _f: bool) -> void: play_at("impact", at, 0.8, randf_range(0.85, 1.15)))


func unbind() -> void:
	player = null
	visual = null
	weapons = null


func _on_state(_from: Player.State, to: Player.State) -> void:
	match to:
		Player.State.TAKEOFF: play("ignition", 0.9 * player.spec.loudness)
		Player.State.BOOST: play("ignition", 0.6 * player.spec.loudness, 1.25)
		Player.State.BRAKE: play("servo", 0.7, 0.8)
		Player.State.LANDING: play("servo", 0.7, 1.1)


func _process(dt: float) -> void:
	var want := {"music": 0.55, "reactor": 0.0, "thruster": 0.0, "roar": 0.0, "wind": 0.0, "city": 0.0, "rain": 0.0, "charge": 0.0}
	var pitch := {}
	var fast := 6.0
	if player and is_instance_valid(player):
		var spd := player.speed()
		var loud := player.spec.loudness
		var air := player.is_airborne()
		var t := visual.thrust
		want.music = 0.30
		want.reactor = 0.16 + 0.12 * t
		pitch.reactor = 1.0 + spd * 0.0022
		want.thruster = clampf(t * 0.42, 0.0, 0.65) * loud if air else 0.0
		pitch.thruster = 0.82 + 0.35 * clampf(t, 0.0, 2.0) * 0.6 + spd * 0.0008
		want.roar = smoothstep(55.0, 170.0, spd) * 0.75 * loud if player.state == Player.State.BOOST else smoothstep(80.0, 190.0, spd) * 0.25
		pitch.roar = 0.85 + spd * 0.0016
		want.wind = pow(clampf(spd / 185.0, 0.0, 1.0), 1.25) * 0.95
		pitch.wind = 0.65 + spd * 0.0042
		want.city = clampf(1.0 - player.global_position.y / 520.0, 0.08, 1.0) * 0.5 * (1.0 - 0.6 * smoothstep(30.0, 120.0, spd))
		want.rain = rain_level * 0.6
		if weapons and weapons.charge > 0.0:
			want.charge = 0.55
			if not (_loops.charge as AudioStreamPlayer).playing and weapons.charge < 0.2:
				(_loops.charge as AudioStreamPlayer).play()
		if player.state == Player.State.GROUNDED and spd > 1.0:
			var ph := floorf(visual.walk_phase / PI)
			if ph != _step_phase:
				_step_phase = ph
				play("step", clampf(0.25 + spd * 0.03, 0.2, 0.6), randf_range(0.9, 1.1))
	var paused := get_tree().paused
	for f: String in _loops:
		var p: AudioStreamPlayer = _loops[f]
		var g: float = want[f] * (0.0 if paused and f != "music" else 1.0)
		var cur := db_to_linear(p.volume_db)
		cur = lerpf(cur, g, 1.0 - exp(-(fast if f != "music" else 1.2) * dt))
		p.volume_db = linear_to_db(maxf(cur, 0.0001))
		if pitch.has(f):
			p.pitch_scale = maxf(lerpf(p.pitch_scale, pitch[f], 1.0 - exp(-5.0 * dt)), 0.1)
		if f == "charge":
			if want.charge <= 0.0 and p.playing and cur < 0.02:
				p.stop()
		elif cur > 0.002 and not p.playing:
			p.play()
		elif cur <= 0.002 and p.playing:
			p.stop()
