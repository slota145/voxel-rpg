class_name LodTree
extends RefCounted
## Which terrain chunks to show around a point: a quadtree. Big chunks far away, small (detailed) chunks near.
## Leaves never overlap and leave no holes. Keys: Vector3i(chunk x, chunk z, level); a chunk of level L
## is ChunkMesher.CELLS << L columns wide.

## A node splits into four when the point is closer than SPLIT_DISTANCE x its size.
const SPLIT_DISTANCE := 1.0


## Leaves around center (in columns) up to radius columns. max_level: size of the biggest chunks.
static func leaves(center: Vector2, radius: float, max_level: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var root := float(ChunkMesher.chunk_columns(max_level))
	var lo := Vector2i(floori((center.x - radius) / root), floori((center.y - radius) / root))
	var hi := Vector2i(floori((center.x + radius) / root), floori((center.y + radius) / root))
	for z in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			_visit(Vector3i(x, z, max_level), center, radius, out)
	return out


static func _visit(key: Vector3i, center: Vector2, radius: float, out: Array[Vector3i]) -> void:
	var d := distance(key, center)
	if d > radius:
		return
	if key.z > 0 and d < SPLIT_DISTANCE * ChunkMesher.chunk_columns(key.z):
		for c in children(key):
			_visit(c, center, radius, out)
	else:
		out.append(key)


static func children(key: Vector3i) -> Array[Vector3i]:
	var x := key.x * 2
	var z := key.y * 2
	var l := key.z - 1
	return [Vector3i(x, z, l), Vector3i(x + 1, z, l), Vector3i(x, z + 1, l), Vector3i(x + 1, z + 1, l)]


## Area of a chunk in columns.
static func rect(key: Vector3i) -> Rect2:
	var size := float(ChunkMesher.chunk_columns(key.z))
	return Rect2(Vector2(key.x, key.y) * size, Vector2(size, size))


## Distance from a point to the nearest point of a chunk (0 inside), in columns.
static func distance(key: Vector3i, point: Vector2) -> float:
	var r := rect(key)
	var nearest := Vector2(clampf(point.x, r.position.x, r.end.x), clampf(point.y, r.position.y, r.end.y))
	return nearest.distance_to(point)


static func overlaps(a: Vector3i, b: Vector3i) -> bool:
	return rect(a).intersects(rect(b))
