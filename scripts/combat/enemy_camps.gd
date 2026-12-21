class_name EnemyCamps
extends RefCounted
## Where enemies live (GDD 7): camps of 1-3 enemies spread over the land, chosen from the world seed.
## The kind comes from the region's biome (Biome.enemies), the level from the land (WorldRegions.level_at).
## No camps in the sea, near shrines, villages or the start. Pure logic, cached per cell.
## With animals: groups of animals (Biome.animals) instead, anywhere on land (their own cells and chance).
## Dungeon entrances have their own camp of guards in front of them (DungeonType.guards).

const SALT := 401


class Camp:
	extends RefCounted
	## The cell it belongs to (its id).
	var cell: Vector2i
	var column: Vector2i
	var type: EnemyType
	var level := 1
	var count := 1
	## Guards standing at set places (a graveyard's): where each stands and who it is; empty: around column.
	var spots: Array[Vector2i] = []
	var kinds: Array[EnemyType] = []


var generator: TerrainGenerator
var config: CombatConfig
var animals := false
var _start := Vector2i.ZERO
var _salt := SALT
var _cache: Dictionary = {}  # cell -> Camp or null
var _guards: Dictionary = {}  # cell -> Camp (guards of dungeon entrances)


func _init(gen: TerrainGenerator, combat_config: CombatConfig, start: Vector2i, animal_groups := false) -> void:
	generator = gen
	config = combat_config
	_start = start
	animals = animal_groups
	_salt = SALT + (1000 if animals else 0)


## Camps whose centre is within a distance (columns) of a column.
func camps_near(column: Vector2i, distance: float) -> Array[Camp]:
	var result: Array[Camp] = []
	var size := config.camp_cell
	var reach := ceili(distance / size)
	var home := Vector2i(floori(float(column.x) / size), floori(float(column.y) / size))
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var camp := camp_in(home + Vector2i(dx, dz))
			if camp and Vector2(camp.column - column).length() <= distance:
				result.append(camp)
	if not animals:
		for site in generator.places.dungeons_near(generator, column, distance + RegionPlaces.FARM_RADIUS):
			var guard := guards_of(site)
			if guard and Vector2(guard.column - column).length() <= distance:
				result.append(guard)
	return result


## The camp of guards in front of a dungeon's entrance (null when its kind has none).
func guards_of(site: RegionPlaces.DungeonSite) -> Camp:
	if site.type.guards.is_empty():
		return null
	var cell := Vector2i((1 << 28) + site.region.x, site.region.y)
	if _guards.has(cell):
		return _guards[cell]
	var camp := Camp.new()
	camp.cell = cell
	camp.column = site.yard + site.dir * 4
	camp.type = site.type.guards[0]
	camp.level = site.level
	camp.count = site.type.guard_count
	if not site.guard_spots.is_empty():
		camp.column = site.yard
		camp.spots = site.guard_spots
		for k in site.guard_kinds:
			camp.kinds.append(site.type.guards[k])
		camp.count = camp.spots.size()
	_guards[cell] = camp
	return camp


## The camp of a cell, or null when the cell has none.
func camp_in(cell: Vector2i) -> Camp:
	if _guards.has(cell):
		return _guards[cell]
	if _cache.has(cell):
		return _cache[cell]
	var camp := _make(cell)
	_cache[cell] = camp
	return camp


func _make(cell: Vector2i) -> Camp:
	var regions := generator.regions
	var chance := config.animal_chance if animals else config.camp_chance
	if float(regions.hash_of(cell.x, cell.y, _salt) % 10000) / 10000.0 >= chance:
		return null
	var size := config.camp_cell
	var margin := 6
	var column := cell * size + Vector2i(
		margin + regions.hash_of(cell.x, cell.y, _salt + 1) % (size - 2 * margin),
		margin + regions.hash_of(cell.x, cell.y, _salt + 2) % (size - 2 * margin))
	if generator.height_at(column.x, column.y) <= generator.config.sea_level + 1:
		return null
	if not animals and Vector2(column - _start).length() < config.safe_from_start:
		return null
	if not animals and not _away_from_places(column):
		return null
	var region := regions.region_at(column.x, column.y)
	var enemies := regions.biome_of(region).animals if animals else regions.biome_of(region).enemies
	if enemies.is_empty():
		return null
	var camp := Camp.new()
	camp.cell = cell
	camp.column = column
	camp.type = enemies[regions.hash_of(cell.x, cell.y, _salt + 3) % enemies.size()]
	var r := regions.region(region)
	var spread := regions.hash_of(cell.x, cell.y, _salt + 4) % (2 * config.level_spread + 1) - config.level_spread
	camp.level = clampi(regions.level_at(column.x, column.y) + spread, r.level_min, r.level_max)
	var group := camp.type.group
	camp.count = group.x + regions.hash_of(cell.x, cell.y, _salt + 5) % (group.y - group.x + 1)
	return camp


func _away_from_places(column: Vector2i) -> bool:
	var p := Vector2(column)
	var places := generator.places
	for s in places.sites_around(generator, column):
		if s.has_capital() and p.distance_to(Vector2(s.capital)) < places.config.village_radius + config.safe_from_villages:
			return false
		for shrine in s.shrines:
			if p.distance_to(Vector2(shrine.column)) < config.safe_from_shrines:
				return false
		for site in s.dungeons:
			if p.distance_to(Vector2(site.yard)) < site.radius() + config.safe_from_shrines:
				return false
	return true
