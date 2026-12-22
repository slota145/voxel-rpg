class_name Harbors
extends RefCounted
## Where harbours stand: wooden piers on the coast with a ship moored alongside. A pure function of the world's
## seed (nothing is saved): the world is cut into cells, each with a coast and open water in front has one.
## Pure logic, cached per cell; used on the main thread only.

const SALT := 911
## Cells of this many columns, looked through on a grid of this step.
const CELL := 420
const STEP := 30
## Two harbours are never closer than this (columns): the one of the earlier cell stays.
const SPACING := 160.0
## The shore must be this low (blocks above the sea) for this many columns inland.
const SHORE_HEIGHT := 4
const SHORE_DEPTH := 6
## Water of this depth (blocks) starts at most this many columns from the shore, and goes on this far.
const DEEP := 3
const SHALLOWS := 22
const OPEN_WATER := 90
## The pier reaches this many columns past the shallows (the ship lies alongside its end).
const PIER_REACH := 26
## Half of the pier's width and how far beside its middle line the ship lies (m).
const PIER_HALF := 1.25
const BERTH := 3.75


class Harbor:
	extends RefCounted
	var id := ""
	## The last land column, where the pier begins; dir: towards the sea.
	var shore := Vector2i.ZERO
	var dir := Vector2i(0, -1)
	## Length of the pier in columns.
	var length := 0
	var block_size := 0.5

	func start() -> Vector3:
		return Vector3((shore.x + 0.5) * block_size, 0, (shore.y + 0.5) * block_size)

	func forward() -> Vector3:
		return Vector3(dir.x, 0, dir.y)

	## The side of the pier the ship lies at.
	func side() -> Vector3:
		return Vector3(-dir.y, 0, dir.x)

	func end() -> Vector3:
		return start() + forward() * length * block_size

	## Middle of the moored ship and its heading (bow out to sea).
	func berth() -> Vector3:
		return end() - forward() * 5.0 + side() * BERTH

	func heading() -> float:
		return atan2(-float(dir.x), -float(dir.y))

	## Where one stands to go on board.
	func gangway() -> Vector3:
		return end() - forward() * 5.0

	func column() -> Vector2i:
		return shore + dir * (length / 2)


var generator: TerrainGenerator
var _cache: Dictionary = {}  # cell -> Harbor or null
var _raw: Dictionary = {}  # the same before looking at the neighbours


func _init(gen: TerrainGenerator) -> void:
	generator = gen


## Harbours whose pier is within a distance (columns) of a column, nearest first.
func near(column: Vector2i, distance: float) -> Array[Harbor]:
	var result: Array[Harbor] = []
	var a := _cell_of(Vector2(column) - Vector2.ONE * distance)
	var b := _cell_of(Vector2(column) + Vector2.ONE * distance)
	for z in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var h := in_cell(Vector2i(x, z))
			if h and Vector2(h.column() - column).length() <= distance:
				result.append(h)
	result.sort_custom(func(p: Harbor, q: Harbor) -> bool:
		return Vector2(p.column() - column).length() < Vector2(q.column() - column).length())
	return result


## The nearest harbour within a distance, or null.
func nearest(column: Vector2i, distance: float) -> Harbor:
	var list := near(column, distance)
	return list[0] if not list.is_empty() else null


func in_cell(cell: Vector2i) -> Harbor:
	if not _cache.has(cell):
		var h := _found(cell)
		for d: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0)]:
			var other := _found(cell + d) if h else null
			if other and Vector2(other.shore - h.shore).length() < SPACING:
				h = null
		_cache[cell] = h
	return _cache[cell]


func _found(cell: Vector2i) -> Harbor:
	if not _raw.has(cell):
		_raw[cell] = _find(cell)
	return _raw[cell]


static func _cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))


func _find(cell: Vector2i) -> Harbor:
	var n := CELL / STEP
	var corner := cell * CELL
	var land := PackedByteArray()
	land.resize((n + 1) * (n + 1))
	var some_land := false
	var some_sea := false
	for z in n + 1:
		for x in n + 1:
			var is_land := generator.continent_at(corner.x + x * STEP, corner.y + z * STEP) >= 0.0
			land[z * (n + 1) + x] = int(is_land)
			some_land = some_land or is_land
			some_sea = some_sea or not is_land
	if not some_land or not some_sea:
		return null
	var pairs: Array[Array] = []
	for z in n + 1:
		for x in n + 1:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				if x + d.x > n or z + d.y > n or land[z * (n + 1) + x] == land[(z + d.y) * (n + 1) + x + d.x]:
					continue
				var from := corner + Vector2i(x, z) * STEP
				if land[z * (n + 1) + x] == 1:
					pairs.append([from, d])
				else:
					pairs.append([from + d * STEP, -d])
	var regions := generator.regions
	var first := regions.hash_of(cell.x, cell.y, SALT) % maxi(1, pairs.size())
	for i in pairs.size():
		var pair: Array = pairs[(first + i) % pairs.size()]
		var h := _try(pair[0], pair[1])
		if h:
			h.id = "harbor_%d_%d" % [cell.x, cell.y]
			return h
	return null


## A harbour on the way from a land column to the sea, or null when the place does not suit.
func _try(from: Vector2i, dir: Vector2i) -> Harbor:
	var sea := generator.config.sea_level
	var shore := from
	for i in STEP + 1:
		var p := from + dir * i
		if generator.height_at(p.x, p.y) < sea:
			break
		shore = p
	for i in range(0, SHORE_DEPTH + 1):
		var p := shore - dir * i
		var h := generator.height_at(p.x, p.y)
		if h < sea or h > sea + SHORE_HEIGHT:
			return null
	var deep := -1
	for i in range(1, SHALLOWS + 1):
		var p := shore + dir * i
		if generator.height_at(p.x, p.y) <= sea - DEEP:
			deep = i
			break
	if deep < 0:
		return null
	# open water where the ship lies and sails out
	var side := Vector2i(-dir.y, dir.x)
	for i in range(deep, deep + OPEN_WATER, 4):
		for across: int in [-10, 0, 8, 16]:
			var p := shore + dir * i + side * across
			if i > deep + 3 and generator.height_at(p.x, p.y) > sea - DEEP:
				return null
	# no dungeon or village right there
	for s in generator.places.sites_around(generator, shore):
		for site in s.dungeons:
			if Vector2(site.yard - shore).length() < site.radius() + 40.0:
				return null
		if s.has_capital() and Vector2(s.capital - shore).length() < generator.places.config.village_radius + 15.0:
			return null
	var h := Harbor.new()
	h.shore = shore
	h.dir = dir
	h.length = deep + PIER_REACH
	h.block_size = generator.config.block_size
	return h
