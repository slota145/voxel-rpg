class_name TreePlanter
extends RefCounted
## Trees (GDD 4: round block trees), a pure function of the seed like the terrain, so nothing is saved.
## The world is split into tree spots of SPOT x SPOT columns; in each spot a tree may grow (chance = the biome's
## tree density) on gentle grass. Pure data, safe on worker threads.
## Some biomes grow giants: a thick trunk and a crown of several block balls.
## Meshes: near chunks get full block trees, farther ones simple box trees. In near chunks all crowns are first
## put into one block grid, so where crowns grow into each other the hidden faces are left out (a forest roof).

## Vertex alpha of leaves: they sway a little in the wind (see the terrain shader).
const LEAF_SWAY := 0.7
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
	## Radius of the main ball of the crown.
	var radius: int
	## Trunk width in columns (1-3).
	var width := 1
	var giant := false
	## Crown balls: x, y, z offset from the trunk's first column and the ground (blocks), radius; 4 numbers per ball.
	var balls := PackedInt32Array()
	var canopy: Color
	var canopy_alt: Color
	var trunk: Color
	## Random number for this tree (shape details).
	var hash: int

	## Centre of the main crown ball, in blocks above the ground.
	func canopy_center() -> int:
		return trunk_height + radius - 1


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
	if gen.places.keeps_clear(gen, mix.region, column):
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
	tree.giant = _hash(h, 7, 7) % 1000 < int(biome.giant_chance * 1000.0)
	var heights := biome.giant_trunk_height if tree.giant else biome.trunk_height
	var radii := biome.giant_canopy_radius if tree.giant else biome.canopy_radius
	tree.trunk_height = heights.x + (h >> 26) % (heights.y - heights.x + 1)
	tree.radius = radii.x + (h >> 30) % (radii.y - radii.x + 1)
	tree.width = 3 if tree.giant else (2 if tree.radius >= 5 else 1)
	# the main ball sits over the middle of the trunk
	var mid := (tree.width - 1) / 2
	tree.balls = PackedInt32Array([mid, tree.canopy_center(), mid, tree.radius])
	if tree.giant:
		# smaller balls around and a bit below the main one: a cloud-like crown
		var count := 3 + (h >> 34) % 2
		for k in count:
			var angle := TAU * (k + float((h >> (36 + k * 3)) % 8) / 16.0) / count
			var r := roundi(tree.radius * 0.6)
			var away := tree.radius * 0.75
			tree.balls.append_array([mid + roundi(cos(angle) * away), tree.canopy_center() - roundi(tree.radius * 0.35),
				mid + roundi(sin(angle) * away), r])
	tree.canopy = biome.canopy_color
	tree.canopy_alt = biome.canopy_alt_color
	tree.trunk = biome.trunk_color
	return tree


## Adds trees to mesh arrays. origin: the chunk's first column (vertices are relative to it).
## detailed: block crowns; otherwise boxes. Trunks are added before crowns: returns the index count after the
## trunks, so a caller can give only trunks collision.
static func add_trees(trees: Array[Plant], origin: Vector2i, bs: float, detailed: bool,
		verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> int:
	for tree in trees:
		var x := (tree.column.x - origin.x) * bs
		var z := (tree.column.y - origin.y) * bs
		var y0 := tree.ground * bs
		var y1 := (tree.ground + tree.canopy_center()) * bs
		add_box(verts, normals, colors, indices, Vector3(x, y0, z), Vector3(x + tree.width * bs, y1, z + tree.width * bs),
			tree.trunk, false)
	var trunk_indices := indices.size()
	if detailed:
		_add_crowns(trees, origin, bs, verts, normals, colors, indices)
	else:
		for tree in trees:
			_add_simple_canopy(tree, origin, bs, verts, normals, colors, indices)
	return trunk_indices


## All block crowns of a chunk, through one grid: a face is drawn only where no crown block is next to it.
static func _add_crowns(trees: Array[Plant], origin: Vector2i, bs: float, verts: PackedVector3Array,
		normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> void:
	if trees.is_empty():
		return
	# grid bounds in blocks, relative to the chunk origin (x, z) and absolute (y)
	var lo := Vector3i(1 << 30, 1 << 30, 1 << 30)
	var hi := -lo
	for tree in trees:
		var base := Vector3i(tree.column.x - origin.x, tree.ground, tree.column.y - origin.y)
		for k in range(0, tree.balls.size(), 4):
			var c := base + Vector3i(tree.balls[k], tree.balls[k + 1], tree.balls[k + 2])
			var r := tree.balls[k + 3]
			lo = Vector3i(mini(lo.x, c.x - r), mini(lo.y, c.y - r), mini(lo.z, c.z - r))
			hi = Vector3i(maxi(hi.x, c.x + r), maxi(hi.y, c.y + r), maxi(hi.z, c.z + r))
	lo -= Vector3i.ONE  # an empty border, so neighbours of edge blocks are always inside the grid
	hi += Vector3i.ONE
	var size := hi - lo + Vector3i.ONE
	var grid := PackedByteArray()  # 0 = air, otherwise the number of the tree (1-based) whose crown it is
	grid.resize(size.x * size.y * size.z)
	for t in trees.size():
		var tree := trees[t]
		var base := Vector3i(tree.column.x - origin.x, tree.ground, tree.column.y - origin.y)
		for k in range(0, tree.balls.size(), 4):
			var c := base + Vector3i(tree.balls[k], tree.balls[k + 1], tree.balls[k + 2]) - lo
			var r := tree.balls[k + 3]
			var limit := r * r + r * 0.6
			for dy in range(-r, r + 1):
				var squash := dy * 1.25 if dy > 0 else float(dy)
				for dz in range(-r, r + 1):
					var row := ((c.y + dy) * size.z + c.z + dz) * size.x + c.x
					for dx in range(-r, r + 1):
						if dx * dx + squash * squash + dz * dz <= limit and grid[row + dx] == 0:
							grid[row + dx] = mini(t + 1, 255)
	var step_y := size.x * size.z
	var dirs: Array[Vector3i] = [Vector3i.UP, Vector3i.DOWN, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]
	var offsets := PackedInt32Array([step_y, -step_y, -1, 1, -size.x, size.x])
	for y in range(1, size.y - 1):
		for z in range(1, size.z - 1):
			for x in range(1, size.x - 1):
				var i := (y * size.z + z) * size.x + x
				var t := grid[i]
				if t == 0:
					continue
				var tree := trees[t - 1]
				var vh := _hash(tree.hash, (x + lo.x) * 31 + z + lo.z, y + lo.y)
				var color := tree.canopy if vh % 3 else tree.canopy_alt
				var j := (float(vh % 100) / 100.0 - 0.5) * 0.06
				color = Color(color.r + j, color.g + j, color.b + j, LEAF_SWAY)
				var p := Vector3(x + lo.x, y + lo.y, z + lo.z) * bs
				for k in 6:
					if grid[i + offsets[k]] == 0:
						_add_face(verts, normals, colors, indices, p, p + Vector3(bs, bs, bs), dirs[k], color)


static func _add_simple_canopy(tree: Plant, origin: Vector2i, bs: float, verts: PackedVector3Array,
		normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> void:
	for k in range(0, tree.balls.size(), 4):
		var r := float(tree.balls[k + 3])
		var c := Vector3((tree.column.x - origin.x + tree.balls[k] + 0.5) * bs,
			(tree.ground + tree.balls[k + 1] + 0.5) * bs, (tree.column.y - origin.y + tree.balls[k + 2] + 0.5) * bs)
		var wide := Vector3(r + 0.5, r - 1.0, r + 0.5) * bs
		var tall := Vector3(r - 1.0, r + 0.3, r - 1.0) * bs
		add_box(verts, normals, colors, indices, c - wide, c + wide, Color(tree.canopy, LEAF_SWAY), true)
		if k == 0:
			add_box(verts, normals, colors, indices, c - tall, c + tall, Color(tree.canopy_alt, LEAF_SWAY), true)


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
