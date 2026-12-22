class_name SuitCatalog
extends RefCounted
## Handling differences between the four armors.

const ORDER := ["kestrel", "bastion", "swift", "nightjar"]


static func spec(id: String) -> SuitSpec:
	var s := SuitSpec.new()
	s.id = id
	match id:
		"bastion":
			s.title = "BASTION"
			s.role = "Heavy"
			s.blurb = "A flying wall. Slow to turn, hard to stop, and it hits like a dropped safe."
			s.hover_speed = 13.0
			s.cruise_speed = 42.0
			s.boost_speed = 100.0
			s.overdrive_speed = 172.0
			s.accel = 0.70
			s.agility = 0.68
			s.pulse_damage = 24.0
			s.pulse_interval = 0.24
			s.lance_damage = 170.0
			s.armor = 190.0
			s.loudness = 1.25
		"swift":
			s.title = "SWIFT"
			s.role = "Light"
			s.blurb = "All wing, no patience. The quickest off the pad and the sharpest through a gap."
			s.hover_speed = 19.0
			s.cruise_speed = 56.0
			s.boost_speed = 128.0
			s.overdrive_speed = 218.0
			s.accel = 1.35
			s.agility = 1.35
			s.pulse_damage = 10.0
			s.pulse_interval = 0.11
			s.lance_damage = 65.0
			s.armor = 65.0
			s.loudness = 0.9
		"nightjar":
			s.title = "NIGHTJAR"
			s.role = "Stealth"
			s.blurb = "Matte plates and a whisper of thrust. Drones notice it late."
			s.hover_speed = 16.0
			s.cruise_speed = 50.0
			s.boost_speed = 112.0
			s.overdrive_speed = 190.0
			s.accel = 1.05
			s.agility = 1.15
			s.pulse_damage = 13.0
			s.pulse_interval = 0.17
			s.lance_damage = 120.0
			s.armor = 80.0
			s.loudness = 0.4
		_:
			s.blurb = "The one that started it. Balanced, honest, and happiest at full throttle."
	return s
