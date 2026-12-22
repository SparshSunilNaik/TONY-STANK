class_name CityPlan
extends RefCounted
## The map: grid dimensions, districts, land and landmark blocks. All lookups
## are pure functions of position, so every chunk agrees without coordination.

const SEED := 20817
const PITCH := Vector2(124.0, 156.0)     # block spacing
const ROAD := Vector2(14.0, 10.0)        # half widths of avenues and streets
const WALK := 4.0                        # sidewalk depth
const COLS := 16
const ROWS := 16
const ORIGIN := Vector2(-1054.0, -1248.0)  # centre of the first road crossing
const LAND_EAST := 945.0
const RIVER_EAST := 1375.0
const WATER_Y := -3.0

enum Kind { NORMAL, PARK, PLAZA, HOME, SPIRE, HALO, TWINS, CLOCK, STADIUM, CRANE, EMPTY }

const SPECIAL := {
	Vector2i(9, 8): Kind.HOME, Vector2i(6, 10): Kind.SPIRE, Vector2i(8, 4): Kind.HALO, Vector2i(5, 7): Kind.TWINS,
	Vector2i(10, 6): Kind.CLOCK, Vector2i(3, 12): Kind.STADIUM, Vector2i(4, 9): Kind.CRANE, Vector2i(7, 12): Kind.PLAZA, Vector2i(11, 3): Kind.PLAZA,
}
const PARK_RECT := Rect2i(4, 3, 3, 3)


static func block_centre(b: Vector2i) -> Vector2:
	return ORIGIN + Vector2((b.x + 0.5) * PITCH.x, (b.y + 0.5) * PITCH.y)


static func kind(b: Vector2i) -> Kind:
	if PARK_RECT.has_point(b):
		return Kind.PARK
	return SPECIAL.get(b, Kind.NORMAL)


## Typical building height around a point.
static func skyline(p: Vector2) -> float:
	var h := 24.0
	h += 205.0 * exp(-p.distance_squared_to(Vector2(-250, 330)) / (400.0 * 400.0))
	h += 165.0 * exp(-p.distance_squared_to(Vector2(130, -470)) / (330.0 * 330.0))
	h += 60.0 * exp(-p.distance_squared_to(Vector2(560, 60)) / (260.0 * 260.0))
	h += 55.0 * exp(-p.distance_squared_to(Vector2(1720, 160)) / (260.0 * 260.0))
	return h


static func home_pad() -> Vector3:
	var c := block_centre(Vector2i(9, 8))
	return Vector3(c.x - 30.0, 196.0, c.y + 16.0)


## Every block to generate: the main island plus the far bank.
static func blocks() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in COLS:
		for y in ROWS:
			out.append(Vector2i(x, y))
	for x in range(20, 26):
		for y in range(2, 14):
			out.append(Vector2i(x, y))
	return out
