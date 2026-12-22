class_name FlightModel
extends RefCounted
## Pure flight maths: velocity in, velocity out. No nodes, so it can be tested
## directly. Two regimes are blended by speed:
##   slow  - velocity chases the stick, precise and immediate
##   fast  - heading and speed are steered separately, so turning at speed
##           carves an arc and keeps momentum instead of skidding sideways

const G := 9.8

var spec := SuitSpec.new()


## `wish` is world-space intent with length 0..1; `forward_amount` is how much
## of it is stick-forward, which selects cruise over precision speed.
func target_speed(wish: Vector3, forward_amount: float, boost: bool, overdrive: float) -> float:
	if boost:
		return lerpf(spec.boost_speed, spec.overdrive_speed, overdrive)
	return lerpf(spec.hover_speed * 1.25, spec.cruise_speed, clampf(forward_amount, 0.0, 1.0)) * wish.length()


func step(v: Vector3, wish: Vector3, forward_amount: float, boost: bool, overdrive: float,
		advanced: bool, dt: float) -> Vector3:
	if wish.length_squared() < 0.0004:
		return coast(v, advanced, dt)
	var want := wish.normalized()
	var top := target_speed(wish, forward_amount, boost, overdrive)
	var spd := v.length()

	# Gravity still means something: dives run faster, climbs a little slower.
	if spd > 25.0:
		var slope := -v.y / spd
		top += slope * (42.0 if slope > 0.0 else 14.0)

	# Slow regime.
	var a_max := (95.0 if boost else 46.0) * spec.accel
	var slow := v + ((want * top - v) * (3.6 * spec.accel)).limit_length(a_max) * dt

	# Fast regime.
	var w := smoothstep(14.0, 34.0, spd)
	if w <= 0.0:
		return slow
	var dir := v / maxf(spd, 0.001)
	var align := dir.dot(want)
	if align < -0.35:
		return slow  # reversing: treat it as thrusting the other way
	var turn := lerpf(5.4, 2.7, smoothstep(30.0, 170.0, spd)) * spec.agility
	if advanced:
		turn *= 0.6
	var ndir := dir.slerp(want, 1.0 - exp(-turn * dt)).normalized() if align < 0.99999 else want
	var nspd := spd
	if top > spd:
		nspd += minf((top - spd) * 1.5 + 8.0, a_max) * spec.accel * dt
		nspd = minf(nspd, top)
	else:
		nspd -= ((spd - top) * (0.55 if advanced else 0.95) + 4.0) * dt
		nspd = maxf(nspd, top)
	return slow.lerp(ndir * nspd, w)


func coast(v: Vector3, advanced: bool, dt: float) -> Vector3:
	var k := 0.45 if advanced else 1.7
	var out := v * exp(-k * dt)
	return out.move_toward(Vector3.ZERO, (0.8 if advanced else 3.5) * dt)


func brake(v: Vector3, dt: float) -> Vector3:
	return (v * exp(-2.7 * dt)).move_toward(Vector3.ZERO, 22.0 * dt)
