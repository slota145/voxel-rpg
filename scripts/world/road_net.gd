class_name RoadNet
extends RefCounted
## The roads and paths touching one region (pure data from the seed, like the terrain): village streets,
## roads from its capital to the capitals of the four neighbouring regions, and paths from its shrines to the
## capital. Roads wind a little (displaced control points, smoothed). A grid of cells lists the pieces near each
## cell, so asking "is this column on a road?" stays cheap. Built by RegionPlaces.

const CELL := 32

## Kinds of ways, from widest: road (between villages), street (in a village), path (to a shrine or a door).
class Way:
	extends RefCounted
	var points := PackedVector2Array()
	var half_width := 1.5
	var kind := "road"

var ways: Array[Way] = []
var _grid: Dictionary = {}  # cell -> Array of [a: Vector2, b: Vector2, half_width: float, way index]


func add(way: Way) -> void:
	if way.points.size() < 2:
		return
	var index := ways.size()
	ways.append(way)
	for i in way.points.size() - 1:
		var a := way.points[i]
		var b := way.points[i + 1]
		var lo := Vector2i(floori((minf(a.x, b.x) - way.half_width - 2) / CELL), floori((minf(a.y, b.y) - way.half_width - 2) / CELL))
		var hi := Vector2i(floori((maxf(a.x, b.x) + way.half_width + 2) / CELL), floori((maxf(a.y, b.y) + way.half_width + 2) / CELL))
		for cz in range(lo.y, hi.y + 1):
			for cx in range(lo.x, hi.x + 1):
				var key := Vector2i(cx, cz)
				if not _grid.has(key):
					_grid[key] = []
				_grid[key].append([a, b, way.half_width, index])


## The way covering a column ("road", "street", "path") or "" ; the centre line is "<kind>_mid" (wheel tracks
## and cobbles get a lighter middle).
func way_at(x: int, z: int) -> String:
	var pieces: Array = _grid.get(Vector2i(floori(float(x) / CELL), floori(float(z) / CELL)), [])
	if pieces.is_empty():
		return ""
	var p := Vector2(x + 0.5, z + 0.5)
	var best := ""
	var best_rank := 99
	for piece: Array in pieces:
		var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, piece[0], piece[1]))
		var half: float = piece[2]
		if d <= half:
			var way := ways[piece[3]]
			var rank := RANKS.find(way.kind)
			if rank < best_rank:
				best_rank = rank
				best = way.kind + ("_mid" if d < half * 0.35 else "")
	return best


## Distance from a column to the nearest way (INF when none is near).
func distance(column: Vector2i) -> float:
	var pieces: Array = _grid.get(Vector2i(floori(float(column.x) / CELL), floori(float(column.y) / CELL)), [])
	var p := Vector2(column) + Vector2(0.5, 0.5)
	var best := INF
	for piece: Array in pieces:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, piece[0], piece[1])) - float(piece[2]))
	return best


const RANKS := ["street", "road", "path"]


## A winding way from a to b: control points every `step` columns pushed sideways by up to `wiggle`
## (from the hash), then smoothed (Catmull-Rom) into short pieces.
static func winding(a: Vector2, b: Vector2, seed_hash: int, step: float, wiggle: float) -> PackedVector2Array:
	var length := a.distance_to(b)
	var count := maxi(1, int(length / step))
	var side := (b - a).normalized().orthogonal()
	var controls := PackedVector2Array([a])
	var h := seed_hash
	for i in range(1, count):
		h = (h * 1103515245 + 12345) & 0x7fffffff
		var push := (float(h % 1000) / 1000.0 - 0.5) * 2.0 * wiggle
		# less wiggle near the ends so ways meet their villages head-on
		push *= sin(PI * float(i) / count)
		controls.append(a.lerp(b, float(i) / count) + side * push)
	controls.append(b)
	var out := PackedVector2Array()
	for i in controls.size() - 1:
		var p0 := controls[maxi(0, i - 1)]
		var p1 := controls[i]
		var p2 := controls[i + 1]
		var p3 := controls[mini(controls.size() - 1, i + 2)]
		for k in 4:
			var t := k / 4.0
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(b)
	return out
