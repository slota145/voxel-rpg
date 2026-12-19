class_name Flora
extends RefCounted
## Small plants on grass near the player: grass tufts and flowers (only in the nearest chunks, no collision).
## Each one is two crossed, two-sided quads; their tops sway in the wind (vertex alpha, see the terrain shader).
## How many grow and which flowers come from the biome (Biome.flora_density, flower_chance, flower_colors).

## Vertex alpha of tops: how much they sway (lower = more).
const TOP_SWAY := 0.4
## Tuft size in metres: width, and height range.
const TUFT_WIDTH := 0.3
const TUFT_HEIGHT := Vector2(0.18, 0.36)
const FLOWER_HEIGHT := Vector2(0.28, 0.42)
const FLOWER_HEAD := 0.12
## Tops are lit like the ground (normals up), so the plants blend into the grass under them.
const _UP := Vector3.UP


## Whether a plant grows on the column and which: 0 none, 1 grass tuft, 2 flower.
static func kind_at(x: int, z: int, biome: Biome) -> int:
	if biome == null or biome.flora_density <= 0.0:
		return 0
	var h := TerrainGenerator.hash_of(x * 3 + 11, z * 5 - 7)
	if float(h % 10000) / 10000.0 >= biome.flora_density:
		return 0
	if not biome.flower_colors.is_empty() and float((h >> 14) % 1000) / 1000.0 < biome.flower_chance:
		return 2
	return 1


## Adds the plant of kind (1 tuft, 2 flower) standing on the top centre of a column at local position base.
static func add(kind: int, base: Vector3, ground: Color, x: int, z: int, biome: Biome,
		verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> void:
	var h := TerrainGenerator.hash_of(x * 7 - 3, z * 11 + 5)
	var r1 := float(h % 1000) / 1000.0
	var r2 := float((h >> 10) % 1000) / 1000.0
	# a little off the column centre, turned at random
	var at := base + Vector3((r1 - 0.5) * 0.12, 0.0, (r2 - 0.5) * 0.12)
	var angle := r1 * PI
	var leaf := ground.lightened(0.08) if r2 > 0.5 else ground.darkened(0.06)
	if kind == 1:
		var height := lerpf(TUFT_HEIGHT.x, TUFT_HEIGHT.y, r2)
		_cross(at, angle, TUFT_WIDTH, height, ground.darkened(0.12), leaf, verts, normals, colors, indices)
		return
	var height := lerpf(FLOWER_HEIGHT.x, FLOWER_HEIGHT.y, r2)
	_cross(at, angle, 0.16, height, ground.darkened(0.15), ground.darkened(0.05), verts, normals, colors, indices)
	var petal: Color = biome.flower_colors[(h >> 20) % biome.flower_colors.size()]
	petal.a = TOP_SWAY
	var heart := Color(1.0, 0.86, 0.3, TOP_SWAY)
	_head(at + Vector3(0, height, 0), petal, heart, verts, normals, colors, indices)


## Two crossed quads, each visible from both sides; bottom colour still, top colour swaying.
static func _cross(at: Vector3, angle: float, width: float, height: float, bottom: Color, top: Color,
		verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> void:
	var t := top
	t.a = TOP_SWAY
	for k in 2:
		var a := angle + k * PI * 0.5
		var d := Vector3(cos(a), 0, sin(a)) * width * 0.5
		var corners := [at - d, at - d + Vector3(0, height, 0), at + d + Vector3(0, height, 0), at + d]
		var start := verts.size()
		for c in 4:
			verts.append(corners[c])
			normals.append(_UP)
			colors.append(t if c == 1 or c == 2 else bottom)
		indices.append_array([start, start + 1, start + 2, start, start + 2, start + 3,
			start, start + 2, start + 1, start, start + 3, start + 2])


## A flower head: a small flat cross of petals around a bright heart, all swaying.
static func _head(at: Vector3, petal: Color, heart: Color,
		verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> void:
	var s := FLOWER_HEAD
	var w := s * 0.38
	for rect: Rect2 in [Rect2(-s, -w, s * 2.0, w * 2.0), Rect2(-w, -s, w * 2.0, s * 2.0)]:
		_flat(at, rect, 0.0, petal, verts, normals, colors, indices)
	_flat(at, Rect2(-w, -w, w * 2.0, w * 2.0), 0.012, heart, verts, normals, colors, indices)


static func _flat(at: Vector3, rect: Rect2, lift: float, color: Color,
		verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> void:
	var start := verts.size()
	for c: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		verts.append(at + Vector3(c.x, lift, c.y))
		normals.append(_UP)
		colors.append(color)
	indices.append_array([start, start + 2, start + 1, start, start + 3, start + 2,
		start, start + 1, start + 2, start, start + 2, start + 3])
