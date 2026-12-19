class_name GatherSpots
extends RefCounted
## Where gathering spots are (GDD 9): the world is cut into cells of CELL columns; a cell may hold one spot
## (chance = the biome's gather_chance), of a kind from the biome's list (Biome.gather) whose tier fits the
## region's level. Never in the sea, on steep ground, next to trees or in villages and on shrine pads.
## A pure function of the seed (cached per cell); only what was gathered is saved (WorldProgress.gathered).

const CELL := 12
const SALT := 907
## Spots keep this far (columns) from tree trunks.
const TREE_GAP := 4


class Spot:
	extends RefCounted
	## Its id in saves: "x,z" of the column.
	var id := ""
	var column: Vector2i
	## Ground height (blocks).
	var ground := 0
	var type: GatherType
	## Random number for its look.
	var hash := 0


var generator: TerrainGenerator
var loot: LootConfig
var _cache: Dictionary = {}  # cell -> Spot or null


func _init(gen: TerrainGenerator, loot_config: LootConfig) -> void:
	generator = gen
	loot = loot_config


## Spots within a distance (columns) of a column.
func spots_near(column: Vector2i, distance: float) -> Array[Spot]:
	var result: Array[Spot] = []
	var reach := ceili(distance / CELL)
	var home := Vector2i(floori(float(column.x) / CELL), floori(float(column.y) / CELL))
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var spot := spot_in(home + Vector2i(dx, dz))
			if spot and Vector2(spot.column - column).length() <= distance:
				result.append(spot)
	return result


func spot_in(cell: Vector2i) -> Spot:
	if _cache.has(cell):
		return _cache[cell]
	var spot := _make(cell)
	_cache[cell] = spot
	return spot


func _make(cell: Vector2i) -> Spot:
	var regions := generator.regions
	var h := regions.hash_of(cell.x, cell.y, SALT)
	var column := cell * CELL + Vector2i(1 + h % (CELL - 2), 1 + (h >> 8) % (CELL - 2))
	var mix := regions.mix_at(column.x, column.y)
	var biome := mix.biome
	if biome.gather.is_empty() or float((h >> 16) % 1000) / 1000.0 >= biome.gather_chance:
		return null
	var ground := generator.height_at(column.x, column.y)
	var above := ground - generator.config.sea_level
	if above <= 1 or above >= generator.config.snow_height - 4:
		return null
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if absi(generator.height_at(column.x + d.x, column.y + d.y) - ground) > 1:
			return null
	if generator.places.keeps_clear(generator, mix.region, column):
		return null
	for tree in TreePlanter.trees_in(generator, Rect2i(column - Vector2i(TREE_GAP + 2, TREE_GAP + 2), Vector2i(2 * TREE_GAP + 5, 2 * TREE_GAP + 5))):
		var center := Vector2(tree.column) + Vector2.ONE * (tree.width - 1) * 0.5
		if center.distance_to(Vector2(column)) < TREE_GAP + tree.width * 0.5:
			return null
	var type := pick_type(biome.gather, loot.tier_of(regions.level_at(column.x, column.y)), regions.hash_of(cell.x, cell.y, SALT + 1))
	if type == null:
		return null
	var spot := Spot.new()
	spot.id = "%d,%d" % [column.x, column.y]
	spot.column = column
	spot.ground = ground
	spot.type = type
	spot.hash = regions.hash_of(cell.x, cell.y, SALT + 2)
	return spot


## A kind by weight among those of the highest tier not above the land's tier (older tiers stay where nothing
## newer exists yet).
static func pick_type(types: Array[GatherType], tier: int, h: int) -> GatherType:
	var best := 0
	for t in types:
		if t.tier <= tier:
			best = maxi(best, t.tier)
	var pool: Array[GatherType] = []
	var total := 0.0
	for t in types:
		if t.tier == best:
			pool.append(t)
			total += t.weight
	if pool.is_empty():
		return null
	var roll := float(h % 10000) / 10000.0 * total
	for t in pool:
		roll -= t.weight
		if roll < 0.0:
			return t
	return pool[-1]


## What gathering a spot gives: material id -> count.
static func yield_of(type: GatherType, rng: RandomNumberGenerator) -> Dictionary:
	return {LootConfig.material_id(type.family, type.tier): rng.randi_range(type.amount.x, type.amount.y)}
