class_name SeaCamps
extends RefCounted
## Where the enemies of the sea are, from the world's seed: pirate ships, sharks and serpents in cells of open water,
## away from harbours; and, in far bigger cells, the lairs of krakens in the deep. Levels come from the land's
## regions, which go on over the sea. Pure logic, cached.

const SALT := 951
const CELL := 210
const KRAKEN_CELL := 1000
## Chances of a cell: pirates, sharks, a serpent.
const PIRATES := 0.3
const SHARKS := 0.28
const SERPENTS := 0.14
const KRAKENS := 0.75
## None this close (columns) to harbours.
const SAFE := 130.0
const KRAKEN_SAFE := 260.0


class Camp:
	extends RefCounted
	var cell := Vector2i.ZERO
	var column := Vector2i.ZERO
	var type: EnemyType
	var level := 1
	var count := 1


var generator: TerrainGenerator
var harbors: Harbors
var pirate: EnemyType = load("res://data/sea/pirate_ship.tres")
var shark: EnemyType = load("res://data/sea/shark.tres")
var serpent: EnemyType = load("res://data/sea/sea_serpent.tres")
var kraken: EnemyType = load("res://data/sea/kraken.tres")
var _cache: Dictionary = {}


func _init(gen: TerrainGenerator, harbor_places: Harbors) -> void:
	generator = gen
	harbors = harbor_places


func near(column: Vector2i, distance: float) -> Array[Camp]:
	var result: Array[Camp] = []
	for big: bool in [false, true]:
		var size := KRAKEN_CELL if big else CELL
		var a := Vector2i(((Vector2(column) - Vector2.ONE * distance) / size).floor())
		var b := Vector2i(((Vector2(column) + Vector2.ONE * distance) / size).floor())
		for z in range(a.y, b.y + 1):
			for x in range(a.x, b.x + 1):
				var camp := camp_in(Vector2i(x, z), big)
				if camp and Vector2(camp.column - column).length() <= distance:
					result.append(camp)
	return result


func camp_in(cell: Vector2i, big := false) -> Camp:
	var key := Vector3i(cell.x, cell.y, int(big))
	if not _cache.has(key):
		_cache[key] = _make_kraken(cell) if big else _make(cell)
	return _cache[key]


func _make(cell: Vector2i) -> Camp:
	var r := generator.regions
	var roll := float(r.hash_of(cell.x, cell.y, SALT) % 10000) / 10000.0
	if roll >= PIRATES + SHARKS + SERPENTS:
		return null
	var column := cell * CELL + Vector2i(30 + r.hash_of(cell.x, cell.y, SALT + 1) % (CELL - 60),
		30 + r.hash_of(cell.x, cell.y, SALT + 2) % (CELL - 60))
	if not _open(column, 40, 5) or harbors.nearest(column, SAFE):
		return null
	var camp := Camp.new()
	camp.cell = cell
	camp.column = column
	camp.level = r.level_at(column.x, column.y)
	if roll < PIRATES:
		camp.type = pirate
	elif roll < PIRATES + SHARKS:
		camp.type = shark
	else:
		camp.type = serpent
	var group := camp.type.group
	camp.count = group.x + r.hash_of(cell.x, cell.y, SALT + 3) % (group.y - group.x + 1)
	return camp


func _make_kraken(cell: Vector2i) -> Camp:
	var r := generator.regions
	if float(r.hash_of(cell.x, cell.y, SALT + 10) % 10000) / 10000.0 >= KRAKENS:
		return null
	for i in 10:
		var column := cell * KRAKEN_CELL + Vector2i(60 + r.hash_of(cell.x, cell.y, SALT + 11 + i * 2) % (KRAKEN_CELL - 120),
			60 + r.hash_of(cell.x, cell.y, SALT + 12 + i * 2) % (KRAKEN_CELL - 120))
		if _open(column, 90, 14) and harbors.nearest(column, KRAKEN_SAFE) == null:
			var camp := Camp.new()
			camp.cell = cell + Vector2i(1 << 26, 0)  # apart from the small cells
			camp.column = column
			camp.type = kraken
			var region := r.region(r.region_at(column.x, column.y))
			camp.level = clampi(r.level_at(column.x, column.y) + 2, region.level_min, region.level_max)
			return camp
	return null


## Water of a depth (blocks) at a column and around it.
func _open(column: Vector2i, radius: int, depth: int) -> bool:
	var top := generator.config.sea_level - depth
	if generator.height_at(column.x, column.y) > top:
		return false
	for i in 8:
		var p := Vector2(column) + Vector2.from_angle(TAU * i / 8.0) * radius
		if generator.height_at(int(p.x), int(p.y)) > top:
			return false
	return true
