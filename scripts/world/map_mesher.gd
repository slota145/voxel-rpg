class_name MapMesher
extends RefCounted
## The 3D world map as a block model of the discovered land (GDD 12): one block per ExplorationMap cell,
## undiscovered cells left out, so the explored area stands like a piece of carved terrain on its base.
## Region borders run as light lines over the tops; forests get little block trees.
## Pure data, safe on a worker thread. Map units: one cell = 1.0; heights exaggerated for readability.

const EXAGGERATION := 2.5
const WATER := Color(0.25, 0.55, 0.85)
const DEEP_WATER := Color(0.12, 0.3, 0.6)
const BORDER := Color(1.0, 0.92, 0.6)
## Half-width of a border line, in cells.
const BORDER_WIDTH := 0.09
## Most trees on one cell (in a thick forest).
const MAX_TREES := 4

## Returns {"arrays": mesh arrays or [], "cells": number of cells drawn,
## "regions": {region id: Vector4(sum of x, sum of top, sum of z, cells)} for the discovered cells of each region}.
## first_cell: the map's top-left cell; size: cells per side.
static func build(gen: TerrainGenerator, exploration: ExplorationMap, first_cell: Vector2i, size: int) -> Dictionary:
	var cell_cols := ExplorationMap.CELL
	var sea := gen.config.sea_level
	var base := height_units(gen, sea - gen.config.ocean_depth - 6)
	var n := size + 2
	var tops := PackedFloat32Array()  # displayed top in map units, NAN = not discovered
	var heights := PackedInt32Array()
	var mixes: Array = []  # biome values per cell (null when not discovered)
	tops.resize(n * n)
	heights.resize(n * n)
	mixes.resize(n * n)
	for j in n:
		for i in n:
			var cell := first_cell + Vector2i(i - 1, j - 1)
			var inside := i > 0 and j > 0 and i <= size and j <= size
			if not inside or not exploration.is_discovered(cell):
				tops[j * n + i] = NAN
				continue
			var cx := cell.x * cell_cols + cell_cols / 2
			var cz := cell.y * cell_cols + cell_cols / 2
			var h := gen.height_at(cx, cz)
			heights[j * n + i] = h
			mixes[j * n + i] = gen.regions.mix_at(cx, cz)
			tops[j * n + i] = height_units(gen, maxi(h, sea))

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var drawn := 0
	var regions := {}
	for j in range(1, size + 1):
		for i in range(1, size + 1):
			var y := tops[j * n + i]
			if is_nan(y):
				continue
			drawn += 1
			var h := heights[j * n + i]
			var mix: WorldRegions.Mix = mixes[j * n + i]
			var sum: Vector4 = regions.get(mix.region, Vector4.ZERO)
			regions[mix.region] = sum + Vector4(i - 0.5, y, j - 0.5, 1.0)
			var cell := first_cell + Vector2i(i - 1, j - 1)
			var top: Color
			var side: Color
			if h <= sea:
				top = WATER.lerp(DEEP_WATER, clampf(float(sea - h) / gen.config.ocean_depth, 0.0, 1.0))
				side = top.darkened(0.25)
			else:
				var drop := 0
				for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
					var other := tops[(j + d.y) * n + i + d.x]
					if not is_nan(other):
						drop = maxi(drop, h - heights[(j + d.y) * n + i + d.x])
				top = gen.top_color(cell.x * cell_cols, cell.y * cell_cols, h, drop / 4, mix)  # 16+ blocks between cells = rock
				side = gen.side_color(cell.x * cell_cols, cell.y * cell_cols, top)
			var x0 := float(i - 1)
			var z0 := float(j - 1)
			ChunkMesher.add_quad(verts, normals, colors, indices, Vector3.UP,
				[Vector3(x0, y, z0), Vector3(x0 + 1, y, z0), Vector3(x0 + 1, y, z0 + 1), Vector3(x0, y, z0 + 1)], top, top)
			for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var other := tops[(j + d.y) * n + i + d.x]
				var bottom := base if is_nan(other) else other
				if bottom >= y:
					continue
				ChunkMesher.add_wall(verts, normals, colors, indices, Vector3(d.x, 0, d.y), x0, x0 + 1, z0, z0 + 1,
					bottom, y, side.darkened(0.35 if is_nan(other) else 0.15), side)
			# a border line along edges shared with another region
			for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var other_mix: WorldRegions.Mix = mixes[(j + d.y) * n + i + d.x]
				if other_mix == null or other_mix.region == mix.region:
					continue
				var a := Vector3(x0, y + 0.02, z0)
				var b := Vector3(x0 + 1, y + 0.02, z0 + 1)
				if d.x < 0:
					b.x = x0 + BORDER_WIDTH
				elif d.x > 0:
					a.x = x0 + 1 - BORDER_WIDTH
				elif d.y < 0:
					b.z = z0 + BORDER_WIDTH
				else:
					a.z = z0 + 1 - BORDER_WIDTH
				ChunkMesher.add_quad(verts, normals, colors, indices, Vector3.UP,
					[Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z)], BORDER, BORDER)
			if h > sea + 1 and TerrainGenerator.is_grass(top):
				_add_trees(verts, normals, colors, indices, mix, cell, Vector3(x0, y, z0))
	_add_houses(gen, exploration, first_cell, size, regions, verts, normals, colors, indices)
	if verts.is_empty():
		return {"arrays": [], "cells": 0, "regions": {}}
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	return {"arrays": arrays, "cells": drawn, "regions": regions}


## Little block trees on a cell, as many as the biome's forest is thick.
static func _add_trees(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray,
		indices: PackedInt32Array, mix: WorldRegions.Mix, cell: Vector2i, corner: Vector3) -> void:
	var h := TerrainGenerator.hash_of(cell.x * 3 + 1, cell.y * 5 + 2)
	var count := int(mix.tree_density * MAX_TREES + float(h % 100) / 100.0)
	for k in mini(count, MAX_TREES):
		var hk := TerrainGenerator.hash_of(h, k)
		var p := corner + Vector3(0.2 + float(hk % 60) / 100.0, 0.0, 0.2 + float((hk >> 8) % 60) / 100.0)
		var color := mix.biome.canopy_color if hk % 2 else mix.biome.canopy_alt_color
		var s := 0.16 + float((hk >> 16) % 6) / 100.0
		TreePlanter.add_box(verts, normals, colors, indices, p - Vector3(s, 0, s), p + Vector3(s, s * 2.6, s), color, false)


## A terrain height (blocks) in map units.
static func height_units(gen: TerrainGenerator, blocks: int) -> float:
	return float(blocks) / ExplorationMap.CELL * EXAGGERATION


## Little houses of the villages in discovered cells.
static func _add_houses(gen: TerrainGenerator, exploration: ExplorationMap, first_cell: Vector2i, size: int,
		regions: Dictionary, verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray,
		indices: PackedInt32Array) -> void:
	var cell := float(ExplorationMap.CELL)
	for region: Vector2i in regions:
		var sites := gen.places.sites(gen, region)
		for house in sites.houses:
			var c := Vector2(house.rect.get_center())
			if not exploration.is_discovered(ExplorationMap.cell_of(Vector2i(c))):
				continue
			var p := c / cell - Vector2(first_cell)
			if p.x < 0 or p.y < 0 or p.x > size or p.y > size:
				continue
			var half := Vector2(house.rect.size) / cell / 2.0
			var y := height_units(gen, house.floor_height)
			var a := Vector3(p.x - half.x, y, p.y - half.y)
			var b := Vector3(p.x + half.x, y + 0.35, p.y + half.y)
			TreePlanter.add_box(verts, normals, colors, indices, a, b, house.wall, false)
			TreePlanter.add_box(verts, normals, colors, indices, a + Vector3(-0.06, 0.35, -0.06), b + Vector3(0.06, 0.22, 0.06),
				house.roof, false)
