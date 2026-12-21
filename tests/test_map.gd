extends "res://tests/test_base.gd"
## Discovering the world, the minimap and the 3D map: ExplorationMap, saving progress per world and character,
## MapPainter pictures, MapMesher model, and both maps in the real world scene.


func run() -> void:
	remove_tree("user://test_saves")
	_test_exploration()
	_test_progress_saves()
	var gen := TerrainGenerator.new(42)
	_test_painter(gen)
	_test_mesher(gen)
	await _test_world()
	remove_tree("user://test_saves")


func _test_exploration() -> void:
	var map := ExplorationMap.new()
	check(map.discovered_count() == 0 and not map.dirty, "nothing discovered at first")
	check(not map.is_discovered(Vector2i(0, 0)), "unknown cell is hidden")
	var changed := map.reveal(Vector2i(0, 0), 64.0)
	check(map.dirty and not changed.is_empty(), "revealing marks the map as changed")
	check(map.is_discovered(Vector2i(0, 0)) and map.is_discovered(Vector2i(-1, -1)), "cells around the point are discovered")
	check(not map.is_discovered(Vector2i(10, 0)), "far cells stay hidden")
	var count := map.discovered_count()
	# radius 64 columns = 4 cells: about pi * 4^2 cells
	check(count > 40 and count < 60, "round area discovered (%d cells)" % count)
	check(map.reveal(Vector2i(0, 0), 64.0).is_empty(), "revealing the same place changes nothing")
	check(changed.size() == 4, "area around 0,0 touches four tiles (%d)" % changed.size())
	map.reveal(Vector2i(-5000, 7000), 30.0)
	var copy := ExplorationMap.from_dict(JSON.parse_string(JSON.stringify(map.to_dict())))
	check(copy.discovered_count() == map.discovered_count(), "saved and loaded the same (%d)" % copy.discovered_count())
	check(copy.is_discovered(ExplorationMap.cell_of(Vector2i(-5000, 7000))), "far area survives saving")
	var other := ExplorationMap.from_dict({"cell": 99, "tile": 64, "tiles": {}})
	check(other.discovered_count() == 0, "a different layout starts fresh")


func _test_progress_saves() -> void:
	var saves := SaveStore.new("user://test_saves")
	var w: Dictionary = saves.create_world("A", "1")
	var w2: Dictionary = saves.create_world("B", "2")
	var c: Dictionary = saves.create_character("Aria")
	var c2: Dictionary = saves.create_character("Bo")
	check(saves.load_progress(w.id, c.id).exploration.discovered_count() == 0, "new character sees nothing")
	var progress := WorldProgress.new()
	var map := progress.exploration
	map.reveal(Vector2i(100, 100), 80.0)
	check(progress.discover_shrine("0_0_1") and not progress.discover_shrine("0_0_1"), "a shrine is discovered once")
	check(saves.save_progress(w.id, c.id, progress) and not progress.is_dirty(), "progress saved")
	var loaded := saves.load_progress(w.id, c.id)
	check(loaded.has_shrine("0_0_1") and not loaded.has_shrine("0_0_2"), "discovered shrines saved")
	var other_progress := WorldProgress.new()
	var other := other_progress.exploration
	other.reveal(Vector2i(0, 0), 40.0)
	saves.save_progress(w2.id, c.id, other_progress)
	saves.save_progress(w.id, c2.id, other_progress)
	check(saves.load_progress(w.id, c.id).exploration.discovered_count() == map.discovered_count(), "progress loaded")
	check(saves.load_progress(w.id, c2.id).exploration.discovered_count() == other.discovered_count(),
		"another character has its own discoveries")
	check(not saves.save_progress("../x", c.id, progress), "bad ids are refused")
	saves.delete_world(w.id)
	check(saves.load_progress(w.id, c.id).exploration.discovered_count() == 0, "deleting a world deletes its progress")
	check(saves.load_progress(w2.id, c.id).exploration.discovered_count() > 0, "other worlds keep their progress")
	saves.delete_character(c.id)
	check(saves.load_progress(w2.id, c.id).exploration.discovered_count() == 0, "deleting a character deletes its progress")


func _test_painter(gen: TerrainGenerator) -> void:
	var spawn := gen.find_spawn()
	var tile := MapPainter.tile_of(spawn)
	var img := MapPainter.paint_tile(gen, tile)
	check(img.get_width() == MapPainter.TILE_PX, "terrain picture size")
	var origin := tile * MapPainter.tile_columns()
	var local := (spawn - origin) / MapPainter.PIXEL
	var land := img.get_pixelv(local)
	check(not _blue(land), "land at the spawn is not blue (%s)" % land)
	var sea := _find_sea(gen)
	var sea_tile := MapPainter.tile_of(sea)
	var sea_img := MapPainter.paint_tile(gen, sea_tile)
	var sea_px := sea_img.get_pixelv((sea - sea_tile * MapPainter.tile_columns()) / MapPainter.PIXEL)
	check(_blue(sea_px), "sea is blue (%s)" % sea_px)

	var map := ExplorationMap.new()
	map.reveal(Vector2i(8, 8), 40.0)
	var fog := MapPainter.paint_fog(map, Vector2i(-5, -5), 10)
	check(fog.get_pixel(5, 5).a == 0.0, "discovered cell is clear")
	check(fog.get_pixel(0, 0).a == 1.0, "undiscovered cell is fogged")


func _test_mesher(gen: TerrainGenerator) -> void:
	var map := ExplorationMap.new()
	check(MapMesher.build(gen, map, Vector2i(-8, -8), 16).cells == 0, "empty map when nothing is discovered")
	var spawn := gen.find_spawn()
	map.reveal(spawn, 64.0)
	var cell := ExplorationMap.cell_of(spawn)
	var result := MapMesher.build(gen, map, cell - Vector2i(8, 8), 16)
	check(result.cells == map.discovered_count(), "one block per discovered cell (%d)" % result.cells)
	var verts: PackedVector3Array = result.arrays[Mesh.ARRAY_VERTEX]
	var bounds := AABB(verts[0], Vector3.ZERO)
	for v in verts:
		bounds = bounds.expand(v)
	check(bounds.size.x <= 10.0 and bounds.size.z <= 10.0, "model covers only the discovered area (%s)" % bounds.size)
	var cut := MapMesher.build(gen, map, cell + Vector2i(2, 2), 16)
	check(cut.cells < result.cells and cut.cells > 0, "cells outside the model are left out")


func _test_world() -> void:
	root.size = Vector2i(1280, 720)
	var w: Dictionary = game.saves.create_world("Map", "42")
	var c: Dictionary = game.saves.create_character("Mapper")
	game.world_id = w.id
	game.character_id = c.id
	change_scene_to_file(game.WORLD)
	await wait_frames(2)
	var world := current_scene
	for i in 1500:
		await process_frame
		if not world.loading:
			break
	check(not world.loading, "world loaded")
	var banner: RegionBanner = world.get_node("%RegionBanner")
	var gen: TerrainGenerator = world.generator
	var start_region := gen.regions.region(gen.regions.start_region())
	await wait_frames(40)
	check(banner.shown_text() == start_region.display_name() and banner.modulate.a > 0.5,
		"region name shown after loading (%s, %.2f)" % [banner.shown_text(), banner.modulate.a])
	var minimap: Minimap = world.get_node("%Minimap")
	var map: WorldMap = world.get_node("%WorldMap")
	check(minimap.is_visible_in_tree() and not map.visible, "minimap shown, map closed")
	check(world.exploration.discovered_count() > 100, "land around the start is discovered (%d)" % world.exploration.discovered_count())
	for i in 300:
		await process_frame
		if minimap.ready_tiles() >= 9:
			break
	check(minimap.ready_tiles() >= 9, "minimap pictures painted (%d)" % minimap.ready_tiles())
	var before: int = world.exploration.discovered_count()
	var player: Player = world.get_node("%Player")
	player.global_position += Vector3(80, 0, 0)
	player.global_position.y = player.ground_height(player.global_position) + 0.5
	await create_timer(world.REVEAL_INTERVAL * 2.0).timeout  # headless frames are fast: wait by the clock
	await wait_frames(2)
	check(world.exploration.discovered_count() > before, "walking discovers more")

	var key := InputEventAction.new()
	key.action = "map"
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await wait_frames(2)
	check(map.visible and paused, "M opens the map and pauses the game")
	check(not minimap.is_visible_in_tree(), "minimap hidden under the map")
	for i in 300:
		await process_frame
		if map.is_built():
			break
	check(map.is_built() and map.cells_drawn() == _cells_in(world.exploration, map),
		"map model shows the discovered cells (%d)" % map.cells_drawn())
	check(map.region_labels().any(func(t: String) -> bool: return t.contains(start_region.name)),
		"map names the discovered region %s" % [map.region_labels()])
	var d := map.distance
	map.zoom(0.5)
	check(map.distance < d, "map zooms")
	map.turn(1.0)
	check(absf(map.yaw - 1.0) < 0.001, "map turns")
	var esc := InputEventAction.new()
	esc.action = "pause"
	esc.pressed = true
	Input.parse_input_event(esc)
	Input.flush_buffered_events()
	await wait_frames(2)
	check(not map.visible and not paused and not world.paused, "Esc closes the map, back to the game")

	minimap.open_requested.emit()
	await wait_frames(2)
	check(map.visible, "tapping the minimap opens the map")
	map.close()
	await wait_frames(2)
	check(not paused, "closing the map resumes the game")

	# shrines: walking up to one discovers it, the map lists it, fast travel takes the player there
	var bs := gen.config.block_size
	var home := player.global_position
	var column := Vector2i(floori(home.x / bs), floori(home.z / bs))
	var near := gen.places.shrines_near(gen, column, 4000.0)
	near.sort_custom(func(a: RegionPlaces.Shrine, b: RegionPlaces.Shrine) -> bool:
		return Vector2(a.column - column).length() < Vector2(b.column - column).length())
	check(not near.is_empty(), "there are shrines around the start")
	if not near.is_empty():
		var shrine: RegionPlaces.Shrine = near[0]
		check(not world.progress.has_shrine(shrine.id), "shrines start undiscovered")
		await _teleport(world, player, shrine.column + Vector2i(4, 4))
		world.update_shrines()
		check(world.progress.has_shrine(shrine.id), "walking up to a shrine discovers it")
		check(banner.shown_text() == tr("SHRINE_DISCOVERED"), "the discovery is announced")
		var view := world.get_node_or_null("Shrines/Shrine_" + shrine.id) as ShrineView
		check(view != null and view.discovered, "the shrine stands in the world and glows")
		check(minimap.shrines.has(shrine), "the minimap shows the discovered shrine")

		await _teleport(world, player, column)
		world.open_map()
		for i in 300:
			await process_frame
			if map.is_built():
				break
		check(map.discovered_shrines().has(shrine), "the map knows the discovered shrine")
		map.show_list()
		await wait_frames(2)
		check(map._list.visible and map._list_rows.get_child_count() >= 1, "the shrine list opens")
		map.select(shrine)
		check(map.selected == shrine and map._selection.visible, "a shrine can be picked")
		map._travel_button.pressed.emit()
		check(not map.visible and world.loading and player.frozen, "travelling closes the map and loads the land there")
		for i in 1500:
			await process_frame
			if not world.loading:
				break
		await physics(30)
		var at := Vector2(player.global_position.x, player.global_position.z) / bs
		check(not world.loading and at.distance_to(Vector2(shrine.column)) < 10.0,
			"fast travel arrives at the shrine (%.1f columns away)" % at.distance_to(Vector2(shrine.column)))
		check(player.is_on_floor(), "standing on the ground after travel")

	# dungeons: an entrance on discovered land gets a marker on the map
	var me: Vector2i = world.player_column()
	var mine: RegionPlaces.DungeonSite = null
	var mine_region := gen.regions.region_at(me.x, me.y)
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			for site in gen.places.sites(gen, mine_region + Vector2i(dx, dz)).dungeons:
				if mine == null or Vector2(site.yard - me).length() < Vector2(mine.yard - me).length():
					mine = site
	check(mine != null, "there is a dungeon entrance around")
	if mine:
		await _teleport(world, player, mine.yard + mine.dir * -8)
		world.open_map()
		for i in 300:
			await process_frame
			if map.is_built():
				break
		check(map.dungeon_markers().has(mine.id), "the map marks the discovered dungeon (%s in %s)" % [mine.id, map.dungeon_markers()])
		map.close()
		await wait_frames(2)

	var count: int = world.exploration.discovered_count()
	var shrines: int = world.progress.shrines.size()
	world.quit_to_menu()
	await wait_frames(3)
	var saved: WorldProgress = game.saves.load_progress(w.id, c.id)
	check(saved.exploration.discovered_count() == count and saved.shrines.size() == shrines,
		"discoveries saved on quit (%d cells, %d shrines)" % [count, shrines])


## Puts the player on a column and waits until the land there is built.
func _teleport(world: Node, player: Player, column: Vector2i) -> void:
	var gen: TerrainGenerator = world.generator
	var bs := gen.config.block_size
	player.frozen = true
	player.global_position = Vector3((column.x + 0.5) * bs, gen.height_at(column.x, column.y) * bs + 0.1, (column.y + 0.5) * bs)
	var terrain: TerrainStreamer = world.get_node("%Terrain")
	for i in 1500:
		await process_frame
		if terrain.is_ready_at(player.global_position):
			break
	player.frozen = false


func physics(count: int) -> void:
	for i in count:
		await physics_frame


func _cells_in(exploration: ExplorationMap, map: WorldMap) -> int:
	var first: Vector2i = map._first_cell
	var n := 0
	for z in WorldMap.MAP_CELLS:
		for x in WorldMap.MAP_CELLS:
			if exploration.is_discovered(first + Vector2i(x, z)):
				n += 1
	return n


func _blue(c: Color) -> bool:
	return c.b > c.r + 0.15 and c.b > c.g


func _find_sea(gen: TerrainGenerator) -> Vector2i:
	for r in range(100, 4000, 50):
		for k in 16:
			var p := Vector2i(Vector2.from_angle(k * TAU / 16) * r)
			if gen.height_at(p.x, p.y) < gen.config.sea_level - 6:
				return p
	return Vector2i.MAX
