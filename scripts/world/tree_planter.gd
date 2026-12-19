class_name TreePlanter
extends RefCounted
## Trees (GDD 4: round block trees), a pure function of the seed like the terrain, so nothing is saved.
## The world is split into tree spots of SPOT x SPOT columns; in each spot a tree may grow (chance = the biome's
## tree density) on gentle grass. Pure data, safe on worker threads.
## Meshes: near chunks get full block trees (a block ball on a trunk), farther ones simple box trees.

## Columns per side of one tree spot.
const SPOT := 7
## Trees keep this many columns away from the spot's edges, so trunks never touch.
const MARGIN := 1
## Steepest ground (height difference over 2 columns, in blocks) a tree grows on.
const MAX_SLOPE := 2
## How much darker the undersides of canopies are.
const SHADE := 0.25


## One tree (named Plant: Godot already has a Tree class). Positions in columns, heights in blocks.
class Plant:
	extends RefCounted
	var column: Vector2i
	## Height of the ground the trunk stands on.
	var ground: int
	var trunk_height: int
	var radius: int
	var canopy: Color
	var canopy_alt: Color
	var trunk: Color
	## Random number for this tree (shape details).
	var hash: int

	## Centre of the canopy ball, in blocks above the ground.
	func canopy_center() -> float:
		return trunk_height + radius - 1.0


## Trees whose trunk stands inside a rectangle of columns.
static func trees_in(gen: TerrainGenerator, rect: Rect2i) -> Array[Plant]:
	var result: Array[Plant] = []
	var a := Vector2i(floori(float(rect.position.x) / SPOT), floori(float(rect.position.y) / SPOT))
	var b := Vector2i(floori(float(rect.end.x - 1) / SPOT), floori(float(rect.end.y - 1) / SPOT))
	for sz in range(a.y, b.y + 1):
		for sx in range(a.x, b.x + 1):
			var tree := tree_in_spot(gen, Vector2i(sx, sz))
			if tree and rect.has_point(tree.column):
				result.append(tree)
	return result


## The tree growing in one spot, or null.
static func tree_in_spot(gen: TerrainGenerator, spot: Vector2i) -> Plant:
	var h := _hash(gen.world_seed, spot.x, spot.y)
	var inner := SPOT - 2 * MARGIN
	var column := spot * SPOT + Vector2i(MARGIN + h % inner, MARGIN + (h >> 8) % inner)
	var mix := gen.regions.mix_at(column.x, column.y)
	if float((h >> 16) % 1000) / 1000.0 >= mix.tree_density:
		return null
	var ground := gen.height_at(column.x, column.y)
	var above := ground - gen.config.sea_level
	if above <= 2 or above >= gen.config.rock_height - 6:
		return null
	for d: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
		if absi(gen.height_at(column.x + d.x, column.y + d.y) - ground) > MAX_SLOPE:
			return null
	var biome := mix.biome
	var tree := Plant.new()
	tree.column = column
	tree.ground = ground
	tree.hash = h
	var heights := biome.trunk_height
	var radii := biome.canopy_radius
	tree.trunk_height = heights.x + (h >> 26) % (heights.y - heights.x + 1)
	tree.radius = radii.x + (h >> 30) % (radii.y - radii.x + 1)
	tree.canopy = biome.canopy_color
	tree.canopy_alt = biome.canopy_alt_color
	tree.trunk = biome.trunk_color
	return tree


## Adds trees to mesh arrays. origin: the chunk's first column (vertices are relative to it).
## detailed: block-ball canopies; otherwise two boxes. Returns nothing; trunks are added before canopies
## so a caller can tell them apart by index count (see trunk_indices).
static func add_trees(trees: Array[Plant], origin: Vector2i, bs: float, detailed: bool,
		verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> int:
	for tree in trees:
		var x := (tree.column.x - origin.x) * bs
		var z := (tree.column.y - origin.y) * bs
		var width := 2 if tree.radius >= 5 else 1
		var y0 := tree.ground * bs
		var y1 := (tree.ground + tree.canopy_center()) * bs
		add_box(verts, normals, colors, indices, Vector3(x, y0, z), Vector3(x + width * bs, y1, z + width * bs),
			tree.trunk, false)
	var trunk_indices := indices.size()
	var shapes := {}  # radius -> visible faces of the ball
	for tree in trees:
		if detailed:
			if not shapes.has(tree.radius):
				shapes[tree.radius] = _ball_faces(tree.radius)
			_add_ball(tree, shapes[tree.radius], origin, bs, verts, normals, colors, indices)
		else:
			_add_simple_canopy(tree, origin, bs, verts, normals, colors, indices)
	return trunk_indices


## Visible faces of a block ball of radius r: pairs [block offset, face normal]. Slightly flattened on top.
static func _ball_faces(r: int) -> Array:
	var limit := r * r + r * 0.6
	var side := 2 * r + 3
	var solid := PackedByteArray()
	solid.resize(side * side * side)
	for dy in range(-r, r + 1):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var squash := dy * 1.25 if dy > 0 else float(dy)
				if dx * dx + squash * squash + dz * dz <= limit:
					solid[((dy + r + 1) * side + dz + r + 1) * side + dx + r + 1] = 1
	var faces := []
	for dy in range(-r, r + 1):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if not solid[((dy + r + 1) * side + dz + r + 1) * side + dx + r + 1]:
					continue
				for n: Vector3i in [Vector3i.UP, Vector3i.DOWN, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
					if not solid[((dy + n.y + r + 1) * side + dz + n.z + r + 1) * side + dx + n.x + r + 1]:
						faces.append([Vector3i(dx, dy, dz), n])
	return faces


static func _add_ball(tree: Plant, faces: Array, origin: Vector2i, bs: float, verts: PackedVector3Array,
		normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> void:
	var width := 2 if tree.radius >= 5 else 1
	# block (0, 0, 0) of the ball sits right above the trunk
	var base := Vector3(tree.column.x - origin.x + (width - 1) * 0.5, tree.ground + tree.canopy_center(),
		tree.column.y - origin.y + (width - 1) * 0.5)
	for face: Array in faces:
		var d: Vector3i = face[0]
		var vh := _hash(tree.hash, d.x * 31 + d.z, d.y)
		var color := tree.canopy if vh % 3 else tree.canopy_alt
		var j := (float(vh % 100) / 100.0 - 0.5) * 0.06
		color = Color(color.r + j, color.g + j, color.b + j)
		var p := (base + Vector3(d)) * bs
		_add_face(verts, normals, colors, indices, p, p + Vector3(bs, bs, bs), face[1], color)


static func _add_simple_canopy(tree: Plant, origin: Vector2i, bs: float, verts: PackedVector3Array,
		normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> void:
	var r := float(tree.radius)
	var width := 2 if tree.radius >= 5 else 1
	var c := Vector3((tree.column.x - origin.x + width * 0.5) * bs, (tree.ground + tree.canopy_center() + 0.5) * bs,
		(tree.column.y - origin.y + width * 0.5) * bs)
	var wide := Vector3(r + 0.5, r - 1.0, r + 0.5) * bs
	var tall := Vector3(r - 1.0, r + 0.3, r - 1.0) * bs
	add_box(verts, normals, colors, indices, c - wide, c + wide, tree.canopy, true)
	add_box(verts, normals, colors, indices, c - tall, c + tall, tree.canopy_alt, true)


## A box; bottom: whether its bottom face is drawn.
static func add_box(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray,
		indices: PackedInt32Array, a: Vector3, b: Vector3, color: Color, bottom: bool) -> void:
	for n: Vector3i in [Vector3i.UP, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
		_add_face(verts, normals, colors, indices, a, b, n, color)
	if bottom:
		_add_face(verts, normals, colors, indices, a, b, Vector3i.DOWN, color)


## One face of the box a..b facing n; faces lower down and facing down are darker.
static func _add_face(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray,
		indices: PackedInt32Array, a: Vector3, b: Vector3, n: Vector3i, color: Color) -> void:
	var corners: Array
	match n:
		Vector3i.UP:
			corners = [Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)]
		Vector3i.DOWN:
			corners = [Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z), Vector3(a.x, a.y, a.z)]
		Vector3i.LEFT:
			corners = [Vector3(a.x, a.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z)]
		Vector3i.RIGHT:
			corners = [Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3(b.x, a.y, a.z)]
		Vector3i.FORWARD:
			corners = [Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, a.y, a.z)]
		_:
			corners = [Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z)]
	var shade := color.darkened(SHADE) if n == Vector3i.DOWN else color
	var low := shade.darkened(0.12) if n.y == 0 else shade
	ChunkMesher.add_quad(verts, normals, colors, indices, Vector3(n), corners, low, shade)


static func _hash(seed_value: int, x: int, z: int) -> int:
	var h := (x * 73856093) ^ (z * 19349663) ^ (seed_value * 2654435761)
	h = (h ^ (h >> 13)) * 1274126177
	h = (h ^ (h >> 16)) * 668265263
	return absi(h ^ (h >> 15))
