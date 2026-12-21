class_name ChunkMesher
extends RefCounted
## Builds the mesh (and collision faces) of one terrain chunk; pure data, safe to run on worker threads.
## At detail level L a chunk is CELLS << L columns wide. Near chunks (levels 0-1) have CELLS x CELLS cells,
## far ones FAR_CELLS x FAR_CELLS bigger cells (hidden by distance and fog), so far terrain stays cheap. Only visible faces are made: the top of each column and the walls down to
## lower neighbours. Walls on the chunk border reach SKIRT cells lower to hide cracks between levels.
## Trees (TreePlanter) whose trunk stands in the chunk are added too: block balls up to level 0,
## simple box trees up to TREE_LEVEL, none farther (forests there are just darker grass). Trunks collide, canopies not.
## Village houses (HouseMesher) whose footprint starts in the chunk are added up to HOUSE_LEVEL; they collide.
## Grass tufts and flowers (Flora) grow on grass in level 0 chunks only; they don't collide.

const CELLS := 32
const FAR_CELLS := 16
## From this level on chunks use FAR_CELLS.
const FAR_LEVEL := 2
const SKIRT := 4
## Walls get darker towards the bottom (cheap depth, the "voxel" shading).
const WALL_SHADE := 0.18
## Corners of a top face next to higher neighbours get darker (soft shade in dips and at the foot of walls).
const CORNER_SHADE := 0.11
## Farthest level that still has trees.
const TREE_LEVEL := 2
## Farthest level that still has village houses (they are few, so they are seen from far away).
const HOUSE_LEVEL := 4

const _DIRS: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]


## Columns covered by one chunk side at the given level.
static func chunk_columns(level: int) -> int:
	return CELLS << level


## Cells along one side of a chunk at the given level.
static func cells_for(level: int) -> int:
	return FAR_CELLS if level >= FAR_LEVEL else CELLS


## First column of a chunk. Chunk keys are Vector3i(chunk x, chunk z, detail level).
static func chunk_origin(key: Vector3i) -> Vector2i:
	return Vector2i(key.x, key.y) * chunk_columns(key.z)


## Returns {"arrays": mesh arrays (or [] when empty), "faces": collision triangles or empty}.
static func build(gen: TerrainGenerator, key: Vector3i, with_collision: bool) -> Dictionary:
	var cells := cells_for(key.z)
	var step := chunk_columns(key.z) / cells
	var origin := chunk_origin(key)
	var bs := gen.config.block_size
	var size := cells + 2
	var heights := PackedInt32Array()
	heights.resize(size * size)
	for j in size:
		for i in size:
			heights[j * size + i] = gen.height_at(origin.x + (i - 1) * step + step / 2, origin.y + (j - 1) * step + step / 2)

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var cell := step * bs
	# plants grow only in the nearest chunks; the biome of the chunk centre is close enough for them
	var plants: Array = []
	var flora_biome: Biome = null
	if key.z == 0:
		var half := chunk_columns(0) / 2
		flora_biome = gen.regions.mix_at(origin.x + half, origin.y + half).biome
	for j in range(1, cells + 1):
		for i in range(1, cells + 1):
			var h := heights[j * size + i]
			var col_x := origin.x + (i - 1) * step
			var col_z := origin.y + (j - 1) * step
			var max_drop := 0
			for d in _DIRS:
				max_drop = maxi(max_drop, h - heights[(j + d.y) * size + i + d.x])
			var top := gen.top_color(col_x, col_z, h, max_drop / step)
			var side := gen.side_color(col_x, col_z, top)
			var lip := top if TerrainGenerator.is_grass(top) else side
			if flora_biome and TerrainGenerator.is_grass(top):
				var kind := Flora.kind_at(col_x, col_z, flora_biome)
				if kind:
					plants.append([kind, col_x, col_z, h, top])
			var x0 := (i - 1) * cell
			var z0 := (j - 1) * cell
			var x1 := x0 + cell
			var z1 := z0 + cell
			var y := h * bs
			var shade: Array[Color] = []
			for c: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
				var a := int(heights[j * size + i + c.x] > h)
				var b2 := int(heights[(j + c.y) * size + i] > h)
				var d2 := int(heights[(j + c.y) * size + i + c.x] > h)
				var occ := 3 if a + b2 == 2 else a + b2 + d2
				shade.append(top.darkened(CORNER_SHADE * occ))
			add_top(verts, normals, colors, indices,
				[Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)], shade)
			for d in _DIRS:
				var ni := i + d.x
				var nj := j + d.y
				var bottom := heights[nj * size + ni]
				if ni == 0 or nj == 0 or ni == cells + 1 or nj == cells + 1:
					bottom = mini(bottom, h - SKIRT * step)
				if bottom >= h:
					continue
				var b := bottom * bs
				var lip_y := (h - 1) * bs
				var n := Vector3(d.x, 0, d.y)
				if lip_y > b:
					add_wall(verts, normals, colors, indices, n, x0, x1, z0, z1, lip_y, y, lip, lip)
					add_wall(verts, normals, colors, indices, n, x0, x1, z0, z1, b, lip_y, side.darkened(WALL_SHADE), side)
				else:
					add_wall(verts, normals, colors, indices, n, x0, x1, z0, z1, b, y, lip.darkened(WALL_SHADE), lip)

	if key.z <= HOUSE_LEVEL:
		var houses := HouseMesher.houses_in(gen, Rect2i(origin, Vector2i(chunk_columns(key.z), chunk_columns(key.z))))
		HouseMesher.add_houses(houses, origin, bs, gen.regions.config.foundation_color, verts, normals, colors, indices)
		if key.z <= 1:
			var props := HouseMesher.props_in(gen, Rect2i(origin, Vector2i(chunk_columns(key.z), chunk_columns(key.z))))
			HouseMesher.add_props(props, origin, bs, verts, normals, colors, indices)
	var solid := indices.size()
	if key.z <= TREE_LEVEL:
		var trees := TreePlanter.trees_in(gen, Rect2i(origin, Vector2i(chunk_columns(key.z), chunk_columns(key.z))))
		solid = TreePlanter.add_trees(trees, origin, bs, key.z == 0, verts, normals, colors, indices)
	if key.z <= 1:
		var fields := HouseMesher.props_in(gen, Rect2i(origin, Vector2i(chunk_columns(key.z), chunk_columns(key.z))))
		HouseMesher.add_crops(fields, origin, bs, verts, normals, colors, indices)
	for p: Array in plants:
		var base := Vector3((p[1] - origin.x + 0.5) * bs, p[3] * bs, (p[2] - origin.y + 0.5) * bs)
		Flora.add(p[0], base, p[4], p[1], p[2], flora_biome, verts, normals, colors, indices)

	if verts.is_empty():
		return {"arrays": [], "faces": PackedVector3Array()}
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var faces := PackedVector3Array()
	if with_collision:
		faces.resize(solid)
		for k in solid:
			faces[k] = verts[indices[k]]
	return {"arrays": arrays, "faces": faces}


static func add_wall(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray,
		indices: PackedInt32Array, n: Vector3, x0: float, x1: float, z0: float, z1: float,
		bottom: float, top: float, color_bottom: Color, color_top: Color) -> void:
	var corners: Array
	if n.x < 0:
		corners = [Vector3(x0, bottom, z0), Vector3(x0, top, z0), Vector3(x0, top, z1), Vector3(x0, bottom, z1)]
	elif n.x > 0:
		corners = [Vector3(x1, bottom, z1), Vector3(x1, top, z1), Vector3(x1, top, z0), Vector3(x1, bottom, z0)]
	elif n.z < 0:
		corners = [Vector3(x1, bottom, z0), Vector3(x1, top, z0), Vector3(x0, top, z0), Vector3(x0, bottom, z0)]
	else:
		corners = [Vector3(x0, bottom, z1), Vector3(x0, top, z1), Vector3(x1, top, z1), Vector3(x1, bottom, z1)]
	add_quad(verts, normals, colors, indices, n, corners, color_bottom, color_top)


## A top face with its own colour per corner; the quad is split along the diagonal that keeps the shade smooth.
static func add_top(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray,
		indices: PackedInt32Array, corners: Array, shade: Array[Color]) -> void:
	var start := verts.size()
	for k in 4:
		verts.append(corners[k])
		normals.append(Vector3.UP)
		colors.append(shade[k])
	if shade[0].v + shade[2].v >= shade[1].v + shade[3].v:
		indices.append_array([start, start + 1, start + 2, start, start + 2, start + 3])
	else:
		indices.append_array([start + 1, start + 2, start + 3, start + 1, start + 3, start])


## Adds a quad; corners go clockwise seen from outside, corners 1 and 2 are the "top" ones for walls.
static func add_quad(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray,
		indices: PackedInt32Array, n: Vector3, corners: Array, color_bottom: Color, color_top: Color) -> void:
	var start := verts.size()
	for k in 4:
		verts.append(corners[k])
		normals.append(n)
		colors.append(color_top if k == 1 or k == 2 else color_bottom)
	indices.append_array([start, start + 1, start + 2, start, start + 2, start + 3])
