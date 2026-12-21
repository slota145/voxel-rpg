extends "res://tests/test_base.gd"
## Regions and biomes (GDD 5.2): split of the world, levels from the distance, biomes from the climate,
## names, smooth borders, trees. Places of regions (GDD 5.3): capital villages and shrines.


func run() -> void:
	var gen := TerrainGenerator.new(42)
	var regions := gen.regions
	_test_regions(gen, regions)
	_test_levels(regions)
	_test_biomes(gen, regions)
	_test_trees(gen, regions)
	_test_places(gen, regions)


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
				# beside the centre: the capital village (no trees) is usually right at it
				var c := Vector2i(regions.center_of(id)) + Vector2i(320, 260)
				var village := gen.places.sites(gen, id).capital
				if village != Vector2i.MAX and Vector2(c - village).length() < 260:
					c = Vector2i(regions.center_of(id)) - Vector2i(320, 260)
				if regions.region_at(c.x, c.y) == id and gen.continent_at(c.x, c.y) > 0.4 \
						and gen.height_at(c.x, c.y) < gen.config.sea_level + gen.config.rock_height - 10:
					return c
	return Vector2i.ZERO


func _test_places(gen: TerrainGenerator, regions: WorldRegions) -> void:
	var capitals := 0
	var shrine_total := 0
	var flat := true
	var dry := true
	var inside := true
	var spaced := true
	var houses_ok := true
	var clear := true
	var ids := {}
	for z in range(-2, 3):
		for x in range(-2, 3):
			var id := Vector2i(x, z)
			var s := gen.places.sites(gen, id)
			var cfg := regions.config
			if s.has_capital():
				capitals += 1
				var c := s.capital
				inside = inside and regions.region_at(c.x, c.y) == id
				dry = dry and s.capital_height > gen.config.sea_level + 2
				for k in 12:
					var p := c + Vector2i(Vector2.from_angle(k * 0.52) * (cfg.village_radius - 2) * float(k % 3 + 1) / 3.0)
					flat = flat and gen.height_at(p.x, p.y) == s.capital_height
				# mine and farm sheds stand by their dungeon, not in the village
				var village := s.houses.filter(func(hs: RegionPlaces.House) -> bool:
					for site: RegionPlaces.DungeonSite in s.dungeons:
						if Vector2(hs.rect.get_center() - site.yard).length() < site.radius() + 6:
							return false
					return true)
				houses_ok = houses_ok and village.size() >= cfg.house_count.x
				for i in s.houses.size():
					var house := s.houses[i]
					for j in range(i + 1, s.houses.size()):
						houses_ok = houses_ok and not house.rect.intersects(s.houses[j].rect)
				for house: RegionPlaces.House in village:
					houses_ok = houses_ok and Vector2(house.rect.get_center() - c).length() < cfg.village_radius
				for tree in TreePlanter.trees_in(gen, Rect2i(c - Vector2i(80, 80), Vector2i(160, 160))):
					clear = clear and Vector2(tree.column - c).length() > cfg.village_radius
				check_capital_shrine(s)
			for shrine in s.shrines:
				shrine_total += int(not shrine.capital)
				ids[shrine.id] = true
				dry = dry and shrine.height > gen.config.sea_level + 2
				flat = flat and gen.height_at(shrine.column.x + 3, shrine.column.y - 2) == shrine.height
				inside = inside and regions.region_at(shrine.column.x, shrine.column.y) == id
				for other in s.shrines:
					if other != shrine and not shrine.capital and not other.capital:
						spaced = spaced and Vector2(other.column - shrine.column).length() >= cfg.shrine_spacing
	check(capitals >= 15, "most regions have a capital (%d of 25)" % capitals)
	check(shrine_total >= 25 * 3, "regions have shrines (%d outside capitals in 25 regions)" % shrine_total)
	check(inside, "capitals and shrines lie in their own region")
	check(dry and flat, "villages and shrine pads are dry, flat ground")
	check(spaced, "shrines keep apart")
	check(houses_ok, "villages: enough houses, none overlapping, all inside")
	check(clear, "no trees in villages")
	var first := gen.places.sites(gen, Vector2i(0, 0))
	var again := TerrainGenerator.new(42).places.sites(TerrainGenerator.new(42), Vector2i(0, 0))
	check(first.capital == again.capital and first.shrines.size() == again.shrines.size(), "same seed, same places")
	if not first.shrines.is_empty():
		var shrine := first.shrines[first.shrines.size() - 1]
		check(gen.places.shrine_by_id(gen, shrine.id).column == shrine.column, "shrines are found by id")
		check(not shrine.display_name().is_empty(), "shrines have names (%s)" % shrine.display_name())

	# a village chunk: houses are solid and the square is paved
	var village: RegionPlaces.Sites = null
	for z in range(-2, 3):
		for x in range(-2, 3):
			var s := gen.places.sites(gen, Vector2i(x, z))
			if village == null and s.has_capital():
				village = s
	var house := village.houses[0]
	var key := Vector3i(floori(house.rect.position.x / 32.0), floori(house.rect.position.y / 32.0), 0)
	var built := ChunkMesher.build(gen, key, true)
	var origin := ChunkMesher.chunk_origin(key)
	var bs := gen.config.block_size
	var wall_x := (house.rect.position.x - origin.x) * bs
	var mid_z := (house.rect.get_center().y - origin.y + 0.5) * bs
	var y := (house.floor_height + 3) * bs
	var hit := false
	for k in range(0, built.faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(Vector3(wall_x - 1.0, y, mid_z), Vector3(wall_x + 0.2, y, mid_z),
				built.faces[k], built.faces[k + 1], built.faces[k + 2]):
			hit = true
			break
	check(hit, "house walls are solid")
	var square := gen.top_color(village.capital.x + 2, village.capital.y, village.capital_height, 0)
	check(square.is_equal_approx(regions.config.square_color) or absf(square.r - regions.config.square_color.r) < 0.05,
		"the village square is paved")


func check_capital_shrine(s: RegionPlaces.Sites) -> void:
	var has := s.shrines.any(func(sh: RegionPlaces.Shrine) -> bool: return sh.capital and sh.column == s.capital)
	if not has:
		check(false, "capital %s has a shrine on its square" % s.region)
