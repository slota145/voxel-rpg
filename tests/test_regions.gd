extends "res://tests/test_base.gd"
## Regions and biomes (GDD 5.2): split of the world, levels from the distance, biomes from the climate,
## names, smooth borders, trees.


func run() -> void:
	var gen := TerrainGenerator.new(42)
	var regions := gen.regions
	_test_regions(gen, regions)
	_test_levels(regions)
	_test_biomes(gen, regions)
	_test_trees(gen, regions)


func _test_regions(gen: TerrainGenerator, regions: WorldRegions) -> void:
	var again := WorldRegions.new(42)
	var same := true
	for i in 200:
		var p := Vector2i(i * 997 - 90000, i * 613 - 50000)
		same = same and regions.region_at(p.x, p.y) == again.region_at(p.x, p.y)
	check(same, "same seed, same regions")
	var r := regions.region(regions.region_at(5000, -3000))
	check(r.name == again.region(r.id).name and not r.name.is_empty(), "same seed, same names (%s)" % r.name)
	check(r.name[0] == r.name[0].to_upper(), "names start with a capital letter")
	check(WorldRegions.new(7).region(r.id).name != r.name or WorldRegions.new(8).region(r.id).name != r.name,
		"another seed, other names")

	var names := {}
	for z in range(-3, 3):
		for x in range(-3, 3):
			names[regions.region(Vector2i(x, z)).name] = true
	check(names.size() >= 30, "names rarely repeat (%d different of 36)" % names.size())

	# average size along a long line: about config.region_size
	var changes := 0
	var last := regions.region_at(-60000, 1234)
	for x in range(-60000, 60000, 50):
		var id := regions.region_at(x, 1234)
		if id != last:
			changes += 1
			last = id
	var size := 120000.0 / maxi(changes, 1)
	var expected := regions.config.region_size
	check(size > expected * 0.5 and size < expected * 2.0, "regions about %d columns wide (%d)" % [expected, size])

	var start := regions.region(regions.start_region())
	check(start.id == regions.region_at(0, 0), "start region holds the centre")
	var spawn := gen.find_spawn()
	check(regions.region_at(spawn.x, spawn.y) == start.id, "the start is in the start region")
	check(start.biome.id == "meadow" and start.level_min == 1 and start.level_max == 10,
		"start region: meadows, levels 1-10 (%s %d-%d)" % [start.biome.id, start.level_min, start.level_max])
	check(start.display_name().contains(start.name), "shown name contains the made-up name (%s)" % start.display_name())


func _test_levels(regions: WorldRegions) -> void:
	check(regions.levels_for_ring(0) == Vector2i(1, 10) and regions.levels_for_ring(1) == Vector2i(10, 20),
		"first rings: 1-10, 10-20")
	check(regions.levels_for_ring(6) == Vector2i(55, 60), "last band 55-60")
	var end1 := regions.levels_for_ring(7)
	var end2 := regions.levels_for_ring(8)
	check(end1.x >= 60 and end2.x > end1.x, "end-game regions keep growing (%s, %s)" % [end1, end2])
	var rising := true
	var previous := 0
	for k in 12:
		var id := regions.region_at(k * 3000, 0)
		var level := regions.region(id).level_min
		rising = rising and level >= previous
		previous = level
	check(rising and previous > 30, "levels grow with the distance from the start (up to %d)" % previous)


func _test_biomes(gen: TerrainGenerator, regions: WorldRegions) -> void:
	var count := {}
	var mountain_height := []
	var meadow_height := []
	for z in range(-6, 6):
		for x in range(-6, 6):
			var id := Vector2i(x, z)
			var biome := regions.biome_of(id).id
			count[biome] = count.get(biome, 0) + 1
			var c := regions.center_of(id)
			if gen.continent_at(int(c.x), int(c.y)) < 0.4:
				continue  # near the sea everything is low
			var heights := 0.0
			for k in 16:
				var p := c + Vector2.from_angle(k * 0.4) * k * 40.0
				heights += gen.height_at(int(p.x), int(p.y))
			if biome == "mountains":
				mountain_height.append(heights / 16.0)
			elif biome == "meadow":
				meadow_height.append(heights / 16.0)
	check(count.size() == 3 and count.values().min() >= 10, "meadows, forests and mountains all appear %s" % count)
	if not mountain_height.is_empty() and not meadow_height.is_empty():
		var m: float = mountain_height.reduce(func(a: float, b: float) -> float: return a + b) / mountain_height.size()
		var l: float = meadow_height.reduce(func(a: float, b: float) -> float: return a + b) / meadow_height.size()
		check(m > l + 10.0, "mountain regions are higher than meadows (%.0f vs %.0f blocks)" % [m, l])
	else:
		check(false, "found inland mountain and meadow regions")

	# borders blend: the biome values change gradually
	var worst := 0.0
	var prev := regions.mix_at(-30000, 777)
	for x in range(-30000, 30000, 4):
		var mix := regions.mix_at(x, 777)
		worst = maxf(worst, absf(mix.hill_scale - prev.hill_scale))
		prev = mix
	check(worst < 0.08, "land blends across region borders (biggest jump %.3f)" % worst)


func _test_trees(gen: TerrainGenerator, regions: WorldRegions) -> void:
	var forest := _center_of_biome(gen, regions, "forest")
	var meadow := _center_of_biome(gen, regions, "meadow")
	var area := Vector2i(200, 200)
	var in_forest := TreePlanter.trees_in(gen, Rect2i(forest - area / 2, area))
	var in_meadow := TreePlanter.trees_in(gen, Rect2i(meadow - area / 2, area))
	check(in_forest.size() > 200, "forests are thick (%d trees on 100 x 100 m)" % in_forest.size())
	check(in_meadow.size() < in_forest.size() / 5, "meadows have few trees (%d)" % in_meadow.size())
	var giants := in_forest.filter(func(t: TreePlanter.Plant) -> bool: return t.giant)
	check(giants.size() > 0 and giants.size() < in_forest.size() / 5, "forests have a few giants (%d)" % giants.size())
	check(giants.all(func(t: TreePlanter.Plant) -> bool: return t.trunk_height >= 24 and t.width == 3 and t.balls.size() >= 16),
		"giants: tall thick trunk, crown of several balls")
	check(in_forest.all(func(t: TreePlanter.Plant) -> bool: return t.trunk_height >= 12),
		"forest trees are tall (trunks 6 m and more)")
	check(not in_meadow.any(func(t: TreePlanter.Plant) -> bool: return t.giant), "no giants on meadows")
	var on_land := true
	for tree in in_forest:
		on_land = on_land and tree.ground > gen.config.sea_level + 2 and tree.ground == gen.height_at(tree.column.x, tree.column.y)
	check(on_land, "trees stand on land, on the ground")
	var again := TreePlanter.trees_in(TerrainGenerator.new(42), Rect2i(forest - area / 2, area))
	check(again.size() == in_forest.size(), "same seed, same trees")
	var spawn := gen.find_spawn()
	check(TreePlanter.trees_in(gen, Rect2i(spawn - Vector2i(4, 4), Vector2i(9, 9))).is_empty(), "no tree on the start")

	var key := Vector3i(floori(forest.x / 32.0), floori(forest.y / 32.0), 0)
	var near := ChunkMesher.build(gen, key, true)
	var bare := 0
	var trees := TreePlanter.trees_in(gen, Rect2i(ChunkMesher.chunk_origin(key), Vector2i(32, 32)))
	check(not trees.is_empty(), "forest chunk has trees (%d)" % trees.size())
	var indices: PackedInt32Array = near.arrays[Mesh.ARRAY_INDEX]
	check(near.faces.size() < indices.size(), "tree tops have no collision")
	var verts: PackedVector3Array = near.arrays[Mesh.ARRAY_VERTEX]
	var tallest := -INF
	for v in verts:
		tallest = maxf(tallest, v.y)
	var tree := trees[0]
	check(tallest >= (tree.ground + tree.trunk_height) * gen.config.block_size, "trees rise above the ground")
	var trunk_hit := false
	var bs := gen.config.block_size
	var trunk_point := Vector3((tree.column.x - ChunkMesher.chunk_origin(key).x + 0.5) * bs, (tree.ground + 2) * bs,
		(tree.column.y - ChunkMesher.chunk_origin(key).y) * bs)
	for k in range(0, near.faces.size(), 3):
		var a: Vector3 = near.faces[k]
		var b: Vector3 = near.faces[k + 1]
		var c: Vector3 = near.faces[k + 2]
		if Geometry3D.segment_intersects_triangle(trunk_point + Vector3(0, 0, -1), trunk_point + Vector3(0, 0, 0.1), a, b, c):
			trunk_hit = true
			break
	check(trunk_hit, "trunks are solid")
	var far := ChunkMesher.build(gen, Vector3i(key.x >> 3, key.y >> 3, 3), false)
	bare = far.arrays[Mesh.ARRAY_VERTEX].size()
	check(bare < 60000, "far forest chunks stay light (%d vertices)" % bare)


func _center_of_biome(gen: TerrainGenerator, regions: WorldRegions, biome: String) -> Vector2i:
	for r in range(0, 8):
		for z in range(-r, r + 1):
			for x in range(-r, r + 1):
				var id := Vector2i(x, z)
				if regions.biome_of(id).id != biome:
					continue
				var c := Vector2i(regions.center_of(id))
				if gen.continent_at(c.x, c.y) > 0.4 and gen.height_at(c.x, c.y) < gen.config.sea_level + gen.config.rock_height - 10:
					return c
	return Vector2i.ZERO
