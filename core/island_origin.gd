class_name IslandOrigin
extends RefCounted

const VERSION = 1
const BUDGET = 6
const MAX_LEVEL = 4
enum { FIELDS, GRID, RESERVE }
const CLASSIC = [2, 2, 2]

static func valid(points: Variant, complete: bool = true) -> bool:
	if not points is Array or points.size() != 3: return false
	var spent = 0
	for level in points:
		if not level is int or level < 0 or level > MAX_LEVEL: return false
		spent += level
	return spent == BUDGET if complete else spent <= BUDGET

static func from_seed(world_seed: int) -> Array:
	# Sample complete allocations uniformly without consuming the world's event RNG.
	var choices = []
	for fields in range(MAX_LEVEL + 1):
		for grid in range(MAX_LEVEL + 1):
			var reserve = BUDGET - fields - grid
			if reserve >= 0 and reserve <= MAX_LEVEL: choices.append([fields, grid, reserve])
	var rng = RandomNumberGenerator.new()
	rng.seed = world_seed
	return choices[rng.randi_range(0, choices.size() - 1)]

static func treasury(points: Array) -> int:
	return 200 + 25 * points[RESERVE]

static func field_capacity(points: Array) -> int:
	return 36 + 8 * points[FIELDS]

static func town_power(points: Array) -> int:
	return 18 + 4 * points[GRID]
