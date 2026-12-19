class_name MapMesher
extends RefCounted
## The 3D world map as a block model of the discovered land (GDD 12): one block per ExplorationMap cell,
## undiscovered cells left out, so the explored area stands like a piece of carved terrain on its base.
## Pure data, safe on a worker thread. Map units: one cell = 1.0; heights exaggerated for readability.

const EXAGGERATION := 2.5
const WATER := Color(0.25, 0.55, 0.85)
const DEEP_WATER := Color(0.12, 0.3, 0.6)

## Returns {"arrays": mesh arrays or [], "cells": number of cells drawn}.
## first_cell: the map's top-left cell; size: cells per side.
static func build(gen: TerrainGenerator, exploration: ExplorationMap, first_cell: Vector2i, size: int) -> Dictionary:
	var cell_cols := ExplorationMap.CELL
	var sea := gen.config.sea_level
	var base := height_units(gen, sea - gen.config.ocean_depth - 6)
	var n := size + 2
	var tops := PackedFloat32Array()  # displayed top in map units, NAN = not discovered
	var heights := PackedInt32Array()
	tops.resize(n * n)
	heights.resize(n * n)
	for j in n:
		for i in n:
			var cell := first_cell + Vector2i(i - 1, j - 1)
			var inside := i > 0 and j > 0 and i <= size and j <= size
			if not inside or not exploration.is_discovered(cell):
				tops[j * n + i] = NAN
				continue
			var h := gen.height_at(cell.x * cell_cols + cell_cols / 2, cell.y * cell_cols + cell_cols / 2)
			heights[j * n + i] = h
			tops[j * n + i] = height_units(gen, maxi(h, sea))

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var drawn := 0
	for j in range(1, size + 1):
		for i in range(1, size + 1):
			var y := tops[j * n + i]
			if is_nan(y):
				continue
			drawn += 1
			var h := heights[j * n + i]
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
				top = gen.top_color(cell.x * cell_cols, cell.y * cell_cols, h, drop / 4)  # 16+ blocks up or down between cells = rock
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
	if verts.is_empty():
		return {"arrays": [], "cells": 0}
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	return {"arrays": arrays, "cells": drawn}


## A terrain height (blocks) in map units.
static func height_units(gen: TerrainGenerator, blocks: int) -> float:
	return float(blocks) / ExplorationMap.CELL * EXAGGERATION
