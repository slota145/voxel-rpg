class_name ExplorationMap
extends RefCounted
## Which parts of a world a character has discovered (GDD: discoveries belong to a world AND a character).
## The world is split into cells of CELL columns; cells are stored as bits in tiles of TILE x TILE cells,
## so a big explored area stays small on disk. Pure logic: no nodes, testable headless.

## Columns per side of one cell (16 columns = 8 m).
const CELL := 16
## Cells per side of one storage tile.
const TILE := 64
const FORMAT := 1

## Tile key -> bits (TILE * TILE / 8 bytes).
var _tiles: Dictionary = {}
var dirty := false


## Cell containing a column.
static func cell_of(column: Vector2i) -> Vector2i:
	return Vector2i(floori(float(column.x) / CELL), floori(float(column.y) / CELL))


static func tile_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cell.x) / TILE), floori(float(cell.y) / TILE))


func is_discovered(cell: Vector2i) -> bool:
	var bits: PackedByteArray = _tiles.get(tile_of(cell), PackedByteArray())
	if bits.is_empty():
		return false
	var i := _bit_index(cell)
	return bits[i >> 3] & (1 << (i & 7)) != 0


## Discovers every cell whose centre is within radius columns of a column.
## Returns the tiles that changed (to redraw only those).
func reveal(column: Vector2i, radius: float) -> Array[Vector2i]:
	var changed: Array[Vector2i] = []
	var center := Vector2(column) / CELL
	var r := radius / CELL
	for cz in range(floori(center.y - r), ceili(center.y + r) + 1):
		for cx in range(floori(center.x - r), ceili(center.x + r) + 1):
			if Vector2(cx + 0.5, cz + 0.5).distance_to(center) > r:
				continue
			var cell := Vector2i(cx, cz)
			if is_discovered(cell):
				continue
			var tile := tile_of(cell)
			if not _tiles.has(tile):
				var bits := PackedByteArray()
				bits.resize(TILE * TILE / 8)
				_tiles[tile] = bits
			var i := _bit_index(cell)
			_tiles[tile][i >> 3] |= 1 << (i & 7)
			dirty = true
			if not tile in changed:
				changed.append(tile)
	return changed


func discovered_count() -> int:
	var n := 0
	for bits: PackedByteArray in _tiles.values():
		for b in bits:
			while b:
				n += b & 1
				b >>= 1
	return n


func tiles() -> Array:
	return _tiles.keys()


static func _bit_index(cell: Vector2i) -> int:
	return posmod(cell.y, TILE) * TILE + posmod(cell.x, TILE)


# --- saving ---

func to_dict() -> Dictionary:
	var tiles := {}
	for key: Vector2i in _tiles:
		tiles["%d,%d" % [key.x, key.y]] = Marshalls.raw_to_base64(_tiles[key])
	return {"format": FORMAT, "cell": CELL, "tile": TILE, "tiles": tiles}


static func from_dict(data: Dictionary) -> ExplorationMap:
	var map := ExplorationMap.new()
	if int(data.get("cell", 0)) != CELL or int(data.get("tile", 0)) != TILE:
		return map  # another layout: start fresh rather than show wrong places
	var tiles: Variant = data.get("tiles", {})
	if tiles is Dictionary:
		for key: String in tiles:
			var parts := key.split(",")
			var bits := Marshalls.base64_to_raw(str(tiles[key]))
			if parts.size() == 2 and bits.size() == TILE * TILE / 8:
				map._tiles[Vector2i(parts[0].to_int(), parts[1].to_int())] = bits
	return map
