extends "res://tests/test_base.gd"
## Terrain from the seed: repeatable, start on land, seas exist, chunk meshes and the level-of-detail tree.


func run() -> void:
	var gen := TerrainGenerator.new(12345)
	var same := TerrainGenerator.new(12345)
	var other := TerrainGenerator.new(999)
	var equal := true
	var differs := false
	for i in 200:
		var x := i * 37 - 3000
		var z := i * 53 - 4000
		equal = equal and gen.height_at(x, z) == same.height_at(x, z)
		differs = differs or gen.height_at(x, z) != other.height_at(x, z)
	check(equal, "same seed, same terrain")
	check(differs, "another seed, another terrain")
	check(TerrainGenerator.new(9007199254740993).height_at(10, 10) is int, "64-bit seeds work")

	var sea := 0
	var land := 0
	var lowest := 1000
	var highest := -1000
	for x in range(-3000, 3000, 60):
		for z in range(-3000, 3000, 60):
			var h := gen.height_at(x, z)
			lowest = mini(lowest, h)
			highest = maxi(highest, h)
			if h <= gen.config.sea_level:
				sea += 1
			else:
				land += 1
	check(sea > 0 and land > 0, "seas and land (%d sea, %d land samples)" % [sea, land])
	check(lowest >= gen.config.sea_level - gen.config.ocean_depth - 1, "sea floor not deeper than the config")
	check(highest > 20, "hills and mountains rise (highest %d blocks)" % highest)

	for s in [1, 2, 3, 42, 777, 123456789]:
		var g := TerrainGenerator.new(s)
		var spawn := g.find_spawn()
		var h := g.height_at(spawn.x, spawn.y)
		check(h > g.config.sea_level + 1 and spawn.length() < 400, "seed %d: start on land near the centre %s" % [s, spawn])

	var c := gen.top_color(0, 0, gen.config.sea_level + 1, 0)
	check(c.r > c.g, "sand by the sea")
	check(gen.top_color(0, 0, gen.config.sea_level + gen.config.snow_height + 2, 0).b > 0.9, "snow on peaks")

	# chunk meshes
	var near := ChunkMesher.build(gen, Vector3i(0, 0, 0), true)
	var verts: PackedVector3Array = near.arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = near.arrays[Mesh.ARRAY_INDEX]
	check(verts.size() > 4 * 32 * 32 - 1, "detailed chunk has a top for every column")
	# ground (and trunks, houses) collide; grass tufts and flowers come last and don't
	var solid_ok: bool = near.faces.size() > 4 * 32 * 32 and near.faces.size() <= indices.size()
	for k in mini(near.faces.size(), 3000):
		solid_ok = solid_ok and near.faces[k] == verts[indices[k]]
	check(solid_ok, "detailed chunk has collision")
	var bs := gen.config.block_size
	var inside := true
	for v in verts:
		inside = inside and v.x >= -0.001 and v.z >= -0.001 and v.x <= 32 * bs + 0.001 and v.z <= 32 * bs + 0.001
	check(inside, "chunk stays within its area")
	var top_ok := true
	for k in range(0, verts.size(), 4):
		var n: Vector3 = near.arrays[Mesh.ARRAY_NORMAL][k]
		var on_grid := is_equal_approx(verts[k].x / bs, roundf(verts[k].x / bs)) and is_equal_approx(verts[k].z / bs, roundf(verts[k].z / bs))
		if n == Vector3.UP and on_grid:  # plants are off the column grid
			var col := Vector2i(floori(verts[k].x / bs + 0.01), floori(verts[k].z / bs + 0.01))
			top_ok = top_ok and is_equal_approx(verts[k].y, gen.height_at(col.x, col.y) * bs)
	check(top_ok, "top faces at the generator's heights")
	var far := ChunkMesher.build(gen, Vector3i(0, 0, 3), false)
	check(far.arrays[Mesh.ARRAY_VERTEX].size() < verts.size() * 2, "far chunks are not heavier than near ones")
	check(far.faces.is_empty() and not far.arrays.is_empty(), "far chunk without collision")
	check(ChunkMesher.chunk_columns(3) == 8 * ChunkMesher.chunk_columns(0), "far chunks cover more ground")

	# level-of-detail tree
	var center := Vector2(123.0, -456.0)
	var radius := 1200.0
	var leaves := LodTree.leaves(center, radius, 5)
	var no_overlap := true
	for i in leaves.size():
		for j in range(i + 1, leaves.size()):
			no_overlap = no_overlap and not LodTree.overlaps(leaves[i], leaves[j])
	check(no_overlap, "chunks never overlap (%d chunks)" % leaves.size())
	var covered := true
	for k in 300:
		var p := center + Vector2.from_angle(k * 2.4) * (radius * 0.9) * sqrt(float(k) / 300.0)
		var hits := leaves.filter(func(l: Vector3i) -> bool: return LodTree.rect(l).has_point(p)).size()
		covered = covered and hits == 1
	check(covered, "no holes: every point near the player is in exactly one chunk")
	var nearest: Array = leaves.filter(func(l: Vector3i) -> bool: return LodTree.rect(l).has_point(center))
	check(nearest.size() == 1 and nearest[0].z == 0, "the chunk under the player is the most detailed")
	check(leaves.any(func(l: Vector3i) -> bool: return l.z >= 3), "far chunks are coarse")
	var low := LodTree.leaves(center, 160.0 / gen.config.block_size, 5)
	var low_verts := 0
	for key in low:
		var built := ChunkMesher.build(gen, key, false)
		low_verts += built.arrays[Mesh.ARRAY_VERTEX].size() if not built.arrays.is_empty() else 0
	check(low.size() < 100 and low_verts < 500000,
		"phone-friendly on low quality (%d chunks, %d k vertices)" % [low.size(), low_verts / 1000])
	check(leaves.size() < 160, "not too many chunks on high quality (%d)" % leaves.size())
